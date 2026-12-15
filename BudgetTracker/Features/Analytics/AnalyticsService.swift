import Foundation

struct MonthTotals: Equatable {
    let month: Date
    let income: Decimal
    let expenses: Decimal
    let transactionCount: Int

    var balance: Decimal { income - expenses }

    static func empty(month: Date) -> MonthTotals {
        MonthTotals(month: month, income: 0, expenses: 0, transactionCount: 0)
    }
}

struct CategorySpending: Equatable {
    let categoryID: UUID?
    let category: Category?
    let amount: Decimal
    let share: Decimal
}

struct MonthComparison: Equatable {
    let incomeChange: Decimal?
    let expensesChange: Decimal?
    let balanceDifference: Decimal
}

struct AnalyticsReport: Equatable {
    let month: Date
    let totals: MonthTotals
    let previousTotals: MonthTotals
    let comparison: MonthComparison
    let categories: [CategorySpending]
    let trend: [MonthTotals]
    let skippedTransactionCount: Int
    let convertedTransactionCount: Int
    let ratesDate: Date?
}

struct AnalyticsService {
    let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    func startOfMonth(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    func month(_ month: Date, offsetBy value: Int) -> Date {
        let start = startOfMonth(month)
        guard let shifted = calendar.date(byAdding: .month, value: value, to: start) else { return start }
        return startOfMonth(shifted)
    }

    func contains(_ date: Date, inMonth month: Date) -> Bool {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return false }
        return date >= interval.start && date < interval.end
    }

    func amount(of transaction: Transaction, in currencyCode: String, rates: ExchangeRates?) -> Decimal? {
        if transaction.currencyCode == currencyCode { return transaction.amount }
        guard let converted = rates?.convert(transaction.amount, from: transaction.currencyCode, to: currencyCode) else {
            return nil
        }
        var exact = converted
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, 2, .plain)
        return rounded
    }

    func totals(
        for month: Date,
        in transactions: [Transaction],
        currencyCode: String,
        rates: ExchangeRates? = nil
    ) -> MonthTotals {
        let start = startOfMonth(month)
        var income: Decimal = 0
        var expenses: Decimal = 0
        var count = 0
        for transaction in transactions where contains(transaction.date, inMonth: start) {
            guard let value = amount(of: transaction, in: currencyCode, rates: rates) else { continue }
            count += 1
            switch transaction.type {
            case .income: income += value
            case .expense: expenses += value
            }
        }
        return MonthTotals(month: start, income: income, expenses: expenses, transactionCount: count)
    }

    func categoryBreakdown(
        for month: Date,
        in transactions: [Transaction],
        categories: [Category],
        currencyCode: String,
        rates: ExchangeRates? = nil
    ) -> [CategorySpending] {
        let categoriesByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var amounts: [UUID?: Decimal] = [:]
        for transaction in transactions
        where transaction.type == .expense && contains(transaction.date, inMonth: month) {
            guard let value = amount(of: transaction, in: currencyCode, rates: rates) else { continue }
            let key = transaction.categoryID.flatMap { categoriesByID[$0] == nil ? nil : $0 }
            amounts[key, default: 0] += value
        }
        let total = amounts.values.reduce(0, +)
        guard total > 0 else { return [] }

        return amounts
            .map { id, amount in
                CategorySpending(
                    categoryID: id,
                    category: id.flatMap { categoriesByID[$0] },
                    amount: amount,
                    share: amount / total
                )
            }
            .sorted { lhs, rhs in
                if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
                if (lhs.category == nil) != (rhs.category == nil) { return rhs.category == nil }
                let lhsName = lhs.category?.name ?? ""
                let rhsName = rhs.category?.name ?? ""
                if lhsName != rhsName { return lhsName < rhsName }
                return (lhs.categoryID?.uuidString ?? "") < (rhs.categoryID?.uuidString ?? "")
            }
    }

    func comparison(current: MonthTotals, previous: MonthTotals) -> MonthComparison {
        MonthComparison(
            incomeChange: percentChange(from: previous.income, to: current.income),
            expensesChange: percentChange(from: previous.expenses, to: current.expenses),
            balanceDifference: current.balance - previous.balance
        )
    }

    func percentChange(from previous: Decimal, to current: Decimal) -> Decimal? {
        guard previous != 0 else { return nil }
        return (current - previous) / previous * 100
    }

    func trend(
        endingAt month: Date,
        months count: Int,
        in transactions: [Transaction],
        currencyCode: String,
        rates: ExchangeRates? = nil
    ) -> [MonthTotals] {
        guard count > 0 else { return [] }
        let months = (0..<count).reversed().map { self.month(month, offsetBy: -$0) }
        let firstMonth = months[0]
        let lastMonth = months[months.count - 1]
        guard let endInterval = calendar.dateInterval(of: .month, for: lastMonth) else {
            return months.map(MonthTotals.empty)
        }

        var income: [Date: Decimal] = [:]
        var expenses: [Date: Decimal] = [:]
        var counts: [Date: Int] = [:]
        for transaction in transactions
        where transaction.date >= firstMonth && transaction.date < endInterval.end {
            guard let value = amount(of: transaction, in: currencyCode, rates: rates) else { continue }
            let key = startOfMonth(transaction.date)
            counts[key, default: 0] += 1
            switch transaction.type {
            case .income: income[key, default: 0] += value
            case .expense: expenses[key, default: 0] += value
            }
        }
        return months.map {
            MonthTotals(month: $0, income: income[$0] ?? 0, expenses: expenses[$0] ?? 0, transactionCount: counts[$0] ?? 0)
        }
    }

    func report(
        for month: Date,
        transactions: [Transaction],
        categories: [Category],
        currencyCode: String,
        rates: ExchangeRates? = nil,
        trendLength: Int = 6
    ) -> AnalyticsReport {
        let start = startOfMonth(month)
        let previousMonth = self.month(start, offsetBy: -1)
        let current = totals(for: start, in: transactions, currencyCode: currencyCode, rates: rates)
        let previous = totals(for: previousMonth, in: transactions, currencyCode: currencyCode, rates: rates)
        let foreign = transactions.filter {
            $0.currencyCode != currencyCode && contains($0.date, inMonth: start)
        }
        let converted = foreign.filter { amount(of: $0, in: currencyCode, rates: rates) != nil }.count

        return AnalyticsReport(
            month: start,
            totals: current,
            previousTotals: previous,
            comparison: comparison(current: current, previous: previous),
            categories: categoryBreakdown(
                for: start,
                in: transactions,
                categories: categories,
                currencyCode: currencyCode,
                rates: rates
            ),
            trend: trend(endingAt: start, months: trendLength, in: transactions, currencyCode: currencyCode, rates: rates),
            skippedTransactionCount: foreign.count - converted,
            convertedTransactionCount: converted,
            ratesDate: converted > 0 ? rates?.date : nil
        )
    }
}
