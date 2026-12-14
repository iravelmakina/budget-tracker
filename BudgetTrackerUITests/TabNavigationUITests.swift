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
        XCTAssertEqual(app.staticTexts["transactions.summary"].label, "10 transactions")

        let screens = [
            ("Categories", "categories.summary"),
            ("Analytics", "analytics.summary"),
            ("Settings", "settings.summary"),
            ("Transactions", "transactions.summary")
        ]
        for (tab, identifier) in screens {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.staticTexts[identifier].waitForExistence(timeout: 5), "\(tab) screen did not appear")
        }
    }

    func testAddButtonOpensAddTransactionScreen() {
        let addButton = app.buttons["transactions.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))

        addButton.tap()

        XCTAssertTrue(app.staticTexts["addTransaction.placeholder"].waitForExistence(timeout: 5))
    }
}
