import XCTest
@testable import BudgetTracker

final class TransactionRowFormatterTests: XCTestCase {
    private let kyiv = calendar(timeZone: "Europe/Kyiv")
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private let minus = "\u{2212}"
    private let nbsp = "\u{00A0}"

    private func formatter(_ locale: String = "en_GB") -> TransactionRowFormatter {
        TransactionRowFormatter(locale: Locale(identifier: locale), calendar: kyiv)
    }

    private func row(_ amount: String, _ type: TransactionType, note: String = "", category: BudgetTracker.Category?) -> TransactionRow {
        TransactionRow(
            transaction: Transaction(
                amount: decimal(amount),
                currencyCode: "UAH",
                type: type,
                categoryID: category?.id ?? UUID(),
                date: kyiv.date(2026, 12, 14),
                note: note
            ),
            category: category
        )
    }

    func testExpenseRow() {
        let content = formatter("uk_UA").content(for: row("250", .expense, note: "Silpo", category: groceries))

        XCTAssertEqual(content.title, "Groceries")
        XCTAssertEqual(content.note, "Silpo")
        XCTAssertEqual(content.amount, "\(minus)250,00\(nbsp)₴")
        XCTAssertFalse(content.isIncome)
        XCTAssertEqual(content.iconName, "cart.fill")
        XCTAssertEqual(content.colorHex, "#34C759")
    }

    func testIncomeRowHasPlusSign() {
        let content = formatter("uk_UA").content(for: row("1000", .income, category: groceries))

        XCTAssertEqual(content.amount, "+1\(nbsp)000,00\(nbsp)₴")
        XCTAssertTrue(content.isIncome)
    }

    func testOneVoiceOverLabelForTheWholeRow() {
        let content = formatter().content(for: row("250", .expense, note: "Silpo", category: groceries))

        XCTAssertEqual(content.accessibilityLabel, "Groceries, expense, 250.00 Ukrainian hryvnias, 14 December, note: Silpo")
    }

    func testVoiceOverLabelWithoutNote() {
        let content = formatter().content(for: row("42000", .income, category: groceries))

        XCTAssertEqual(content.accessibilityLabel, "Groceries, income, 42,000.00 Ukrainian hryvnias, 14 December")
    }

    func testDeletedCategoryIsUncategorised() {
        let content = formatter().content(for: row("10", .expense, category: nil))

        XCTAssertEqual(content.title, "Uncategorised")
        XCTAssertNil(content.iconName)
        XCTAssertNil(content.colorHex)
    }

    func testSectionTotalText() {
        let section = TransactionSection(
            id: kyiv.date(2026, 12, 14, 0),
            title: "Today",
            netTotals: [
                MoneyAmount(amount: decimal("-250"), currencyCode: "UAH"),
                MoneyAmount(amount: decimal("15"), currencyCode: "USD")
            ],
            rows: []
        )

        XCTAssertEqual(formatter("uk_UA").totalText(for: section), "\(minus)250,00\(nbsp)₴ · +15,00\(nbsp)USD")
    }
}
