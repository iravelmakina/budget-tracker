import XCTest

final class TransactionsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(list.waitForExistence(timeout: 5))
    }

    private var list: XCUIElement { app.tables["transactions.list"] }
    private var saveButton: XCUIElement { app.buttons["transactionForm.save"] }
    private var amountField: XCUIElement { app.textFields["transactionForm.amount"] }
    private var decimalSeparator: String { Locale.current.decimalSeparator ?? "," }

    private func header(startingWith title: String) -> XCUIElement {
        list.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func row(containing text: String) -> XCUIElement {
        list.cells.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval = 5) {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        wait(for: [gone], timeout: timeout)
    }

    private func openAddForm() {
        app.buttons["transactions.add"].tap()
        XCTAssertTrue(app.navigationBars["New Transaction"].waitForExistence(timeout: 5))
        XCTAssertTrue(amountField.waitForExistence(timeout: 5))
    }

    private func clearAmount() {
        let text = amountField.value as? String ?? ""
        amountField.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        amountField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: text.count))
    }

    private func pickCategory(_ name: String) {
        app.cells["transactionForm.category"].tap()
        let cell = app.cells["categoryPicker.\(name)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.tap()
        XCTAssertTrue(app.cells["transactionForm.category"].waitForExistence(timeout: 5))
    }

    func testAddedTransactionAppearsUnderToday() {
        openAddForm()
        amountField.typeText("123\(decimalSeparator)45")
        pickCategory("Cafes")
        app.buttons["transactionForm.keyboardDone"].tapIfExists()
        let note = app.textFields["transactionForm.note"]
        note.tap()
        note.typeText("UI test lunch")

        XCTAssertTrue(saveButton.isEnabled)
        saveButton.tap()

        waitUntilGone(app.navigationBars["New Transaction"])
        let added = row(containing: "UI test lunch")
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        XCTAssertTrue(added.label.contains("Cafes"))
        XCTAssertTrue(added.label.contains("123"))
        let today = header(startingWith: "Today")
        let yesterday = header(startingWith: "Yesterday")
        XCTAssertGreaterThan(added.frame.minY, today.frame.minY)
        XCTAssertLessThan(added.frame.minY, yesterday.frame.minY)
    }

    func testTransactionCanBeSavedWithoutACategory() {
        openAddForm()
        amountField.typeText("64")
        let note = app.textFields["transactionForm.note"]
        note.tap()
        note.typeText("UI test no category")

        XCTAssertTrue(saveButton.isEnabled)
        saveButton.tap()

        waitUntilGone(app.navigationBars["New Transaction"])
        let added = row(containing: "UI test no category")
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        XCTAssertTrue(added.label.contains("Uncategorised"))
    }

    func testSaveIsDisabledForEmptyOrZeroAmount() {
        openAddForm()
        XCTAssertFalse(saveButton.isEnabled)

        pickCategory("Groceries")
        XCTAssertFalse(saveButton.isEnabled, "empty amount")

        amountField.tap()
        amountField.typeText("0")
        XCTAssertFalse(saveButton.isEnabled, "zero amount")
        XCTAssertTrue(app.staticTexts["Enter an amount greater than 0"].waitForExistence(timeout: 2))

        clearAmount()
        amountField.typeText("5")
        XCTAssertTrue(saveButton.isEnabled)

        clearAmount()
        XCTAssertFalse(saveButton.isEnabled, "cleared amount")
    }

    func testAmountFieldRejectsAThirdDecimalDigitAndASecondSeparator() {
        openAddForm()

        amountField.typeText("12\(decimalSeparator)345")
        XCTAssertEqual(amountField.value as? String, "12\(decimalSeparator)34")

        amountField.typeText(decimalSeparator)
        XCTAssertEqual(amountField.value as? String, "12\(decimalSeparator)34")
    }

    func testEditingTheAmountUpdatesTheRow() {
        let original = row(containing: "Flat white")
        XCTAssertTrue(original.waitForExistence(timeout: 5))
        XCTAssertTrue(original.label.contains("185"))
        original.tap()
        XCTAssertTrue(app.navigationBars["Edit Transaction"].waitForExistence(timeout: 5))

        clearAmount()
        amountField.typeText("207")
        saveButton.tap()

        waitUntilGone(app.navigationBars["Edit Transaction"])
        let predicate = NSPredicate(format: "label CONTAINS %@", "207")
        expectation(for: predicate, evaluatedWith: row(containing: "Flat white"))
        waitForExpectations(timeout: 5)
        XCTAssertFalse(row(containing: "Flat white").label.contains("185"))
    }

    func testSwipeToDeleteRemovesTheRow() {
        let metro = row(containing: "Metro")
        XCTAssertTrue(metro.waitForExistence(timeout: 5))

        metro.swipeLeft()
        app.buttons["Delete"].tap()

        waitUntilGone(metro)
    }

    func testDeleteFromTheEditForm() {
        let market = row(containing: "Market")
        XCTAssertTrue(market.waitForExistence(timeout: 5))
        market.tap()
        XCTAssertTrue(app.navigationBars["Edit Transaction"].waitForExistence(timeout: 5))

        app.cells["transactionForm.delete"].tap()
        app.sheets.buttons["Delete Transaction"].tap()

        waitUntilGone(app.navigationBars["Edit Transaction"])
        waitUntilGone(market)
    }

    func testCancelWithChangesAsksToDiscard() {
        openAddForm()
        amountField.typeText("9")

        app.buttons["transactionForm.cancel"].tap()
        let discard = app.buttons["Discard Changes"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()

        waitUntilGone(app.navigationBars["New Transaction"])
    }
}

private extension XCUIElement {
    func tapIfExists() {
        if waitForExistence(timeout: 1) { tap() }
    }
}
