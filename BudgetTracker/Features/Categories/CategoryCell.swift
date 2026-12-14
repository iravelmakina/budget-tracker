import UIKit

/// One row of the category list: icon, name, this month's budget and a progress bar (owner: Kristina).
/// At accessibility text sizes the icon, name and status stack vertically instead of squeezing side by side.
final class CategoryCell: UITableViewCell {
    static let reuseIdentifier = "CategoryCell"

    private let iconView = CategoryIconView(diameter: 40)
    private let nameLabel = UILabel(style: .headline)
    private let statusLabel = UILabel(style: .subheadline, color: Palette.secondaryText)
    private let detailLabel = UILabel(style: .subheadline, color: Palette.secondaryText)
    private let progressView = BudgetProgressView()
    private let topRow = UIStackView()
    private let contentStack = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator

        statusLabel.textAlignment = .natural
        statusLabel.setContentHuggingPriority(.required, for: .horizontal)
        statusLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        topRow.addArrangedSubview(nameLabel)
        topRow.addArrangedSubview(statusLabel)
        topRow.spacing = Spacing.small

        let textStack = UIStackView(arrangedSubviews: [topRow, detailLabel, progressView])
        textStack.axis = .vertical
        textStack.spacing = Spacing.xSmall
        textStack.setCustomSpacing(Spacing.small, after: detailLabel)

        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(textStack)
        contentStack.spacing = Spacing.medium
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        ])

        // One VoiceOver element per row: "Groceries, ₴2,080 of ₴6,000, ₴3,920 left, 34% used, button".
        isAccessibilityElement = true
        accessibilityTraits = .button

        updateLayoutForTextSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (cell: CategoryCell, _) in
            cell.updateLayoutForTextSize()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with row: CategoriesViewModel.Row) {
        iconView.configure(symbolName: row.iconName, colorHex: row.colorHex)
        nameLabel.text = row.name
        detailLabel.text = row.detailText

        if let budget = row.budget {
            statusLabel.text = budget.statusText
            statusLabel.textColor = budget.level == .limitReached ? Palette.negative : Palette.secondaryText
            statusLabel.isHidden = false
            progressView.isHidden = false
            progressView.setProgress(budget.progress, tone: budget.level.tone)
            accessibilityValue = [budget.amountsText, budget.statusText, budget.percentText].joined(separator: ", ")
        } else {
            statusLabel.text = nil
            statusLabel.isHidden = true
            progressView.isHidden = true
            accessibilityValue = row.detailText
        }
        accessibilityLabel = row.name
        accessibilityIdentifier = "category.\(row.name)"
    }

    private func updateLayoutForTextSize() {
        // At accessibility sizes the icon goes above the text, so long names get the full width instead of
        // breaking mid-word, and the name and status stack instead of squeezing side by side.
        let isLarge = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        topRow.axis = isLarge ? .vertical : .horizontal
        topRow.alignment = isLarge ? .leading : .firstBaseline
        contentStack.axis = isLarge ? .vertical : .horizontal
        contentStack.alignment = isLarge ? .leading : .center
    }
}

extension BudgetLevel {
    /// How the design system's progress bar shows this level.
    var tone: BudgetProgressView.Tone {
        switch self {
        case .underLimit: return .normal
        case .nearLimit: return .warning
        case .limitReached: return .critical
        }
    }
}
