import Combine
import Foundation

/// Settings screen (owner: Iryna): base currency and "Clear all data".
@MainActor
final class SettingsViewModel {
    @Published private(set) var baseCurrencyCode: String
    @Published private(set) var transactionCount = 0
    @Published private(set) var categoryCount = 0
    /// Set when clearing fails; the view shows it and calls `errorShown()`.
    @Published private(set) var errorMessage: String?

    /// Set by the coordinator: opens the currency picker.
    var onSelectBaseCurrency: (() -> Void)?

    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository
    ) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        baseCurrencyCode = settingsRepository.baseCurrencyCode

        settingsRepository.baseCurrencyChanges
            .sink { [weak self] code in self?.baseCurrencyCode = code }
            .store(in: &cancellables)
        transactionRepository.changes
            .sink { [weak self] transactions in self?.transactionCount = transactions.count }
            .store(in: &cancellables)
        categoryRepository.changes
            .sink { [weak self] categories in self?.categoryCount = categories.count }
            .store(in: &cancellables)
    }

    var storedDataText: String {
        "\(transactionCount) transactions, \(categoryCount) categories"
    }

    var canClearData: Bool {
        transactionCount > 0 || categoryCount > 0
    }

    /// Text for the confirmation alert, so the user sees exactly what will be deleted.
    var clearDataConfirmationMessage: String {
        "This deletes \(storedDataText) from this device. It can't be undone."
    }

    func baseCurrencyTapped() {
        onSelectBaseCurrency?()
    }

    /// Call only after the user confirmed. Transactions go first, so none is left pointing at a deleted category.
    func clearAllData() {
        do {
            try transactionRepository.deleteAll()
            try categoryRepository.deleteAll()
        } catch {
            errorMessage = "Couldn't clear data: \(error.localizedDescription)"
        }
    }

    func errorShown() {
        errorMessage = nil
    }
}
