import Combine
import Foundation

/// User preferences that several features read, starting with the base currency
/// (Transactions uses it as the default for new entries, Analytics for totals).
///
/// Same rules as the other repositories: `baseCurrencyChanges` sends the current value on subscribe,
/// then every change on the main thread (the first value arrives on the subscribing thread, so subscribe from main).
protocol SettingsRepository: AnyObject {
    var baseCurrencyCode: String { get }
    var baseCurrencyChanges: AnyPublisher<String, Never> { get }
    /// `code` is an ISO 4217 code such as "UAH" or "EUR".
    func setBaseCurrency(_ code: String)
}
