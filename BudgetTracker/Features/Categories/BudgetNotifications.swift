import Foundation
import UserNotifications

/// One local notification about a category's budget: 80% used, or the limit reached.
struct BudgetAlert: Equatable {
    let categoryID: UUID
    /// `.nearLimit` (80%) or `.limitReached` (100%).
    let level: BudgetLevel
    /// The first instant of the month the alert is about.
    let month: Date
    let title: String
    let body: String

    /// Stable per category, month and threshold, so the system replaces a repeat instead of stacking it.
    var identifier: String {
        let threshold = level == .limitReached ? 100 : 80
        return "budget.\(categoryID.uuidString).\(Int(month.timeIntervalSince1970)).\(threshold)"
    }
}

/// Sends budget notifications. Async because asking for permission and handing a request to the system both are.
/// The feature depends only on this protocol: tests pass a mock, UI-test launches pass `NoBudgetNotifications`.
protocol BudgetNotificationScheduling: AnyObject {
    /// Asks for permission the first time; afterwards returns what the user chose.
    func requestAuthorization() async -> Bool
    /// Shows `alert` now, if the user allows notifications.
    func schedule(_ alert: BudgetAlert) async
}

/// Does nothing. For tests and UI-test launches, where a permission prompt would block the screen.
final class NoBudgetNotifications: BudgetNotificationScheduling {
    func requestAuthorization() async -> Bool { false }
    func schedule(_ alert: BudgetAlert) async {}
}

/// The parts of `UNUserNotificationCenter` the scheduler uses, so tests can replace the system center with a mock.
protocol UserNotificationCenterClient: AnyObject {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
}

extension UNUserNotificationCenter: UserNotificationCenterClient {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }
}

/// Budget notifications through `UNUserNotificationCenter`, using its async API, so nothing blocks the main thread.
/// It is also the center's delegate, so a notification still shows as a banner while the app is open
/// (that's exactly when spending is added and a threshold is crossed).
final class UserNotificationBudgetScheduler: NSObject, BudgetNotificationScheduling, UNUserNotificationCenterDelegate {
    private let center: UserNotificationCenterClient

    init(center: UserNotificationCenterClient) {
        self.center = center
        super.init()
    }

    /// The scheduler the app uses. The center keeps its delegate weakly, so whoever calls this must keep the result.
    static func live() -> UserNotificationBudgetScheduler {
        let center = UNUserNotificationCenter.current()
        let scheduler = UserNotificationBudgetScheduler(center: center)
        center.delegate = scheduler
        return scheduler
    }

    func requestAuthorization() async -> Bool {
        switch await center.authorizationStatus() {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            // A failed request (e.g. no notification entitlement) is treated like "not allowed".
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    func schedule(_ alert: BudgetAlert) async {
        guard await requestAuthorization() else { return }

        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        // Groups one category's alerts together in Notification Center.
        content.threadIdentifier = "budget.\(alert.categoryID.uuidString)"

        // `trigger: nil` delivers it right away.
        let request = UNNotificationRequest(identifier: alert.identifier, content: content, trigger: nil)
        // If the system refuses, there is nothing useful to show the user; the budget screen still shows the status.
        try? await center.add(request)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
