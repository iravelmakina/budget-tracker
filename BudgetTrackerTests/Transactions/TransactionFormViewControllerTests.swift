import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionFormViewControllerTests: XCTestCase {
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private var window: UIWindow?

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func show(_ viewModel: TransactionFormViewModel) -> UITableView? {
        let controller = TransactionFormViewController(viewModel: viewModel)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return nil }
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        self.window = window
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        return controller.view as? UITableView
    }

    private func makeViewModel(categories: [BudgetTracker.Category]) -> TransactionFormViewModel {
        TransactionFormViewModel(
            mode: .add,
            transactionRepository: MockTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(seed: categories),
            settingsRepository: InMemorySettingsRepository(),
            dateProvider: FixedDateProvider(now: Date())
        )
    }

    private func cell(_ identifier: String, in tableView: UITableView?) -> UITableViewCell? {
        tableView?.layoutIfNeeded()
        return tableView?.visibleCells.first { $0.accessibilityIdentifier == identifier }
    }

    func testSelectedCategoryAppearsInItsRow() {
        let viewModel = makeViewModel(categories: [groceries])
        let tableView = show(viewModel)
        XCTAssertEqual((cell("transactionForm.category", in: tableView)?.contentConfiguration as? UIListContentConfiguration)?.secondaryText, "Choose")

        viewModel.didSelectCategory(groceries)

        let content = cell("transactionForm.category", in: tableView)?.contentConfiguration as? UIListContentConfiguration
        XCTAssertEqual(content?.secondaryText, "Groceries")
    }

    func testNoCategoriesShowsAHintInsteadOfThePicker() {
        let tableView = show(makeViewModel(categories: []))

        XCTAssertNotNil(cell("transactionForm.noCategories", in: tableView))
        XCTAssertNil(cell("transactionForm.category", in: tableView))
    }

    func testControllerIsDeallocatedAfterDismissal() {
        weak var weakController: TransactionFormViewController?
        weak var weakViewModel: TransactionFormViewModel?

        autoreleasepool {
            let viewModel = makeViewModel(categories: [groceries])
            let controller = TransactionFormViewController(viewModel: viewModel)
            controller.loadViewIfNeeded()
            weakController = controller
            weakViewModel = viewModel
        }

        XCTAssertNil(weakController)
        XCTAssertNil(weakViewModel)
    }
}
