import UIKit

final class TransactionsEmptyStateView: UIView {
    var onAction: (() -> Void)?

    private let imageView = UIImageView()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let actionButton = UIButton(configuration: .filled())

    override init(frame: CGRect) {
        super.init(frame: frame)

        imageView.tintColor = .secondaryLabel
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .largeTitle)
        imageView.isAccessibilityElement = false

        titleLabel.font = .preferredFont(forTextStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityIdentifier = "transactions.empty.title"

        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        actionButton.configuration?.title = String(localized: "Add transaction", comment: "Empty transactions list button")
        actionButton.configuration?.cornerStyle = .large
        actionButton.accessibilityIdentifier = "transactions.empty.add"
        actionButton.addAction(UIAction { [weak self] _ in self?.onAction?() }, for: .primaryActionTriggered)

        let stack = UIStackView(arrangedSubviews: [imageView, titleLabel, messageLabel, actionButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = Spacing.small
        stack.setCustomSpacing(Spacing.medium, after: messageLabel)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            actionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(systemImage: String, title: String, message: String, showsAction: Bool) {
        imageView.image = UIImage(systemName: systemImage)
        titleLabel.text = title
        messageLabel.text = message
        actionButton.isHidden = !showsAction
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard !actionButton.isHidden else { return false }
        return actionButton.point(inside: convert(point, to: actionButton), with: event)
    }
}
