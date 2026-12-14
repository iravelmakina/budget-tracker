import Foundation

/// The list's segmented control: All / Expenses / Income.
enum TransactionFilter: Int, CaseIterable {
    case all
    case expenses
    case income

    func includes(_ transaction: Transaction) -> Bool {
        switch self {
        case .all: return true
        case .expenses: return transaction.type == .expense
        case .income: return transaction.type == .income
        }
    }
}

extension Transaction {
    /// The amount with its meaning applied: income is positive, an expense negative.
    /// `amount` itself is always stored positive.
    var signedAmount: Decimal {
        type == .income ? amount : -amount
    }
}
