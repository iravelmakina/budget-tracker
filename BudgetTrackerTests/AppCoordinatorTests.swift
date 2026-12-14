import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class AppCoordinatorTests: XCTestCase {
    func testStartShowsFourTabsInOrder() throws {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let coordinator = AppCoordinator(window: window, screenFactory: ScreenFactory(container: .makeDefault()))

        coordinator.start()

        let tabBarController = try XCTUnwrap(window.rootViewController as? UITabBarController)
        let navigationControllers = try XCTUnwrap(tabBarController.viewControllers as? [UINavigationController])
        XCTAssertEqual(navigationControllers.map { $0.tabBarItem.title }, AppTab.allCases.map(\.title))
        XCTAssertTrue(navigationControllers[0].topViewController is TransactionsViewController)
        XCTAssertTrue(navigationControllers[1].topViewController is CategoriesViewController)
        XCTAssertTrue(navigationControllers[2].topViewController is AnalyticsViewController)
        XCTAssertTrue(navigationControllers[3].topViewController is SettingsViewController)
    }

    func testScreensAreDeallocatedWhenTheWindowIsTornDown() {
        weak var weakTabBarController: UITabBarController?

        autoreleasepool {
            let window = UIWindow(frame: UIScreen.main.bounds)
            let coordinator = AppCoordinator(window: window, screenFactory: ScreenFactory(container: .makeDefault()))
            coordinator.start()
            weakTabBarController = window.rootViewController as? UITabBarController
            window.isHidden = true
            window.rootViewController = nil
        }
        // UIKit releases some view-controller references on the next run-loop pass, so let it run once.
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))

        XCTAssertNil(weakTabBarController)
    }
}
