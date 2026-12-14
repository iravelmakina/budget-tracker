import Combine
import UIKit

final class AnalyticsViewController: UIViewController {
    private let viewModel: AnalyticsDashboardViewModel
    private var cancellables = Set<AnyCancellable>()
    private var renderedMonthTitle: String?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let monthLabel = AnalyticsTheme.label(.headline)
    private let previousButton = AnalyticsViewController.chevronButton(systemImage: "chevron.left", label: "Previous month")
    private let nextButton = AnalyticsViewController.chevronButton(systemImage: "chevron.right", label: "Next month")

    private let balanceBlock = UIStackView()
    private let balanceLabel = AnalyticsTheme.moneyLabel(.largeTitle, size: 34, weight: .bold)
    private let balanceChangeLabel = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)
    private let totalsStack = UIStackView()
    private let incomeColumn = AnalyticsTotalColumn(title: "Income", valueColor: AnalyticsTheme.income)
    private let expensesColumn = AnalyticsTotalColumn(title: "Expenses", valueColor: AnalyticsTheme.primaryText)

    private let donutChart = DonutChartView()
    private let donutHolder = UIView()
    private let legendStack = UIStackView()
    private let emptyLabel = AnalyticsTheme.label(.body, color: AnalyticsTheme.secondaryText)

    private let trendsButton = AnalyticsDisclosureButton(
        systemImage: "chart.bar.fill",
        title: "Trends",
        subtitle: "Income and expenses, last 6 months"
    )
    private let skippedLabel = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)
    private let convertedLabel = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)

    init(viewModel: AnalyticsDashboardViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Analytics"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = AnalyticsTheme.background
        navigationItem.largeTitleDisplayMode = .always
        buildLayout()
        bind()
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 20
        contentStack.alpha = 0
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.small),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.large),
            contentStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: AnalyticsTheme.screenInset),
            contentStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -AnalyticsTheme.screenInset)
        ])

        contentStack.addArrangedSubview(makeMonthCard())
        contentStack.addArrangedSubview(makeSummaryCard())
        contentStack.addArrangedSubview(makeSection(title: "Spending by category", content: makeCategoryCard()))

        trendsButton.accessibilityIdentifier = "analytics.trends"
        trendsButton.addAction(UIAction { [weak self] _ in self?.viewModel.trendsTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(trendsButton)

        skippedLabel.accessibilityIdentifier = "analytics.skipped"
        convertedLabel.accessibilityIdentifier = "analytics.converted"
        let notes = UIStackView(arrangedSubviews: [convertedLabel, skippedLabel])
        notes.axis = .vertical
        notes.spacing = 4
        contentStack.addArrangedSubview(indented(notes))

        updateTotalsAxis()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: AnalyticsViewController, _: UITraitCollection) in
            controller.updateTotalsAxis()
        }
    }

    private func makeMonthCard() -> UIView {
        let card = AnalyticsCardView(padding: 6)
        monthLabel.textAlignment = .center
        monthLabel.accessibilityIdentifier = "analytics.month"
        monthLabel.accessibilityTraits = .header

        previousButton.accessibilityIdentifier = "analytics.previousMonth"
        nextButton.accessibilityIdentifier = "analytics.nextMonth"
        previousButton.addAction(UIAction { [weak self] _ in self?.viewModel.showPreviousMonth() }, for: .touchUpInside)
        nextButton.addAction(UIAction { [weak self] _ in self?.viewModel.showNextMonth() }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [previousButton, monthLabel, nextButton])
        row.alignment = .center
        row.spacing = Spacing.small
        card.contentStack.addArrangedSubview(row)
        return card
    }

    private func makeSummaryCard() -> UIView {
        let card = AnalyticsCardView(spacing: 14)

        let balanceTitle = AnalyticsTheme.label(.subheadline, color: AnalyticsTheme.secondaryText)
        balanceTitle.text = "Balance"
        balanceBlock.axis = .vertical
        balanceBlock.spacing = 2
        [balanceTitle, balanceLabel, balanceChangeLabel].forEach(balanceBlock.addArrangedSubview)
        balanceBlock.isAccessibilityElement = true
        balanceBlock.accessibilityIdentifier = "analytics.balance"

        totalsStack.spacing = Spacing.medium
        totalsStack.distribution = .fillEqually
        totalsStack.alignment = .top
        incomeColumn.accessibilityIdentifier = "analytics.income"
        expensesColumn.accessibilityIdentifier = "analytics.expenses"
        totalsStack.addArrangedSubview(incomeColumn)
        totalsStack.addArrangedSubview(expensesColumn)

        [balanceBlock, AnalyticsSeparatorView(), totalsStack].forEach(card.contentStack.addArrangedSubview)
        return card
    }

    private func makeCategoryCard() -> UIView {
        let card = AnalyticsCardView(spacing: Spacing.medium)

        donutChart.translatesAutoresizingMaskIntoConstraints = false
        donutChart.captionLabel.text = "Spent"
        donutChart.accessibilityIdentifier = "analytics.categories"
        donutChart.accessibilityLabel = "Spending by category"
        donutHolder.addSubview(donutChart)
        NSLayoutConstraint.activate([
            donutChart.topAnchor.constraint(equalTo: donutHolder.topAnchor, constant: Spacing.small),
            donutChart.bottomAnchor.constraint(equalTo: donutHolder.bottomAnchor),
            donutChart.centerXAnchor.constraint(equalTo: donutHolder.centerXAnchor),
            donutChart.widthAnchor.constraint(equalToConstant: 200),
            donutChart.heightAnchor.constraint(equalTo: donutChart.widthAnchor)
        ])

        legendStack.axis = .vertical

        emptyLabel.textAlignment = .center
        emptyLabel.accessibilityIdentifier = "analytics.empty"
        emptyLabel.isHidden = true

        [donutHolder, legendStack, emptyLabel].forEach(card.contentStack.addArrangedSubview)
        return card
    }

    private func makeSection(title: String, content: UIView) -> UIView {
        let header = AnalyticsTheme.label(.headline)
        header.text = title
        header.accessibilityTraits = .header
        let stack = UIStackView(arrangedSubviews: [indented(header), content])
        stack.axis = .vertical
        stack.spacing = Spacing.small
        return stack
    }

    private func indented(_ view: UIView) -> UIView {
        let container = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: AnalyticsTheme.cardPadding),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -AnalyticsTheme.cardPadding)
        ])
        container.isHidden = view.isHidden
        return container
    }

    private func bind() {
        viewModel.$content
            .compactMap { $0 }
            .sink { [weak self] content in
                self?.render(content)
            }
            .store(in: &cancellables)
    }

    private func render(_ content: AnalyticsContent) {
        let monthChanged = renderedMonthTitle != content.monthTitle
        renderedMonthTitle = content.monthTitle

        monthLabel.text = content.monthTitle
        nextButton.isEnabled = content.canGoForward

        balanceLabel.text = content.balanceText
        balanceLabel.textColor = content.balanceIsNegative ? .systemRed : AnalyticsTheme.primaryText
        balanceChangeLabel.text = content.balanceChange.text
        balanceBlock.accessibilityLabel = "Balance"
        balanceBlock.accessibilityValue = "\(content.balanceText). \(content.balanceChange.accessibilityText)"

        incomeColumn.configure(value: content.incomeText, change: content.incomeChange)
        expensesColumn.configure(value: content.expensesText, change: content.expensesChange)

        donutChart.valueLabel.text = content.totalExpensesText
        donutChart.setSegments(
            content.slices.map { .init(fraction: CGFloat($0.fraction), color: AnalyticsTheme.categoryColor(hex: $0.colorHex)) },
            animated: monthChanged
        )
        donutChart.accessibilityValue = content.slices.isEmpty
            ? content.emptyText
            : content.slices.map { "\($0.title) \($0.percentText), \($0.amountText)" }.joined(separator: "; ")
        donutHolder.isHidden = content.slices.isEmpty
        renderLegend(content.slices)
        emptyLabel.text = content.emptyText
        emptyLabel.isHidden = content.emptyText == nil

        skippedLabel.text = content.skippedText
        skippedLabel.isHidden = content.skippedText == nil
        convertedLabel.text = content.convertedText
        convertedLabel.isHidden = content.convertedText == nil

        if contentStack.alpha == 0 {
            UIView.animate(withDuration: 0.25) { self.contentStack.alpha = 1 }
        }
    }

    private func renderLegend(_ slices: [AnalyticsSlice]) {
        legendStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, slice) in slices.enumerated() {
            if index > 0 {
                legendStack.addArrangedSubview(AnalyticsSeparatorView(leadingInset: 44))
            }
            legendStack.addArrangedSubview(AnalyticsLegendRow(slice: slice))
        }
        legendStack.isHidden = slices.isEmpty
    }

    private func updateTotalsAxis() {
        totalsStack.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
    }

    private static func chevronButton(systemImage: String, label: String) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: systemImage, withConfiguration: UIImage.SymbolConfiguration(weight: .semibold))
        let button = UIButton(configuration: configuration)
        button.accessibilityLabel = label
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44)
        ])
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }
}

