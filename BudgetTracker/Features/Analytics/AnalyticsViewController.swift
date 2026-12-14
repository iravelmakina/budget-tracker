import Combine
import UIKit

final class AnalyticsViewController: UIViewController {
    private let viewModel: AnalyticsDashboardViewModel
    private var cancellables = Set<AnyCancellable>()
    private var renderedMonthTitle: String?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let periodLabel = MonoLabel()
    private let monthLabel = UILabel()
    private let yearLabel = MonoLabel(size: 13, textStyle: .footnote, weight: .bold)
    private let previousButton = AnalyticsButtons.outlinedCircle(systemImage: "chevron.left", accessibilityLabel: "Previous month")
    private let nextButton = AnalyticsButtons.outlinedCircle(systemImage: "chevron.right", accessibilityLabel: "Next month")

    private let balanceCaption = MonoLabel()
    private let balanceLabel = UILabel()
    private let balanceChangeLabel = MonoLabel()

    private let totalsStack = UIStackView()
    private let incomeCard = AnalyticsTotalCardView(caption: "[ 02 ] Income", markerColor: AnalyticsTheme.accent)
    private let expensesCard = AnalyticsTotalCardView(caption: "[ 03 ] Expenses", markerColor: AnalyticsTheme.expenses)

    private let categoryCard = AnalyticsCardView(spacing: 16)
    private let categoryCaption = MonoLabel()
    private let donutChart = DonutChartView()
    private let legendStack = UIStackView()
    private let emptyLabel = UILabel()

