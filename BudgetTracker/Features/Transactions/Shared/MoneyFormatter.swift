import Foundation

struct MoneyFormatter {
    static let minusSign = "\u{2212}"
    static let plusSign = "+"

    private let locale: Locale

    init(locale: Locale = .current) {
        self.locale = locale
    }

    func currencySymbol(for currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currencyCode
        return formatter.currencySymbol ?? currencyCode
    }

    func string(_ amount: Decimal, currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currencyCode
        let magnitude = abs(amount)
        return formatter.string(from: magnitude as NSDecimalNumber) ?? "\(magnitude) \(currencyCode)"
    }

    func string(for transaction: Transaction) -> String {
        let sign = transaction.type == .income ? Self.plusSign : Self.minusSign
        return sign + string(transaction.amount, currencyCode: transaction.currencyCode)
    }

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
