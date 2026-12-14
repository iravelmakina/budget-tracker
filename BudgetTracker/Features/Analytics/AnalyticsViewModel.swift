import Combine
import Foundation

/// Placeholder view model for the dashboard (owner: Kiril).
/// Shows how to combine two repositories: `combineLatest` emits whenever either list changes.
@MainActor
final class AnalyticsViewModel {
    @Published private(set) var summary = ""

    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository

        transactionRepository.changes
            .combineLatest(categoryRepository.changes)
            .map { transactions, categories in
                let thisMonth = transactions.filter {
                    calendar.isDate($0.date, equalTo: now(), toGranularity: .month)
                }
                return "\(thisMonth.count) transactions this month across \(categories.count) categories"
            }
            .sink { [weak self] text in
                self?.summary = text
            }
            .store(in: &cancellables)
    }
}
