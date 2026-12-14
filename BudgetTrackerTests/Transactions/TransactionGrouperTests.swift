import XCTest
@testable import BudgetTracker

final class TransactionGrouperTests: XCTestCase {
    private let kyiv = calendar(timeZone: "Europe/Kyiv")
    private let locale = Locale(identifier: "en_GB")
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private lazy var now = kyiv.date(2026, 12, 14)

    private func grouper(calendar: Calendar? = nil) -> TransactionGrouper {
        TransactionGrouper(calendar: calendar ?? kyiv, dateProvider: FixedDateProvider(now: now), locale: locale)
    }

    private func transaction(
        _ amount: String,
        _ type: TransactionType = .expense,
        on date: Date,
        currency: String = "UAH",
        categoryID: UUID? = nil
    ) -> Transaction {
        Transaction(amount: decimal(amount), currencyCode: currency, type: type, categoryID: categoryID ?? groceries.id, date: date)
    }

    private func sections(_ transactions: [Transaction], filter: TransactionFilter = .all) -> [TransactionSection] {
        grouper().sections(for: transactions, categories: [groceries], filter: filter)
    }


    func testEmptyInputGivesNoSections() {
        XCTAssertEqual(sections([]), [])
    }

    func testTodayAndYesterdayTitles() {
        let result = sections([
            transaction("1", on: kyiv.date(2026, 12, 14, 9)),
            transaction("2", on: kyiv.date(2026, 12, 13, 20))
        ])

        XCTAssertEqual(result.map(\.title), ["Today", "Yesterday"])
    }

    func testOlderDayThisYearHasNoYear() {
        XCTAssertEqual(sections([transaction("1", on: kyiv.date(2026, 12, 8))]).map(\.title), ["8 December"])
    }

    func testPastYearIncludesYear() {
        XCTAssertEqual(sections([transaction("1", on: kyiv.date(2025, 12, 31))]).map(\.title), ["31 December 2025"])
    }


    func testDaysNewestFirstAndRowsNewestFirst() {
        let morning = transaction("1", on: kyiv.date(2026, 12, 14, 8))
        let evening = transaction("2", on: kyiv.date(2026, 12, 14, 19))
        let lastWeek = transaction("3", on: kyiv.date(2026, 12, 7))
        let lastYear = transaction("4", on: kyiv.date(2025, 6, 1))

        let result = sections([lastWeek, morning, lastYear, evening])

        XCTAssertEqual(result.map(\.id), [kyiv.date(2026, 12, 14, 0), kyiv.date(2026, 12, 7, 0), kyiv.date(2025, 6, 1, 0)])
        XCTAssertEqual(result.first?.rows.map(\.id), [evening.id, morning.id])
    }

    func testRowsWithTheSameDateKeepAStableOrder() {
        let date = kyiv.date(2026, 12, 14, 10)
        let items = (0..<5).map { transaction("\($0 + 1)", on: date) }

        let first = sections(items).first?.rows.map(\.id)
        let second = sections(items.reversed()).first?.rows.map(\.id)

        XCTAssertEqual(first, second)
    }

    func testMidnightSplitsDays() {
        let beforeMidnight = transaction("1", on: kyiv.date(2026, 12, 13, 23, 59))
        let afterMidnight = transaction("2", on: kyiv.date(2026, 12, 14, 0, 1))

        let result = sections([beforeMidnight, afterMidnight])

        XCTAssertEqual(result.map(\.title), ["Today", "Yesterday"])
        XCTAssertEqual(result.map { $0.rows.map(\.id) }, [[afterMidnight.id], [beforeMidnight.id]])
    }

    func testTimeZoneDecidesTheDay() {
        let utc = calendar(timeZone: "UTC")
        let item = transaction("1", on: utc.date(2026, 12, 13, 23, 30))

        let inKyiv = grouper(calendar: kyiv).sections(for: [item], categories: [], filter: .all)
        let inUTC = grouper(calendar: utc).sections(for: [item], categories: [], filter: .all)

        XCTAssertEqual(inKyiv.map(\.title), ["Today"])
        XCTAssertEqual(inUTC.map(\.title), ["Yesterday"])
    }


    func testNetTotalIsIncomeMinusExpenses() {
        let day = kyiv.date(2026, 12, 14)
        let result = sections([
            transaction("1000", .income, on: day),
            transaction("250.50", on: day),
            transaction("100", on: day)
        ])

        XCTAssertEqual(result.first?.netTotals, [MoneyAmount(amount: decimal("649.5"), currencyCode: "UAH")])
    }

    func testNetTotalsAreKeptPerCurrency() {
        let day = kyiv.date(2026, 12, 14)
        let result = sections([
            transaction("100", on: day, currency: "UAH"),
            transaction("20", .income, on: day, currency: "USD"),
            transaction("5", on: day, currency: "USD")
        ])

        XCTAssertEqual(result.first?.netTotals, [
            MoneyAmount(amount: decimal("-100"), currencyCode: "UAH"),
            MoneyAmount(amount: decimal("15"), currencyCode: "USD")
        ])
    }


    func testFilterKeepsOnlyMatchingTypeAndTotalsWhatIsShown() {
        let day = kyiv.date(2026, 12, 14)
        let salary = transaction("1000", .income, on: day)
        let coffee = transaction("80", on: day)

        let expenses = sections([salary, coffee], filter: .expenses)
        let income = sections([salary, coffee], filter: .income)

        XCTAssertEqual(expenses.first?.rows.map(\.id), [coffee.id])
        XCTAssertEqual(expenses.first?.netTotals, [MoneyAmount(amount: decimal("-80"), currencyCode: "UAH")])
        XCTAssertEqual(income.first?.rows.map(\.id), [salary.id])
    }

    func testDayWithNothingMatchingTheFilterIsDropped() {
        let result = sections([
            transaction("1000", .income, on: kyiv.date(2026, 12, 13)),
            transaction("80", on: kyiv.date(2026, 12, 14))
        ], filter: .income)

        XCTAssertEqual(result.map(\.title), ["Yesterday"])
    }

    func testRowsCarryTheirCategoryOrNilWhenItWasDeleted() {
        let day = kyiv.date(2026, 12, 14)
        let known = transaction("1", on: day, categoryID: groceries.id)
        let orphan = transaction("2", on: kyiv.date(2026, 12, 14, 13), categoryID: UUID())

        let rows = sections([known, orphan]).first?.rows ?? []

        XCTAssertEqual(rows.map(\.category), [nil, groceries])
    }
}
