import UIKit
import XCTest
@testable import BudgetTracker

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
