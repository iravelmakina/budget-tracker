import Foundation

/// Formats amounts in a transaction's own currency, e.g. "−250,00 ₴" and "+1 000,00 ₴" in Ukrainian.
///
/// The sign is written out so the meaning doesn't depend on colour alone. It is the real minus sign
/// (U+2212), not a hyphen, and the number itself is always formatted as a positive value.
struct MoneyFormatter {
    static let minusSign = "\u{2212}"
    static let plusSign = "+"

    private let locale: Locale

    init(locale: Locale = .current) {
        self.locale = locale
    }

    /// Without a sign: "250,00 ₴". A negative amount is shown by its magnitude.
    func string(_ amount: Decimal, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currencyCode
        let magnitude = abs(amount)
        return formatter.string(from: magnitude as NSDecimalNumber) ?? "\(magnitude) \(currencyCode)"
    }

    /// A transaction: "−" for an expense, "+" for income.
    func string(for transaction: Transaction) -> String {
        let sign = transaction.type == .income ? Self.plusSign : Self.minusSign
        return sign + string(transaction.amount, currencyCode: transaction.currencyCode)
    }

    /// A net total: "+" above zero, "−" below, no sign for zero.
    func signedString(_ money: MoneyAmount) -> String {
        let sign: String
        if money.amount > 0 {
            sign = Self.plusSign
        } else if money.amount < 0 {
            sign = Self.minusSign
        } else {
            sign = ""
        }
        return sign + string(money.amount, currencyCode: money.currencyCode)
    }
}
