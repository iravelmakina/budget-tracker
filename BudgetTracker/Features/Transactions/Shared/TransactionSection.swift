import Foundation

/// An amount in one currency.
struct MoneyAmount: Hashable {
    let amount: Decimal
    let currencyCode: String
}

/// One row of the list: a transaction and its category.
struct TransactionRow: Hashable, Identifiable {
    let transaction: Transaction
    /// `nil` when the category was deleted; the row is shown as "Uncategorised".
    let category: Category?

    var id: UUID { transaction.id }
}

/// One calendar day of the list.
struct TransactionSection: Hashable, Identifiable {
    /// The start of the day in the grouper's calendar and time zone.
    let id: Date
    /// "Today", "Yesterday", or a localized date (with the year only for past years).
    let title: String
    /// Income minus expenses of the rows shown, one entry per currency (sorted by code), since
    /// amounts in different currencies can't be added without conversion.
    let netTotals: [MoneyAmount]
    /// Newest first.
    let rows: [TransactionRow]
}
