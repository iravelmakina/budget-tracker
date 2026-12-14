import Combine
import Foundation

/// `ExchangeRateService` backed by the National Bank of Ukraine's public API (no key needed).
/// NBU publishes how many UAH one unit of each currency costs, which fits UAH as the default base currency.
///
/// - Network: `URLSession.dataTaskPublisher` (Combine). The answer is checked and decoded on the session's
///   background queue; the result is delivered on the main thread.
/// - Cache: the last good rates are kept in memory and in `UserDefaults` (so they survive relaunches).
///   While they are younger than `cacheLifetime`, no request is made at all. If a request fails, the last
///   good rates are returned instead of the error, so the app still shows rates offline.
/// - `session`, `defaults` and `now` are injected so tests use a mocked `URLProtocol`, their own
///   defaults suite and a fixed clock.
final class NBUExchangeRateService: ExchangeRateService {
    // A literal that is a valid URL, so this cannot fail.
    static let endpoint = URL(string: "https://bank.gov.ua/NBUStatService/v1/statdirectory/exchange?json")!
    static let cacheKey = "nbuExchangeRatesCache"

    private let session: URLSession
    private let defaults: UserDefaults
    private let cacheLifetime: TimeInterval
    private let now: () -> Date
    /// The cache is written on the session's queue and read on the caller's, so it is guarded.
    private let lock = NSLock()
    private var cache: CachedRates?

    init(
        session: URLSession = .shared,
        defaults: UserDefaults = .standard,
        cacheLifetime: TimeInterval = 60 * 60,
        now: @escaping () -> Date = Date.init
    ) {
        self.session = session
        self.defaults = defaults
        self.cacheLifetime = cacheLifetime
        self.now = now
        cache = defaults.data(forKey: Self.cacheKey).flatMap { try? JSONDecoder().decode(CachedRates.self, from: $0) }
    }

    func latestRates() -> AnyPublisher<ExchangeRates, ExchangeRateError> {
        if let cached = cachedRates(), now().timeIntervalSince(cached.savedAt) < cacheLifetime {
            return Just(cached.rates)
                .setFailureType(to: ExchangeRateError.self)
                .receive(on: DispatchQueue.main)
                .eraseToAnyPublisher()
        }
        return session.dataTaskPublisher(for: Self.endpoint)
            .mapError { ExchangeRateError.network($0.localizedDescription) }
            .flatMap { output in Self.parse(data: output.data, response: output.response).publisher }
            .handleEvents(receiveOutput: { [weak self] rates in self?.save(rates) })
            .catch { [weak self] error -> AnyPublisher<ExchangeRates, ExchangeRateError> in
                // Offline or a bad answer: the last good rates are better than nothing.
                guard let stale = self?.cachedRates() else {
                    return Fail(error: error).eraseToAnyPublisher()
                }
                return Just(stale.rates).setFailureType(to: ExchangeRateError.self).eraseToAnyPublisher()
            }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    // MARK: - Parsing

    /// One element of NBU's JSON array, e.g. `{"cc": "USD", "rate": 45.3354, "exchangedate": "15.12.2026", ...}`.
    private struct NBURate: Decodable {
        let cc: String
        let rate: Double
        let exchangedate: String
    }

    /// Internal (not private) so tests can call it directly.
    static func parse(data: Data, response: URLResponse) -> Result<ExchangeRates, ExchangeRateError> {
        guard let http = response as? HTTPURLResponse else { return .failure(.invalidResponse) }
        guard (200..<300).contains(http.statusCode) else { return .failure(.badStatus(http.statusCode)) }
        guard let items = try? JSONDecoder().decode([NBURate].self, from: data),
              let first = items.first,
              let date = dateFormatter.date(from: first.exchangedate) else {
            return .failure(.invalidResponse)
        }
        var uahPerUnit: [String: Decimal] = [:]
        for item in items {
            // JSON numbers arrive as Double. Going through the shortest text ("45.3354") gives the exact
            // Decimal; `Decimal(item.rate)` would keep binary noise like 45.33540000000000512.
            guard let rate = Decimal(string: String(item.rate), locale: posixLocale), rate > 0 else { continue }
            uahPerUnit[item.cc] = rate
        }
        return .success(ExchangeRates(date: date, uahPerUnit: uahPerUnit))
    }

    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    /// NBU dates look like "15.12.2026" and are Kyiv dates.
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = posixLocale
        formatter.timeZone = TimeZone(identifier: "Europe/Kyiv")
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }()

    // MARK: - Cache

    /// What is saved: the rates (as text, so no Double rounding on the way) and when they were fetched.
    private struct CachedRates: Codable {
        let date: Date
        let uahPerUnit: [String: String]
        let savedAt: Date

        var rates: ExchangeRates {
            ExchangeRates(date: date, uahPerUnit: uahPerUnit.compactMapValues { Decimal(string: $0, locale: NBUExchangeRateService.posixLocale) })
        }
    }

    private func cachedRates() -> CachedRates? {
        lock.withLock { cache }
    }

    private func save(_ rates: ExchangeRates) {
        let cached = CachedRates(
            date: rates.date,
            uahPerUnit: rates.uahPerUnit.mapValues { NSDecimalNumber(decimal: $0).stringValue },
            savedAt: now()
        )
        lock.withLock { cache = cached }
        if let data = try? JSONEncoder().encode(cached) {
            defaults.set(data, forKey: Self.cacheKey)
        }
    }
}
