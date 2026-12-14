import XCTest

final class TabNavigationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Fresh in-memory store with seed data, so every run starts from the same state.
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func testEveryTabShowsItsScreenWithSeedData() {
        XCTAssertTrue(app.staticTexts["transactions.summary"].waitForExistence(timeout: 5))

        // The element that proves each tab's screen is showing.
        let screens: [(tab: String, element: XCUIElement)] = [
            ("Categories", app.staticTexts["categories.summary"]),
            ("Analytics", app.staticTexts["analytics.summary"]),
            ("Settings", app.cells["settings.baseCurrency"]),
            ("Transactions", app.staticTexts["transactions.summary"])
        ]
        for (tab, element) in screens {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(element.waitForExistence(timeout: 5), "\(tab) screen did not appear")
        }
    }
}
