import UIKit

/// A rounded panel on the grouped background, like a section of an inset-grouped table (design system owner: Kristina).
/// Put content in `stackView`; it is pinned to the card's margins.
final class CardView: UIView {
    let stackView = UIStackView()

    init(spacing: CGFloat = Spacing.small) {
        super.init(frame: .zero)
        backgroundColor = Palette.surface
        layer.cornerRadius = CornerRadius.large
        layer.cornerCurve = .continuous
        directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: Spacing.medium, leading: Spacing.medium, bottom: Spacing.medium, trailing: Spacing.medium
        )

        stackView.axis = .vertical
        stackView.spacing = spacing
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: layoutMarginsGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: layoutMarginsGuide.bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
