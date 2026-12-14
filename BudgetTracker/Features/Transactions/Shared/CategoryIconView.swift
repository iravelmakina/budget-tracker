import UIKit

final class CategoryIconView: UIView {
    private let imageView = UIImageView()

    init() {
        let diameter: CGFloat = 36
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = diameter / 2
        layer.cornerCurve = .circular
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

    func configure(iconName: String?, colorHex: String?) {
        backgroundColor = colorHex.flatMap { UIColor(hex: $0) } ?? .systemGray
        imageView.image = iconName.flatMap { UIImage(systemName: $0) } ?? UIImage(systemName: "questionmark")
    }
}
