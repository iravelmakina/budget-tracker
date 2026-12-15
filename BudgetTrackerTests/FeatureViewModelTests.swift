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

    /// Proves the `[weak self]` in the sink: if it captured strongly, the view model would never be freed.
    func testViewModelsAreDeallocatedWhileRepositoriesLive() {
        let (transactions, categories) = makeRepositories()
        weak var weakAnalytics: AnalyticsDashboardViewModel?

        autoreleasepool {
            let analyticsViewModel = AnalyticsDashboardViewModel(
                transactionRepository: transactions,
                categoryRepository: categories,
                settingsRepository: InMemorySettingsRepository()
            )
            weakAnalytics = analyticsViewModel
        }

        XCTAssertNil(weakAnalytics)
    }
}
