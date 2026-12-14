import UIKit

/// The four tabs, in display order.
enum AppTab: Int, CaseIterable {
    case transactions
    case categories
    case analytics
    case settings

    var title: String {
        switch self {
        case .transactions: return "Transactions"
        case .categories: return "Categories"
        case .analytics: return "Analytics"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .transactions: return "list.bullet.rectangle"
        case .categories: return "square.grid.2x2"
        case .analytics: return "chart.pie"
        case .settings: return "gearshape"
        }
    }

    var accessibilityIdentifier: String { "tab.\(String(describing: self))" }
}

/// Owns navigation: builds the tab bar and decides which screen is shown next.
/// View controllers never push or present other screens themselves (a confirmation alert about the
/// current screen is the screen's own business); they tell their view model,
/// the view model calls a closure, and the coordinator reacts here.
@MainActor
final class AppCoordinator {
    private let window: UIWindow
    private let screenFactory: ScreenFactory

    init(window: UIWindow, screenFactory: ScreenFactory) {
        self.window = window
        self.screenFactory = screenFactory
    }

    func start() {
        let tabBarController = UITabBarController()
        tabBarController.viewControllers = AppTab.allCases.map(makeNavigationController(for:))
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }

    private func makeNavigationController(for tab: AppTab) -> UINavigationController {
        let navigationController = UINavigationController()
        navigationController.navigationBar.prefersLargeTitles = true

        let item = UITabBarItem(title: tab.title, image: UIImage(systemName: tab.systemImage), tag: tab.rawValue)
        item.accessibilityIdentifier = tab.accessibilityIdentifier
        navigationController.tabBarItem = item

        let root: UIViewController
        switch tab {
        case .transactions:
            // The view model stores this closure, and the navigation controller (indirectly) owns the view model.
            // Capturing `self` and `navigationController` weakly avoids a retain cycle.
            root = screenFactory.makeTransactionsScreen(onAddTransaction: { [weak self, weak navigationController] in
                guard let self, let navigationController else { return }
                self.showAddTransaction(in: navigationController)
            })
        case .categories:
            root = screenFactory.makeCategoriesScreen()
        case .analytics:
            root = screenFactory.makeAnalyticsScreen()
        case .settings:
            root = screenFactory.makeSettingsScreen(onSelectBaseCurrency: { [weak self, weak navigationController] in
                guard let self, let navigationController else { return }
                self.showCurrencyPicker(in: navigationController)
            })
        }
        navigationController.viewControllers = [root]
        return navigationController
    }

    private func showAddTransaction(in navigationController: UINavigationController) {
        navigationController.pushViewController(screenFactory.makeAddTransactionScreen(), animated: true)
    }

    private func showCurrencyPicker(in navigationController: UINavigationController) {
        // After a choice, go back to Settings. `weak` again: the picker's view model holds this closure.
        let picker = screenFactory.makeCurrencyPickerScreen(onFinish: { [weak navigationController] in
            navigationController?.popViewController(animated: true)
        })
        navigationController.pushViewController(picker, animated: true)
    }
}
