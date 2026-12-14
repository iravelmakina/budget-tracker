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

    func testAnalyticsCountsOnlyThisMonth() throws {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let lastMonth = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30))!
        let category = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
        let transactions = InMemoryTransactionRepository(seed: [
            Transaction(amount: 1, currencyCode: "UAH", type: .expense, categoryID: category.id, date: now),
            Transaction(amount: 2, currencyCode: "UAH", type: .expense, categoryID: category.id, date: lastMonth)
        ])

        let viewModel = AnalyticsViewModel(
            transactionRepository: transactions,
            categoryRepository: InMemoryCategoryRepository(seed: [category]),
            now: { now },
            calendar: calendar
        )

        XCTAssertEqual(viewModel.summary, "1 transactions this month across 1 categories")
    }

    func testSettingsSummaryShowsStoredCounts() throws {
        let (transactions, categories) = makeRepositories()
        let viewModel = SettingsViewModel(transactionRepository: transactions, categoryRepository: categories)

        try transactions.deleteAll()

        XCTAssertEqual(viewModel.summary, "Base currency: UAH. Stored: 0 transactions, 5 categories")
    }

    /// Proves the `[weak self]` in the sink: if it captured strongly, the view model would never be freed.
    func testViewModelsAreDeallocatedWhileRepositoriesLive() {
        let (transactions, categories) = makeRepositories()
        weak var weakTransactions: TransactionsViewModel?
        weak var weakAnalytics: AnalyticsViewModel?

        autoreleasepool {
            let transactionsViewModel = TransactionsViewModel(transactionRepository: transactions)
            let analyticsViewModel = AnalyticsViewModel(transactionRepository: transactions, categoryRepository: categories)
            weakTransactions = transactionsViewModel
            weakAnalytics = analyticsViewModel
        }

        XCTAssertNil(weakTransactions)
        XCTAssertNil(weakAnalytics)
    }
}
