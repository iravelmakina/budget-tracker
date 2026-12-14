import Combine
import XCTest
@testable import BudgetTracker

/// Answers every request of a session with what `handler` returns, so the API client is tested
/// without the network. The handler and the request count are shared static state, reset in `setUp`.
final class MockURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var _handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    private static var _requests: [URLRequest] = []

    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))? {
        get { lock.withLock { _handler } }
        set { lock.withLock { _handler = newValue } }
    }

    static var requests: [URLRequest] { lock.withLock { _requests } }

    static func reset() {
        lock.withLock {
            _handler = nil
            _requests = []
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.withLock { Self._requests.append(request) }
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class ExchangeRatesTests: XCTestCase {
    private let rates = ExchangeRates(date: Date(timeIntervalSince1970: 0), uahPerUnit: ["USD": 40, "EUR": 50])

    func testConvertsThroughHryvnia() {
        XCTAssertEqual(rates.convert(10, from: "USD", to: "EUR"), 8)
        XCTAssertEqual(rates.convert(10, from: "EUR", to: "UAH"), 500)
        XCTAssertEqual(rates.price(of: "UAH", in: "USD"), Decimal(string: "0.025"))
    }

    func testHryvniaIsAlwaysOneAndUnknownCurrenciesGiveNil() {
        XCTAssertEqual(rates.uahPerUnit["UAH"], 1)
        XCTAssertEqual(rates.price(of: "UAH", in: "UAH"), 1)
        XCTAssertNil(rates.convert(1, from: "JPY", to: "UAH"))
        XCTAssertNil(rates.convert(1, from: "UAH", to: "JPY"))
    }
}

final class NBUExchangeRateServiceTests: XCTestCase {
    private let suiteName = "NBUExchangeRateServiceTests"
    private var defaults: UserDefaults!
    private var session: URLSession!
    /// The service's clock; tests move it forward instead of waiting.
    private var currentTime = Date(timeIntervalSince1970: 1_800_000_000)

    private let nbuJSON = Data("""
    [{"r030":840,"txt":"Долар США","rate":45.3354,"cc":"USD","exchangedate":"15.12.2026","special":"N"},
     {"r030":978,"txt":"Євро","rate":48.785,"cc":"EUR","exchangedate":"15.12.2026","special":null}]
    """.utf8)

    override func setUp() {
        super.setUp()
        MockURLProtocol.reset()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        session = URLSession(configuration: configuration)
    }

    override func tearDown() {
        MockURLProtocol.reset()
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeService(cacheLifetime: TimeInterval = 3600) -> NBUExchangeRateService {
        NBUExchangeRateService(session: session, defaults: defaults, cacheLifetime: cacheLifetime) { [unowned self] in
            self.currentTime
        }
    }

    private func respond(status: Int = 200, body: Data) {
        MockURLProtocol.handler = { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (response, body)
        }
    }

    /// Subscribes, waits for the single result and records whether it arrived on the main thread.
    private func fetch(from service: NBUExchangeRateService) -> (Result<ExchangeRates, ExchangeRateError>?, onMain: Bool) {
        let done = expectation(description: "rates")
        var result: Result<ExchangeRates, ExchangeRateError>?
        var onMain = false
        let subscription = service.latestRates().sink(
            receiveCompletion: { completion in
                if case .failure(let error) = completion { result = .failure(error) }
                onMain = Thread.isMainThread
                done.fulfill()
            },
            receiveValue: { rates in result = .success(rates) }
        )
        wait(for: [done], timeout: 5)
        subscription.cancel()
        return (result, onMain)
    }

    func testDecodesNBURatesExactlyAndDeliversOnMain() throws {
        respond(body: nbuJSON)

        let (result, onMain) = fetch(from: makeService())
        let rates = try XCTUnwrap(result).get()

        XCTAssertEqual(rates.uahPerUnit["USD"], Decimal(string: "45.3354"), "no Double noise")
        XCTAssertEqual(rates.uahPerUnit["EUR"], Decimal(string: "48.785"))
        XCTAssertEqual(rates.uahPerUnit["UAH"], 1)
        var kyiv = Calendar(identifier: .gregorian)
        kyiv.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Kyiv"))
        XCTAssertEqual(kyiv.dateComponents([.year, .month, .day], from: rates.date), DateComponents(year: 2026, month: 12, day: 15))
        XCTAssertTrue(onMain)
        XCTAssertEqual(MockURLProtocol.requests.map(\.url), [NBUExchangeRateService.endpoint])
    }

    func testFreshCacheAnswersWithoutARequest() throws {
        respond(body: nbuJSON)
        let service = makeService()

        let first = try XCTUnwrap(fetch(from: service).0).get()
        currentTime += 59 * 60
        let second = try XCTUnwrap(fetch(from: service).0).get()

        XCTAssertEqual(first, second)
        XCTAssertEqual(MockURLProtocol.requests.count, 1)
    }

    func testExpiredCacheIsFetchedAgain() throws {
        respond(body: nbuJSON)
        let service = makeService()
        _ = fetch(from: service)

        currentTime += 61 * 60
        respond(body: Data(#"[{"cc":"USD","rate":46.1,"exchangedate":"16.12.2026"}]"#.utf8))
        let rates = try XCTUnwrap(fetch(from: service).0).get()

        XCTAssertEqual(MockURLProtocol.requests.count, 2)
        XCTAssertEqual(rates.uahPerUnit["USD"], Decimal(string: "46.1"))
    }

    func testCacheSurvivesARelaunch() throws {
        respond(body: nbuJSON)
        _ = fetch(from: makeService())
        MockURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }

        // A new service on the same defaults is what the next app launch looks like.
        let rates = try XCTUnwrap(fetch(from: makeService()).0).get()

        XCTAssertEqual(rates.uahPerUnit["USD"], Decimal(string: "45.3354"))
        XCTAssertEqual(MockURLProtocol.requests.count, 1, "still fresh, so no request")
    }

    func testFailedRefreshReturnsTheLastGoodRates() throws {
        respond(body: nbuJSON)
        let service = makeService()
        _ = fetch(from: service)

        currentTime += 2 * 60 * 60
        respond(status: 500, body: Data())
        let rates = try XCTUnwrap(fetch(from: service).0).get()

        XCTAssertEqual(MockURLProtocol.requests.count, 2, "it did try again")
        XCTAssertEqual(rates.uahPerUnit["EUR"], Decimal(string: "48.785"))
    }

    func testServerErrorWithoutCacheFails() {
        respond(status: 503, body: Data())

        XCTAssertEqual(fetch(from: makeService()).0, .failure(.badStatus(503)))
    }

    func testUnreadableAnswerFails() {
        respond(body: Data(#"{"message":"maintenance"}"#.utf8))

        XCTAssertEqual(fetch(from: makeService()).0, .failure(.invalidResponse))
    }

    func testNoConnectionFails() throws {
        MockURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }

        let result = try XCTUnwrap(fetch(from: makeService()).0)

        guard case .failure(.network) = result else {
            return XCTFail("expected a network error, got \(result)")
        }
    }

    func testServiceIsReleasedAfterARequest() {
        respond(body: nbuJSON)
        weak var weakService: NBUExchangeRateService?

        autoreleasepool {
            let service = makeService()
            weakService = service
            _ = fetch(from: service)
        }

        XCTAssertNil(weakService)
    }
}
