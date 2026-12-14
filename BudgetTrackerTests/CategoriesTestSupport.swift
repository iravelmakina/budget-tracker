import Combine
import Foundation
import UserNotifications
@testable import BudgetTracker

/// The app's model, not the Objective-C runtime's `Category`, which is also visible in test files.
typealias Category = BudgetTracker.Category

/// Shared helpers for the Categories tests (owner: Kristina).
enum CategoriesTestSupport {
    /// A fixed calendar and time zone, so month boundaries don't depend on the machine running the tests.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv")!
        return calendar
    }()

    static let locale = Locale(identifier: "en_US")

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    static func money(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
    }

    static func expense(
        _ amount: String,
        in category: Category,
        on date: Date,
        currencyCode: String = "UAH"
    ) -> Transaction {
        Transaction(amount: money(amount), currencyCode: currencyCode, type: .expense, categoryID: category.id, date: date)
    }

    /// Number formatters put non-breaking spaces between a currency code and the amount; tests compare plain text.
    static func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }

    static var calculator: BudgetCalculator { BudgetCalculator(calendar: calendar) }
    static var moneyText: MoneyText { MoneyText(locale: locale) }
}

/// Records what the feature asks for instead of showing real notifications.
final class MockBudgetNotifier: BudgetNotificationScheduling {
    private(set) var scheduled: [BudgetAlert] = []
    private(set) var authorizationRequests = 0
    var allowsNotifications = true

    func requestAuthorization() async -> Bool {
        authorizationRequests += 1
        return allowsNotifications
    }

    func schedule(_ alert: BudgetAlert) async {
        scheduled.append(alert)
    }
}

/// Stands in for `UNUserNotificationCenter`, so the scheduler can be tested without the system prompt.
final class MockNotificationCenter: UserNotificationCenterClient {
    struct Failure: Error {}

    var status: UNAuthorizationStatus
    var grantsPermission = true
    var failsRequest = false
    var failsAdd = false
    private(set) var requestedOptions: [UNAuthorizationOptions] = []
    private(set) var added: [UNNotificationRequest] = []

    init(status: UNAuthorizationStatus) {
        self.status = status
    }

    func authorizationStatus() async -> UNAuthorizationStatus { status }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        requestedOptions.append(options)
        if failsRequest { throw Failure() }
        status = grantsPermission ? .authorized : .denied
        return grantsPermission
    }

    func add(_ request: UNNotificationRequest) async throws {
        if failsAdd { throw Failure() }
        added.append(request)
    }
}

/// A category repository whose writes always fail, for error paths.
final class FailingCategoryRepository: CategoryRepository {
    private let wrapped: InMemoryCategoryRepository

    init(seed: [Category] = []) {
        wrapped = InMemoryCategoryRepository(seed: seed)
    }

    var changes: AnyPublisher<[Category], Never> { wrapped.changes }
    func fetchAll() throws -> [Category] { try wrapped.fetchAll() }
    func fetch(id: UUID) throws -> Category? { try wrapped.fetch(id: id) }
    func add(_ category: Category) throws { throw RepositoryError.storageFailure("disk full") }
    func update(_ category: Category) throws { throw RepositoryError.storageFailure("disk full") }
    func delete(id: UUID) throws { throw RepositoryError.storageFailure("disk full") }
    func deleteAll() throws { throw RepositoryError.storageFailure("disk full") }
}
