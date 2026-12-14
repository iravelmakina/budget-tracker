# Analytics

Owner: Kiril
Scope: monthly dashboard, charts, background aggregation.

Notes for this feature only (decisions, open questions, agent hints). Only the owner edits this file.

## Structure
- `AnalyticsService`: pure aggregation on `Decimal` (month totals, category breakdown, comparison with the previous month, 6-month trend). No UIKit, safe to run off the main thread.
- `AnalyticsContentBuilder` (`AnalyticsContent.swift`): turns a report into display text and chart fractions. Doubles appear only here, as chart geometry; money stays `Decimal`.
- `AnalyticsDashboardViewModel`: `CombineLatest4` of transactions, categories, base currency and the selected month → `receive(on:)` an injected serial queue (`.userInitiated`) → aggregation → `receive(on: .main)` → `@Published content`. Sinks use `[weak self]`.
- Screens: `AnalyticsViewController` (dashboard) and `AnalyticsTrendsViewController`, both fed by the same view model. Trends is opened only through `AnalyticsCoordinator.showTrends(viewModel:)`; the closure captures the coordinator and the view model weakly.
- `Views/`: `AnalyticsTheme` (system colors and fonts), cards shaped like inset grouped sections, category icons, and the charts drawn with `CAShapeLayer` (`DonutChartView`, `BarChartView`). No chart library.

## Decisions
- Other currencies are converted to the base currency with `ExchangeRateService` (NBU rates, PR #8), each amount rounded to cents, and the screen says which rates day was used. If there are no rates yet or the request fails, totals use the base currency only and the screen lists the records it could not count.
- The month switcher cannot go past the current month.
- The donut shows the 4 biggest categories and groups the rest as "Other" when there are more than 5. A deleted category shows as "Uncategorised".
- Same look as the other tabs (agreed with the team): system grouped background, large title, system fonts with Dynamic Type, monospaced digits for money, income in `systemGreen`, the minus sign `−`, and each category in its own color with a white SF Symbol in a circle, like Transactions.
- Charts skip their animations when Reduce Motion is on.

## Accessibility identifiers
`analytics.month`, `analytics.previousMonth`, `analytics.nextMonth`, `analytics.balance`, `analytics.income`, `analytics.expenses`, `analytics.categories`, `analytics.empty`, `analytics.skipped`, `analytics.converted`, `analytics.trends`, `trends.title`, `trends.chart`.

## Tests
`AnalyticsServiceTests`, `AnalyticsContentBuilderTests`, `AnalyticsDashboardViewModelTests` (background queue, delivery on main, deallocation), `AnalyticsChartViewsTests`, `AnalyticsCoordinatorTests`, `AnalyticsUITests`.
