import Combine
import XCTest
@testable import BudgetTracker

/// Answers with the given results in order (the last one repeats), on the main thread like the real service.
private final class ScriptedExchangeRateService: ExchangeRateService {
    private var results: [Result<ExchangeRates, ExchangeRateError>]

    init(_ results: [Result<ExchangeRates, ExchangeRateError>]) {
        self.results = results
    }

    func latestRates() -> AnyPublisher<ExchangeRates, ExchangeRateError> {
        let next = results.count > 1 ? results.removeFirst() : results[0]
        return next.publisher.receive(on: DispatchQueue.main).eraseToAnyPublisher()
    }
}

@MainActor
final class SettingsRatesTests: XCTestCase {
    private let english = Locale(identifier: "en_US")

    private func makeViewModel(
        service: ExchangeRateService = FixedExchangeRateService(),
        settings: SettingsRepository = InMemorySettingsRepository()
    ) -> SettingsViewModel {
        SettingsViewModel(
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(),
            settingsRepository: settings,
            exchangeRateService: service,
            locale: english
        )
    }

    /// Waits until the rates request has finished (the service delivers asynchronously on main).
    private func waitForRates(_ viewModel: SettingsViewModel) {
        let finished = expectation(description: "rates request finished")
        let subscription = viewModel.$isLoadingRates
            .filter { !$0 }
            .first()
            .sink { _ in finished.fulfill() }
        wait(for: [finished], timeout: 5)
        subscription.cancel()
    }

    func testShowsLoadingThenEveryOtherCurrencyInTheBaseCurrency() {
        let viewModel = makeViewModel()
        XCTAssertEqual(viewModel.ratesState, .loading)
        XCTAssertTrue(viewModel.isLoadingRates)

        waitForRates(viewModel)

        XCTAssertEqual(viewModel.ratesState, .loaded(
            rows: [
                .init(code: "USD", title: "1 USD", value: "45.3354 UAH"),
                .init(code: "EUR", title: "1 EUR", value: "48.785 UAH"),
                .init(code: "GBP", title: "1 GBP", value: "58.4116 UAH"),
                .init(code: "PLN", title: "1 PLN", value: "10.9248 UAH")
            ],
            source: "National Bank of Ukraine, Dec 15, 2026"
        ))
    }

    func testRowsFollowTheBaseCurrency() {
        let settings = InMemorySettingsRepository()
        let viewModel = makeViewModel(settings: settings)
        waitForRates(viewModel)

        settings.setBaseCurrency("EUR")

        guard case .loaded(let rows, _) = viewModel.ratesState else {
            return XCTFail("expected rates, got \(viewModel.ratesState)")
        }
        XCTAssertEqual(rows.map(\.code), ["UAH", "USD", "GBP", "PLN"], "EUR itself is not listed")
        XCTAssertEqual(rows.first, .init(code: "UAH", title: "1 UAH", value: "0.0205 EUR"))
        XCTAssertEqual(rows[1].value, "0.9293 EUR")
    }

    func testFailureWithoutRatesShowsTheError() {
        let viewModel = makeViewModel(service: FixedExchangeRateService(error: .network("offline")))

        waitForRates(viewModel)

        XCTAssertEqual(viewModel.ratesState, .failed(message: "No connection: offline"))
    }

    func testFailedRefreshKeepsTheShownRates() {
        let service = ScriptedExchangeRateService([
            .success(FixedExchangeRateService.sample),
            .failure(.badStatus(500))
        ])
        let viewModel = makeViewModel(service: service)
        waitForRates(viewModel)
        let shown = viewModel.ratesState

        viewModel.loadRates()
        XCTAssertTrue(viewModel.isLoadingRates)
        XCTAssertEqual(viewModel.ratesState, shown, "old rows stay while refreshing")
        waitForRates(viewModel)

        XCTAssertEqual(viewModel.ratesState, shown)
    }

    func testReleasedWhileARequestIsPending() {
        weak var weakViewModel: SettingsViewModel?

        autoreleasepool {
            let viewModel = makeViewModel()
            weakViewModel = viewModel
            XCTAssertTrue(viewModel.isLoadingRates) // the request is still queued on main
        }

        XCTAssertNil(weakViewModel)
    }
}
