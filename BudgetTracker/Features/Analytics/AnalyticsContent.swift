import Foundation

struct AnalyticsChangeText: Equatable {
    let text: String
    let accessibilityText: String
}

struct AnalyticsSlice: Equatable {
    let title: String
    let iconName: String
    let colorHex: String?
    let amountText: String
    let percentText: String
    let fraction: Double
}

struct AnalyticsBar: Equatable {
    let label: String
    let title: String
    let incomeFraction: Double
    let expensesFraction: Double
    let incomeText: String
    let expensesText: String
    let accessibilityLabel: String
    let isSelected: Bool
}

struct AnalyticsContent: Equatable {
    let monthTitle: String
    let canGoForward: Bool
    let balanceText: String
    let balanceIsNegative: Bool
    let balanceChange: AnalyticsChangeText
    let incomeText: String
    let incomeChange: AnalyticsChangeText
    let expensesText: String
    let expensesChange: AnalyticsChangeText
    let totalExpensesText: String
    let slices: [AnalyticsSlice]
    let emptyText: String?
    let skippedText: String?
    let convertedText: String?
    let trendTitle: String
    let trendScaleText: String
    let trendBars: [AnalyticsBar]
}

struct AnalyticsContentBuilder {
    static let maximumSlices = 5
    static let minusSign = "\u{2212}"
    static let plusSign = "+"
    static let otherIconName = "ellipsis"
    static let uncategorisedIconName = "questionmark"

    let calendar: Calendar
    let locale: Locale
    private let fullMonthFormatter: DateFormatter
    private let shortMonthFormatter: DateFormatter
    private let yearFormatter: DateFormatter
    private let dayFormatter: DateFormatter

    init(calendar: Calendar = .current, locale: Locale = .current) {
        self.calendar = calendar
        self.locale = locale
        fullMonthFormatter = Self.makeFormatter(template: "LLLL", calendar: calendar, locale: locale)
        shortMonthFormatter = Self.makeFormatter(template: "LLL", calendar: calendar, locale: locale)
        yearFormatter = Self.makeFormatter(template: "y", calendar: calendar, locale: locale)
        dayFormatter = Self.makeFormatter(template: "d MMM y", calendar: calendar, locale: locale)
    }

    func content(for report: AnalyticsReport, currencyCode: String, currentMonth: Date) -> AnalyticsContent {
        let previousShortName = shortMonthName(report.previousTotals.month)
        let previousFullName = fullMonthName(report.previousTotals.month)
        let hasPreviousData = report.previousTotals.transactionCount > 0
        let totals = report.totals

        return AnalyticsContent(
            monthTitle: "\(fullMonthName(report.month)) \(year(report.month))",
            canGoForward: report.month < currentMonth,
            balanceText: signed(totals.balance, currencyCode, showsPlus: false),
            balanceIsNegative: totals.balance < 0,
            balanceChange: balanceChange(
                report.comparison.balanceDifference,
                hasPreviousData: hasPreviousData,
                currencyCode: currencyCode,
                shortName: previousShortName,
                fullName: previousFullName
            ),
            incomeText: money(totals.income, currencyCode),
            incomeChange: percentChange(
                report.comparison.incomeChange,
                shortName: previousShortName,
                fullName: previousFullName
            ),
            expensesText: money(totals.expenses, currencyCode),
            expensesChange: percentChange(
                report.comparison.expensesChange,
                shortName: previousShortName,
                fullName: previousFullName
            ),
            totalExpensesText: money(totals.expenses, currencyCode),
            slices: slices(for: report.categories, currencyCode: currencyCode),
            emptyText: emptyText(for: report),
            skippedText: skippedText(report.skippedTransactionCount),
            convertedText: convertedText(report.convertedTransactionCount, ratesDate: report.ratesDate),
            trendTitle: trendTitle(report.trend),
            trendScaleText: trendScaleText(report.trend),
            trendBars: bars(for: report.trend, selectedMonth: report.month, currencyCode: currencyCode)
        )
    }

    func money(_ value: Decimal, _ currencyCode: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = currencyCode
        let magnitude = abs(value)
        return formatter.string(from: magnitude as NSDecimalNumber) ?? "\(magnitude) \(currencyCode)"
    }

    func signed(_ value: Decimal, _ currencyCode: String, showsPlus: Bool = true) -> String {
        let sign: String
        if value < 0 {
            sign = Self.minusSign
        } else if value > 0 && showsPlus {
            sign = Self.plusSign
        } else {
            sign = ""
        }
        return sign + money(value, currencyCode)
    }

    private func percentChange(_ change: Decimal?, shortName: String, fullName: String) -> AnalyticsChangeText {
        guard let change else {
            return AnalyticsChangeText(text: "No data for \(shortName)", accessibilityText: "No data for \(fullName)")
        }
        let percent = rounded(abs(change))
        let percentText = NSDecimalNumber(decimal: percent).stringValue
        if percent == 0 {
            return AnalyticsChangeText(text: "Same as \(shortName)", accessibilityText: "Same as \(fullName)")
        }
        if change > 0 {
            return AnalyticsChangeText(
                text: "\(Self.plusSign)\(percentText)% vs \(shortName)",
                accessibilityText: "Up \(percentText) percent compared with \(fullName)"
            )
        }
        return AnalyticsChangeText(
            text: "\(Self.minusSign)\(percentText)% vs \(shortName)",
            accessibilityText: "Down \(percentText) percent compared with \(fullName)"
        )
    }

