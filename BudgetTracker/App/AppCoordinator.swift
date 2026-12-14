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

/// The main coordinator: builds the tab bar and starts one coordinator per feature.
/// Each feature coordinator (in its own `Features/<Name>/` folder) creates its screens and decides what is shown
/// next, so features don't share a navigation file. This one only switches between them (one per tab).
///
/// View controllers never push or present other screens themselves (a confirmation alert about the current
/// screen is the screen's own business): they tell their view model, the view model calls a closure, and the
/// feature coordinator reacts.
@MainActor
final class AppCoordinator {
    private let window: UIWindow
    private let container: AppContainer
    /// Kept strongly so the feature coordinators live as long as the app. They don't point back here.
    private var featureCoordinators: [AnyObject] = []

    init(window: UIWindow, container: AppContainer) {
        self.window = window
        self.container = container
    }

    func start() {
        let transactions = TransactionsCoordinator(
            navigationController: makeNavigationController(for: .transactions),
            transactionRepository: container.transactionRepository,
            categoryRepository: container.categoryRepository,
            settingsRepository: container.settingsRepository
        )
        let categories = CategoriesCoordinator(
            navigationController: makeNavigationController(for: .categories),
            categoryRepository: container.categoryRepository,
            transactionRepository: container.transactionRepository,
            settingsRepository: container.settingsRepository,
            notifier: container.budgetNotifier
        )
        let analytics = AnalyticsCoordinator(
            navigationController: makeNavigationController(for: .analytics),
            transactionRepository: container.transactionRepository,
            categoryRepository: container.categoryRepository,
            settingsRepository: container.settingsRepository,
            exchangeRateService: container.exchangeRateService
        )
        let settings = SettingsCoordinator(
            navigationController: makeNavigationController(for: .settings),
            transactionRepository: container.transactionRepository,
            categoryRepository: container.categoryRepository,
            settingsRepository: container.settingsRepository,
            exchangeRateService: container.exchangeRateService
        )
        transactions.start()
        categories.start()
        analytics.start()
        settings.start()
        featureCoordinators = [transactions, categories, analytics, settings]

        let tabBarController = UITabBarController()
        tabBarController.viewControllers = [
            transactions.navigationController,
            categories.navigationController,
            analytics.navigationController,
            settings.navigationController
        ]
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }

    private func makeNavigationController(for tab: AppTab) -> UINavigationController {
        let navigationController = UINavigationController()
        navigationController.navigationBar.prefersLargeTitles = true
        let item = UITabBarItem(title: tab.title, image: UIImage(systemName: tab.systemImage), tag: tab.rawValue)
        item.accessibilityIdentifier = tab.accessibilityIdentifier
        navigationController.tabBarItem = item
        return navigationController
    }
}
