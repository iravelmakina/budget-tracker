import XCTest
@testable import BudgetTracker

/// Budget maths: remaining, percentage used, overspending, and the edge cases from the task
/// (zero limit, going over, a new month).
final class BudgetCalculatorTests: XCTestCase {
    private typealias T = CategoriesTestSupport
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: 6000)
    private let calculator = CategoriesTestSupport.calculator
    private let december = CategoriesTestSupport.date(2026, 12, 14)

    private func status(_ spent: String, limit: String) -> BudgetStatus {
        BudgetStatus(limit: T.money(limit), spent: T.money(spent))
    }

    // MARK: BudgetStatus

    func testWithinBudget() {
        let status = status("1500", limit: "6000")

        XCTAssertEqual(status.remaining, 4500)
        XCTAssertEqual(status.overspent, 0)
        XCTAssertFalse(status.isOverspent)
        XCTAssertEqual(status.usedPercent, 25)
        XCTAssertEqual(status.progress, 0.25, accuracy: 0.0001)
        XCTAssertEqual(status.level, .underLimit)
    }

    func testEightyPercentIsTheWarningBoundary() {
        XCTAssertEqual(status("4799.99", limit: "6000").level, .underLimit)
        XCTAssertEqual(status("4800", limit: "6000").level, .nearLimit)
        XCTAssertEqual(status("5999.99", limit: "6000").level, .nearLimit)
    }

    func testSpendingExactlyTheLimitReachesItWithoutOverspending() {
        let status = status("6000", limit: "6000")

        XCTAssertEqual(status.level, .limitReached)
        XCTAssertFalse(status.isOverspent)
        XCTAssertEqual(status.remaining, 0)
        XCTAssertEqual(status.usedPercent, 100)
        XCTAssertEqual(status.progress, 1)
    }

    func testOverspendingGivesNegativeRemainingAndAFullBar() {
        let status = status("6250.50", limit: "6000")

        XCTAssertTrue(status.isOverspent)
        XCTAssertEqual(status.level, .limitReached)
        XCTAssertEqual(status.remaining, T.money("-250.50"))
        XCTAssertEqual(status.overspent, T.money("250.50"))
        XCTAssertEqual(status.progress, 1, "the bar never goes past full")
        XCTAssertGreaterThan(status.usedPercent!, 104)
    }

    func testZeroLimitWithNoSpendingIsFine() {
        let status = status("0", limit: "0")

        XCTAssertEqual(status.level, .underLimit, "a zero limit alone must not count as reached (and notify)")
        XCTAssertFalse(status.isOverspent)
        XCTAssertEqual(status.usedPercent, 0)
        XCTAssertEqual(status.progress, 0)
    }

    func testZeroLimitWithAnySpendingIsOverspentWithoutDividingByZero() {
        let status = status("0.01", limit: "0")

        XCTAssertEqual(status.level, .limitReached)
        XCTAssertTrue(status.isOverspent)
        XCTAssertNil(status.usedPercent, "there is no percentage of zero")
        XCTAssertEqual(status.progress, 1)
        XCTAssertEqual(status.overspent, T.money("0.01"))
    }

    func testDecimalMoneyHasNoRoundingError() {
        // With Double, 0.1 + 0.2 is 0.30000000000000004, which is over a 0.3 limit.
        let category = Category(name: "Tiny", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: T.money("0.3"))
        let transactions = [
            T.expense("0.1", in: category, on: december),
            T.expense("0.2", in: category, on: december)
        ]

        let status = calculator.status(for: category, transactions: transactions, monthOf: december, currencyCode: "UAH")

        XCTAssertEqual(status?.spent, T.money("0.3"))
        XCTAssertEqual(status?.isOverspent, false)
        XCTAssertEqual(status?.remaining, 0)
    }

    // MARK: BudgetCalculator

    func testNoLimitMeansNoStatus() {
        let entertainment = Category(name: "Entertainment", iconName: "film.fill", colorHex: "#BF5AF2")
        let transactions = [T.expense("420", in: entertainment, on: december)]

        XCTAssertNil(calculator.status(for: entertainment, transactions: transactions, monthOf: december, currencyCode: "UAH"))
        XCTAssertEqual(calculator.spent(in: entertainment.id, transactions: transactions, monthOf: december, currencyCode: "UAH"), 420)
    }

    func testOnlyThisCategorysExpensesInTheBaseCurrencyCount() {
        let other = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
        let transactions = [
            T.expense("1250.50", in: groceries, on: december),
            T.expense("830.20", in: groceries, on: december),
            T.expense("999", in: other, on: december),
            T.expense("50", in: groceries, on: december, currencyCode: "EUR"),
            Transaction(amount: 5000, currencyCode: "UAH", type: .income, categoryID: groceries.id, date: december)
        ]

        let status = calculator.status(for: groceries, transactions: transactions, monthOf: december, currencyCode: "UAH")

        XCTAssertEqual(status?.spent, T.money("2080.70"))
        XCTAssertEqual(status?.remaining, T.money("3919.30"))
    }

    func testNewMonthStartsFromZero() {
        let lastSecondOfNovember = T.date(2026, 11, 30, 23, 59, 59)
        let firstSecondOfDecember = T.date(2026, 12, 1, 0, 0, 0)
        let firstSecondOfJanuary = T.date(2027, 1, 1, 0, 0, 0)
        let transactions = [
            T.expense("5000", in: groceries, on: lastSecondOfNovember),
            T.expense("100", in: groceries, on: firstSecondOfDecember),
            T.expense("7", in: groceries, on: firstSecondOfJanuary)
        ]

        func spent(monthOf date: Date) -> Decimal? {
            calculator.status(for: groceries, transactions: transactions, monthOf: date, currencyCode: "UAH")?.spent
        }

        XCTAssertEqual(spent(monthOf: T.date(2026, 11, 15)), 5000)
        XCTAssertEqual(spent(monthOf: december), 100, "November's spending must not count in December")
        XCTAssertEqual(spent(monthOf: T.date(2026, 12, 31, 23, 59, 59)), 100, "the next month's first instant isn't December")
        XCTAssertEqual(spent(monthOf: firstSecondOfJanuary), 7)
        XCTAssertEqual(spent(monthOf: T.date(2027, 2, 1)), 0)
    }

    func testLevelsAreOrdered() {
        XCTAssertLessThan(BudgetLevel.underLimit, .nearLimit)
        XCTAssertLessThan(BudgetLevel.nearLimit, .limitReached)
    }
}
