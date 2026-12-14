import UIKit

final class MonoLabel: UILabel {
    private let size: CGFloat
    private let textStyle: UIFont.TextStyle
    private let weight: UIFont.Weight

    var monoText: String? {
        didSet { applyMonoText() }
    }

    var monoColor: UIColor = AnalyticsTheme.secondaryText {
        didSet { applyMonoText() }
    }

    init(size: CGFloat = 11, textStyle: UIFont.TextStyle = .caption2, weight: UIFont.Weight = .medium) {
        self.size = size
        self.textStyle = textStyle
        self.weight = weight
        super.init(frame: .zero)
        numberOfLines = 0
        adjustsFontForContentSizeCategory = false
        applyMonoText()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (label: MonoLabel, _: UITraitCollection) in
            label.applyMonoText()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func applyMonoText() {
        let font = AnalyticsTheme.monoFont(size: size, textStyle: textStyle, weight: weight, compatibleWith: traitCollection)
        self.font = font
        guard let monoText else {
            attributedText = nil
            return
        }
        attributedText = NSAttributedString(
            string: monoText.uppercased(),
            attributes: [
                .font: font,
                .kern: AnalyticsTheme.monoKern,
                .foregroundColor: monoColor
            ]
        )
        accessibilityLabel = monoText
    }
}
