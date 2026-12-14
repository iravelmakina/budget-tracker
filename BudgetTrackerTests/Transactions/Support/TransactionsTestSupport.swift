import Combine
import Foundation
import XCTest
@testable import BudgetTracker

extension XCTestCase {
    func waitForValue<P: Publisher>(
        _ publisher: P,
        timeout: TimeInterval = 2,
        where predicate: @escaping (P.Output) -> Bool
    ) where P.Failure == Never {
        let matched = expectation(description: "publisher sends a matching value")
        matched.assertForOverFulfill = false
        let cancellable = publisher.sink { value in
            if predicate(value) { matched.fulfill() }
        }
        wait(for: [matched], timeout: timeout)
        cancellable.cancel()
    }
}

struct FixedDateProvider: DateProvider {
    var now: Date
}

func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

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
