import UIKit

/// A category's SF Symbol in a filled circle of the category's colour (design system owner: Kristina).
/// It grows with Dynamic Type (up to twice its size, so it doesn't push the text off screen).
/// Decorative for VoiceOver: the row or screen around it says the category's name.
final class CategoryIconView: UIView {
    private let imageView = UIImageView()
    private let baseDiameter: CGFloat
    private let textStyle: UIFont.TextStyle
    private lazy var widthConstraint = widthAnchor.constraint(equalToConstant: baseDiameter)
    private lazy var heightConstraint = heightAnchor.constraint(equalToConstant: baseDiameter)

    init(diameter: CGFloat = 36, relativeTo textStyle: UIFont.TextStyle = .body) {
        baseDiameter = diameter
        self.textStyle = textStyle
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerCurve = .circular
        isAccessibilityElement = false

        imageView.contentMode = .center
        imageView.tintColor = Palette.onColor
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        NSLayoutConstraint.activate([
            widthConstraint,
            heightConstraint,
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)

        updateSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: CategoryIconView, _) in
            view.updateSize()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The current diameter in points, after Dynamic Type scaling.
    var diameter: CGFloat { widthConstraint.constant }

    /// `colorHex` is a category's stored colour; our palette colours are drawn as adaptive system colours.
    func configure(symbolName: String, colorHex: String) {
        imageView.image = UIImage(systemName: symbolName) ?? UIImage(systemName: "questionmark")
        backgroundColor = Palette.color(forCategoryHex: colorHex)
    }

    /// For rows whose category may be missing (e.g. an "Uncategorised" transaction): a gray circle with a question mark.
    func configure(iconName: String?, colorHex: String?) {
        configure(symbolName: iconName ?? "questionmark", colorHex: colorHex ?? "")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }

    private func updateSize() {
        let scaled = UIFontMetrics(forTextStyle: textStyle).scaledValue(for: baseDiameter, compatibleWith: traitCollection)
        let size = min(scaled, baseDiameter * 2)
        widthConstraint.constant = size
        heightConstraint.constant = size
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: size * 0.45, weight: .semibold)
    }
}
