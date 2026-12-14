import XCTest
@testable import BudgetTracker

/// View models are `@MainActor`, so the test class is too.
@MainActor
final class FeatureViewModelTests: XCTestCase {
    private func makeRepositories() -> (InMemoryTransactionRepository, InMemoryCategoryRepository) {
        let categories = SeedData.categories()
        return (
            InMemoryTransactionRepository(seed: SeedData.transactions(for: categories)),
            InMemoryCategoryRepository(seed: categories)
        )
    }

    func testTransactionsSummaryFollowsRepository() throws {
        let repository = InMemoryTransactionRepository()
        let viewModel = TransactionsViewModel(transactionRepository: repository)
        XCTAssertEqual(viewModel.summary, "0 transactions")

        try repository.add(Transaction(amount: 5, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: Date()))

        XCTAssertEqual(viewModel.summary, "1 transactions")
    }

    func testAddTappedCallsCoordinatorClosure() {
        let viewModel = TransactionsViewModel(transactionRepository: InMemoryTransactionRepository())
        var calls = 0
        viewModel.onAddTransaction = { calls += 1 }

        viewModel.addTapped()

        XCTAssertEqual(calls, 1)
    }

    func testCategoriesSummaryCountsBudgets() {
        let (_, categories) = makeRepositories()
        let viewModel = CategoriesViewModel(categoryRepository: categories)

        XCTAssertEqual(viewModel.summary, "5 categories, 3 with a monthly budget")
    }

    /// Proves the `[weak self]` in the sink: if it captured strongly, the view model would never be freed.
    func testViewModelsAreDeallocatedWhileRepositoriesLive() {
        let (transactions, categories) = makeRepositories()
        weak var weakTransactions: TransactionsViewModel?
        weak var weakAnalytics: AnalyticsDashboardViewModel?

        autoreleasepool {
            let transactionsViewModel = TransactionsViewModel(transactionRepository: transactions)
            let analyticsViewModel = AnalyticsDashboardViewModel(
                transactionRepository: transactions,
                categoryRepository: categories,
                settingsRepository: InMemorySettingsRepository()
            )
            weakTransactions = transactionsViewModel
            weakAnalytics = analyticsViewModel
        }

        XCTAssertNil(weakTransactions)
        XCTAssertNil(weakAnalytics)
    }
}
