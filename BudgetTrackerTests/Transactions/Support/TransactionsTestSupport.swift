import Foundation
@testable import BudgetTracker

/// A clock that always says the same time.
struct FixedDateProvider: DateProvider {
    var now: Date
}

/// Exact decimal from text ("1250.50"); a `Double` literal would not be exact.
func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

/// Gregorian calendar in a fixed time zone, so tests don't depend on the machine's settings.
func calendar(timeZone identifier: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: identifier)!
    return calendar
}

extension Calendar {
    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
}
