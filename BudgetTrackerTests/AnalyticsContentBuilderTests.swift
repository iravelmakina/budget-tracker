import XCTest
@testable import BudgetTracker

final class AnalyticsContentBuilderTests: XCTestCase {
    private var calendar: Calendar!
    private var service: AnalyticsService!
    private var builder: AnalyticsContentBuilder!

    override func setUp() {
        super.setUp()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv")!
        self.calendar = calendar
        service = AnalyticsService(calendar: calendar)
        builder = AnalyticsContentBuilder(calendar: calendar, locale: Locale(identifier: "en_US"))
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }

    private func category(_ name: String) -> BudgetTracker.Category {
        Category(name: name, iconName: "circle", colorHex: "#787878")
    }

    private func content(
        _ transactions: [Transaction],
        categories: [BudgetTracker.Category] = [],
        month: Date? = nil,
        currentMonth: Date? = nil
    ) -> AnalyticsContent {
        let month = month ?? date(2026, 12, 14)
        let report = service.report(for: month, transactions: transactions, categories: categories, currencyCode: "UAH")
        return builder.content(
            for: report,
            currencyCode: "UAH",
            currentMonth: service.startOfMonth(currentMonth ?? date(2026, 12, 14))
        )
    }

    private func expense(_ amount: Decimal, _ categoryID: UUID, _ date: Date, currency: String = "UAH") -> Transaction {
        Transaction(amount: amount, currencyCode: currency, type: .expense, categoryID: categoryID, date: date)
    }

    private func income(_ amount: Decimal, _ date: Date) -> Transaction {
        Transaction(amount: amount, currencyCode: "UAH", type: .income, categoryID: UUID(), date: date)
    }

    func testMoneyUsesCurrencyFormatAndMinusSign() {
        XCTAssertEqual(plain(builder.money(42000, "UAH")), "UAH 42,000.00")
        XCTAssertEqual(plain(builder.money(Decimal(string: "1250.5")!, "UAH")), "UAH 1,250.50")
        XCTAssertEqual(plain(builder.money(-300, "UAH")), "UAH 300.00")
        XCTAssertEqual(plain(builder.signed(-300, "UAH")), "\u{2212}UAH 300.00")
        XCTAssertEqual(plain(builder.signed(300, "UAH")), "+UAH 300.00")
        XCTAssertEqual(plain(builder.signed(300, "UAH", showsPlus: false)), "UAH 300.00")
        XCTAssertEqual(plain(builder.signed(0, "UAH")), "UAH 0.00")
    }

    func testMonthTitleAndForwardLimit() {
        let current = content([], month: date(2026, 12, 3))
        let past = content([], month: date(2026, 11, 3))

        XCTAssertEqual(current.monthTitle, "December 2026")
        XCTAssertFalse(current.canGoForward)
        XCTAssertEqual(past.monthTitle, "November 2026")
        XCTAssertTrue(past.canGoForward)
    }

    func testChangesAgainstPreviousMonth() {
        let groceries = category("Groceries")
        let content = content([
            income(40000, date(2026, 11, 2)),
            expense(2000, groceries.id, date(2026, 11, 5)),
            income(40000, date(2026, 12, 2)),
            expense(1500, groceries.id, date(2026, 12, 5))
        ], categories: [groceries])

        XCTAssertEqual(content.incomeChange.text, "Same as Nov")
        XCTAssertEqual(content.expensesChange.text, "\u{2212}25% vs Nov")
        XCTAssertEqual(content.expensesChange.accessibilityText, "Down 25 percent compared with November")
        XCTAssertEqual(plain(content.balanceChange.text), "+UAH 500.00 vs Nov")
        XCTAssertEqual(plain(content.balanceChange.accessibilityText), "UAH 500.00 more than in November")
        XCTAssertEqual(plain(content.balanceText), "UAH 38,500.00")
        XCTAssertFalse(content.balanceIsNegative)
    }

    func testNoPreviousDataAndNegativeBalance() {
        let groceries = category("Groceries")
        let content = content([expense(Decimal(string: "120.75")!, groceries.id, date(2026, 12, 5))], categories: [groceries])

        XCTAssertEqual(content.incomeChange.text, "No data for Nov")
        XCTAssertEqual(content.expensesChange.text, "No data for Nov")
        XCTAssertEqual(content.balanceChange.accessibilityText, "No data for November")
        XCTAssertEqual(plain(content.balanceText), "\u{2212}UAH 120.75")
        XCTAssertTrue(content.balanceIsNegative)
        XCTAssertNil(content.emptyText)
    }

    func testSlicesKeepFourBiggestAndGroupTheRestAsOther() {
        let names = ["A", "B", "C", "D", "E", "F"]
        let categories = names.map(category)
        let amounts: [Decimal] = [500, 200, 100, 100, 60, 40]
        let transactions = zip(categories, amounts).map { expense($1, $0.id, date(2026, 12, 4)) }

        let slices = content(transactions, categories: categories).slices

        XCTAssertEqual(slices.map(\.title), ["A", "B", "C", "D", "Other"])
        XCTAssertEqual(slices.map(\.percentText), ["50%", "20%", "10%", "10%", "10%"])
        XCTAssertEqual(slices.map(\.colorHex), ["#787878", "#787878", "#787878", "#787878", nil])
        XCTAssertEqual(slices.map(\.iconName), ["circle", "circle", "circle", "circle", AnalyticsContentBuilder.otherIconName])
        XCTAssertEqual(slices.map(\.fraction).reduce(0, +), 1, accuracy: 0.000_001)
        XCTAssertEqual(plain(slices[4].amountText), "UAH 100.00")
    }

