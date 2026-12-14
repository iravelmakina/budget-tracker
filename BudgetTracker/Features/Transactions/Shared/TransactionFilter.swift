import Foundation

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
    var signedAmount: Decimal {
        type == .income ? amount : -amount
    }
}
