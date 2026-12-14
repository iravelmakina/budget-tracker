import Foundation

/// A budget status turned into the texts every Categories screen shows, so the list and the budget screen agree.
struct BudgetSummary: Equatable {
    /// "₴2,080.70 of ₴6,000"
    let amountsText: String
    /// "₴3,919.30 left", "Limit reached" or "₴250 over".
    let statusText: String
    /// "34% used", or "Over budget" for a zero limit with spending (no percentage exists).
    let percentText: String
    /// 0...1 for the progress bar.
    let progress: Double
    let level: BudgetLevel
    let isOverspent: Bool

    init(status: BudgetStatus, currencyCode: String, moneyText: MoneyText) {
        let limit = moneyText.display(status.limit, currencyCode: currencyCode)
        amountsText = "\(moneyText.display(status.spent, currencyCode: currencyCode)) of \(limit)"
        if status.isOverspent {
            statusText = "\(moneyText.display(status.overspent, currencyCode: currencyCode)) over"
        } else if status.level == .limitReached {
            statusText = "Limit reached"
        } else {
            statusText = "\(moneyText.display(status.remaining, currencyCode: currencyCode)) left"
        }
        percentText = status.usedPercent.map { "\(moneyText.percent($0)) used" } ?? "Over budget"
        progress = status.progress
        level = status.level
        isOverspent = status.isOverspent
    }
}

/// Text for the "Delete category?" confirmation, shared by the list and the budget screen.
enum CategoryDeletionText {
    static func message(name: String, transactionCount: Int) -> String {
        switch transactionCount {
        case 0:
            return "\"\(name)\" has no transactions. This can't be undone."
        case 1:
            return "Its 1 transaction will stay, shown as Uncategorised. This can't be undone."
        default:
            return "Its \(transactionCount) transactions will stay, shown as Uncategorised. This can't be undone."
        }
    }
}
