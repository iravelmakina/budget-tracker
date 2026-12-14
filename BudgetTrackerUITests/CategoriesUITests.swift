import XCTest

/// Key Categories flows on a fresh in-memory store with seed data (owner: Kristina).
final class CategoriesUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        app.tabBars.buttons["Categories"].tap()
    }

    /// Opens the form, types a name, picks an icon and a colour, and saves.
    private func addCategory(named name: String) {
        app.buttons["categories.add"].tap()
        let nameField = app.textFields["categoryForm.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText(name)
        app.cells["icon.pawprint.fill"].tap()
        app.cells["color.Purple"].tap()
        app.buttons["categoryForm.save"].tap()
        XCTAssertTrue(app.cells["category.\(name)"].waitForExistence(timeout: 5), "\(name) not in the list")
    }

    func testAddingACategoryShowsItInTheList() {
        let summary = app.staticTexts["categories.summary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertEqual(summary.label, "5 categories, 3 with a monthly budget")

        addCategory(named: "Pets")

        XCTAssertEqual(summary.label, "6 categories, 3 with a monthly budget")
        XCTAssertTrue(app.cells["category.Pets"].label.contains("Pets"))
    }

    func testDuplicateNameCantBeSaved() {
        app.buttons["categories.add"].tap()
        let nameField = app.textFields["categoryForm.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("groceries")

        XCTAssertTrue(app.staticTexts["categoryForm.validation"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["categoryForm.save"].isEnabled)

        app.buttons["categoryForm.cancel"].tap()
        XCTAssertTrue(app.staticTexts["categories.summary"].waitForExistence(timeout: 5))
    }

    func testSettingAndRemovingAMonthlyLimit() {
        addCategory(named: "Gym")
        app.cells["category.Gym"].tap()

        let status = app.staticTexts["budget.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertEqual(status.label, "No monthly limit yet")

        let field = app.textFields["budget.limitField"]
        field.tap()
        field.typeText("1000")
        app.buttons["budget.saveLimit"].tap()

        // Nothing spent yet in a new category, so the whole limit is left.
        XCTAssertTrue(app.staticTexts["budget.percent"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["budget.percent"].label, "0% used")
        XCTAssertTrue(status.label.hasSuffix("left"), "status was \(status.label)")
        XCTAssertTrue(app.otherElements["budget.progress"].exists)

        app.buttons["budget.removeLimit"].tap()
        XCTAssertEqual(status.label, "No monthly limit yet")
    }

    func testInvalidLimitShowsAnError() {
        app.cells["category.Groceries"].tap()
        let field = app.textFields["budget.limitField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))

        field.tap()
        field.clearText()
        app.buttons["budget.saveLimit"].tap()

        let error = app.staticTexts["budget.limitError"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertEqual(error.label, "Enter an amount like 1500 or 1500.50.")
    }

    func testDeletingACategoryFromItsBudgetScreen() {
        addCategory(named: "Temp")
        app.cells["category.Temp"].tap()

        let delete = app.buttons["budget.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()
        let alert = app.alerts["Delete category?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Delete"].tap()

        // Back on the list, without the category.
        XCTAssertTrue(app.staticTexts["categories.summary"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.cells["category.Temp"].exists)
        XCTAssertEqual(app.staticTexts["categories.summary"].label, "5 categories, 3 with a monthly budget")
    }
}

private extension XCUIElement {
    /// Deletes whatever is in a text field.
    func clearText() {
        guard let text = value as? String, !text.isEmpty, text != placeholderValue else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: text.count))
    }
}
