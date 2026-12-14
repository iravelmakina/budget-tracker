import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class AppCoordinatorTests: XCTestCase {
    func testStartShowsFourTabsInOrder() throws {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let coordinator = AppCoordinator(window: window, container: .makeDefault())

        coordinator.start()

        let tabBarController = try XCTUnwrap(window.rootViewController as? UITabBarController)
        let navigationControllers = try XCTUnwrap(tabBarController.viewControllers as? [UINavigationController])
        XCTAssertEqual(navigationControllers.map { $0.tabBarItem.title }, AppTab.allCases.map(\.title))
        XCTAssertTrue(navigationControllers[0].topViewController is TransactionsListViewController)
        XCTAssertTrue(navigationControllers[1].topViewController is CategoriesViewController)
        XCTAssertTrue(navigationControllers[2].topViewController is AnalyticsViewController)
        XCTAssertTrue(navigationControllers[3].topViewController is SettingsViewController)
    }

    /// Fails if any capture that should be weak is strong:
    /// - `[weak self]` in a feature coordinator's route closure → feature coordinator ↔ its screens' view model cycle,
    ///   so that tab's navigation controller and screens are never freed;
    /// - `[weak self]` in a view controller's Combine sink → that view controller never deallocates.
    /// The main coordinator must be freed too (nothing should point back to it).
    func testCoordinatorAndEveryScreenAreDeallocated() {
        weak var weakCoordinator: AppCoordinator?
        weak var weakTabBarController: UITabBarController?
        var weakScreens: [WeakBox] = []

        autoreleasepool {
            let window = UIWindow(frame: UIScreen.main.bounds)
            let coordinator = AppCoordinator(window: window, container: .makeDefault())
            coordinator.start()
            weakCoordinator = coordinator

            let tabBarController = window.rootViewController as? UITabBarController
            weakTabBarController = tabBarController
            for case let navigationController as UINavigationController in tabBarController?.viewControllers ?? [] {
                let root = navigationController.viewControllers.first
                root?.loadViewIfNeeded() // runs bind(), which creates the view controller's sinks
                weakScreens.append(WeakBox(navigationController))
                weakScreens.append(WeakBox(root))
            }
            // Take the screens off screen, as when the scene goes away.
            window.isHidden = true
            window.rootViewController = nil
        }
        // Nothing else holds the coordinator, so only a strong capture in a route closure could keep it alive.
        XCTAssertNil(weakCoordinator, "something holds the main coordinator strongly")

        // UIKit releases view controllers a moment after they leave the window, so wait (up to 2 s) for that.
        let released = NSPredicate { _, _ in weakTabBarController == nil && weakScreens.allSatisfy { $0.object == nil } }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: released, object: nil)], timeout: 2)

        let stillAlive = ([weakTabBarController] + weakScreens.map(\.object)).compactMap { $0 }.map { String(describing: type(of: $0)) }
        XCTAssertEqual(stillAlive, [], "not deallocated: \(stillAlive)")
    }
}

/// Holds an object weakly, so a test can keep a list of things that must deallocate.
private final class WeakBox {
    weak var object: AnyObject?
    init(_ object: AnyObject?) { self.object = object }
}
