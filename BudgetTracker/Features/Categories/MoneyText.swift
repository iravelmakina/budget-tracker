import Foundation

/// Turns money into text and back for the Categories screens. Foundation only, so view models can use it.
struct MoneyText {
    var locale: Locale = .current

    /// "₴6,000" or "₴1,250.50": the currency symbol and grouping of the user's locale, cents only when there are any.
    func display(_ amount: Decimal, currencyCode: String) -> String {
        // "₴1,250.5" reads wrong for money: either no cents at all or both digits.
        var rounded = Decimal()
        var value = amount
        NSDecimalRound(&rounded, &value, 0, .plain)
        let digits = rounded == amount ? 0 : 2
        return amount.formatted(.currency(code: currencyCode).locale(locale).precision(.fractionLength(digits)))
    }

    /// A percentage such as 85.7 as "85%". Rounded down, so 99.9% never shows as a misleading "100%".
    func percent(_ value: Decimal) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down).locale(locale))
    }

    /// The value to put back into a text field for editing: no grouping and no symbol, e.g. "1250,5" in Ukrainian.
    func editable(_ amount: Decimal) -> String {
        amount.formatted(.number.grouping(.never).precision(.fractionLength(0...2)).locale(locale))
    }

    /// Reads an amount the user typed. Accepts "1500", "1500.50", "1500,50" and "1 500", whatever the locale,
    /// because the decimal pad shows a comma in some regions and a point in others.
    /// Returns `nil` for anything else: letters, a minus sign, more than two decimals, or an empty field.
    func parse(_ text: String) -> Decimal? {
        let compact = text
            .filter { !$0.isWhitespace && $0 != "'" }
            .replacingOccurrences(of: ",", with: ".")
        let pattern = #"^[0-9]{1,12}(\.[0-9]{0,2})?$"#
        guard compact.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return Decimal(string: compact, locale: Locale(identifier: "en_US_POSIX"))
    }
}
