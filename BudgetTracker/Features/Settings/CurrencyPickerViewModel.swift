import Combine
import Foundation

/// List of currencies to choose the base currency from (owner: Iryna).
@MainActor
final class CurrencyPickerViewModel {
    struct Option: Equatable {
        let code: String
        let name: String
        let isSelected: Bool
    }

    /// Immutable, so it can be read from any thread (used as a default argument below).
    nonisolated static let supportedCodes = ["UAH", "USD", "EUR", "GBP", "PLN"]

    @Published private(set) var options: [Option] = []

    /// Set by the coordinator: called after a choice, so it can close the picker.
    var onFinish: (() -> Void)?

    private let settingsRepository: SettingsRepository
    private let codes: [String]
    private let locale: Locale
    private var cancellables = Set<AnyCancellable>()

    init(settingsRepository: SettingsRepository, codes: [String] = supportedCodes, locale: Locale = .current) {
        self.settingsRepository = settingsRepository
        self.codes = codes
        self.locale = locale

        settingsRepository.baseCurrencyChanges
            .sink { [weak self] selected in self?.rebuildOptions(selected: selected) }
            .store(in: &cancellables)
    }

    func select(code: String) {
        settingsRepository.setBaseCurrency(code)
        onFinish?()
    }

    private func rebuildOptions(selected: String) {
        options = codes.map { code in
            Option(code: code, name: locale.localizedString(forCurrencyCode: code) ?? code, isSelected: code == selected)
        }
    }
}
