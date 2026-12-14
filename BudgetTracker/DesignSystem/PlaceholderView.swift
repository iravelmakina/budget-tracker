import UIKit

/// A centred icon, title and message. Used by screens that are not built yet.
final class PlaceholderView: UIView {
    private let imageView = UIImageView()
    private let titleLabel = UILabel()
    let messageLabel = UILabel()

    init(systemImage: String, title: String) {
        super.init(frame: .zero)
        backgroundColor = .systemBackground

        imageView.image = UIImage(systemName: systemImage)
        imageView.tintColor = .secondaryLabel
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .largeTitle)

        titleLabel.text = title
        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true

        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [imageView, titleLabel, messageLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = Spacing.small
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// A whole screen made of one `PlaceholderView`, for routes whose real screen does not exist yet.
final class PlaceholderViewController: UIViewController {
    private let placeholderView: PlaceholderView

    init(title: String, systemImage: String, message: String, accessibilityIdentifier: String) {
        placeholderView = PlaceholderView(systemImage: systemImage, title: title)
        placeholderView.messageLabel.text = message
        placeholderView.messageLabel.accessibilityIdentifier = accessibilityIdentifier
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = placeholderView
    }
}
