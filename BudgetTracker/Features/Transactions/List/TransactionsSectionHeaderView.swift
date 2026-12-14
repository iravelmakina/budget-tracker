import UIKit

final class TransactionsSectionHeaderView: UITableViewHeaderFooterView {
    static let reuseIdentifier = "TransactionsSectionHeaderView"

    private let titleLabel = UILabel()
    private let totalLabel = UILabel()

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits = .header

        totalLabel.font = .preferredFont(forTextStyle: .subheadline)
        totalLabel.adjustsFontForContentSizeCategory = true
        totalLabel.textColor = .secondaryLabel
        totalLabel.numberOfLines = 0
        totalLabel.textAlignment = .right
        totalLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let stack = UIStackView(arrangedSubviews: [titleLabel, totalLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.alignment = .firstBaseline
        stack.spacing = 8
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, total: String) {
        titleLabel.text = title
        totalLabel.text = total
        titleLabel.accessibilityLabel = total.isEmpty ? title : "\(title), \(total)"
        totalLabel.isAccessibilityElement = false
    }
}
