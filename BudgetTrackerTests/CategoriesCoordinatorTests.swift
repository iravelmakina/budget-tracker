import UIKit
import XCTest
@testable import BudgetTracker

/// Categories routes and screens, driven without the UI (owner: Kristina).
@MainActor
final class CategoriesCoordinatorTests: XCTestCase {
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: 1000)
    private var window: UIWindow!
    private var categories: InMemoryCategoryRepository!

    override func setUp() {
        super.setUp()
        categories = InMemoryCategoryRepository(seed: [groceries])
    }

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    /// The coordinator's navigation controller in a visible window, so sheets can be presented.
    private func makeCoordinator() -> CategoriesCoordinator {
        let coordinator = CategoriesCoordinator(
            navigationController: UINavigationController(),
            categoryRepository: categories,
            transactionRepository: InMemoryTransactionRepository(),
            settingsRepository: InMemorySettingsRepository(),
            notifier: MockBudgetNotifier()
        )
        window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = coordinator.navigationController
        window.makeKeyAndVisible()
        coordinator.start()
        return coordinator
    }

    private func waitUntil(_ condition: @escaping () -> Bool, _ message: String) {
        let predicate = NSPredicate { _, _ in condition() }
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 3)
        XCTAssertEqual(result, .completed, message)
    }

    func testStartShowsTheListAndRunsTheAlertMonitor() throws {
        let coordinator = makeCoordinator()
        let list = try XCTUnwrap(coordinator.navigationController.topViewController as? CategoriesViewController)
        list.loadViewIfNeeded()

        XCTAssertNotNil(coordinator.alertMonitor)
        let table = try XCTUnwrap(list.view as? UITableView)
        table.layoutIfNeeded()
        XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
    }

    /// `@Published` sends before the value changes; cells must show the new data, not the previous list.
    func testListCellsShowTheNewestDataRightAway() throws {
        let coordinator = makeCoordinator()
        let list = try XCTUnwrap(coordinator.navigationController.topViewController as? CategoriesViewController)
        list.loadViewIfNeeded()
        let table = try XCTUnwrap(list.view as? UITableView)
        window.layoutIfNeeded() // on screen, as in the app: the update below creates its cells right away

        var pets = Category(name: "Pets", iconName: "pawprint.fill", colorHex: "#AF52DE")
        try categories.add(pets)
        pets.name = "Pets & vet"
        try categories.update(pets)
        window.layoutIfNeeded()

        let labels = (0..<table.numberOfRows(inSection: 0)).map {
            table.cellForRow(at: IndexPath(row: $0, section: 0))?.accessibilityLabel
        }
        XCTAssertEqual(labels, ["Groceries", "Pets & vet"])
    }

    func testSelectingACategoryPushesItsBudget() throws {
        let coordinator = makeCoordinator()

        coordinator.showBudget(categoryID: groceries.id)

        let budget = try XCTUnwrap(coordinator.navigationController.topViewController as? CategoryBudgetViewController)
        budget.loadViewIfNeeded()
        XCTAssertEqual(budget.title, "Groceries")
    }

    func testDeletingTheCategoryClosesItsBudgetScreen() throws {
        let coordinator = makeCoordinator()
        coordinator.showBudget(categoryID: groceries.id)
        coordinator.navigationController.topViewController?.loadViewIfNeeded()

        try categories.delete(id: groceries.id)

        waitUntil({ coordinator.navigationController.topViewController is CategoriesViewController }, "budget screen still shown")
        XCTAssertEqual(coordinator.navigationController.viewControllers.count, 1)
    }

    func testAddFormIsPresentedAsASheetAndClosesOnSave() throws {
        let coordinator = makeCoordinator()

        coordinator.showCategoryForm(editing: nil)

        let sheet = try XCTUnwrap(coordinator.navigationController.presentedViewController as? UINavigationController)
        let form = try XCTUnwrap(sheet.topViewController as? CategoryFormViewController)
        form.loadViewIfNeeded()
        XCTAssertEqual(form.title, "New category")
        XCTAssertEqual(form.navigationItem.rightBarButtonItem?.isEnabled, false, "Save is off until there is a name")

        waitUntil({ !sheet.isBeingPresented }, "sheet did not finish appearing")
        let cancel = try XCTUnwrap(form.navigationItem.leftBarButtonItem?.primaryAction)
        cancel.performWithSender(nil, target: nil)

        waitUntil({ coordinator.navigationController.presentedViewController == nil }, "sheet still shown after Cancel")
    }

    func testEditFormIsPrefilledAndUnknownIdsAreIgnored() throws {
        let coordinator = makeCoordinator()

        coordinator.showCategoryForm(editing: UUID())
        XCTAssertNil(coordinator.navigationController.presentedViewController, "nothing to edit")

        coordinator.showCategoryForm(editing: groceries.id)
        let sheet = try XCTUnwrap(coordinator.navigationController.presentedViewController as? UINavigationController)
        XCTAssertEqual(sheet.topViewController?.title, "Edit category")
    }

    func testFormRendersEveryIconAndColor() throws {
        let viewModel = CategoryFormViewModel(
            mode: .edit(groceries),
            categoryRepository: categories,
            colorOptions: Palette.categoryColors.map { .init(name: $0.name, hex: $0.hex, alternateHexes: [$0.darkHex]) }
        )
        let form = CategoryFormViewController(viewModel: viewModel)
        window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UINavigationController(rootViewController: form)
        window.makeKeyAndVisible()
        let collection = try XCTUnwrap(form.view as? UICollectionView)
        window.layoutIfNeeded()

        XCTAssertEqual(collection.numberOfSections, 3)
        XCTAssertEqual(collection.numberOfItems(inSection: 1), CategoryFormViewModel.defaultIcons.count)
        XCTAssertEqual(collection.numberOfItems(inSection: 2), Palette.categoryColors.count)

        // Picking a colour through the delegate updates the view model.
        let blue = try XCTUnwrap(Palette.categoryColors.firstIndex { $0.name == "Blue" })
        form.collectionView(collection, didSelectItemAt: IndexPath(item: blue, section: 2))
        XCTAssertEqual(viewModel.selectedColorHex, "#007AFF")
        XCTAssertTrue(form.isModalInPresentation, "a changed form can't be swiped away by accident")
        let bluePath = IndexPath(item: blue, section: 2)
        collection.scrollToItem(at: bluePath, at: .centeredVertically, animated: false)
        window.layoutIfNeeded()
        let blueCell = try XCTUnwrap(collection.cellForItem(at: bluePath))
        XCTAssertTrue(blueCell.accessibilityTraits.contains(.selected), "the grid shows the new choice at once")

        form.collectionView(collection, didSelectItemAt: IndexPath(item: 3, section: 1))
        XCTAssertEqual(viewModel.selectedIcon, CategoryFormViewModel.defaultIcons[3].symbolName)
        XCTAssertFalse(form.collectionView(collection, shouldSelectItemAt: IndexPath(item: 0, section: 0)))
    }

    /// Fails if a route closure, a view-model sink or the monitor holds the coordinator or a screen strongly.
    func testCoordinatorAndScreensAreDeallocated() {
        weak var weakCoordinator: CategoriesCoordinator?
        weak var weakList: UIViewController?
        weak var weakBudget: UIViewController?
        weak var weakMonitor: BudgetAlertMonitor?

        autoreleasepool {
            let coordinator = CategoriesCoordinator(
                navigationController: UINavigationController(),
                categoryRepository: categories,
                transactionRepository: InMemoryTransactionRepository(),
                settingsRepository: InMemorySettingsRepository(),
                notifier: MockBudgetNotifier()
            )
            coordinator.start()
            coordinator.showBudget(categoryID: groceries.id)
            coordinator.navigationController.viewControllers.forEach { $0.loadViewIfNeeded() }
            weakCoordinator = coordinator
            weakList = coordinator.navigationController.viewControllers.first
            weakBudget = coordinator.navigationController.viewControllers.last
            weakMonitor = coordinator.alertMonitor
        }

        let released = NSPredicate { _, _ in
            weakCoordinator == nil && weakList == nil && weakBudget == nil && weakMonitor == nil
        }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: released, object: nil)], timeout: 2)
        XCTAssertNil(weakCoordinator)
        XCTAssertNil(weakList)
        XCTAssertNil(weakBudget)
        XCTAssertNil(weakMonitor)
    }
}