    private let trendsButton = AnalyticsButtons.accentPill(title: "Trends · 6 months", systemImage: "arrow.right")
    private let skippedLabel = MonoLabel()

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
        AnalyticsButtons.applyNavigationStyle(to: navigationItem, title: "Analytics / Monthly")
        buildLayout()
        bind()
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.alpha = 0
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.large),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: Spacing.medium),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -Spacing.medium)
        ])

        contentStack.addArrangedSubview(makePeriodHeader())
        contentStack.setCustomSpacing(28, after: contentStack.arrangedSubviews[0])
        contentStack.addArrangedSubview(makeBalanceBlock())
        contentStack.setCustomSpacing(24, after: contentStack.arrangedSubviews[1])

        totalsStack.spacing = 12
        totalsStack.distribution = .fillEqually
        totalsStack.addArrangedSubview(incomeCard)
        totalsStack.addArrangedSubview(expensesCard)
        incomeCard.accessibilityIdentifier = "analytics.income"
        expensesCard.accessibilityIdentifier = "analytics.expenses"
        contentStack.addArrangedSubview(totalsStack)

        contentStack.addArrangedSubview(makeCategoryCard())
        contentStack.setCustomSpacing(20, after: categoryCard)

        trendsButton.accessibilityIdentifier = "analytics.trends"
        trendsButton.addAction(UIAction { [weak self] _ in self?.viewModel.trendsTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(trendsButton)

        skippedLabel.textAlignment = .center
        skippedLabel.accessibilityIdentifier = "analytics.skipped"
        contentStack.addArrangedSubview(skippedLabel)

        updateTotalsAxis()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: AnalyticsViewController, _: UITraitCollection) in
            controller.updateTotalsAxis()
        }
    }

    private func makePeriodHeader() -> UIView {
        periodLabel.monoText = "[ 00 ] Period"

        monthLabel.font = AnalyticsTheme.displayFont(size: 44, textStyle: .largeTitle)
        monthLabel.adjustsFontForContentSizeCategory = true
        monthLabel.textColor = AnalyticsTheme.primaryText
        monthLabel.adjustsFontSizeToFitWidth = true
        monthLabel.minimumScaleFactor = 0.6
        monthLabel.accessibilityIdentifier = "analytics.month"
        monthLabel.accessibilityTraits = .header

        yearLabel.monoColor = AnalyticsTheme.secondaryText
        yearLabel.numberOfLines = 1

        let titleStack = UIStackView(arrangedSubviews: [periodLabel, monthLabel, yearLabel])
        titleStack.axis = .vertical
        titleStack.spacing = 2
        titleStack.setCustomSpacing(6, after: periodLabel)

        previousButton.accessibilityIdentifier = "analytics.previousMonth"
        nextButton.accessibilityIdentifier = "analytics.nextMonth"
        previousButton.addAction(UIAction { [weak self] _ in self?.viewModel.showPreviousMonth() }, for: .touchUpInside)
        nextButton.addAction(UIAction { [weak self] _ in self?.viewModel.showNextMonth() }, for: .touchUpInside)

        let buttons = UIStackView(arrangedSubviews: [previousButton, nextButton])
        buttons.spacing = 8
        buttons.alignment = .center

        let row = UIStackView(arrangedSubviews: [titleStack, buttons])
        row.alignment = .bottom
        row.spacing = 12
        titleStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        buttons.setContentHuggingPriority(.required, for: .horizontal)
        buttons.setContentCompressionResistancePriority(.required, for: .horizontal)
        return row
    }

    private func makeBalanceBlock() -> UIView {
        let divider = UIView()
        divider.backgroundColor = AnalyticsTheme.grid
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

        balanceCaption.monoText = "[ 01 ] Balance"
        balanceLabel.font = AnalyticsTheme.displayFont(size: 64, textStyle: .largeTitle)
        balanceLabel.adjustsFontForContentSizeCategory = true
        balanceLabel.textColor = AnalyticsTheme.primaryText
        balanceLabel.adjustsFontSizeToFitWidth = true
        balanceLabel.minimumScaleFactor = 0.4
        balanceLabel.numberOfLines = 1
        balanceChangeLabel.monoColor = AnalyticsTheme.primaryText

        let stack = UIStackView(arrangedSubviews: [divider, balanceCaption, balanceLabel, balanceChangeLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.setCustomSpacing(14, after: divider)
        stack.isAccessibilityElement = true
        stack.accessibilityIdentifier = "analytics.balance"
        return stack
    }

    private func makeCategoryCard() -> UIView {
        categoryCaption.monoText = "[ 04 ] By category"

        donutChart.translatesAutoresizingMaskIntoConstraints = false
        donutChart.captionLabel.monoText = "Spent"
        donutChart.accessibilityIdentifier = "analytics.categories"
        donutChart.accessibilityLabel = "Expenses by category"
        let donutHolder = UIView()
        donutHolder.addSubview(donutChart)
        NSLayoutConstraint.activate([
            donutChart.topAnchor.constraint(equalTo: donutHolder.topAnchor, constant: 4),
            donutChart.bottomAnchor.constraint(equalTo: donutHolder.bottomAnchor, constant: -4),
            donutChart.centerXAnchor.constraint(equalTo: donutHolder.centerXAnchor),
            donutChart.widthAnchor.constraint(equalToConstant: 216),
            donutChart.heightAnchor.constraint(equalTo: donutChart.widthAnchor)
        ])

        legendStack.axis = .vertical
        legendStack.spacing = 0

        emptyLabel.font = AnalyticsTheme.bodyFont()
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = AnalyticsTheme.secondaryText
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.accessibilityIdentifier = "analytics.empty"
        emptyLabel.isHidden = true

        [categoryCaption, donutHolder, legendStack, emptyLabel].forEach(categoryCard.contentStack.addArrangedSubview)
        return categoryCard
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
        let monthChanged = renderedMonthTitle != "\(content.monthTitle) \(content.yearTitle)"
        renderedMonthTitle = "\(content.monthTitle) \(content.yearTitle)"

        monthLabel.text = content.monthTitle
        monthLabel.accessibilityLabel = "\(content.monthTitle.capitalized) \(content.yearTitle)"
        yearLabel.monoText = content.yearTitle
        nextButton.isEnabled = content.canGoForward

        balanceLabel.text = content.balanceText
        balanceChangeLabel.monoText = content.balanceChange.text
        balanceChangeLabel.monoColor = content.balanceIsNegative ? AnalyticsTheme.secondaryText : AnalyticsTheme.primaryText
        let balanceStack = balanceLabel.superview
        balanceStack?.accessibilityLabel = "Balance"
        balanceStack?.accessibilityValue = "\(content.balanceText). \(content.balanceChange.accessibilityText)"

        incomeCard.configure(value: content.incomeText, change: content.incomeChange)
        expensesCard.configure(value: content.expensesText, change: content.expensesChange)

        donutChart.valueLabel.text = content.totalExpensesText
        donutChart.setSegments(
            content.slices.map { .init(fraction: CGFloat($0.fraction), color: AnalyticsTheme.sliceColor(at: $0.toneIndex)) },
            animated: monthChanged
        )
        donutChart.accessibilityValue = content.slices.isEmpty
            ? content.emptyText
            : content.slices.map { "\($0.title) \($0.percentText), \($0.amountText)" }.joined(separator: "; ")
        renderLegend(content.slices)
        emptyLabel.text = content.emptyText
        emptyLabel.isHidden = content.emptyText == nil

        skippedLabel.monoText = content.skippedText
        skippedLabel.isHidden = content.skippedText == nil

        if contentStack.alpha == 0 {
            UIView.animate(withDuration: 0.25) { self.contentStack.alpha = 1 }
        }
    }

    private func renderLegend(_ slices: [AnalyticsSlice]) {
        legendStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, slice) in slices.enumerated() {
            let row = AnalyticsLegendRow(slice: slice, color: AnalyticsTheme.sliceColor(at: slice.toneIndex))
            row.showsDivider = index > 0
            legendStack.addArrangedSubview(row)
        }
        legendStack.isHidden = slices.isEmpty
    }

    private func updateTotalsAxis() {
        totalsStack.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
    }
}

