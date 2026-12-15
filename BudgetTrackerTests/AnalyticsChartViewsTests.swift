import UIKit
import XCTest
@testable import BudgetTracker

@MainActor
final class AnalyticsChartViewsTests: XCTestCase {
    func testDonutSplitsTheRingByFraction() {
        let donut = DonutChartView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))

        donut.setSegments([
            .init(fraction: 0.5, color: .red),
            .init(fraction: 0.3, color: .green),
            .init(fraction: 0.2, color: .blue)
        ], animated: false)
        donut.layoutIfNeeded()

        XCTAssertEqual(donut.segmentLayers.count, 3)
        XCTAssertEqual(donut.segmentLayers[0].strokeStart, 0.003, accuracy: 0.0001)
        XCTAssertEqual(donut.segmentLayers[0].strokeEnd, 0.497, accuracy: 0.0001)
        XCTAssertEqual(donut.segmentLayers[1].strokeStart, 0.503, accuracy: 0.0001)
        XCTAssertEqual(donut.segmentLayers[2].strokeEnd, 0.997, accuracy: 0.0001)
        XCTAssertNotNil(donut.segmentLayers[0].path)
        XCTAssertEqual(donut.segmentLayers[0].lineWidth, donut.lineWidth)
    }

    func testDonutWithOneSegmentFillsTheWholeRingAndReplacesOldLayers() {
        let donut = DonutChartView(frame: CGRect(x: 0, y: 0, width: 120, height: 120))
        donut.setSegments([.init(fraction: 1, color: .red), .init(fraction: 1, color: .blue)], animated: true)

        donut.setSegments([.init(fraction: 1, color: .red)], animated: true)

        XCTAssertEqual(donut.segmentLayers.count, 1)
        XCTAssertEqual(donut.segmentLayers[0].strokeStart, 0)
        XCTAssertEqual(donut.segmentLayers[0].strokeEnd, 1)
        XCTAssertEqual(donut.layer.sublayers?.flatMap { $0.sublayers ?? [] }.filter { $0 is CAShapeLayer }.count, 1)
    }

    func testDonutWithoutDataShowsOnlyTheTrack() {
        let donut = DonutChartView(frame: CGRect(x: 0, y: 0, width: 120, height: 120))

        donut.setSegments([], animated: true)
        donut.layoutIfNeeded()

        XCTAssertTrue(donut.segmentLayers.isEmpty)
        XCTAssertTrue(donut.isAccessibilityElement)
    }

    func testBarChartScalesBarsAndExposesOneAccessibilityElementPerMonth() throws {
        let chart = BarChartView(frame: CGRect(x: 0, y: 0, width: 300, height: 220))
        let groups = [
            BarChartView.Group(label: "Nov", income: 1, expenses: 0.25, isSelected: false, accessibilityLabel: "November"),
            BarChartView.Group(label: "Dec", income: 0.5, expenses: 0, isSelected: true, accessibilityLabel: "December")
        ]

        chart.setGroups(groups, scaleText: "40K", animated: true)
        chart.layoutIfNeeded()

        let plot = chart.plotRect
        let bars = try XCTUnwrap(chart.layer.sublayers?.compactMap { $0 as? CAShapeLayer }.filter { $0.anchorPoint.y == 1 })
        XCTAssertEqual(bars.count, 4)
        XCTAssertEqual(bars[0].bounds.height, plot.height, accuracy: 0.5)
        XCTAssertEqual(bars[1].bounds.height, plot.height / 2, accuracy: 0.5)
        XCTAssertEqual(bars[2].bounds.height, plot.height / 4, accuracy: 0.5)
        XCTAssertEqual(bars[3].bounds.height, 0)
        XCTAssertNotNil(bars[0].animation(forKey: "grow"))

        let elements = try XCTUnwrap(chart.accessibilityElements as? [UIAccessibilityElement])
        XCTAssertEqual(elements.map(\.accessibilityLabel), ["November", "December"])
        XCTAssertTrue(elements[1].accessibilityTraits.contains(.selected))
        XCTAssertFalse(elements[0].accessibilityTraits.contains(.selected))
    }

    func testBarHeightKeepsTinyValuesVisible() {
        let chart = BarChartView()

        XCTAssertEqual(chart.barHeight(for: 0, plotHeight: 100), 0)
        XCTAssertEqual(chart.barHeight(for: 0.001, plotHeight: 100), 2)
        XCTAssertEqual(chart.barHeight(for: 2, plotHeight: 100), 100)
    }

    func testThemeUsesSystemColorsAndCategoryColors() {
        XCTAssertEqual(AnalyticsTheme.background, .systemGroupedBackground)
        XCTAssertEqual(AnalyticsTheme.card, .secondarySystemGroupedBackground)
        XCTAssertEqual(AnalyticsTheme.income, .systemGreen)
        XCTAssertEqual(AnalyticsTheme.categoryColor(hex: "#34C759"), UIColor(hex: "#34C759"))
        XCTAssertEqual(AnalyticsTheme.categoryColor(hex: nil), AnalyticsTheme.otherCategory)
        XCTAssertEqual(AnalyticsTheme.categoryColor(hex: "not a color"), AnalyticsTheme.otherCategory)
    }

    func testCardLooksLikeAnInsetGroupedSection() {
        let card = AnalyticsCardView()

        XCTAssertEqual(card.backgroundColor, AnalyticsTheme.card)
        XCTAssertEqual(card.layer.cornerRadius, AnalyticsTheme.cornerRadius)
        XCTAssertEqual(card.layer.cornerCurve, .continuous)
    }

    func testCategoryIconUsesTheCategoryColorAndSymbol() {
        let icon = AnalyticsCategoryIconView()

        icon.configure(iconName: "cart.fill", colorHex: "#34C759")
        XCTAssertEqual(icon.backgroundColor, UIColor(hex: "#34C759"))

        icon.configure(iconName: "no.such.symbol", colorHex: nil)
        XCTAssertEqual(icon.backgroundColor, AnalyticsTheme.otherCategory)
        XCTAssertNotNil((icon.subviews.first as? UIImageView)?.image)
    }

    func testDisclosureButtonHighlightsLikeATableRow() {
        let button = AnalyticsDisclosureButton(systemImage: "chart.bar.fill", title: "Trends", subtitle: "Last 6 months")

        button.isHighlighted = true
        XCTAssertEqual(button.backgroundColor, .systemFill)
        button.isHighlighted = false
        XCTAssertEqual(button.backgroundColor, AnalyticsTheme.card)
        XCTAssertTrue(button.accessibilityTraits.contains(.button))
        XCTAssertEqual(button.accessibilityLabel, "Trends")
    }
}

