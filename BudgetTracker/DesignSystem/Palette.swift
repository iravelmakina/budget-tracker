import UIKit

/// The app's colours (design system owner: Kristina).
///
/// Every colour here is dynamic: it has a light and a dark variant and switches with Dark Mode and
/// Increase Contrast on its own. Screens use these names instead of raw values, so the whole app changes in one place.
enum Palette {
    // MARK: Semantic colours

    static let accent = UIColor.systemBlue
    /// Within budget, income.
    static let positive = UIColor.systemGreen
    /// 80% of a budget used.
    static let warning = UIColor.systemOrange
    /// Budget reached or overspent, destructive actions.
    static let negative = UIColor.systemRed

    static let background = UIColor.systemGroupedBackground
    /// Cards and cells on top of `background`.
    static let surface = UIColor.secondarySystemGroupedBackground
    /// The empty part of a progress bar.
    static let track = UIColor.tertiarySystemFill

    static let primaryText = UIColor.label
    static let secondaryText = UIColor.secondaryLabel
    /// Symbols drawn on top of a category colour.
    static let onColor = UIColor.white

    // MARK: Category colours

    /// A colour a category can have. `hex` is what gets stored in `Category.colorHex`.
    struct CategoryColor: Equatable {
        /// Spoken by VoiceOver, e.g. "Green".
        let name: String
        /// The light-mode value, stored in the model.
        let hex: String
        /// The same colour's dark-mode value. Older data (e.g. the seed) may store this one instead.
        let darkHex: String
        /// The system colour, which adapts to Dark Mode and Increase Contrast.
        let color: UIColor
    }

    /// The colours offered in the category form: the iOS system colours, so they look right in both modes.
    static let categoryColors: [CategoryColor] = [
        CategoryColor(name: "Red", hex: "#FF3B30", darkHex: "#FF453A", color: .systemRed),
        CategoryColor(name: "Orange", hex: "#FF9500", darkHex: "#FF9F0A", color: .systemOrange),
        CategoryColor(name: "Yellow", hex: "#FFCC00", darkHex: "#FFD60A", color: .systemYellow),
        CategoryColor(name: "Green", hex: "#34C759", darkHex: "#30D158", color: .systemGreen),
        CategoryColor(name: "Mint", hex: "#00C7BE", darkHex: "#63E6E2", color: .systemMint),
        CategoryColor(name: "Teal", hex: "#30B0C7", darkHex: "#40C8E0", color: .systemTeal),
        CategoryColor(name: "Cyan", hex: "#32ADE6", darkHex: "#64D2FF", color: .systemCyan),
        CategoryColor(name: "Blue", hex: "#007AFF", darkHex: "#0A84FF", color: .systemBlue),
        CategoryColor(name: "Indigo", hex: "#5856D6", darkHex: "#5E5CE6", color: .systemIndigo),
        CategoryColor(name: "Purple", hex: "#AF52DE", darkHex: "#BF5AF2", color: .systemPurple),
        CategoryColor(name: "Pink", hex: "#FF2D55", darkHex: "#FF375F", color: .systemPink),
        CategoryColor(name: "Brown", hex: "#A2845E", darkHex: "#AC8E68", color: .systemBrown),
        CategoryColor(name: "Gray", hex: "#8E8E93", darkHex: "#98989D", color: .systemGray)
    ]

    /// The palette entry for a stored hex, matching either its light or its dark value. `nil` for a custom colour.
    static func categoryColor(matching hex: String) -> CategoryColor? {
        let key = normalized(hex)
        return categoryColors.first { normalized($0.hex) == key || normalized($0.darkHex) == key }
    }

    /// What to draw for a category's stored colour: the adaptive system colour when it is one of ours,
    /// otherwise the exact hex, and gray if the text isn't a colour at all.
    static func color(forCategoryHex hex: String) -> UIColor {
        categoryColor(matching: hex)?.color ?? UIColor(hex: hex) ?? .systemGray
    }

    private static func normalized(_ hex: String) -> String {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if text.hasPrefix("#") { text.removeFirst() }
        return text
    }
}
