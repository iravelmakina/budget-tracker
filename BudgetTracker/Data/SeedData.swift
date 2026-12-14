import Foundation

/// Demo data so every screen has something to show on first launch.
/// Dates are relative to `now`, so "this month" always has data.
enum SeedData {
    static let currencyCode = "UAH"

    static func categories() -> [Category] {
        [
            Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: money("6000")),
            Category(name: "Transport", iconName: "bus.fill", colorHex: "#0A84FF", monthlyLimit: money("1500")),
            Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A", monthlyLimit: money("2000")),
            Category(name: "Entertainment", iconName: "film.fill", colorHex: "#BF5AF2"),
            Category(name: "Salary", iconName: "banknote.fill", colorHex: "#30D158")
        ]
    }

    static func transactions(for categories: [Category], now: Date = Date(), calendar: Calendar = .current) -> [Transaction] {
        func id(_ name: String) -> UUID? { categories.first { $0.name == name }?.id }
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: now) ?? now }

        // (category, amount, type, days ago, note)
        let rows: [(String, String, TransactionType, Int, String)] = [
            ("Salary", "42000", .income, 1, "December salary"),
            ("Groceries", "1250.50", .expense, 0, "Silpo"),
            ("Cafes", "185", .expense, 0, "Flat white"),
            ("Transport", "30", .expense, 1, "Metro"),
            ("Groceries", "830.20", .expense, 3, "Market"),
            ("Entertainment", "420", .expense, 5, "Cinema"),
            ("Transport", "260", .expense, 8, "Taxi"),
            ("Cafes", "540", .expense, 12, "Lunch with team"),
            ("Salary", "42000", .income, 32, "November salary"),
            ("Groceries", "2100", .expense, 35, "Weekly shop")
        ]

        return rows.compactMap { name, amount, type, days, note in
            guard let categoryID = id(name) else { return nil }
            return Transaction(
                amount: money(amount),
                currencyCode: currencyCode,
                type: type,
                categoryID: categoryID,
                date: daysAgo(days),
                note: note
            )
        }
    }

    /// Builds a `Decimal` from text so "1250.50" stays exact (a `Double` literal would not).
    private static func money(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }
}
