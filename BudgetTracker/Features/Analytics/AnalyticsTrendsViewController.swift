import Combine
import UIKit

final class AnalyticsTrendsViewController: UIViewController {
    private let viewModel: AnalyticsDashboardViewModel
    private var cancellables = Set<AnyCancellable>()
    private var renderedTrendTitle: String?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let captionLabel = MonoLabel()
    private let titleLabel = UILabel()
    private let chart = BarChartView()
    private let monthsStack = UIStackView()

    init(viewModel: AnalyticsDashboardViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Trends"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = AnalyticsTheme.background
        AnalyticsButtons.applyNavigationStyle(to: navigationItem, title: "Analytics / Trends")
        buildLayout()
        bind()
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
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

        captionLabel.monoText = "[ 05 ] Last 6 months"
        titleLabel.font = AnalyticsTheme.displayFont(size: 44, textStyle: .largeTitle)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = AnalyticsTheme.primaryText
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.5
        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "trends.title"

        let header = UIStackView(arrangedSubviews: [captionLabel, titleLabel, makeLegend()])
        header.axis = .vertical
        header.spacing = 6
        header.setCustomSpacing(14, after: titleLabel)
        contentStack.addArrangedSubview(header)
        contentStack.setCustomSpacing(20, after: header)

        let chartCard = AnalyticsCardView()
        let chartCaption = MonoLabel()
        chartCaption.monoText = "[ 06 ] Income vs expenses"
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 240).isActive = true
        chart.accessibilityIdentifier = "trends.chart"
        [chartCaption, chart].forEach(chartCard.contentStack.addArrangedSubview)
        contentStack.addArrangedSubview(chartCard)

        let monthsCard = AnalyticsCardView(spacing: 0)
        let monthsCaption = MonoLabel()
        monthsCaption.monoText = "[ 07 ] By month"
        monthsStack.axis = .vertical
        monthsCard.contentStack.addArrangedSubview(monthsCaption)
        monthsCard.contentStack.setCustomSpacing(8, after: monthsCaption)
        monthsCard.contentStack.addArrangedSubview(monthsStack)
        contentStack.addArrangedSubview(monthsCard)
    }

    private func makeLegend() -> UIView {
        let legend = UIStackView(arrangedSubviews: [
            legendItem(title: "Income", color: AnalyticsTheme.accent),
            legendItem(title: "Expenses", color: AnalyticsTheme.expenses),
            UIView()
        ])
        legend.spacing = 16
        legend.alignment = .center
        return legend
    }

    private func legendItem(title: String, color: UIColor) -> UIView {
        let swatch = UIView()
        swatch.backgroundColor = color
        swatch.layer.cornerRadius = 2
        swatch.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            swatch.widthAnchor.constraint(equalToConstant: 10),
            swatch.heightAnchor.constraint(equalToConstant: 10)
        ])
        let label = MonoLabel()
        label.monoColor = AnalyticsTheme.primaryText
        label.monoText = title
        label.numberOfLines = 1
        let item = UIStackView(arrangedSubviews: [swatch, label])
        item.spacing = 6
        item.alignment = .center
        return item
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
        let changed = renderedTrendTitle != content.trendTitle
        renderedTrendTitle = content.trendTitle
        titleLabel.text = content.trendTitle
        chart.setGroups(
            content.trendBars.map {
                BarChartView.Group(
                    label: $0.label,
                    income: CGFloat($0.incomeFraction),
                    expenses: CGFloat($0.expensesFraction),
                    isSelected: $0.isSelected,
                    accessibilityLabel: $0.accessibilityLabel
                )
            },
            scaleText: content.trendScaleText,
            animated: changed
        )

        monthsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, bar) in content.trendBars.reversed().enumerated() {
            monthsStack.addArrangedSubview(AnalyticsMonthRow(bar: bar, showsDivider: index > 0))
        }
    }
}

final class AnalyticsMonthRow: UIView {
    init(bar: AnalyticsBar, showsDivider: Bool) {
        super.init(frame: .zero)

        let monthLabel = MonoLabel(size: 12, weight: .bold)
        monthLabel.monoColor = bar.isSelected ? AnalyticsTheme.onAccent : AnalyticsTheme.primaryText
        monthLabel.monoText = bar.label
        monthLabel.numberOfLines = 1
        monthLabel.textAlignment = .center
        let monthPill = UIView()
        monthPill.backgroundColor = bar.isSelected ? AnalyticsTheme.accent : .clear
        monthPill.layer.cornerRadius = 11
        monthLabel.translatesAutoresizingMaskIntoConstraints = false
        monthPill.addSubview(monthLabel)
        monthPill.translatesAutoresizingMaskIntoConstraints = false

        let incomeLabel = valueLabel(text: "+ \(bar.incomeText)", color: AnalyticsTheme.primaryText)
        let expensesLabel = valueLabel(text: "− \(bar.expensesText)", color: AnalyticsTheme.secondaryText)
        let values = UIStackView(arrangedSubviews: [incomeLabel, expensesLabel])
        values.axis = .vertical
        values.alignment = .trailing
        values.spacing = 2

        let row = UIStackView(arrangedSubviews: [monthPill, UIView(), values])
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        let divider = UIView()
        divider.backgroundColor = AnalyticsTheme.grid
        divider.isHidden = !showsDivider
        divider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider)

        NSLayoutConstraint.activate([
            monthLabel.topAnchor.constraint(equalTo: monthPill.topAnchor, constant: 4),
            monthLabel.bottomAnchor.constraint(equalTo: monthPill.bottomAnchor, constant: -4),
            monthLabel.leadingAnchor.constraint(equalTo: monthPill.leadingAnchor, constant: 10),
            monthLabel.trailingAnchor.constraint(equalTo: monthPill.trailingAnchor, constant: -10),
            monthPill.widthAnchor.constraint(greaterThanOrEqualToConstant: 56),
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
        accessibilityLabel = bar.accessibilityLabel
        if bar.isSelected { accessibilityTraits.insert(.selected) }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func valueLabel(text: String, color: UIColor) -> UILabel {
        let label = MonoLabel(size: 12, weight: .semibold)
        label.monoColor = color
        label.monoText = text
        label.numberOfLines = 1
        label.textAlignment = .right
        return label
    }
}
