import XCTest

final class TransactionsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        // Fresh in-memory store with seed data, so every run starts from the same state.
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func testListShowsSeedData() {
        let summary = app.staticTexts["transactions.summary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertEqual(summary.label, "10 transactions")
    }

    func testAddButtonOpensAddTransactionScreen() {
        let addButton = app.buttons["transactions.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))

        addButton.tap()

        XCTAssertTrue(app.staticTexts["addTransaction.placeholder"].waitForExistence(timeout: 5))
    }
}
