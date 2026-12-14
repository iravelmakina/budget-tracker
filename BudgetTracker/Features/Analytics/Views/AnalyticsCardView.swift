import UIKit

final class AnalyticsCardView: UIView {
    let contentStack = UIStackView()

    init(spacing: CGFloat = 12) {
        super.init(frame: .zero)
        backgroundColor = AnalyticsTheme.card
        layer.cornerRadius = AnalyticsTheme.cornerRadius
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        updateBorderColor()

        contentStack.axis = .vertical
        contentStack.spacing = spacing
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentStack)

        let padding = AnalyticsTheme.cardPadding
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: padding),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: padding),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -padding),
            contentStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -padding)
        ])

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (card: AnalyticsCardView, _: UITraitCollection) in
            card.updateBorderColor()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func updateBorderColor() {
        layer.borderColor = AnalyticsTheme.cardBorder.resolvedColor(with: traitCollection).cgColor
    }
}
