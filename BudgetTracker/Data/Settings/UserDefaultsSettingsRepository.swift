import Combine
import Foundation

/// `SettingsRepository` saved in `UserDefaults`, so the choice survives relaunches.
/// Small key-value preferences belong in UserDefaults; Core Data is for the user's records.
final class UserDefaultsSettingsRepository: SettingsRepository {
    static let baseCurrencyKey = "baseCurrencyCode"

    private let defaults: UserDefaults
    private let defaultCurrencyCode: String
    private let subject: CurrentValueSubject<String, Never>

    init(defaults: UserDefaults = .standard, defaultCurrencyCode: String = "UAH") {
        self.defaults = defaults
        self.defaultCurrencyCode = defaultCurrencyCode
        subject = CurrentValueSubject(defaults.string(forKey: Self.baseCurrencyKey) ?? defaultCurrencyCode)
    }

    /// Read from UserDefaults (thread-safe), so it is current even right after a write from another thread.
    var baseCurrencyCode: String {
        defaults.string(forKey: Self.baseCurrencyKey) ?? defaultCurrencyCode
    }

    var baseCurrencyChanges: AnyPublisher<String, Never> { subject.eraseToAnyPublisher() }

    func setBaseCurrency(_ code: String) {
        defaults.set(code, forKey: Self.baseCurrencyKey)
        publish()
    }

    /// Same rule as the stores: send on main, and read the value at send time,
    /// so a delayed send from a background write can never overwrite a newer choice.
    private func publish() {
        if Thread.isMainThread {
            subject.send(baseCurrencyCode)
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.subject.send(self.baseCurrencyCode)
            }
        }
    }
}
