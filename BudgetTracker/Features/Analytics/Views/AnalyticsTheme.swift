import UIKit

enum AnalyticsTheme {
    static let background = color(light: "#F4F4F2", dark: "#0B0B0B")
    static let card = color(light: "#FFFFFF", dark: "#191919")
    static let cardBorder = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.08)
            : UIColor(white: 0, alpha: 0.08)
    }
    static let primaryText = color(light: "#0B0B0B", dark: "#F4F4F2")
    static let secondaryText = color(light: "#5C5C58", dark: "#9A9A94")
    static let accent = color(light: "#C6FF34", dark: "#C6FF34")
    static let onAccent = color(light: "#0B0B0B", dark: "#0B0B0B")
    static let expenses = color(light: "#0B0B0B", dark: "#DFDED7")
    static let grid = color(light: "#DCDBD5", dark: "#2A2A2A")
    static let track = color(light: "#ECEBE6", dark: "#222222")

    static let sliceTones: [UIColor] = [
        accent,
        color(light: "#0B0B0B", dark: "#DFDED7"),
        color(light: "#787878", dark: "#8C8C88"),
        color(light: "#B4B3AD", dark: "#55554F"),
        color(light: "#D9D8D2", dark: "#363634")
    ]

    static let cornerRadius: CGFloat = 24
    static let cardPadding: CGFloat = 20
    static let monoKern: CGFloat = 1.2

    static func sliceColor(at index: Int) -> UIColor {
        sliceTones[index % sliceTones.count]
    }

    static func displayFont(size: CGFloat, textStyle: UIFont.TextStyle, weight: UIFont.Weight = .black) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight, width: .condensed)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base)
    }

    static func monoFont(
        size: CGFloat = 11,
        textStyle: UIFont.TextStyle = .caption2,
        weight: UIFont.Weight = .medium,
        compatibleWith traits: UITraitCollection? = nil
    ) -> UIFont {
        let base = UIFont.monospacedSystemFont(ofSize: size, weight: weight)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base, compatibleWith: traits)
    }

    static func bodyFont(textStyle: UIFont.TextStyle = .subheadline, weight: UIFont.Weight = .regular) -> UIFont {
        let size = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: .systemFont(ofSize: size, weight: weight))
    }

    private static func color(light: String, dark: String) -> UIColor {
        let lightColor = UIColor(hex: light) ?? .label
        let darkColor = UIColor(hex: dark) ?? .label
        return UIColor { $0.userInterfaceStyle == .dark ? darkColor : lightColor }
    }
}
