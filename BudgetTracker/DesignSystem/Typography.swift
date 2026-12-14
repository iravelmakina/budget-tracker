import UIKit

/// The app's text styles (design system owner: Kristina).
///
/// Every font is built from a Dynamic Type text style, so it grows and shrinks with the user's text size.
/// Labels made with `UILabel(style:)` also update live when the size changes in Settings.
enum Typography {
    /// A Dynamic Type font with a weight, e.g. a semibold headline.
    static func font(_ style: UIFont.TextStyle, weight: UIFont.Weight? = nil) -> UIFont {
        guard let weight else { return .preferredFont(forTextStyle: style) }
        return scaledSystemFont(style) { UIFont.systemFont(ofSize: $0, weight: weight) }
    }

    /// For amounts of money: digits all have the same width, so numbers don't jump when they change.
    static func money(_ style: UIFont.TextStyle, weight: UIFont.Weight = .semibold) -> UIFont {
        scaledSystemFont(style) { UIFont.monospacedDigitSystemFont(ofSize: $0, weight: weight) }
    }

    /// A length (an icon or a bar height) scaled the way `style` text is scaled, so it grows with Dynamic Type.
    static func scaled(_ value: CGFloat, relativeTo style: UIFont.TextStyle = .body) -> CGFloat {
        UIFontMetrics(forTextStyle: style).scaledValue(for: value)
    }

    /// `UIFontMetrics` expects the font at the default text size and scales it to the user's size;
    /// a font made this way also keeps scaling in labels with `adjustsFontForContentSizeCategory`.
    private static func scaledSystemFont(_ style: UIFont.TextStyle, make: (CGFloat) -> UIFont) -> UIFont {
        let defaultSize = UIFont.preferredFont(
            forTextStyle: style,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        return UIFontMetrics(forTextStyle: style).scaledFont(for: make(defaultSize))
    }
}

extension UILabel {
    /// A label that follows Dynamic Type and wraps instead of truncating, as HIG asks for large text sizes.
    convenience init(style: UIFont.TextStyle, weight: UIFont.Weight? = nil, color: UIColor = Palette.primaryText) {
        self.init(frame: .zero)
        font = Typography.font(style, weight: weight)
        textColor = color
        adjustsFontForContentSizeCategory = true
        numberOfLines = 0
    }
}
