import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class AnalyticsCoordinatorTests: XCTestCase {
    private func makeCoordinator() -> AnalyticsCoordinator {
        let categories = SeedData.categories()
        return AnalyticsCoordinator(
            navigationController: UINavigationController(),
            transactionRepository: InMemoryTransactionRepository(seed: SeedData.transactions(for: categories)),
            categoryRepository: InMemoryCategoryRepository(seed: categories),
            settingsRepository: InMemorySettingsRepository(),
            exchangeRateService: FixedExchangeRateService()
        )
    }

    private func findView<T: UIView>(_ type: T.Type, identifier: String, in root: UIView) -> T? {
        if let match = root as? T, match.accessibilityIdentifier == identifier { return match }
        for subview in root.subviews {
            if let match = findView(type, identifier: identifier, in: subview) { return match }
        }
        return nil
    }

    func testTrendsButtonPushesTrendsScreenThroughTheCoordinator() throws {
        let coordinator = makeCoordinator()
        coordinator.start()
        let dashboard = try XCTUnwrap(coordinator.navigationController.topViewController as? AnalyticsViewController)
        dashboard.loadViewIfNeeded()

        let trendsButton = try XCTUnwrap(findView(UIButton.self, identifier: "analytics.trends", in: dashboard.view))
        trendsButton.sendActions(for: .touchUpInside)

        let pushed = NSPredicate { _, _ in coordinator.navigationController.topViewController is AnalyticsTrendsViewController }
        wait(for: [XCTNSPredicateExpectation(predicate: pushed, object: nil)], timeout: 2)
        XCTAssertEqual(coordinator.navigationController.viewControllers.count, 2)
    }

    func testScreensRenderSeedDataOnceAggregationFinishes() throws {
        let coordinator = makeCoordinator()
        coordinator.start()
        let dashboard = try XCTUnwrap(coordinator.navigationController.topViewController as? AnalyticsViewController)
        dashboard.loadViewIfNeeded()
        let month = try XCTUnwrap(findView(UILabel.self, identifier: "analytics.month", in: dashboard.view))

        let rendered = NSPredicate { _, _ in month.text?.isEmpty == false }
        wait(for: [XCTNSPredicateExpectation(predicate: rendered, object: nil)], timeout: 2)

        let empty = try XCTUnwrap(findView(UILabel.self, identifier: "analytics.empty", in: dashboard.view))
        XCTAssertTrue(empty.isHidden)
        let nextButton = try XCTUnwrap(findView(UIButton.self, identifier: "analytics.nextMonth", in: dashboard.view))
        XCTAssertFalse(nextButton.isEnabled)

        let previousButton = try XCTUnwrap(findView(UIButton.self, identifier: "analytics.previousMonth", in: dashboard.view))
        let titleBefore = month.text
        previousButton.sendActions(for: .touchUpInside)
        let switched = NSPredicate { _, _ in month.text != titleBefore && nextButton.isEnabled }
        wait(for: [XCTNSPredicateExpectation(predicate: switched, object: nil)], timeout: 2)
    }

    func testTrendsScreenShowsTheSixMonthRange() throws {
        let coordinator = makeCoordinator()
        coordinator.start()
        let viewModel = AnalyticsDashboardViewModel(
            transactionRepository: InMemoryTransactionRepository(),
            categoryRepository: InMemoryCategoryRepository(),
            settingsRepository: InMemorySettingsRepository()
        )
        coordinator.showTrends(viewModel: viewModel)
        let trends = try XCTUnwrap(coordinator.navigationController.topViewController as? AnalyticsTrendsViewController)
        trends.loadViewIfNeeded()
        let title = try XCTUnwrap(findView(UILabel.self, identifier: "trends.title", in: trends.view))

        let rendered = NSPredicate { _, _ in title.text?.contains("–") == true }
        wait(for: [XCTNSPredicateExpectation(predicate: rendered, object: nil)], timeout: 2)
    }

    func testCoordinatorAndBothScreensAreDeallocated() {
        weak var weakCoordinator: AnalyticsCoordinator?
        weak var weakDashboard: UIViewController?
        weak var weakTrends: UIViewController?

        autoreleasepool {
            let window = UIWindow(frame: UIScreen.main.bounds)
            let coordinator = makeCoordinator()
            coordinator.start()
            window.rootViewController = coordinator.navigationController
            window.makeKeyAndVisible()
            let dashboard = coordinator.navigationController.topViewController
            dashboard?.loadViewIfNeeded()
            let trendsButton = dashboard.flatMap { findView(UIButton.self, identifier: "analytics.trends", in: $0.view) }
            trendsButton?.sendActions(for: .touchUpInside)
            coordinator.navigationController.topViewController?.loadViewIfNeeded()

            weakCoordinator = coordinator
            weakDashboard = dashboard
            weakTrends = coordinator.navigationController.topViewController
            window.isHidden = true
            window.rootViewController = nil
        }

        XCTAssertNil(weakCoordinator)
        let released = NSPredicate { _, _ in weakDashboard == nil && weakTrends == nil }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: released, object: nil)], timeout: 2)
        XCTAssertNil(weakDashboard, "dashboard was not deallocated")
        XCTAssertNil(weakTrends, "trends screen was not deallocated")
    }
}
