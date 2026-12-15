import XCTest

final class AnalyticsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        app.tabBars.buttons["Analytics"].tap()
    }

    func testSwitchingMonthAndOpeningTrends() {
        let month = app.staticTexts["analytics.month"]
        XCTAssertTrue(month.waitForExistence(timeout: 5))
        let currentMonth = month.label
        let next = app.buttons["analytics.nextMonth"]
        XCTAssertFalse(next.isEnabled)

        app.buttons["analytics.previousMonth"].tap()

        expectation(for: NSPredicate(format: "label != %@", currentMonth), evaluatedWith: month)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(next.isEnabled)

        next.tap()
        expectation(for: NSPredicate(format: "label == %@", currentMonth), evaluatedWith: month)
        waitForExpectations(timeout: 5)

        let trends = app.buttons["analytics.trends"]
        XCTAssertTrue(trends.waitForExistence(timeout: 5))
        app.swipeUp()
        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: trends)
        waitForExpectations(timeout: 5)
        trends.tap()

        let title = app.staticTexts["trends.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(title.label.contains("–"))
    }

    func testDashboardShowsSeedTotals() {
        let income = app.descendants(matching: .any)["analytics.income"]
        XCTAssertTrue(income.waitForExistence(timeout: 5))
        XCTAssertTrue((income.value as? String)?.contains("42") == true)
        XCTAssertTrue(app.descendants(matching: .any)["analytics.categories"].exists)
        XCTAssertFalse(app.staticTexts["analytics.empty"].exists)
    }
}
