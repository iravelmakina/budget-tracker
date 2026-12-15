import Combine
import UIKit

final class AnalyticsTrendsViewController: UIViewController {
    private let viewModel: AnalyticsDashboardViewModel
    private var cancellables = Set<AnyCancellable>()
    private var renderedTrendTitle: String?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let titleLabel = AnalyticsTheme.label(.headline)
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
        navigationItem.largeTitleDisplayMode = .never
        buildLayout()
        bind()
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 20
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.medium),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.large),
            contentStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: AnalyticsTheme.screenInset),
            contentStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -AnalyticsTheme.screenInset)
        ])

        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "trends.title"

        let chartCard = AnalyticsCardView()
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 220).isActive = true
        chart.accessibilityIdentifier = "trends.chart"
        [makeLegend(), chart].forEach(chartCard.contentStack.addArrangedSubview)
        contentStack.addArrangedSubview(section(header: titleLabel, content: chartCard))

        let monthsHeader = AnalyticsTheme.label(.headline)
        monthsHeader.text = "By month"
        monthsHeader.accessibilityTraits = .header
        let monthsCard = AnalyticsCardView(spacing: 0, padding: 4)
        monthsStack.axis = .vertical
        monthsCard.contentStack.addArrangedSubview(monthsStack)
        contentStack.addArrangedSubview(section(header: monthsHeader, content: monthsCard))
    }

    private func section(header: UILabel, content: UIView) -> UIView {
        let headerContainer = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(header)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: headerContainer.topAnchor),
            header.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor),
            header.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: AnalyticsTheme.cardPadding),
            header.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -AnalyticsTheme.cardPadding)
        ])
        let stack = UIStackView(arrangedSubviews: [headerContainer, content])
        stack.axis = .vertical
        stack.spacing = Spacing.small
        return stack
    }

    private func makeLegend() -> UIView {
        let legend = UIStackView(arrangedSubviews: [
            legendItem(title: "Income", color: AnalyticsTheme.income),
            legendItem(title: "Expenses", color: AnalyticsTheme.expenses),
            UIView()
        ])
        legend.spacing = Spacing.medium
        legend.alignment = .center
        return legend
    }

    private func legendItem(title: String, color: UIColor) -> UIView {
        let dot = UIView()
        dot.backgroundColor = color
        dot.layer.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 8),
            dot.heightAnchor.constraint(equalToConstant: 8)
        ])
        let label = AnalyticsTheme.label(.footnote, color: AnalyticsTheme.secondaryText)
        label.text = title
        label.numberOfLines = 1
        let item = UIStackView(arrangedSubviews: [dot, label])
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
            if index > 0 {
                monthsStack.addArrangedSubview(AnalyticsSeparatorView())
            }
            monthsStack.addArrangedSubview(AnalyticsMonthRow(bar: bar))
        }
    }
}

final class AnalyticsMonthRow: UIView {
    init(bar: AnalyticsBar) {
        super.init(frame: .zero)

        let monthLabel = AnalyticsTheme.label(.body, weight: bar.isSelected ? .semibold : nil)
        monthLabel.text = bar.title

        let incomeLabel = AnalyticsTheme.moneyLabel(.body, size: 17)
        incomeLabel.text = bar.incomeText
        incomeLabel.textColor = bar.incomeFraction > 0 ? AnalyticsTheme.income : AnalyticsTheme.secondaryText
        incomeLabel.textAlignment = .right
        let expensesLabel = AnalyticsTheme.moneyLabel(.subheadline, size: 15, weight: .regular)
        expensesLabel.text = bar.expensesText
        expensesLabel.textColor = AnalyticsTheme.secondaryText
        expensesLabel.textAlignment = .right
        let values = UIStackView(arrangedSubviews: [incomeLabel, expensesLabel])
        values.axis = .vertical
        values.alignment = .trailing
        values.spacing = 2
        values.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [monthLabel, values])
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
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
}
