import UIKit

enum AnalyticsTheme {
    static let background = UIColor.systemGroupedBackground
    static let card = UIColor.secondarySystemGroupedBackground
    static let primaryText = UIColor.label
    static let secondaryText = UIColor.secondaryLabel
    static let separator = UIColor.separator
    static let income = UIColor.systemGreen
    static let expenses = UIColor.systemGray
    static let grid = UIColor.separator
    static let track = UIColor.tertiarySystemFill
    static let otherCategory = UIColor.systemGray

    static var cornerRadius: CGFloat {
        if #available(iOS 26, *) { return 26 }
        return 10
    }

    static let cardPadding: CGFloat = 16
    static let screenInset: CGFloat = 20

    static func categoryColor(hex: String?) -> UIColor {
        hex.flatMap { UIColor(hex: $0) } ?? otherCategory
    }

    static func font(_ textStyle: UIFont.TextStyle, weight: UIFont.Weight? = nil) -> UIFont {
        guard let weight else { return .preferredFont(forTextStyle: textStyle) }
        let size = UIFontDescriptor.preferredFontDescriptor(withTextStyle: textStyle).pointSize
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: .systemFont(ofSize: size, weight: weight))
    }

    static func moneyFont(_ textStyle: UIFont.TextStyle, size: CGFloat, weight: UIFont.Weight = .semibold) -> UIFont {
        UIFontMetrics(forTextStyle: textStyle).scaledFont(for: .monospacedDigitSystemFont(ofSize: size, weight: weight))
    }

    static func label(_ textStyle: UIFont.TextStyle, weight: UIFont.Weight? = nil, color: UIColor = primaryText) -> UILabel {
        let label = UILabel()
        label.font = font(textStyle, weight: weight)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
        return label
    }

    static func moneyLabel(_ textStyle: UIFont.TextStyle, size: CGFloat, weight: UIFont.Weight = .semibold) -> UILabel {
        let label = UILabel()
        label.font = moneyFont(textStyle, size: size, weight: weight)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = primaryText
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        return label
    }
}
