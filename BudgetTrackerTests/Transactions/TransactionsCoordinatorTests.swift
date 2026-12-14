import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionsCoordinatorTests: XCTestCase {
    private var window: UIWindow?

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func makeCoordinator() -> TransactionsCoordinator {
        let coordinator = TransactionsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(),
            settingsRepository: InMemorySettingsRepository()
        )
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = coordinator.navigationController
        window.makeKeyAndVisible()
        self.window = window
        return coordinator
    }

    func testStartsWithTheList() {
        let coordinator = makeCoordinator()

        coordinator.start()

        XCTAssertTrue(coordinator.navigationController.topViewController is TransactionsListViewController)
    }

    func testAddPresentsTheFormModally() throws {
        let coordinator = makeCoordinator()
        coordinator.start()

        coordinator.showAddTransaction()

        let presented = try XCTUnwrap(coordinator.navigationController.presentedViewController as? UINavigationController)
        let form = try XCTUnwrap(presented.topViewController as? TransactionFormViewController)
        XCTAssertEqual(form.title, "New Transaction")
        XCTAssertTrue(presented.presentationController?.delegate === form)
    }
}
