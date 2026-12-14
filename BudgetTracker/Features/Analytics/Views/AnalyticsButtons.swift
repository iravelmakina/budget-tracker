import UIKit

enum AnalyticsButtons {
    static func accentPill(title: String, systemImage: String) -> UIButton {
        var configuration = UIButton.Configuration.filled()
        configuration.baseBackgroundColor = AnalyticsTheme.accent
        configuration.baseForegroundColor = AnalyticsTheme.onAccent
        configuration.cornerStyle = .capsule
        configuration.image = UIImage(systemName: systemImage, withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 10
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 18, leading: 24, bottom: 18, trailing: 24)
        configuration.attributedTitle = AttributedString(
            title.uppercased(),
            attributes: AttributeContainer([
                .font: AnalyticsTheme.monoFont(size: 13, textStyle: .subheadline, weight: .bold),
                .kern: AnalyticsTheme.monoKern
            ])
        )
        let button = UIButton(configuration: configuration)
        button.accessibilityLabel = title
        return button
    }

    static func outlinedCircle(systemImage: String, accessibilityLabel: String) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: systemImage, withConfiguration: UIImage.SymbolConfiguration(weight: .semibold))
        configuration.baseForegroundColor = AnalyticsTheme.primaryText
        configuration.cornerStyle = .capsule
        configuration.background.strokeColor = AnalyticsTheme.cardBorder
        configuration.background.strokeWidth = 1
        configuration.background.backgroundColor = AnalyticsTheme.card
        let button = UIButton(configuration: configuration)
        button.configurationUpdateHandler = { button in
            button.alpha = button.isEnabled ? 1 : 0.3
        }
        button.accessibilityLabel = accessibilityLabel
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44)
        ])
        return button
    }

    static func applyNavigationStyle(to item: UINavigationItem, title: String) {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = AnalyticsTheme.background
        appearance.shadowColor = .clear
        item.standardAppearance = appearance
        item.scrollEdgeAppearance = appearance
        item.compactAppearance = appearance
        item.largeTitleDisplayMode = .never
        item.backButtonDisplayMode = .minimal

        let titleLabel = MonoLabel(size: 12, textStyle: .footnote, weight: .bold)
        titleLabel.monoColor = AnalyticsTheme.primaryText
        titleLabel.monoText = title
        titleLabel.numberOfLines = 1
        item.titleView = titleLabel
    }
}
