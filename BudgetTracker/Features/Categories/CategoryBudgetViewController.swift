import Combine
import UIKit

/// One category's budget (owner: Kristina): this month's progress bar and status, and the monthly limit setting.
final class CategoryBudgetViewController: UIViewController {
    private let viewModel: CategoryBudgetViewModel
    private var cancellables = Set<AnyCancellable>()

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    // Header
    private let iconView = CategoryIconView(diameter: 56, relativeTo: .title2)
    private let nameLabel = UILabel(style: .title2, weight: .bold)
    private let monthLabel = UILabel(style: .subheadline, color: Palette.secondaryText)
    private let headerRow = UIStackView()

    // This month
    private let progressCard = CardView()
    private let amountsLabel = UILabel(style: .title3)
    private let progressView = BudgetProgressView(height: 12)
    private let statusLabel = UILabel(style: .subheadline, weight: .semibold)
    private let percentLabel = UILabel(style: .subheadline, color: Palette.secondaryText)
    private let statusRow = UIStackView()

    // Limit
    private let limitCard = CardView(spacing: Spacing.medium)
    private let limitField = UITextField()
    private let currencyLabel = UILabel(style: .body, color: Palette.secondaryText)
    private let limitErrorLabel = UILabel(style: .footnote, color: Palette.negative)
    private let saveButton = UIButton(configuration: .filled())
    private let removeButton = UIButton(configuration: .plain())
    private let deleteButton = UIButton(configuration: .plain())

