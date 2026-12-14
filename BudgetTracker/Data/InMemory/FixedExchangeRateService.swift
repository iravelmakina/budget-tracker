import Combine
import Foundation

/// `ExchangeRateService` with rates fixed in code: a fake for tests and UI-test launches, so they never
/// touch the network and always see the same numbers. Same delivery rule as the real one: main thread.
final class FixedExchangeRateService: ExchangeRateService {
    /// Real NBU rates for 15.12.2026, so the numbers on screen look familiar.
    static let sample = ExchangeRates(
        date: DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(identifier: "Europe/Kyiv"),
                             year: 2026, month: 12, day: 15).date ?? Date(timeIntervalSince1970: 0),
        uahPerUnit: [
            "USD": Decimal(string: "45.3354") ?? 0,
            "EUR": Decimal(string: "48.785") ?? 0,
            "GBP": Decimal(string: "58.4116") ?? 0,
            "PLN": Decimal(string: "10.9248") ?? 0
        ]
    )

    private let result: Result<ExchangeRates, ExchangeRateError>

    init(rates: ExchangeRates = FixedExchangeRateService.sample) {
        result = .success(rates)
    }

    /// A service that always fails, to test error states.
    init(error: ExchangeRateError) {
        result = .failure(error)
    }

    func latestRates() -> AnyPublisher<ExchangeRates, ExchangeRateError> {
        result.publisher
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }
}
