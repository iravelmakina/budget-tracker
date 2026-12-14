import XCTest

final class SettingsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"] // fresh in-memory data and settings
        app.launch()
        app.tabBars.buttons["Settings"].tap()
    }

    func testChangingBaseCurrency() {
        let currencyRow = app.cells["settings.baseCurrency"]
        XCTAssertTrue(currencyRow.waitForExistence(timeout: 5))
        XCTAssertEqual(currencyRow.value as? String, "UAH")

        currencyRow.tap()
        let euro = app.cells["currency.EUR"]
        XCTAssertTrue(euro.waitForExistence(timeout: 5))
        euro.tap()

        // The picker closes and Settings shows the new choice.
        XCTAssertTrue(currencyRow.waitForExistence(timeout: 5))
        XCTAssertEqual(currencyRow.value as? String, "EUR")
    }

    func testCancellingClearKeepsData() {
        let storedRow = app.cells["settings.storedData"]
        XCTAssertTrue(storedRow.waitForExistence(timeout: 5))
        XCTAssertEqual(storedRow.value as? String, "10 transactions, 5 categories")

        app.cells["settings.clearData"].tap()
        let alert = app.alerts["Clear all data?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Cancel"].tap()

        XCTAssertEqual(storedRow.value as? String, "10 transactions, 5 categories")
    }

    func testClearingDataEmptiesEveryScreen() {
        app.cells["settings.clearData"].tap()
        let alert = app.alerts["Clear all data?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Clear"].tap()

        let storedRow = app.cells["settings.storedData"]
        let emptied = NSPredicate(format: "value == %@", "0 transactions, 0 categories")
        expectation(for: emptied, evaluatedWith: storedRow)
        waitForExpectations(timeout: 5)

        app.tabBars.buttons["Transactions"].tap()
        let summary = app.staticTexts["transactions.summary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertEqual(summary.label, "0 transactions")
    }
}
