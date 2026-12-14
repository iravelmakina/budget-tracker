import UIKit

final class ValidationFooterView: UITableViewHeaderFooterView {
    private let messageLabel = UILabel()

    init() {
        super.init(reuseIdentifier: nil)
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.font = .preferredFont(forTextStyle: .footnote)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .systemRed
        messageLabel.numberOfLines = 0
        messageLabel.accessibilityIdentifier = "transactionForm.amountError"
        contentView.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            messageLabel.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            messageLabel.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            messageLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var message: String? {
        get { messageLabel.text }
        set { messageLabel.text = newValue }
    }
}