    func testMissingCategoryAndTinyShares() {
        let groceries = category("Groceries")
        let content = content([
            expense(999, groceries.id, date(2026, 12, 4)),
            expense(1, UUID(), date(2026, 12, 5))
        ], categories: [groceries])

        XCTAssertEqual(content.slices.map(\.title), ["Groceries", "Uncategorised"])
        XCTAssertEqual(content.slices.map(\.percentText), ["100%", "<1%"])
        XCTAssertEqual(content.slices[1].iconName, AnalyticsContentBuilder.uncategorisedIconName)
        XCTAssertNil(content.slices[1].colorHex)
    }

    func testEmptyAndSkippedTexts() {
        XCTAssertEqual(content([]).emptyText, "No records in December")
        XCTAssertEqual(content([income(10, date(2026, 12, 2))]).emptyText, "No expenses in December")
        XCTAssertNil(content([]).skippedText)

        let groceries = category("Groceries")
        let one = content([expense(5, groceries.id, date(2026, 12, 2), currency: "EUR")])
        let two = content([
            expense(5, groceries.id, date(2026, 12, 2), currency: "EUR"),
            expense(6, groceries.id, date(2026, 12, 3), currency: "USD")
        ])
        XCTAssertEqual(one.skippedText, "1 record in another currency is not counted: no exchange rate for it.")
        XCTAssertEqual(two.skippedText, "2 records in other currencies are not counted: no exchange rate for them.")
        XCTAssertEqual(one.emptyText, "No records in December")
    }

    func testTrendBarsAreScaledToTheLargestValue() {
        let groceries = category("Groceries")
        let content = content([
            income(40000, date(2026, 11, 2)),
            expense(10000, groceries.id, date(2026, 11, 5)),
            income(20000, date(2026, 12, 2))
        ], categories: [groceries])

        XCTAssertEqual(content.trendTitle, "Jul – Dec 2026")
        XCTAssertEqual(content.trendScaleText, "40K")
        XCTAssertEqual(content.trendBars.map(\.label), ["Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])
        XCTAssertEqual(content.trendBars[4].title, "November 2026")
        XCTAssertEqual(plain(content.trendBars[4].incomeText), "+UAH 40,000.00")
        XCTAssertEqual(plain(content.trendBars[4].expensesText), "\u{2212}UAH 10,000.00")
        XCTAssertEqual(plain(content.trendBars[0].incomeText), "UAH 0.00")
        XCTAssertEqual(plain(content.trendBars[0].expensesText), "UAH 0.00")
        XCTAssertEqual(content.trendBars.map(\.incomeFraction), [0, 0, 0, 0, 1, 0.5])
        XCTAssertEqual(content.trendBars.map(\.expensesFraction), [0, 0, 0, 0, 0.25, 0])
        XCTAssertEqual(content.trendBars.map(\.isSelected), [false, false, false, false, false, true])
        XCTAssertEqual(
            plain(content.trendBars[4].accessibilityLabel),
            "November 2026: income UAH 40,000.00, expenses UAH 10,000.00"
        )
    }

    func testTrendTitleAcrossYearsAndEmptyScale() {
        let content = content([], month: date(2027, 2, 10), currentMonth: date(2027, 2, 10))

        XCTAssertEqual(content.trendTitle, "Sep 2026 – Feb 2027")
        XCTAssertEqual(content.trendScaleText, "0")
        XCTAssertTrue(content.trendBars.allSatisfy { $0.incomeFraction == 0 && $0.expensesFraction == 0 })
    }

    func testConvertedTextNamesTheRatesDay() {
        let groceries = category("Groceries")
        let rates = ExchangeRates(date: date(2026, 12, 15), uahPerUnit: ["EUR": 48, "USD": 45])
        let transactions = [
            expense(10, groceries.id, date(2026, 12, 2), currency: "EUR"),
            expense(10, groceries.id, date(2026, 12, 3), currency: "USD"),
            expense(10, groceries.id, date(2026, 12, 4), currency: "PLN")
        ]

        let one = builder.content(
            for: service.report(for: date(2026, 12, 14), transactions: Array(transactions.prefix(1)), categories: [groceries], currencyCode: "UAH", rates: rates),
            currencyCode: "UAH",
            currentMonth: service.startOfMonth(date(2026, 12, 14))
        )
        let mixed = builder.content(
            for: service.report(for: date(2026, 12, 14), transactions: transactions, categories: [groceries], currencyCode: "UAH", rates: rates),
            currencyCode: "UAH",
            currentMonth: service.startOfMonth(date(2026, 12, 14))
        )

        XCTAssertEqual(one.convertedText, "1 record in another currency is converted at the NBU rate for Dec 15, 2026.")
        XCTAssertNil(one.skippedText)
        XCTAssertEqual(mixed.convertedText, "2 records in other currencies are converted at NBU rates for Dec 15, 2026.")
        XCTAssertEqual(mixed.skippedText, "1 record in another currency is not counted: no exchange rate for it.")
        XCTAssertEqual(plain(mixed.expensesText), "UAH 930.00")
        XCTAssertNil(content([]).convertedText)
    }
}
