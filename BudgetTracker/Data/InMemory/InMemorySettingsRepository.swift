import Combine
import Foundation

/// `SettingsRepository` kept in memory: a fake for tests and for UI-test launches.
final class InMemorySettingsRepository: SettingsRepository {
    private let subject: CurrentValueSubject<String, Never>

    init(baseCurrencyCode: String = "UAH") {
        subject = CurrentValueSubject(baseCurrencyCode)
    }

    var baseCurrencyCode: String { subject.value }

    var baseCurrencyChanges: AnyPublisher<String, Never> { subject.eraseToAnyPublisher() }

    func setBaseCurrency(_ code: String) {
        subject.send(code)
    }
}
