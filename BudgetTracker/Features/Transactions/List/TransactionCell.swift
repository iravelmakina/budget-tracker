import UIKit

final class TransactionCell: UITableViewCell {
    static let reuseIdentifier = "TransactionCell"

    private let iconView = CategoryIconView()
    private let titleLabel = UILabel()
    private let noteLabel = UILabel()
    private let amountLabel = UILabel()
    private let textStack = UIStackView()
    private let contentStack = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "transactions.cell"

        titleLabel.font = .preferredFont(forTextStyle: .body)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0

        noteLabel.font = .preferredFont(forTextStyle: .subheadline)
        noteLabel.adjustsFontForContentSizeCategory = true
        noteLabel.textColor = .secondaryLabel
        noteLabel.numberOfLines = 1

        amountLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .monospacedDigitSystemFont(ofSize: 17, weight: .semibold))
        amountLabel.adjustsFontForContentSizeCategory = true
        amountLabel.textAlignment = .natural
        amountLabel.setContentHuggingPriority(.required, for: .horizontal)
        amountLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(noteLabel)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.spacing = 12
        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(textStack)
        contentStack.addArrangedSubview(amountLabel)
        contentView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            contentStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            contentStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])

        updateLayout()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (cell: TransactionCell, _: UITraitCollection) in
            cell.updateLayout()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with content: TransactionRowContent) {
        iconView.configure(iconName: content.iconName, colorHex: content.colorHex)
        titleLabel.text = content.title
        noteLabel.text = content.note
        noteLabel.isHidden = content.note.isEmpty
        amountLabel.text = content.amount
        amountLabel.textColor = content.isIncome ? .systemGreen : .label
        accessibilityLabel = content.accessibilityLabel
    }

    private func updateLayout() {
        let isAccessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        contentStack.axis = isAccessibilitySize ? .vertical : .horizontal
        contentStack.alignment = isAccessibilitySize ? .leading : .center
    }
}
