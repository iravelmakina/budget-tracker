import XCTest
@testable import BudgetTracker

final class AnalyticsServiceTests: XCTestCase {
    private var calendar: Calendar!
    private var service: AnalyticsService!
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
    private let salary = Category(name: "Salary", iconName: "banknote.fill", colorHex: "#30D158")

    override func setUp() {
        super.setUp()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv")!
        self.calendar = calendar
        service = AnalyticsService(calendar: calendar)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    private func money(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
    }

    private func expense(_ amount: String, _ category: BudgetTracker.Category, _ date: Date, currency: String = "UAH") -> Transaction {
        Transaction(amount: money(amount), currencyCode: currency, type: .expense, categoryID: category.id, date: date)
    }

    private func income(_ amount: String, _ date: Date, currency: String = "UAH") -> Transaction {
        Transaction(amount: money(amount), currencyCode: currency, type: .income, categoryID: salary.id, date: date)
    }

    func testTotalsSumIncomeAndExpensesExactly() {
        let transactions = [
            income("42000", date(2026, 12, 1)),
            expense("1250.50", groceries, date(2026, 12, 3)),
            expense("830.20", groceries, date(2026, 12, 10)),
            expense("0.10", cafes, date(2026, 12, 11)),
            expense("0.20", cafes, date(2026, 12, 12))
        ]

        let totals = service.totals(for: date(2026, 12, 14), in: transactions, currencyCode: "UAH")

        XCTAssertEqual(totals.month, date(2026, 12, 1, 0))
        XCTAssertEqual(totals.income, money("42000"))
        XCTAssertEqual(totals.expenses, money("2081.00"))
        XCTAssertEqual(totals.balance, money("39919"))
        XCTAssertEqual(totals.transactionCount, 5)
    }

    func testMonthBoundariesIncludeFirstSecondAndExcludeNextMonth() {
        let transactions = [
            expense("1", groceries, date(2026, 11, 30, 23, 59, 59)),
            expense("10", groceries, date(2026, 12, 1, 0, 0, 0)),
            expense("100", groceries, date(2026, 12, 31, 23, 59, 59)),
            expense("1000", groceries, date(2027, 1, 1, 0, 0, 0))
        ]

        let totals = service.totals(for: date(2026, 12, 14), in: transactions, currencyCode: "UAH")

        XCTAssertEqual(totals.expenses, 110)
        XCTAssertEqual(totals.transactionCount, 2)
    }

    func testMonthBoundariesFollowTheCalendarTimeZone() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let kyivMidnight = date(2026, 12, 1, 0, 30)
        let transactions = [expense("5", groceries, kyivMidnight)]

        let kyivTotals = service.totals(for: date(2026, 12, 14), in: transactions, currencyCode: "UAH")
        let utcTotals = AnalyticsService(calendar: utc).totals(for: date(2026, 12, 14), in: transactions, currencyCode: "UAH")

        XCTAssertEqual(kyivTotals.expenses, 5)
        XCTAssertEqual(utcTotals.expenses, 0)
    }

    func testEmptyDataGivesZeroTotalsAndNoCategories() {
        let report = service.report(for: date(2026, 12, 14), transactions: [], categories: [groceries], currencyCode: "UAH")

        XCTAssertEqual(report.totals, .empty(month: date(2026, 12, 1, 0)))
        XCTAssertEqual(report.previousTotals, .empty(month: date(2026, 11, 1, 0)))
        XCTAssertEqual(report.categories, [])
        XCTAssertNil(report.comparison.incomeChange)
        XCTAssertNil(report.comparison.expensesChange)
        XCTAssertEqual(report.comparison.balanceDifference, 0)
        XCTAssertEqual(report.trend.count, 6)
        XCTAssertTrue(report.trend.allSatisfy { $0.transactionCount == 0 && $0.income == 0 && $0.expenses == 0 })
        XCTAssertEqual(report.skippedTransactionCount, 0)
    }

    func testComparisonWithPreviousMonth() {
        let transactions = [
            income("40000", date(2026, 11, 2)),
            expense("2000", groceries, date(2026, 11, 20)),
            income("42000", date(2026, 12, 1)),
            expense("2500", groceries, date(2026, 12, 5))
        ]

        let report = service.report(for: date(2026, 12, 14), transactions: transactions, categories: [groceries], currencyCode: "UAH")

        XCTAssertEqual(report.previousTotals.income, 40000)
        XCTAssertEqual(report.previousTotals.expenses, 2000)
        XCTAssertEqual(report.comparison.incomeChange, 5)
        XCTAssertEqual(report.comparison.expensesChange, 25)
        XCTAssertEqual(report.comparison.balanceDifference, 1500)
    }

