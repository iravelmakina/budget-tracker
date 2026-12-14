import UIKit
import XCTest
@testable import BudgetTracker

/// Transactions coordinator: what it shows first, and where its routes go.
@MainActor
final class TransactionsCoordinatorTests: XCTestCase {
    func testStartsWithListAndPushesAddScreen() throws {
        let coordinator = TransactionsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(),
            settingsRepository: InMemorySettingsRepository()
        )

        coordinator.start()
        XCTAssertTrue(coordinator.navigationController.topViewController is TransactionsViewController)

        coordinator.showAddTransaction()
        let top = try XCTUnwrap(coordinator.navigationController.topViewController)
        XCTAssertEqual(top.title, "Add transaction")
        XCTAssertEqual(coordinator.navigationController.viewControllers.count, 2)
    }
}
