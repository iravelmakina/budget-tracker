import UIKit
import XCTest
@testable import BudgetTracker

/// Each feature coordinator on its own: what it shows first, and where its routes go.
@MainActor
final class FeatureCoordinatorTests: XCTestCase {
    func testTransactionsStartsWithListAndPushesAddScreen() throws {
        let coordinator = TransactionsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository()
        )

        coordinator.start()
        XCTAssertTrue(coordinator.navigationController.topViewController is TransactionsViewController)

        coordinator.showAddTransaction()
        let top = try XCTUnwrap(coordinator.navigationController.topViewController)
        XCTAssertEqual(top.title, "Add transaction")
        XCTAssertEqual(coordinator.navigationController.viewControllers.count, 2)
    }

    func testCategoriesAndAnalyticsStartWithTheirScreens() {
        let categories = CategoriesCoordinator(
            navigationController: UINavigationController(),
            categoryRepository: InMemoryCategoryRepository(),
            transactionRepository: InMemoryTransactionRepository(),
            settingsRepository: InMemorySettingsRepository(),
            notifier: NoBudgetNotifications()
        )
        let analytics = AnalyticsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository()
        )

        categories.start()
        analytics.start()

        XCTAssertTrue(categories.navigationController.topViewController is CategoriesViewController)
        XCTAssertTrue(analytics.navigationController.topViewController is AnalyticsViewController)
    }

    func testPickingACurrencySavesItAndReturnsToSettings() throws {
        let settingsRepository = InMemorySettingsRepository()
        let coordinator = SettingsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(),
            settingsRepository: settingsRepository
        )
        coordinator.start()
        XCTAssertTrue(coordinator.navigationController.topViewController is SettingsViewController)

        coordinator.showCurrencyPicker()
        let picker = try XCTUnwrap(coordinator.navigationController.topViewController as? CurrencyPickerViewController)
        picker.loadViewIfNeeded()
        // Rows: UAH, USD, EUR, GBP, PLN. Tapping EUR saves it and asks the coordinator to close the picker.
        picker.tableView(picker.tableView, didSelectRowAt: IndexPath(row: 2, section: 0))

        XCTAssertEqual(settingsRepository.baseCurrencyCode, "EUR")
        let backOnSettings = NSPredicate { _, _ in coordinator.navigationController.topViewController is SettingsViewController }
        wait(for: [XCTNSPredicateExpectation(predicate: backOnSettings, object: nil)], timeout: 2)
    }
}
