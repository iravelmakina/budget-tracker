import Foundation

struct TransactionRowContent: Equatable {
    let title: String
    let note: String
    let amount: String
    let isIncome: Bool
    let iconName: String?
    let colorHex: String?
    let accessibilityLabel: String
}

struct TransactionRowFormatter {
    private let locale: Locale
    private let moneyFormatter: MoneyFormatter
    private let dateFormatter: DateFormatter

    init(locale: Locale = .current, calendar: Calendar = .current) {
        self.locale = locale
        moneyFormatter = MoneyFormatter(locale: locale)
        dateFormatter = DateFormatter()
        dateFormatter.locale = locale
        dateFormatter.calendar = calendar
        dateFormatter.timeZone = calendar.timeZone
        dateFormatter.setLocalizedDateFormatFromTemplate("dMMMM")
    }

    func content(for row: TransactionRow) -> TransactionRowContent {
        let transaction = row.transaction
        let title = row.category?.name ?? String(localized: "Uncategorised", comment: "Transaction whose category was deleted")
        let isIncome = transaction.type == .income
        let kind = isIncome
            ? String(localized: "income", comment: "VoiceOver: transaction type")
            : String(localized: "expense", comment: "VoiceOver: transaction type")

        var parts = [title, kind, spokenAmount(transaction.amount, currencyCode: transaction.currencyCode), dateFormatter.string(from: transaction.date)]
        if !transaction.note.isEmpty {
            parts.append(String(localized: "note: \(transaction.note)", comment: "VoiceOver: transaction note"))
        }

        return TransactionRowContent(
            title: title,
            note: transaction.note,
            amount: moneyFormatter.string(for: transaction),
            isIncome: isIncome,
            iconName: row.category?.iconName,
            colorHex: row.category?.colorHex,
            accessibilityLabel: parts.joined(separator: ", ")
        )
    }

    func totalText(for section: TransactionSection) -> String {
        section.netTotals.map(moneyFormatter.signedString).joined(separator: " · ")
    }

    private func spokenAmount(_ amount: Decimal, currencyCode: String) -> String {
        var components = Locale.Components(locale: locale)
        components.currency = Locale.Currency(currencyCode)
        let formatter = NumberFormatter()
        formatter.locale = Locale(components: components)
        formatter.numberStyle = .currencyPlural
        return formatter.string(from: amount as NSDecimalNumber) ?? moneyFormatter.string(amount, currencyCode: currencyCode)
    }
}
