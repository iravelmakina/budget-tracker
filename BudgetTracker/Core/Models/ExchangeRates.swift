import Foundation

/// Official exchange rates for one day: how many hryvnias (UAH) one unit of each currency costs.
/// The National Bank of Ukraine publishes rates against UAH, so every conversion goes through UAH.
/// Values are `Decimal`, like all money in the app.
struct ExchangeRates: Equatable {
    static let hryvniaCode = "UAH"

    /// The day the rates are set for.
    let date: Date
    /// UAH per one unit of each currency code, e.g. "USD": 45.3354. UAH itself is always 1.
    let uahPerUnit: [String: Decimal]

    init(date: Date, uahPerUnit: [String: Decimal]) {
        self.date = date
        var rates = uahPerUnit
        rates[Self.hryvniaCode] = 1
        self.uahPerUnit = rates
    }

    /// How many `currency` units one unit of `code` costs, e.g. `price(of: "USD", in: "UAH")` = 45.3354.
    /// `nil` if either currency has no rate.
    func price(of code: String, in currency: String) -> Decimal? {
        convert(1, from: code, to: currency)
    }

    /// `amount` in `from` expressed in `to`. `nil` if either currency has no rate.
    func convert(_ amount: Decimal, from: String, to: String) -> Decimal? {
        guard let fromRate = uahPerUnit[from], let toRate = uahPerUnit[to], toRate != 0 else {
            return nil
        }
        return amount * fromRate / toRate
    }
}
