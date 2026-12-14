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

    func testCategoriesSummaryCountsBudgets() {
        let (transactions, categories) = makeRepositories()
        let viewModel = CategoriesViewModel(
            categoryRepository: categories,
            transactionRepository: transactions,
            settingsRepository: InMemorySettingsRepository()
        )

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

    /// Proves the `[weak self]` in the sink: if it captured strongly, the view model would never be freed.
    func testViewModelsAreDeallocatedWhileRepositoriesLive() {
        let (transactions, categories) = makeRepositories()
        weak var weakAnalytics: AnalyticsViewModel?

        autoreleasepool {
            let analyticsViewModel = AnalyticsViewModel(transactionRepository: transactions, categoryRepository: categories)
            weakAnalytics = analyticsViewModel
        }

        XCTAssertNil(weakAnalytics)
    }
}