    func testComparisonIsNilWhenPreviousMonthIsZeroAndNegativeWhenSpendingDrops() {
        let previous = MonthTotals(month: date(2026, 11, 1, 0), income: 0, expenses: 400, transactionCount: 1)
        let current = MonthTotals(month: date(2026, 12, 1, 0), income: 1000, expenses: 100, transactionCount: 2)

        let comparison = service.comparison(current: current, previous: previous)

        XCTAssertNil(comparison.incomeChange)
        XCTAssertEqual(comparison.expensesChange, -75)
        XCTAssertEqual(comparison.balanceDifference, 1300)
    }

    func testJanuaryComparesWithDecemberOfThePreviousYear() {
        let transactions = [
            expense("300", groceries, date(2026, 12, 31, 22)),
            expense("600", groceries, date(2027, 1, 2))
        ]

        let report = service.report(for: date(2027, 1, 15), transactions: transactions, categories: [groceries], currencyCode: "UAH")

        XCTAssertEqual(report.month, date(2027, 1, 1, 0))
        XCTAssertEqual(report.previousTotals.month, date(2026, 12, 1, 0))
        XCTAssertEqual(report.previousTotals.expenses, 300)
        XCTAssertEqual(report.comparison.expensesChange, 100)
    }

    func testCategoryBreakdownSortsByAmountAndSharesAddUpToOne() {
        let removedCategoryID = UUID()
        let transactions = [
            expense("600", groceries, date(2026, 12, 2)),
            expense("300", cafes, date(2026, 12, 3)),
            Transaction(amount: 100, currencyCode: "UAH", type: .expense, categoryID: removedCategoryID, date: date(2026, 12, 4)),
            income("42000", date(2026, 12, 1)),
            expense("999", cafes, date(2026, 11, 30))
        ]

        let breakdown = service.categoryBreakdown(
            for: date(2026, 12, 14),
            in: transactions,
            categories: [groceries, cafes, salary],
            currencyCode: "UAH"
        )

        XCTAssertEqual(breakdown.map(\.categoryID), [groceries.id, cafes.id, nil])
        XCTAssertEqual(breakdown.map(\.amount), [600, 300, 100])
        XCTAssertEqual(breakdown.map(\.share), [money("0.6"), money("0.3"), money("0.1")])
        XCTAssertEqual(breakdown[0].category, groceries)
        XCTAssertNil(breakdown[2].category)
        XCTAssertEqual(breakdown.map(\.share).reduce(0, +), 1)
    }

    func testOtherCurrenciesAreSkippedAndCounted() {
        let transactions = [
            expense("100", groceries, date(2026, 12, 2)),
            expense("20", groceries, date(2026, 12, 3), currency: "EUR"),
            income("500", date(2026, 12, 4), currency: "USD"),
            expense("7", groceries, date(2026, 11, 3), currency: "EUR")
        ]

        let report = service.report(for: date(2026, 12, 14), transactions: transactions, categories: [groceries], currencyCode: "UAH")

        XCTAssertEqual(report.totals.expenses, 100)
        XCTAssertEqual(report.totals.income, 0)
        XCTAssertEqual(report.totals.transactionCount, 1)
        XCTAssertEqual(report.skippedTransactionCount, 2)
        XCTAssertEqual(report.categories.map(\.amount), [100])
    }

    func testTrendCoversSixMonthsAcrossTheYearBoundary() {
        let transactions = [
            expense("1", groceries, date(2026, 9, 30)),
            expense("10", groceries, date(2026, 10, 1, 0)),
            income("500", date(2026, 12, 5)),
            expense("40", groceries, date(2027, 2, 28, 23, 59, 59)),
            expense("9999", groceries, date(2027, 3, 1, 0))
        ]

        let trend = service.trend(endingAt: date(2027, 2, 10), months: 5, in: transactions, currencyCode: "UAH")

        XCTAssertEqual(trend.map(\.month), [
            date(2026, 10, 1, 0), date(2026, 11, 1, 0), date(2026, 12, 1, 0), date(2027, 1, 1, 0), date(2027, 2, 1, 0)
        ])
        XCTAssertEqual(trend.map(\.expenses), [10, 0, 0, 0, 40])
        XCTAssertEqual(trend.map(\.income), [0, 0, 500, 0, 0])
        XCTAssertEqual(trend.map(\.transactionCount), [1, 0, 1, 0, 1])
        XCTAssertEqual(service.trend(endingAt: date(2027, 2, 10), months: 0, in: transactions, currencyCode: "UAH"), [])
    }

