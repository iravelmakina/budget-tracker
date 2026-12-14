import Combine
import Foundation

/// Placeholder view model for settings (owner: Iryna). Phase 3 adds base currency and "Clear all data".
@MainActor
final class SettingsViewModel {
    @Published private(set) var summary = ""

    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private var cancellables = Set<AnyCancellable>()

    init(transactionRepository: TransactionRepository, categoryRepository: CategoryRepository) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository

        transactionRepository.changes
            .combineLatest(categoryRepository.changes)
            .map { transactions, categories in
                "Base currency: UAH. Stored: \(transactions.count) transactions, \(categories.count) categories"
            }
            .sink { [weak self] text in
                self?.summary = text
            }
            .store(in: &cancellables)
    }
}
