import XCTest

final class TransactionsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func testListShowsSeedDataGroupedByDay() {
        let list = app.tables["transactions.list"]
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertTrue(header(startingWith: "Today", in: list).waitForExistence(timeout: 5))
        XCTAssertTrue(header(startingWith: "Yesterday", in: list).exists)
        XCTAssertGreaterThan(list.cells.matching(identifier: "transactions.cell").count, 0)
    }

    private func header(startingWith title: String, in list: XCUIElement) -> XCUIElement {
        list.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    func testAddButtonOpensTheForm() {
        let addButton = app.buttons["transactions.add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))

        addButton.tap()

        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["transactionForm.save"].isEnabled)
    }
}
