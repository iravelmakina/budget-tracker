import UIKit
import XCTest
@testable import BudgetTracker

/// Design system: Dark Mode colours, Dynamic Type scaling, and the reusable views (owner: Kristina).
@MainActor
final class DesignSystemTests: XCTestCase {
    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)

    private func hex(_ color: UIColor, in traits: UITraitCollection) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "#%02X%02X%02X", Int(round(red * 255)), Int(round(green * 255)), Int(round(blue * 255)))
    }

    // MARK: Palette

    func testSemanticColorsAdaptToDarkMode() {
        for color in [Palette.background, Palette.surface, Palette.primaryText, Palette.positive, Palette.negative] {
            XCTAssertNotEqual(hex(color, in: light), hex(color, in: dark))
        }
    }

    func testCategoryColorsMatchLightOrDarkHex() {
        // The seed data stores some colours by their dark-mode value; both must map to the same adaptive colour.
        XCTAssertEqual(Palette.categoryColor(matching: "#34c759")?.name, "Green")
        XCTAssertEqual(Palette.categoryColor(matching: "30D158")?.name, "Green")
        XCTAssertEqual(Palette.categoryColor(matching: "#0A84FF")?.name, "Blue")
        XCTAssertNil(Palette.categoryColor(matching: "#123456"))

        let blue = Palette.color(forCategoryHex: "#0A84FF")
        XCTAssertEqual(hex(blue, in: light), hex(.systemBlue, in: light))
        XCTAssertEqual(hex(blue, in: dark), hex(.systemBlue, in: dark))
    }

    func testCustomAndInvalidCategoryColorsHaveAFallback() {
        XCTAssertEqual(hex(Palette.color(forCategoryHex: "#123456"), in: light), "#123456")
        XCTAssertEqual(hex(Palette.color(forCategoryHex: "nope"), in: light), hex(.systemGray, in: light))
    }

    func testPaletteHexesAreValidAndUnique() {
        let all = Palette.categoryColors.flatMap { [$0.hex, $0.darkHex] }
        XCTAssertEqual(Set(all).count, all.count)
        XCTAssertTrue(all.allSatisfy { UIColor(hex: $0) != nil })
    }

    // MARK: Typography

    func testFontsComeFromTextStylesAndKeepTheirWeight() {
        let body = UIFont.preferredFont(forTextStyle: .body)
        XCTAssertEqual(Typography.font(.body), body)
        XCTAssertEqual(Typography.font(.body, weight: .bold).pointSize, body.pointSize, accuracy: 0.5)
        XCTAssertTrue(Typography.font(.headline, weight: .bold).fontDescriptor.symbolicTraits.contains(.traitBold))
        XCTAssertEqual(Typography.money(.title3).pointSize, UIFont.preferredFont(forTextStyle: .title3).pointSize, accuracy: 0.5)
        XCTAssertEqual(Typography.scaled(10), UIFontMetrics(forTextStyle: .body).scaledValue(for: 10))
    }

    func testIconsGrowWithTextSizeButAreCapped() {
        let icon = CategoryIconView(diameter: 40)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        window.addSubview(icon)
        window.isHidden = false
        defer { window.isHidden = true }

        window.traitOverrides.preferredContentSizeCategory = .extraSmall
        window.layoutIfNeeded()
        let small = icon.diameter
        window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        window.layoutIfNeeded()
        let huge = icon.diameter

        XCTAssertLessThan(small, huge)
        XCTAssertEqual(huge, 80, "capped at twice the base size")
    }

    func testLabelFactoryFollowsDynamicType() {
        let label = UILabel(style: .footnote, color: Palette.negative)
        XCTAssertTrue(label.adjustsFontForContentSizeCategory)
        XCTAssertEqual(label.numberOfLines, 0, "wraps instead of truncating at large sizes")
        XCTAssertEqual(label.textColor, Palette.negative)
    }

    // MARK: Views

    func testProgressViewClampsAndDescribesItself() {
        let bar = BudgetProgressView()
        bar.frame = CGRect(x: 0, y: 0, width: 200, height: 8)

        bar.setProgress(1.7, tone: .critical)
        bar.layoutIfNeeded()
        XCTAssertEqual(bar.progress, 1)
        XCTAssertEqual(bar.tone, .critical)
        XCTAssertEqual(bar.subviews.first?.frame.width, 200)

        bar.setProgress(-1, tone: .normal)
        XCTAssertEqual(bar.progress, 0)

        bar.setProgress(.nan, tone: .warning)
        XCTAssertEqual(bar.progress, 0)

        bar.setProgress(0.42, tone: .warning)
        XCTAssertTrue(bar.isAccessibilityElement)
        XCTAssertEqual(bar.accessibilityLabel, "Budget used")
        XCTAssertTrue(bar.accessibilityValue?.contains("42") ?? false)
    }

    func testToneColorsAreSemantic() {
        XCTAssertEqual(BudgetProgressView.Tone.normal.color, Palette.positive)
        XCTAssertEqual(BudgetProgressView.Tone.warning.color, Palette.warning)
        XCTAssertEqual(BudgetProgressView.Tone.critical.color, Palette.negative)
        XCTAssertEqual(BudgetLevel.underLimit.tone, .normal)
        XCTAssertEqual(BudgetLevel.nearLimit.tone, .warning)
        XCTAssertEqual(BudgetLevel.limitReached.tone, .critical)
    }

    func testIconViewIsDecorativeAndFallsBackForUnknownSymbols() {
        let icon = CategoryIconView(diameter: 40)
        icon.configure(symbolName: "not.a.real.symbol", colorHex: "#34C759")

        XCTAssertFalse(icon.isAccessibilityElement)
        XCTAssertEqual(icon.backgroundColor, Palette.color(forCategoryHex: "#34C759"))
        XCTAssertGreaterThanOrEqual(icon.diameter, 40 * 0.8)
        XCTAssertLessThanOrEqual(icon.diameter, 80, "capped at twice the size")
        let imageView = icon.subviews.compactMap { $0 as? UIImageView }.first
        XCTAssertNotNil(imageView?.image, "an unknown symbol still shows something")
    }

    func testIconViewHandlesAMissingCategory() {
        let icon = CategoryIconView()
        icon.configure(iconName: nil, colorHex: nil)

        XCTAssertEqual(icon.backgroundColor, .systemGray)
        XCTAssertNotNil(icon.subviews.compactMap { $0 as? UIImageView }.first?.image)
    }

    func testCardViewUsesTheSurfaceColor() {
        let card = CardView()
        XCTAssertEqual(card.backgroundColor, Palette.surface)
        XCTAssertEqual(card.layer.cornerRadius, CornerRadius.large)
        XCTAssertEqual(card.stackView.axis, .vertical)
    }
}
