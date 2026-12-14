import UIKit

final class AmountInputCell: UITableViewCell {
    let textField = UITextField()
    let currencyLabel = UILabel()

    init() {
        super.init(style: .default, reuseIdentifier: nil)
        selectionStyle = .none

        textField.font = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: .monospacedDigitSystemFont(ofSize: 34, weight: .semibold))
        textField.adjustsFontForContentSizeCategory = true
        textField.keyboardType = .decimalPad
        textField.placeholder = "0"
        textField.accessibilityLabel = String(localized: "Amount", comment: "Amount field")
        textField.accessibilityIdentifier = "transactionForm.amount"

        currencyLabel.font = .preferredFont(forTextStyle: .title2)
        currencyLabel.adjustsFontForContentSizeCategory = true
        currencyLabel.textColor = .secondaryLabel
        currencyLabel.setContentHuggingPriority(.required, for: .horizontal)
        currencyLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let stack = UIStackView(arrangedSubviews: [textField, currencyLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.alignment = .firstBaseline
        stack.spacing = Spacing.small
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            textField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