    func testMonthOffsetsLandOnTheFirstDay() {
        let januaryThirtyFirst = date(2027, 1, 31, 18)

        XCTAssertEqual(service.month(januaryThirtyFirst, offsetBy: 1), date(2027, 2, 1, 0))
        XCTAssertEqual(service.month(januaryThirtyFirst, offsetBy: -1), date(2026, 12, 1, 0))
        XCTAssertEqual(service.month(januaryThirtyFirst, offsetBy: -13), date(2025, 12, 1, 0))
    }

    func testOtherCurrenciesAreConvertedWithExchangeRates() {
        let rates = ExchangeRates(date: date(2026, 12, 15), uahPerUnit: ["EUR": money("48.785"), "USD": money("45.3354")])
        let transactions = [
            expense("100", groceries, date(2026, 12, 2)),
            expense("20", groceries, date(2026, 12, 3), currency: "EUR"),
            income("500", date(2026, 12, 4), currency: "USD"),
            expense("7", cafes, date(2026, 12, 5), currency: "PLN"),
            expense("10", cafes, date(2026, 11, 3), currency: "EUR")
        ]

        let report = service.report(
            for: date(2026, 12, 14),
            transactions: transactions,
            categories: [groceries, cafes],
            currencyCode: "UAH",
            rates: rates
        )

        XCTAssertEqual(report.totals.expenses, money("1075.70"))
        XCTAssertEqual(report.totals.income, money("22667.70"))
        XCTAssertEqual(report.totals.transactionCount, 3)
        XCTAssertEqual(report.previousTotals.expenses, money("487.85"))
        XCTAssertEqual(report.convertedTransactionCount, 2)
        XCTAssertEqual(report.skippedTransactionCount, 1)
        XCTAssertEqual(report.ratesDate, rates.date)
        XCTAssertEqual(report.categories.map(\.amount), [money("1075.70")])
        XCTAssertEqual(report.trend.last?.income, money("22667.70"))
    }

    func testConversionWorksFromAnyBaseCurrencyAndRoundsToCents() {
        let rates = ExchangeRates(date: date(2026, 12, 15), uahPerUnit: ["EUR": money("48.785")])
        let hryvnias = expense("100", groceries, date(2026, 12, 2))

        XCTAssertEqual(service.amount(of: hryvnias, in: "EUR", rates: rates), money("2.05"))
        XCTAssertEqual(service.amount(of: hryvnias, in: "UAH", rates: nil), 100)
        XCTAssertNil(service.amount(of: hryvnias, in: "EUR", rates: nil))
        XCTAssertNil(service.amount(of: hryvnias, in: "GBP", rates: rates))
    }

    func testRatesDateIsOnlyReportedWhenSomethingWasConverted() {
        let rates = ExchangeRates(date: date(2026, 12, 15), uahPerUnit: ["EUR": 48])

        let report = service.report(
            for: date(2026, 12, 14),
            transactions: [expense("100", groceries, date(2026, 12, 2))],
            categories: [groceries],
            currencyCode: "UAH",
            rates: rates
        )

        XCTAssertNil(report.ratesDate)
        XCTAssertEqual(report.convertedTransactionCount, 0)
    }

    func testTransactionsWithoutACategoryAndWithADeletedOneShareOneUncategorisedSlice() {
        let transactions = [
            expense("500", groceries, date(2026, 12, 2)),
            Transaction(amount: 200, currencyCode: "UAH", type: .expense, categoryID: nil, date: date(2026, 12, 3)),
            Transaction(amount: 300, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: date(2026, 12, 4))
        ]

        let report = service.report(for: date(2026, 12, 14), transactions: transactions, categories: [groceries], currencyCode: "UAH")

        XCTAssertEqual(report.totals.expenses, 1000)
        XCTAssertEqual(report.categories.map(\.categoryID), [groceries.id, nil])
        XCTAssertEqual(report.categories.map(\.amount), [500, 500])
        XCTAssertNil(report.categories[1].category)
    }
}
