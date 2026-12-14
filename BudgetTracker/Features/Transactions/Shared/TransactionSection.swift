import Foundation

struct MoneyAmount: Hashable {
    let amount: Decimal
    let currencyCode: String
}

struct TransactionRow: Hashable, Identifiable {
    let transaction: Transaction
    let category: Category?

    var id: UUID { transaction.id }
}

struct TransactionSection: Hashable, Identifiable {
    let id: Date
    let title: String
    let netTotals: [MoneyAmount]
    let rows: [TransactionRow]
}
