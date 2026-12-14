import Combine
import Foundation

/// `SettingsRepository` saved in `UserDefaults`, so the choice survives relaunches.
/// Small key-value preferences belong in UserDefaults; Core Data is for the user's records.
final class UserDefaultsSettingsRepository: SettingsRepository {
    static let baseCurrencyKey = "baseCurrencyCode"

    private let defaults: UserDefaults
    private let subject: CurrentValueSubject<String, Never>

    init(defaults: UserDefaults = .standard, defaultCurrencyCode: String = "UAH") {
        self.defaults = defaults
        subject = CurrentValueSubject(defaults.string(forKey: Self.baseCurrencyKey) ?? defaultCurrencyCode)
    }

    var baseCurrencyCode: String { subject.value }

    var baseCurrencyChanges: AnyPublisher<String, Never> { subject.eraseToAnyPublisher() }

    func setBaseCurrency(_ code: String) {
        defaults.set(code, forKey: Self.baseCurrencyKey)
        if Thread.isMainThread {
            subject.send(code)
        } else {
            DispatchQueue.main.async { [weak self] in self?.subject.send(code) }
        }
    }
}
