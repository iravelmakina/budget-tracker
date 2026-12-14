import Foundation

/// Groups transactions into one section per calendar day, newest day first.
///
/// Pure: the result depends only on the input, the calendar (with its time zone) and the injected clock.
/// The list view model runs it on a background queue; nothing here touches UIKit or shared state
/// (`DateFormatter` is safe to use from one thread at a time, and each grouper is used by one queue).
struct TransactionGrouper {
    private let calendar: Calendar
    private let dateProvider: DateProvider
    private let currentYearFormatter: DateFormatter
    private let pastYearFormatter: DateFormatter

    init(calendar: Calendar = .current, dateProvider: DateProvider, locale: Locale = .current) {
        self.calendar = calendar
        self.dateProvider = dateProvider
        currentYearFormatter = Self.makeFormatter(template: "dMMMM", calendar: calendar, locale: locale)
        pastYearFormatter = Self.makeFormatter(template: "dMMMMy", calendar: calendar, locale: locale)
    }

    func sections(
        for transactions: [Transaction],
        categories: [Category],
        filter: TransactionFilter
    ) -> [TransactionSection] {
        let categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let visible = transactions.filter(filter.includes)
        let byDay = Dictionary(grouping: visible) { calendar.startOfDay(for: $0.date) }
        let today = calendar.startOfDay(for: dateProvider.now)

        return byDay.keys.sorted(by: >).map { day in
            let transactions = byDay[day, default: []].sorted(by: Self.isNewer)
            return TransactionSection(
                id: day,
                title: title(for: day, today: today),
                netTotals: Self.netTotals(of: transactions),
                rows: transactions.map { TransactionRow(transaction: $0, category: categoriesByID[$0.categoryID]) }
            )
        }
    }

    // MARK: - Private

    private func title(for day: Date, today: Date) -> String {
        if day == today {
            return String(localized: "Today", comment: "Transactions list section title")
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), day == yesterday {
            return String(localized: "Yesterday", comment: "Transactions list section title")
        }
        let isCurrentYear = calendar.component(.year, from: day) == calendar.component(.year, from: today)
        return (isCurrentYear ? currentYearFormatter : pastYearFormatter).string(from: day)
    }

    /// Newest first; the id breaks ties so equal dates keep a stable order between updates.
    private static func isNewer(_ lhs: Transaction, than rhs: Transaction) -> Bool {
        if lhs.date != rhs.date { return lhs.date > rhs.date }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func netTotals(of transactions: [Transaction]) -> [MoneyAmount] {
        var totals: [String: Decimal] = [:]
        for transaction in transactions {
            totals[transaction.currencyCode, default: 0] += transaction.signedAmount
        }
        return totals
            .map { MoneyAmount(amount: $0.value, currencyCode: $0.key) }
            .sorted { $0.currencyCode < $1.currencyCode }
    }

    private static func makeFormatter(template: String, calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }
}