    init(viewModel: CategoryBudgetViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.background
        navigationItem.largeTitleDisplayMode = .never

        let edit = UIBarButtonItem(systemItem: .edit, primaryAction: UIAction { [weak self] _ in
            self?.viewModel.editTapped()
        })
        edit.accessibilityIdentifier = "budget.edit"
        navigationItem.rightBarButtonItem = edit

        buildLayout()
        bind()
        updateLayoutForTextSize()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: CategoryBudgetViewController, _) in
            controller.updateLayoutForTextSize()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel.refresh()
    }

    // MARK: Layout

    private func buildLayout() {
        scrollView.keyboardDismissMode = .interactive
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = Spacing.large
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        let content = scrollView.contentLayoutGuide
        let frame = scrollView.frameLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // Follows the keyboard, so the limit field and Save button stay visible while typing.
            scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),

            contentStack.topAnchor.constraint(equalTo: content.topAnchor, constant: Spacing.medium),
            contentStack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -Spacing.large),
            contentStack.leadingAnchor.constraint(equalTo: frame.leadingAnchor, constant: Spacing.medium + Spacing.xSmall),
            contentStack.trailingAnchor.constraint(equalTo: frame.trailingAnchor, constant: -(Spacing.medium + Spacing.xSmall))
        ])

        // Header: icon, name, month.
        nameLabel.accessibilityTraits = .header
        let titles = UIStackView(arrangedSubviews: [nameLabel, monthLabel])
        titles.axis = .vertical
        titles.spacing = Spacing.xSmall
        headerRow.addArrangedSubview(iconView)
        headerRow.addArrangedSubview(titles)
        headerRow.spacing = Spacing.medium

        // This month.
        amountsLabel.font = Typography.money(.title3)
        amountsLabel.accessibilityIdentifier = "budget.amounts"
        statusLabel.accessibilityIdentifier = "budget.status"
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        percentLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        percentLabel.textAlignment = .right
        percentLabel.accessibilityIdentifier = "budget.percent"
        statusRow.addArrangedSubview(statusLabel)
        statusRow.addArrangedSubview(percentLabel)
        statusRow.spacing = Spacing.small
        progressView.accessibilityIdentifier = "budget.progress"
        [amountsLabel, progressView, statusRow].forEach(progressCard.stackView.addArrangedSubview)
        progressCard.stackView.setCustomSpacing(Spacing.medium, after: amountsLabel)

        // Limit.
        let limitTitle = UILabel(style: .headline)
        limitTitle.text = "Monthly limit"
        limitTitle.accessibilityTraits = .header

        limitField.placeholder = "Amount"
        limitField.font = Typography.money(.title2)
        limitField.adjustsFontForContentSizeCategory = true
        limitField.keyboardType = .decimalPad
        limitField.borderStyle = .none
        limitField.accessibilityIdentifier = "budget.limitField"
        limitField.accessibilityLabel = "Monthly limit"
        limitField.addAction(UIAction { [weak self] _ in
            self?.viewModel.setLimitInput(self?.limitField.text ?? "")
        }, for: .editingChanged)
        currencyLabel.setContentHuggingPriority(.required, for: .horizontal)
        currencyLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let fieldRow = UIStackView(arrangedSubviews: [limitField, currencyLabel])
        fieldRow.spacing = Spacing.small
        fieldRow.alignment = .firstBaseline

        limitErrorLabel.isHidden = true
        limitErrorLabel.accessibilityIdentifier = "budget.limitError"

        var save = UIButton.Configuration.filled()
        save.title = "Save limit"
        save.cornerStyle = .large
        save.buttonSize = .large
        saveButton.configuration = save
        saveButton.accessibilityIdentifier = "budget.saveLimit"
        saveButton.addAction(UIAction { [weak self] _ in
            self?.view.endEditing(true)
            self?.viewModel.saveLimit()
        }, for: .primaryActionTriggered)

        var remove = UIButton.Configuration.plain()
        remove.title = "Remove limit"
        remove.baseForegroundColor = Palette.negative
        removeButton.configuration = remove
        removeButton.accessibilityIdentifier = "budget.removeLimit"
        removeButton.addAction(UIAction { [weak self] _ in
            self?.view.endEditing(true)
            self?.viewModel.removeLimit()
        }, for: .primaryActionTriggered)

        let hint = UILabel(style: .footnote, color: Palette.secondaryText)
        hint.text = "You'll get a notification when you reach 80% and 100% of the limit. A new month starts from zero."

        [limitTitle, fieldRow, limitErrorLabel, saveButton, removeButton, hint].forEach(limitCard.stackView.addArrangedSubview)
        limitCard.stackView.setCustomSpacing(Spacing.xSmall, after: fieldRow)
        limitCard.stackView.setCustomSpacing(Spacing.xSmall, after: saveButton)

        var delete = UIButton.Configuration.plain()
        delete.title = "Delete category"
        delete.image = UIImage(systemName: "trash")
        delete.imagePadding = Spacing.small
        delete.baseForegroundColor = Palette.negative
        deleteButton.configuration = delete
        deleteButton.accessibilityIdentifier = "budget.delete"
        deleteButton.addAction(UIAction { [weak self] _ in self?.confirmDelete() }, for: .primaryActionTriggered)

        [headerRow, progressCard, limitCard, deleteButton].forEach(contentStack.addArrangedSubview)
    }

    private func updateLayoutForTextSize() {
        let isLarge = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        headerRow.axis = isLarge ? .vertical : .horizontal
        headerRow.alignment = isLarge ? .leading : .center
        statusRow.axis = isLarge ? .vertical : .horizontal
        statusRow.alignment = isLarge ? .leading : .firstBaseline
        percentLabel.textAlignment = isLarge ? .natural : .right
    }

    // MARK: Binding

    private func bind() {
        viewModel.$state
            .compactMap { $0 }
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)

        viewModel.$limitInput
            .sink { [weak self] text in
                guard let self, self.limitField.text != text else { return }
                self.limitField.text = text
            }
            .store(in: &cancellables)

        viewModel.$limitError
            .sink { [weak self] message in
                self?.limitErrorLabel.text = message
                self?.limitErrorLabel.isHidden = message == nil
                if let message { UIAccessibility.post(notification: .announcement, argument: message) }
            }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in self?.showError(message) }
            .store(in: &cancellables)
    }

    private func render(_ state: CategoryBudgetViewModel.State) {
        title = state.name
        iconView.configure(symbolName: state.iconName, colorHex: state.colorHex)
        nameLabel.text = state.name
        monthLabel.text = state.monthTitle
        currencyLabel.text = state.currencyCode

        if let budget = state.budget {
            amountsLabel.text = budget.amountsText
            statusLabel.text = budget.statusText
            statusLabel.textColor = budget.level == .limitReached ? Palette.negative : Palette.primaryText
            percentLabel.text = budget.percentText
            percentLabel.isHidden = false
            progressView.isHidden = false
            progressView.setProgress(budget.progress, tone: budget.level.tone, animated: true)
            progressView.accessibilityValue = "\(budget.percentText), \(budget.statusText)"
            removeButton.isHidden = false
        } else {
            amountsLabel.text = state.spentText
            statusLabel.text = "No monthly limit yet"
            statusLabel.textColor = Palette.secondaryText
            percentLabel.isHidden = true
            progressView.isHidden = true
            removeButton.isHidden = true
        }
    }

    // MARK: Alerts

    private func confirmDelete() {
        let alert = UIAlertController(
            title: "Delete category?",
            message: viewModel.deleteConfirmationMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.viewModel.delete()
        })
        present(alert, animated: true)
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.viewModel.errorShown()
        })
        present(alert, animated: true)
    }
}
