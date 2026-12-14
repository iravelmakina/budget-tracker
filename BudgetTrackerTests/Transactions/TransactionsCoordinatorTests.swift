import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionsCoordinatorTests: XCTestCase {
    private final class HapticsSpy: Haptics {
        private(set) var successCount = 0
        func success() { successCount += 1 }
    }

    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
    private var window: UIWindow?
    private var haptics = HapticsSpy()

    override func tearDown() {
        window?.rootViewController = nil
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func makeCoordinator(transactions: [Transaction] = []) throws -> TransactionsCoordinator {
        let coordinator = TransactionsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(seed: transactions),
            categoryRepository: InMemoryCategoryRepository(seed: [groceries, cafes]),
            settingsRepository: InMemorySettingsRepository(),
            haptics: haptics
        )
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        window.rootViewController = coordinator.navigationController
        window.makeKeyAndVisible()
        self.window = window
        coordinator.start()
        return coordinator
    }

    private func waitUntil(_ condition: @escaping () -> Bool, timeout: TimeInterval = 3) {
        let predicate = NSPredicate { _, _ in condition() }
        wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: timeout)
    }

    private func presentedForm(of coordinator: TransactionsCoordinator) throws -> (UINavigationController, TransactionFormViewController) {
        let navigation = try XCTUnwrap(coordinator.navigationController.presentedViewController as? UINavigationController)
        let form = try XCTUnwrap(navigation.viewControllers.first as? TransactionFormViewController)
        waitUntil { navigation.view.window != nil && !navigation.isBeingPresented }
        return (navigation, form)
    }

    private func transaction() -> Transaction {
        Transaction(amount: 250, currencyCode: "UAH", type: .expense, categoryID: groceries.id, date: Date().addingTimeInterval(-60), note: "Silpo")
    }

    func testStartsWithTheList() throws {
        let coordinator = try makeCoordinator()

        XCTAssertTrue(coordinator.navigationController.topViewController is TransactionsListViewController)
        XCTAssertEqual(coordinator.navigationController.viewControllers.count, 1)
    }

    func testAddPresentsAnEmptyFormModally() throws {
        let coordinator = try makeCoordinator()

        coordinator.showAddTransaction()

        let (navigation, form) = try presentedForm(of: coordinator)
        XCTAssertEqual(form.title, "New Transaction")
        XCTAssertFalse(form.viewModel.isEditing)
        XCTAssertTrue(navigation.presentationController?.delegate === form)
    }

    func testEditPresentsThePrefilledForm() throws {
        let existing = transaction()
        let coordinator = try makeCoordinator(transactions: [existing])

        coordinator.showEditTransaction(existing)

        let (_, form) = try presentedForm(of: coordinator)
        XCTAssertEqual(form.title, "Edit Transaction")
        XCTAssertEqual(form.viewModel.category, groceries)
        XCTAssertEqual(form.viewModel.note, "Silpo")
    }

    func testPickedCategoryGoesBackToTheForm() throws {
        let coordinator = try makeCoordinator()
        coordinator.showAddTransaction()
        let (navigation, form) = try presentedForm(of: coordinator)

        form.viewModel.didTapCategory()

        let picker = try XCTUnwrap(navigation.topViewController as? CategoryPickerViewController)
        let tableView = try XCTUnwrap(picker.view as? UITableView)
        waitUntil { !navigation.transitionInProgress }
        picker.tableView(tableView, didSelectRowAt: IndexPath(row: 0, section: 0))

        XCTAssertEqual(form.viewModel.category, cafes)
        waitUntil { navigation.topViewController === form }
    }

    func testSavingDismissesTheFormWithAHaptic() throws {
        let existing = transaction()
        let coordinator = try makeCoordinator(transactions: [existing])
        coordinator.showEditTransaction(existing)
        let (_, form) = try presentedForm(of: coordinator)

        form.viewModel.amountChanged("300")
        form.viewModel.save()

        waitUntil { coordinator.navigationController.presentedViewController == nil }
        XCTAssertEqual(haptics.successCount, 1)
    }

    func testCancelDismissesWithoutAHaptic() throws {
        let coordinator = try makeCoordinator()
        coordinator.showAddTransaction()
        let (_, form) = try presentedForm(of: coordinator)

        form.viewModel.cancel()

        waitUntil { coordinator.navigationController.presentedViewController == nil }
        XCTAssertEqual(haptics.successCount, 0)
    }

    func testCoordinatorAndItsScreensAreDeallocated() throws {
        weak var weakCoordinator: TransactionsCoordinator?
        weak var weakList: UIViewController?
        weak var weakForm: TransactionFormViewController?
        weak var weakFormViewModel: TransactionFormViewModel?

        try autoreleasepool {
            let coordinator = try makeCoordinator()
            coordinator.showAddTransaction()
            let (_, form) = try presentedForm(of: coordinator)
            weakCoordinator = coordinator
            weakList = coordinator.navigationController.viewControllers.first
            weakForm = form
            weakFormViewModel = form.viewModel
            coordinator.navigationController.dismiss(animated: false)
            window?.rootViewController = nil
            window?.isHidden = true
            window = nil
        }

        let released = NSPredicate { _, _ in weakCoordinator == nil && weakList == nil && weakForm == nil && weakFormViewModel == nil }
        _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: released, object: nil)], timeout: 3)
        XCTAssertNil(weakCoordinator, "coordinator")
        XCTAssertNil(weakList, "list screen")
        XCTAssertNil(weakForm, "form screen")
        XCTAssertNil(weakFormViewModel, "form view model")
    }
}

private extension UINavigationController {
    var transitionInProgress: Bool {
        transitionCoordinator != nil
    }
}
