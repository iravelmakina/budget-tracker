import UIKit
import XCTest
@testable import BudgetTracker

final class UIColorHexTests: XCTestCase {
    func testParsesHexWithAndWithoutHash() throws {
        for text in ["#FF8000", "ff8000"] {
            let color = try XCTUnwrap(UIColor(hex: text))
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

            XCTAssertEqual(red, 1, accuracy: 0.001)
            XCTAssertEqual(green, 128.0 / 255, accuracy: 0.001)
            XCTAssertEqual(blue, 0, accuracy: 0.001)
        }
    }

    func testRejectsInvalidText() {
        XCTAssertNil(UIColor(hex: "#FFF"))
        XCTAssertNil(UIColor(hex: "zzzzzz"))
        XCTAssertNil(UIColor(hex: ""))
    }
}
