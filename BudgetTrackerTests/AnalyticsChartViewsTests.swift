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

    func testMonoLabelUppercasesWithTracking() throws {
        let label = MonoLabel()

        label.monoText = "[ 01 ] Income"

        XCTAssertEqual(label.attributedText?.string, "[ 01 ] INCOME")
        let kern = try XCTUnwrap(label.attributedText?.attribute(.kern, at: 0, effectiveRange: nil) as? CGFloat)
        XCTAssertEqual(kern, AnalyticsTheme.monoKern)
        XCTAssertEqual(label.accessibilityLabel, "[ 01 ] Income")

        label.monoText = nil
        XCTAssertNil(label.attributedText?.string.nilIfEmpty)
    }

    func testThemeColorsFollowInterfaceStyle() {
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let light = UITraitCollection(userInterfaceStyle: .light)

        XCTAssertEqual(AnalyticsTheme.background.resolvedColor(with: dark), UIColor(hex: "#0B0B0B"))
        XCTAssertEqual(AnalyticsTheme.background.resolvedColor(with: light), UIColor(hex: "#F4F4F2"))
        XCTAssertEqual(AnalyticsTheme.sliceColor(at: 0), AnalyticsTheme.accent)
        XCTAssertEqual(AnalyticsTheme.sliceColor(at: AnalyticsTheme.sliceTones.count), AnalyticsTheme.accent)
    }

    func testCardUsesRoundedCornersAndHairlineBorder() {
        let card = AnalyticsCardView()

        XCTAssertEqual(card.layer.cornerRadius, AnalyticsTheme.cornerRadius)
        XCTAssertEqual(card.layer.borderWidth, 1)
        XCTAssertEqual(card.layer.cornerCurve, .continuous)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
