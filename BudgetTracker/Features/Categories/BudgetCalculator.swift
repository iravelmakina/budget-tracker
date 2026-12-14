import Foundation

/// How close a category is to its monthly limit. Drives the bar colour and the 80% / 100% notifications.
enum BudgetLevel: Int, Comparable {
    /// Under 80% of the limit.
    case underLimit
    /// 80% of the limit or more, but not all of it.
    case nearLimit
    /// The whole limit is used, or more.
    case limitReached

    /// The share of the limit at which `nearLimit` starts.
    static let warningThreshold: Decimal = 80

    static func < (lhs: BudgetLevel, rhs: BudgetLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// One category's budget for one month. All money is `Decimal`, so 0.1 + 0.2 is exactly 0.3.
struct BudgetStatus: Equatable {
    let limit: Decimal
    let spent: Decimal

    /// What is left to spend. Negative when overspent.
    var remaining: Decimal { limit - spent }
    /// How much over the limit; 0 when within it.
    var overspent: Decimal { max(0, spent - limit) }
    var isOverspent: Bool { spent > limit }

    /// Spent as a percentage of the limit (e.g. 85.5). `nil` for a zero limit with spending:
    /// any spending is over a zero limit, but the percentage would be a division by zero.
    var usedPercent: Decimal? {
        if limit > 0 { return spent / limit * 100 }
        return spent > 0 ? nil : 0
    }

    /// For the progress bar: 0...1, full when the limit is reached or overspent.
    var progress: Double {
        guard let usedPercent else { return 1 }
        let fraction = NSDecimalNumber(decimal: usedPercent / 100).doubleValue
        return min(max(fraction, 0), 1)
    }

    var level: BudgetLevel {
        // `spent > 0` so a zero limit with no spending isn't "reached" (and doesn't notify).
        if spent > 0 && spent >= limit { return .limitReached }
        if limit > 0 && spent * 100 >= limit * BudgetLevel.warningThreshold { return .nearLimit }
        return .underLimit
    }
}

/// Works out budgets from transactions. A value type with no state apart from the calendar, so it is easy to test.
///
/// Rules:
/// - Only expenses count; income in the same category does not reduce spending.
/// - Only the calendar month containing `date` counts, so every month starts from zero.
/// - Limits are in the base currency, and there are no exchange rates yet,
///   so only transactions in that currency are counted.
struct BudgetCalculator {
    var calendar: Calendar = .current

    func spent(
        in categoryID: UUID,
        transactions: [Transaction],
        monthOf date: Date,
        currencyCode: String
    ) -> Decimal {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return 0 }
        var total: Decimal = 0
        for transaction in transactions
        where transaction.categoryID == categoryID && transaction.type == .expense && transaction.currencyCode == currencyCode {
            // Not `DateInterval.contains`: it includes `end`, which is the first instant of the next month.
            if transaction.date >= month.start && transaction.date < month.end {
                total += transaction.amount
            }
        }
        return total
    }

    /// `nil` when the category has no monthly limit.
    func status(
        for category: Category,
        transactions: [Transaction],
        monthOf date: Date,
        currencyCode: String
    ) -> BudgetStatus? {
        guard let limit = category.monthlyLimit else { return nil }
        let spent = spent(in: category.id, transactions: transactions, monthOf: date, currencyCode: currencyCode)
        return BudgetStatus(limit: limit, spent: spent)
    }
}
