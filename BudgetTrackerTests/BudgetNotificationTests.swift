import UserNotifications
import XCTest
@testable import BudgetTracker

/// The 80% / 100% notifications: when they fire (through a mock notifier) and what reaches the
/// notification center (through a mock center).
@MainActor
final class BudgetAlertMonitorTests: XCTestCase {
    private typealias T = CategoriesTestSupport
    private var now = CategoriesTestSupport.date(2026, 12, 14)
    private var notifier: MockBudgetNotifier!
    private var transactions: InMemoryTransactionRepository!
    private var categories: InMemoryCategoryRepository!
    private var settings: InMemorySettingsRepository!
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: 1000)

    override func setUp() {
        super.setUp()
        notifier = MockBudgetNotifier()
        transactions = InMemoryTransactionRepository()
        categories = InMemoryCategoryRepository(seed: [groceries])
        settings = InMemorySettingsRepository()
    }

    private func makeMonitor() -> BudgetAlertMonitor {
        BudgetAlertMonitor(
            transactionRepository: transactions,
            categoryRepository: categories,
            settingsRepository: settings,
            notifier: notifier,
            calculator: T.calculator,
            now: { [unowned self] in self.now },
            moneyText: T.moneyText
        )
    }

    /// Adds spending and waits until the monitor has handed any alerts to the notifier.
    private func spend(_ amount: String, with monitor: BudgetAlertMonitor, in category: Category? = nil) async throws {
        try transactions.add(T.expense(amount, in: category ?? groceries, on: now))
        await monitor.lastSchedulingTask?.value
    }

    func testCrossingEightyPercentNotifiesOnce() async throws {
        let monitor = makeMonitor()

        try await spend("700", with: monitor)
        XCTAssertTrue(notifier.scheduled.isEmpty, "70% is not a threshold")

        try await spend("150", with: monitor)
        try await spend("10", with: monitor)

        XCTAssertEqual(notifier.scheduled.map(\.level), [.nearLimit], "86% notifies once; staying above 80% doesn't repeat it")
        let alert = try XCTUnwrap(notifier.scheduled.first)
        XCTAssertEqual(alert.title, "Groceries: 85% of budget used")
        XCTAssertEqual(T.plain(alert.body), "You've spent UAH 850 of UAH 1,000 this month. UAH 150 left.")
        XCTAssertEqual(alert.categoryID, groceries.id)
    }

    func testCrossingOneHundredPercentNotifiesAgain() async throws {
        let monitor = makeMonitor()

        try await spend("800", with: monitor)
        try await spend("300", with: monitor)

        XCTAssertEqual(notifier.scheduled.map(\.level), [.nearLimit, .limitReached])
        XCTAssertEqual(notifier.scheduled.last?.title, "Groceries: over budget")
        XCTAssertEqual(T.plain(notifier.scheduled.last?.body), "You've spent UAH 1,100 of UAH 1,000 this month, UAH 100 over.")
    }

    func testJumpingPastBothThresholdsSendsOnlyTheHundredPercentAlert() async throws {
        let monitor = makeMonitor()

        try await spend("1000", with: monitor)

        XCTAssertEqual(notifier.scheduled.map(\.level), [.limitReached])
        XCTAssertEqual(notifier.scheduled.first?.title, "Groceries: budget used up")
    }

    func testBudgetsAlreadyOverAtLaunchDontNotify() async throws {
        try transactions.add(T.expense("5000", in: groceries, on: now))

        let monitor = makeMonitor()
        try await spend("1", with: monitor)

        XCTAssertNil(monitor.lastSchedulingTask)
        XCTAssertTrue(notifier.scheduled.isEmpty)
    }

    func testNewMonthCanNotifyAgain() async throws {
        let monitor = makeMonitor()
        try await spend("900", with: monitor)
        XCTAssertEqual(notifier.scheduled.count, 1)

        now = T.date(2027, 1, 2)
        try await spend("100", with: monitor)
        XCTAssertEqual(notifier.scheduled.count, 1, "January starts from zero: 10% is no threshold")

        try await spend("750", with: monitor)

        XCTAssertEqual(notifier.scheduled.map(\.level), [.nearLimit, .nearLimit])
        XCTAssertNotEqual(notifier.scheduled[0].identifier, notifier.scheduled[1].identifier, "each month has its own alert")
    }

    func testLoweringTheLimitBelowSpendingNotifies() async throws {
        let monitor = makeMonitor()
        try await spend("500", with: monitor)

        var lowered = groceries
        lowered.monthlyLimit = 400
        try categories.update(lowered)
        await monitor.lastSchedulingTask?.value

        XCTAssertEqual(notifier.scheduled.map(\.level), [.limitReached])
    }

    func testCategoriesWithoutLimitNeverNotify() async throws {
        let entertainment = Category(name: "Entertainment", iconName: "film.fill", colorHex: "#BF5AF2")
        try categories.add(entertainment)
        let monitor = makeMonitor()

        try await spend("100000", with: monitor, in: entertainment)

        XCTAssertTrue(notifier.scheduled.isEmpty)
    }

    func testOtherCurrenciesAreIgnored() async throws {
        let monitor = makeMonitor()

        try transactions.add(T.expense("5000", in: groceries, on: now, currencyCode: "EUR"))
        await monitor.lastSchedulingTask?.value

        XCTAssertTrue(notifier.scheduled.isEmpty)
    }

    func testAlertIdentifierIsStablePerCategoryMonthAndThreshold() {
        let month = T.date(2026, 12, 1, 0)
        let near = BudgetAlert(categoryID: groceries.id, level: .nearLimit, month: month, title: "", body: "")
        let reached = BudgetAlert(categoryID: groceries.id, level: .limitReached, month: month, title: "", body: "")

        XCTAssertTrue(near.identifier.hasSuffix(".80"))
        XCTAssertTrue(reached.identifier.hasSuffix(".100"))
        XCTAssertTrue(near.identifier.contains(groceries.id.uuidString))
    }

    func testMonitorIsDeallocatedWhileRepositoriesLive() {
        weak var weakMonitor: BudgetAlertMonitor?
        autoreleasepool {
            let monitor = makeMonitor()
            weakMonitor = monitor
        }
        XCTAssertNil(weakMonitor, "a strong self in the sink would keep the monitor alive forever")
    }
}

