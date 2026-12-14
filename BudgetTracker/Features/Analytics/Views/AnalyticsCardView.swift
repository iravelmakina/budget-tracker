import UIKit

class AnalyticsCardView: UIView {
    let contentStack = UIStackView()

    init(spacing: CGFloat = 12, padding: CGFloat = AnalyticsTheme.cardPadding) {
        super.init(frame: .zero)
        backgroundColor = AnalyticsTheme.card
        layer.cornerRadius = AnalyticsTheme.cornerRadius
        layer.cornerCurve = .continuous

        contentStack.axis = .vertical
        contentStack.spacing = spacing
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: padding),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: AnalyticsTheme.cardPadding),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -AnalyticsTheme.cardPadding),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -padding)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class AnalyticsSeparatorView: UIView {
    init(leadingInset: CGFloat = 0) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let line = UIView()
        line.backgroundColor = AnalyticsTheme.separator
        line.translatesAutoresizingMaskIntoConstraints = false
        addSubview(line)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 1 / max(UIScreen.main.scale, 1)),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leadingInset),
            line.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class AnalyticsCategoryIconView: UIView {
    private let imageView = UIImageView()

    init(diameter: CGFloat = 32) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = diameter / 2
        isAccessibilityElement = false

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.tintColor = .white
        imageView.contentMode = .scaleAspectFit
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: diameter * 0.45, weight: .semibold)
        addSubview(imageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: diameter),
            heightAnchor.constraint(equalToConstant: diameter),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(iconName: String, colorHex: String?) {
        backgroundColor = AnalyticsTheme.categoryColor(hex: colorHex)
        imageView.image = UIImage(systemName: iconName) ?? UIImage(systemName: AnalyticsContentBuilder.uncategorisedIconName)
    }
}
