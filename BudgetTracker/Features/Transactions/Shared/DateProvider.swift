import Foundation

/// "What time is it now?" Logic asks this instead of calling `Date()`, so tests can fix the clock.
protocol DateProvider {
    var now: Date { get }
}

/// The real clock, used by the app.
struct SystemDateProvider: DateProvider {
    var now: Date { Date() }
}