final class AnalyticsTotalColumn: UIView {
    private let title: String
    private let valueLabel = AnalyticsTheme.moneyLabel(.title3, size: 20)
    private let changeLabel = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)

    init(title: String, valueColor: UIColor) {
        self.title = title
        super.init(frame: .zero)
        let titleLabel = AnalyticsTheme.label(.subheadline, color: AnalyticsTheme.secondaryText)
        titleLabel.text = title
        valueLabel.textColor = valueColor

        let stack = UIStackView(arrangedSubviews: [titleLabel, valueLabel, changeLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        isAccessibilityElement = true
        accessibilityLabel = title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(value: String, change: AnalyticsChangeText) {
        valueLabel.text = value
        changeLabel.text = change.text
        accessibilityValue = "\(value). \(change.accessibilityText)"
    }
}

final class AnalyticsLegendRow: UIView {
    init(slice: AnalyticsSlice) {
        super.init(frame: .zero)
        let icon = AnalyticsCategoryIconView()
        icon.configure(iconName: slice.iconName, colorHex: slice.colorHex)

        let nameLabel = AnalyticsTheme.label(.body)
        nameLabel.text = slice.title
        let percentLabel = AnalyticsTheme.label(.subheadline, color: AnalyticsTheme.secondaryText)
        percentLabel.text = slice.percentText
        let texts = UIStackView(arrangedSubviews: [nameLabel, percentLabel])
        texts.axis = .vertical
        texts.spacing = 2

        let amountLabel = AnalyticsTheme.moneyLabel(.body, size: 17)
        amountLabel.text = slice.amountText
        amountLabel.textAlignment = .right
        amountLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        amountLabel.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [icon, texts, amountLabel])
        row.spacing = 12
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        isAccessibilityElement = true
        accessibilityLabel = slice.title
        accessibilityValue = "\(slice.percentText), \(slice.amountText)"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class AnalyticsDisclosureButton: UIButton {
    init(systemImage: String, title: String, subtitle: String) {
        super.init(frame: .zero)
        backgroundColor = AnalyticsTheme.card
        layer.cornerRadius = AnalyticsTheme.cornerRadius
        layer.cornerCurve = .continuous

        let iconBackground = UIView()
        iconBackground.backgroundColor = .systemBlue
        iconBackground.layer.cornerRadius = 8
        iconBackground.layer.cornerCurve = .continuous
        let icon = UIImageView(image: UIImage(systemName: systemImage))
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconBackground.addSubview(icon)
        iconBackground.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = AnalyticsTheme.label(.body)
        titleLabel.text = title
        let subtitleLabel = AnalyticsTheme.label(.subheadline, color: AnalyticsTheme.secondaryText)
        subtitleLabel.text = subtitle
        let texts = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        texts.axis = .vertical
        texts.spacing = 2

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = .tertiaryLabel
        chevron.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .footnote, scale: .medium)
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [iconBackground, texts, chevron])
        row.spacing = 12
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            iconBackground.widthAnchor.constraint(equalToConstant: 32),
            iconBackground.heightAnchor.constraint(equalToConstant: 32),
            icon.centerXAnchor.constraint(equalTo: iconBackground.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconBackground.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: AnalyticsTheme.cardPadding),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -AnalyticsTheme.cardPadding),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])

        isAccessibilityElement = true
        accessibilityLabel = title
        accessibilityHint = subtitle
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? .systemFill : AnalyticsTheme.card }
    }
}
