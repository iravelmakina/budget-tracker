import Combine
import Foundation

/// Where features get exchange rates from. Features see only this protocol (no URLSession types);
/// `App` picks the implementation: the NBU API on device, fixed rates under tests.
///
/// `latestRates()` delivers one value and finishes, or fails, always on the main thread.
/// Implementations may answer from a cache, so calling it often is cheap.
protocol ExchangeRateService: AnyObject {
    func latestRates() -> AnyPublisher<ExchangeRates, ExchangeRateError>
}

enum ExchangeRateError: Error, Equatable, LocalizedError {
    /// No connection, timeout and other transport failures, with a readable reason.
    case network(String)
    /// The server answered with a non-success HTTP status.
    case badStatus(Int)
    /// The response could not be read as rates.
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .network(let reason):
            return "No connection: \(reason)"
        case .badStatus(let code):
            return "The rates server answered with error \(code)."
        case .invalidResponse:
            return "The rates server sent data the app can't read."
        }
    }
}