/// The real scheduler against a mock `UNUserNotificationCenter`.
final class UserNotificationBudgetSchedulerTests: XCTestCase {
    private let alert = BudgetAlert(
        categoryID: UUID(),
        level: .nearLimit,
        month: CategoriesTestSupport.date(2026, 12, 1, 0),
        title: "Groceries: 85% of budget used",
        body: "You've spent UAH 850 of UAH 1,000 this month. UAH 150 left."
    )

    func testAuthorizedSchedulesAnImmediateNotification() async throws {
        let center = MockNotificationCenter(status: .authorized)
        let scheduler = UserNotificationBudgetScheduler(center: center)

        await scheduler.schedule(alert)

        XCTAssertTrue(center.requestedOptions.isEmpty, "already allowed: don't ask again")
        let request = try XCTUnwrap(center.added.first)
        XCTAssertEqual(request.identifier, alert.identifier)
        XCTAssertEqual(request.content.title, alert.title)
        XCTAssertEqual(request.content.body, alert.body)
        XCTAssertEqual(request.content.threadIdentifier, "budget.\(alert.categoryID.uuidString)")
        XCTAssertNil(request.trigger, "nil trigger = deliver now")
    }

    func testFirstAlertAsksForPermissionThenSchedules() async {
        let center = MockNotificationCenter(status: .notDetermined)
        let scheduler = UserNotificationBudgetScheduler(center: center)

        await scheduler.schedule(alert)

        XCTAssertEqual(center.requestedOptions, [[.alert, .sound]])
        XCTAssertEqual(center.added.count, 1)
    }

    func testDeclinedPermissionSchedulesNothing() async {
        let center = MockNotificationCenter(status: .notDetermined)
        center.grantsPermission = false
        let scheduler = UserNotificationBudgetScheduler(center: center)

        await scheduler.schedule(alert)
        await scheduler.schedule(alert)

        XCTAssertEqual(center.requestedOptions.count, 1, "the system only asks once")
        XCTAssertTrue(center.added.isEmpty)
    }

    func testDeniedOrFailedRequestMeansNotAllowed() async {
        let denied = UserNotificationBudgetScheduler(center: MockNotificationCenter(status: .denied))
        let failing = MockNotificationCenter(status: .notDetermined)
        failing.failsRequest = true

        let deniedResult = await denied.requestAuthorization()
        let failedResult = await UserNotificationBudgetScheduler(center: failing).requestAuthorization()

        XCTAssertFalse(deniedResult)
        XCTAssertFalse(failedResult)
    }

    func testProvisionalCountsAsAllowed() async {
        let allowed = await UserNotificationBudgetScheduler(center: MockNotificationCenter(status: .provisional)).requestAuthorization()
        XCTAssertTrue(allowed)
    }

    func testFailedAddDoesNotCrash() async {
        let center = MockNotificationCenter(status: .authorized)
        center.failsAdd = true

        await UserNotificationBudgetScheduler(center: center).schedule(alert)

        XCTAssertTrue(center.added.isEmpty)
    }

    func testNoOpNotifierNeverAllows() async {
        let notifier = NoBudgetNotifications()
        let allowed = await notifier.requestAuthorization()
        await notifier.schedule(alert)
        XCTAssertFalse(allowed)
    }
}
