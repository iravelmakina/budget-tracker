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

    func testShowsExchangeRatesInTheBaseCurrency() {
        // UI tests use fixed rates (NBU, 15.12.2026), never the network.
        // Numbers follow the simulator's region, so the decimal separator may be "." or ",".
        let usd = app.cells["settings.rate.USD"]
        XCTAssertTrue(usd.waitForExistence(timeout: 5))
        XCTAssertTrue(matches(usd.value, "45[.,]3354 UAH"), "got \(String(describing: usd.value))")

        app.cells["settings.baseCurrency"].tap()
        let euro = app.cells["currency.EUR"]
        XCTAssertTrue(euro.waitForExistence(timeout: 5))
        euro.tap()

        // Back on Settings, prices are now in EUR, and the hryvnia has its own row.
        let hryvnia = app.cells["settings.rate.UAH"]
        XCTAssertTrue(hryvnia.waitForExistence(timeout: 5))
        XCTAssertTrue(matches(hryvnia.value, "0[.,]0205 EUR"), "got \(String(describing: hryvnia.value))")
        XCTAssertFalse(app.cells["settings.rate.EUR"].exists)
    }

    private func matches(_ value: Any?, _ pattern: String) -> Bool {
        guard let text = value as? String else { return false }
        return NSPredicate(format: "SELF MATCHES %@", pattern).evaluate(with: text)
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

        // Every tab reads the same repositories, so every tab must now show nothing.
        let expected = [
            ("Transactions", "transactions.empty.title", "No transactions yet"),
            ("Categories", "categories.summary", "0 categories, 0 with a monthly budget")
        ]
        for (tab, identifier, text) in expected {
            app.tabBars.buttons[tab].tap()
            let summary = app.staticTexts[identifier]
            XCTAssertTrue(summary.waitForExistence(timeout: 5), "\(tab) screen did not appear")
            XCTAssertEqual(summary.label, text, "\(tab) still shows data")
        }

        app.tabBars.buttons["Analytics"].tap()
        let analyticsEmpty = app.staticTexts["analytics.empty"]
        XCTAssertTrue(analyticsEmpty.waitForExistence(timeout: 5), "Analytics screen did not appear")
        XCTAssertTrue(analyticsEmpty.label.hasPrefix("No records in"), "Analytics still shows data")
    }

    func testClearRowIsDisabledWhenThereIsNothingToClear() {
        app.cells["settings.clearData"].tap()
        app.alerts["Clear all data?"].buttons["Clear"].tap()
        let storedRow = app.cells["settings.storedData"]
        expectation(for: NSPredicate(format: "value == %@", "0 transactions, 0 categories"), evaluatedWith: storedRow)
        waitForExpectations(timeout: 5)

        app.cells["settings.clearData"].tap()

        // No second confirmation: the row is disabled once everything is cleared.
        XCTAssertFalse(app.alerts["Clear all data?"].waitForExistence(timeout: 1))
    }
}
