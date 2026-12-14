import Combine
import Foundation

/// `SettingsRepository` kept in memory: a fake for tests and for UI-test launches.
/// Same delivery rules as the real one: changes arrive on the main thread, latest value wins.
final class InMemorySettingsRepository: SettingsRepository {
    private let lock = NSLock()
    private var code: String
    private let subject: CurrentValueSubject<String, Never>

    init(baseCurrencyCode: String = "UAH") {
        code = baseCurrencyCode
        subject = CurrentValueSubject(baseCurrencyCode)
    }

    var baseCurrencyCode: String { lock.withLock { code } }

    var baseCurrencyChanges: AnyPublisher<String, Never> { subject.eraseToAnyPublisher() }

    func setBaseCurrency(_ code: String) {
        lock.withLock { self.code = code }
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