    private func balanceChange(
        _ difference: Decimal,
        hasPreviousData: Bool,
        currencyCode: String,
        shortName: String,
        fullName: String
    ) -> AnalyticsChangeText {
        guard hasPreviousData else {
            return AnalyticsChangeText(text: "No data for \(shortName)", accessibilityText: "No data for \(fullName)")
        }
        if difference == 0 {
            return AnalyticsChangeText(text: "Same as \(shortName)", accessibilityText: "Same as \(fullName)")
        }
        let amount = money(difference, currencyCode)
        return AnalyticsChangeText(
            text: "\(signed(difference, currencyCode)) vs \(shortName)",
            accessibilityText: difference > 0 ? "\(amount) more than in \(fullName)" : "\(amount) less than in \(fullName)"
        )
    }

    private func slices(for categories: [CategorySpending], currencyCode: String) -> [AnalyticsSlice] {
        typealias Item = (title: String, iconName: String, colorHex: String?, amount: Decimal, share: Decimal)
        let named: [Item] = categories.map {
            (
                title: $0.category?.name ?? "Uncategorised",
                iconName: $0.category?.iconName ?? Self.uncategorisedIconName,
                colorHex: $0.category?.colorHex,
                amount: $0.amount,
                share: $0.share
            )
        }
        let visible: [Item]
        if named.count > Self.maximumSlices {
            let tail = named.dropFirst(Self.maximumSlices - 1)
            let other: Item = (
                title: "Other",
                iconName: Self.otherIconName,
                colorHex: nil,
                amount: tail.map(\.amount).reduce(0, +),
                share: tail.map(\.share).reduce(0, +)
            )
            visible = Array(named.prefix(Self.maximumSlices - 1)) + [other]
        } else {
            visible = named
        }

        return visible.map { item in
            AnalyticsSlice(
                title: item.title,
                iconName: item.iconName,
                colorHex: item.colorHex,
                amountText: money(item.amount, currencyCode),
                percentText: percentText(item.share),
                fraction: NSDecimalNumber(decimal: item.share).doubleValue
            )
        }
    }

    private func percentText(_ share: Decimal) -> String {
        let percent = share * 100
        if percent > 0 && percent < 1 { return "<1%" }
        return "\(NSDecimalNumber(decimal: rounded(percent)).stringValue)%"
    }

    private func emptyText(for report: AnalyticsReport) -> String? {
        let name = fullMonthName(report.month)
        if report.totals.transactionCount == 0 { return "No records in \(name)" }
        if report.categories.isEmpty { return "No expenses in \(name)" }
        return nil
    }

    private func skippedText(_ count: Int) -> String? {
        switch count {
        case 0: return nil
        case 1: return "1 record in another currency is not counted: no exchange rate for it."
        default: return "\(count) records in other currencies are not counted: no exchange rate for them."
        }
    }

    private func convertedText(_ count: Int, ratesDate: Date?) -> String? {
        guard count > 0, let ratesDate else { return nil }
        let day = dayFormatter.string(from: ratesDate)
        if count == 1 {
            return "1 record in another currency is converted at the NBU rate for \(day)."
        }
        return "\(count) records in other currencies are converted at NBU rates for \(day)."
    }

    private func trendTitle(_ trend: [MonthTotals]) -> String {
        guard let first = trend.first?.month, let last = trend.last?.month else { return "" }
        if year(first) == year(last) {
            return "\(shortMonthName(first)) – \(shortMonthName(last)) \(year(last))"
        }
        return "\(shortMonthName(first)) \(year(first)) – \(shortMonthName(last)) \(year(last))"
    }

    private func trendScaleText(_ trend: [MonthTotals]) -> String {
        maximum(of: trend).formatted(.number.notation(.compactName).locale(locale))
    }

    private func bars(for trend: [MonthTotals], selectedMonth: Date, currencyCode: String) -> [AnalyticsBar] {
        let scale = maximum(of: trend)
        return trend.map { totals in
            let incomeText = money(totals.income, currencyCode)
            let expensesText = money(totals.expenses, currencyCode)
            return AnalyticsBar(
                label: shortMonthName(totals.month),
                title: "\(fullMonthName(totals.month)) \(year(totals.month))",
                incomeFraction: fraction(totals.income, of: scale),
                expensesFraction: fraction(totals.expenses, of: scale),
                incomeText: (totals.income > 0 ? Self.plusSign : "") + incomeText,
                expensesText: (totals.expenses > 0 ? Self.minusSign : "") + expensesText,
                accessibilityLabel: "\(fullMonthName(totals.month)) \(year(totals.month)): income \(incomeText), expenses \(expensesText)",
                isSelected: totals.month == selectedMonth
            )
        }
    }

    private func maximum(of trend: [MonthTotals]) -> Decimal {
        trend.map { max($0.income, $0.expenses) }.max() ?? 0
    }

    private func fraction(_ value: Decimal, of scale: Decimal) -> Double {
        guard scale > 0 else { return 0 }
        return NSDecimalNumber(decimal: value / scale).doubleValue
    }

    private func rounded(_ value: Decimal) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, 0, .plain)
        return output
    }

    private func fullMonthName(_ date: Date) -> String {
        fullMonthFormatter.string(from: date)
    }

    private func shortMonthName(_ date: Date) -> String {
        shortMonthFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private func year(_ date: Date) -> String {
        yearFormatter.string(from: date)
    }

    private static func makeFormatter(template: String, calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }
}
