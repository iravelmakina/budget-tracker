import Foundation

/// Whether money came in or went out. The amount itself is always positive.
enum TransactionType: String, Codable, CaseIterable {
    case income
    case expense
}

/// One money movement. A value type (struct): copies are independent, like a Go struct passed by value.
struct Transaction: Identifiable, Equatable, Hashable, Codable {
    let id: UUID
    /// Always positive; `type` says whether it is income or an expense. Money is `Decimal`, never `Double`.
    var amount: Decimal
    /// ISO 4217 code, e.g. "UAH", "USD".
    var currencyCode: String
    var type: TransactionType
    /// `nil` when the user saved the transaction without a category.
    var categoryID: UUID?
    var date: Date
    /// Empty string when the user wrote nothing.
    var note: String

    init(
        id: UUID = UUID(),
        amount: Decimal,
        currencyCode: String,
        type: TransactionType,
        categoryID: UUID?,
        date: Date,
        note: String = ""
    ) {
        self.id = id
        self.amount = amount
        self.currencyCode = currencyCode
        self.type = type
        self.categoryID = categoryID
        self.date = date
        self.note = note
    }
}