final class AnalyticsTotalCardView: AnalyticsCardView {
    private let valueLabel = UILabel()
    private let changeLabel = MonoLabel(size: 10)
    private let caption: String

    init(caption: String, markerColor: UIColor) {
        self.caption = caption
        super.init(spacing: 6)

        let marker = UIView()
        marker.backgroundColor = markerColor
        marker.layer.cornerRadius = 4
        marker.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            marker.widthAnchor.constraint(equalToConstant: 8),
            marker.heightAnchor.constraint(equalToConstant: 8)
        ])
        let captionLabel = MonoLabel()
        captionLabel.monoText = caption
        let header = UIStackView(arrangedSubviews: [marker, captionLabel])
        header.spacing = 8
        header.alignment = .center

        valueLabel.font = AnalyticsTheme.displayFont(size: 30, textStyle: .title1)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = AnalyticsTheme.primaryText
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.5

        [header, valueLabel, changeLabel].forEach(contentStack.addArrangedSubview)
        contentStack.setCustomSpacing(12, after: header)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(value: String, change: AnalyticsChangeText) {
        valueLabel.text = value
        changeLabel.monoText = change.text
        accessibilityLabel = caption.replacingOccurrences(of: #"^\[ \d+ \] "#, with: "", options: .regularExpression)
        accessibilityValue = "\(value). \(change.accessibilityText)"
    }
}

final class AnalyticsLegendRow: UIView {
    private let divider = UIView()

    var showsDivider = false {
        didSet { divider.isHidden = !showsDivider }
    }

    init(slice: AnalyticsSlice, color: UIColor) {
        super.init(frame: .zero)
        let swatch = UIView()
        swatch.backgroundColor = color
        swatch.layer.cornerRadius = 3
        swatch.layer.borderWidth = 1
        swatch.layer.borderColor = AnalyticsTheme.cardBorder.resolvedColor(with: traitCollection).cgColor
        swatch.translatesAutoresizingMaskIntoConstraints = false

        let nameLabel = UILabel()
        nameLabel.text = slice.title
        nameLabel.font = AnalyticsTheme.bodyFont(weight: .medium)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = AnalyticsTheme.primaryText
        nameLabel.numberOfLines = 0

        let percentLabel = MonoLabel(size: 11, weight: .bold)
        percentLabel.monoColor = AnalyticsTheme.primaryText
        percentLabel.monoText = slice.percentText
        percentLabel.numberOfLines = 1
        let amountLabel = MonoLabel()
        amountLabel.monoText = slice.amountText
        amountLabel.numberOfLines = 1
        amountLabel.textAlignment = .right

        let values = UIStackView(arrangedSubviews: [percentLabel, amountLabel])
        values.axis = .vertical
        values.alignment = .trailing
        values.spacing = 2
        values.setContentCompressionResistancePriority(.required, for: .horizontal)
        values.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [swatch, nameLabel, values])
        row.spacing = 12
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        divider.backgroundColor = AnalyticsTheme.grid
        divider.isHidden = true
        divider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider)

        NSLayoutConstraint.activate([
            swatch.widthAnchor.constraint(equalToConstant: 12),
            swatch.heightAnchor.constraint(equalToConstant: 12),
            divider.topAnchor.constraint(equalTo: topAnchor),
            divider.leadingAnchor.constraint(equalTo: leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: trailingAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        isAccessibilityElement = true
        accessibilityLabel = slice.title
        accessibilityValue = "\(slice.percentText), \(slice.amountText)"
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (row: AnalyticsLegendRow, _: UITraitCollection) in
            swatch.layer.borderColor = AnalyticsTheme.cardBorder.resolvedColor(with: row.traitCollection).cgColor
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
