import XCTest
@testable import BudgetTracker

final class MoneyFormatterTests: XCTestCase {
    private let formatter = MoneyFormatter(locale: Locale(identifier: "uk_UA"))
    private let nbsp = "\u{00A0}"
    private let minus = "\u{2212}"

    private func transaction(_ amount: String, _ type: TransactionType, currency: String = "UAH") -> Transaction {
        Transaction(amount: decimal(amount), currencyCode: currency, type: type, categoryID: UUID(), date: Date())
    }

    func testExpenseHasMinusSign() {
        XCTAssertEqual(formatter.string(for: transaction("250", .expense)), "\(minus)250,00\(nbsp)₴")
    }

    func testIncomeHasPlusSignAndGrouping() {
        XCTAssertEqual(formatter.string(for: transaction("1000", .income)), "+1\(nbsp)000,00\(nbsp)₴")
    }

    func testUsesTheTransactionsOwnCurrency() {
        XCTAssertEqual(formatter.string(for: transaction("12.5", .expense, currency: "USD")), "\(minus)12,50\(nbsp)USD")
    }

    func testDecimalStaysExact() {
        XCTAssertEqual(formatter.string(decimal("1250.50"), currencyCode: "UAH"), "1\(nbsp)250,50\(nbsp)₴")
    }

    func testCurrencySymbol() {
        XCTAssertEqual(formatter.currencySymbol(for: "UAH"), "₴")
        XCTAssertEqual(MoneyFormatter(locale: Locale(identifier: "en_US")).currencySymbol(for: "USD"), "$")
    }

    func testNetTotalSign() {
        XCTAssertEqual(formatter.signedString(MoneyAmount(amount: decimal("649.5"), currencyCode: "UAH")), "+649,50\(nbsp)₴")
        XCTAssertEqual(formatter.signedString(MoneyAmount(amount: decimal("-30"), currencyCode: "UAH")), "\(minus)30,00\(nbsp)₴")
        XCTAssertEqual(formatter.signedString(MoneyAmount(amount: 0, currencyCode: "UAH")), "0,00\(nbsp)₴")
    }
}
