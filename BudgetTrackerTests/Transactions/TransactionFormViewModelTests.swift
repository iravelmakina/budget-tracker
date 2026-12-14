import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionFormViewModelTests: XCTestCase {
    private let kyiv = calendar(timeZone: "Europe/Kyiv")
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private let salary = Category(name: "Salary", iconName: "banknote.fill", colorHex: "#30D158")
    private lazy var now = kyiv.date(2026, 12, 14, 18)

    private func makeViewModel(
        _ mode: TransactionFormViewModel.Mode = .add,
        repository: TransactionRepository = MockTransactionRepository(),
        categories: CategoryRepository? = nil,
        baseCurrency: String = "UAH"
    ) -> TransactionFormViewModel {
        let settings = InMemorySettingsRepository()
        settings.setBaseCurrency(baseCurrency)
        return TransactionFormViewModel(
            mode: mode,
            transactionRepository: repository,
            categoryRepository: categories ?? InMemoryCategoryRepository(seed: [groceries, salary]),
            settingsRepository: settings,
            dateProvider: FixedDateProvider(now: now),
            locale: Locale(identifier: "uk_UA")
        )
    }

    private func existing() -> Transaction {
        Transaction(
            amount: decimal("1250.5"),
            currencyCode: "USD",
            type: .income,
            categoryID: salary.id,
            date: kyiv.date(2026, 12, 10),
            note: "Bonus"
        )
    }

    func testAddStartsEmptyWithDefaultsAndSaveDisabled() {
        let viewModel = makeViewModel(baseCurrency: "EUR")

        XCTAssertEqual(viewModel.title, "New Transaction")
        XCTAssertFalse(viewModel.isEditing)
        XCTAssertEqual(viewModel.type, .expense)
        XCTAssertEqual(viewModel.amountText, "")
        XCTAssertNil(viewModel.category)
        XCTAssertEqual(viewModel.date, now)
        XCTAssertEqual(viewModel.maximumDate, now)
        XCTAssertEqual(viewModel.currencyCode, "EUR")
        XCTAssertEqual(viewModel.categories, [groceries, salary])
        XCTAssertFalse(viewModel.isSaveEnabled)
        XCTAssertNil(viewModel.amountError)
        XCTAssertFalse(viewModel.hasUnsavedChanges)
    }

    func testSaveEnabledOnlyWithValidAmountAndCategory() {
        let viewModel = makeViewModel()

        viewModel.amountChanged("12,5")
        XCTAssertFalse(viewModel.isSaveEnabled, "no category yet")

        viewModel.didSelectCategory(groceries)
        XCTAssertTrue(viewModel.isSaveEnabled)

        viewModel.amountChanged("0")
        XCTAssertFalse(viewModel.isSaveEnabled)

        viewModel.amountChanged("")
        XCTAssertFalse(viewModel.isSaveEnabled)
    }

    func testAmountErrorAppearsOnlyAfterTypingAndClearsWhenValid() {
        let viewModel = makeViewModel()
        XCTAssertNil(viewModel.amountError)

        viewModel.amountChanged("0")
        XCTAssertEqual(viewModel.amountError, "Enter an amount greater than 0")
        viewModel.amountChanged("")
        XCTAssertEqual(viewModel.amountError, "Enter an amount greater than 0")
        viewModel.amountChanged("1,234")
        XCTAssertEqual(viewModel.amountError, "Use up to 2 decimal places")
        viewModel.amountChanged("1000000000")
        XCTAssertEqual(viewModel.amountError, "The amount is too large")
        viewModel.amountChanged("1.2.3")
        XCTAssertEqual(viewModel.amountError, "Enter a valid amount")
        viewModel.amountChanged("12")
        XCTAssertNil(viewModel.amountError)
    }

    func testSaveAddsTransactionWithExactValues() {
        let repository = MockTransactionRepository()
        let viewModel = makeViewModel(repository: repository)
        let finished = expectation(description: "finished")
        viewModel.onFinish = { result in
            XCTAssertEqual(result, .saved)
            finished.fulfill()
        }
        let pickedDate = kyiv.date(2026, 12, 12, 9, 30)

        viewModel.typeChanged(.income)
        viewModel.amountChanged("1 234,56")
        viewModel.didSelectCategory(salary)
        viewModel.dateChanged(pickedDate)
        viewModel.noteChanged("  December bonus  ")
        viewModel.save()
        XCTAssertTrue(viewModel.isSaving)
        XCTAssertFalse(viewModel.isSaveEnabled, "no double save while one is running")

        wait(for: [finished], timeout: 2)
        let saved = repository.added.first
        XCTAssertEqual(repository.added.count, 1)
        XCTAssertEqual(saved?.amount, decimal("1234.56"))
        XCTAssertEqual(saved?.type, .income)
        XCTAssertEqual(saved?.categoryID, salary.id)
        XCTAssertEqual(saved?.date, pickedDate)
        XCTAssertEqual(saved?.note, "December bonus")
        XCTAssertEqual(saved?.currencyCode, "UAH")
        XCTAssertFalse(viewModel.isSaving)
    }

    func testSaveDoesNothingWhileInvalid() {
        let repository = MockTransactionRepository()
        let viewModel = makeViewModel(repository: repository)
        viewModel.onFinish = { _ in XCTFail("must not finish") }

        viewModel.amountChanged("0")
        viewModel.didSelectCategory(groceries)
        viewModel.save()

        XCTAssertFalse(viewModel.isSaving)
        XCTAssertTrue(repository.added.isEmpty)
    }

    func testSaveErrorKeepsTheFormAndShowsMessage() {
        let repository = MockTransactionRepository()
        repository.addError = RepositoryError.storageFailure("disk full")
        let viewModel = makeViewModel(repository: repository)
        viewModel.onFinish = { _ in XCTFail("must not close on error") }
        viewModel.amountChanged("50")
        viewModel.didSelectCategory(groceries)

        viewModel.save()

        waitForValue(viewModel.$errorMessage) { $0 == "Storage error: disk full" }
        XCTAssertEqual(viewModel.amountText, "50")
        XCTAssertEqual(viewModel.category, groceries)
        XCTAssertTrue(viewModel.isSaveEnabled, "the user can try again")

        viewModel.didDismissError()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testNoteIsLimitedTo100Characters() {
        let viewModel = makeViewModel()

        viewModel.noteChanged(String(repeating: "a", count: 150))

        XCTAssertEqual(viewModel.note.count, TransactionFormViewModel.noteLimit)
    }

    func testKeystrokeChecksUseTheSameRules() {
        let viewModel = makeViewModel()

        XCTAssertTrue(viewModel.canChangeAmount(to: "12,5"))
        XCTAssertFalse(viewModel.canChangeAmount(to: "12,345"))
        XCTAssertFalse(viewModel.canChangeAmount(to: "1,2,"))
        XCTAssertTrue(viewModel.canChangeNote(to: String(repeating: "a", count: 100)))
        XCTAssertFalse(viewModel.canChangeNote(to: String(repeating: "a", count: 101)))
    }

    func testFutureDateIsClampedToNow() {
        let viewModel = makeViewModel()

        viewModel.dateChanged(kyiv.date(2026, 12, 20))

        XCTAssertEqual(viewModel.date, now)
    }

    func testTapCategoryPassesCurrentSelectionToCoordinator() {
        let viewModel = makeViewModel()
        var requested: [BudgetTracker.Category?] = []
        viewModel.onSelectCategory = { requested.append($0) }

        viewModel.didTapCategory()
        viewModel.didSelectCategory(groceries)
        viewModel.didTapCategory()

        XCTAssertEqual(requested, [nil, groceries])
    }

    func testCategoryChangesElsewhereUpdateTheSelection() throws {
        let categories = InMemoryCategoryRepository(seed: [groceries, salary])
        let viewModel = makeViewModel(categories: categories)
        viewModel.didSelectCategory(groceries)

        var renamed = groceries
        renamed.name = "Food"
        try categories.update(renamed)
        XCTAssertEqual(viewModel.category?.name, "Food")

        try categories.delete(id: groceries.id)
        XCTAssertNil(viewModel.category)
        XCTAssertEqual(viewModel.categories, [salary])
    }

    func testNoCategoriesGivesEmptyList() {
        let viewModel = makeViewModel(categories: InMemoryCategoryRepository())

        XCTAssertTrue(viewModel.categories.isEmpty)
    }

    func testUnsavedChangesFollowTheFields() {
        let viewModel = makeViewModel()
        XCTAssertFalse(viewModel.hasUnsavedChanges)

        viewModel.amountChanged("5")
        XCTAssertTrue(viewModel.hasUnsavedChanges)
        viewModel.amountChanged("")
        XCTAssertFalse(viewModel.hasUnsavedChanges, "back to how it opened")

        viewModel.typeChanged(.income)
        XCTAssertTrue(viewModel.hasUnsavedChanges)
        viewModel.typeChanged(.expense)

        viewModel.noteChanged("   ")
        XCTAssertFalse(viewModel.hasUnsavedChanges, "whitespace only is not a note")

        viewModel.didSelectCategory(groceries)
        XCTAssertTrue(viewModel.hasUnsavedChanges)
    }

    func testEditPrefillsFieldsWithoutUnsavedChanges() {
        let transaction = existing()
        let viewModel = makeViewModel(.edit(transaction))

        XCTAssertEqual(viewModel.title, "Edit Transaction")
        XCTAssertTrue(viewModel.isEditing)
        XCTAssertEqual(viewModel.type, .income)
        XCTAssertEqual(viewModel.amountText, "1250,5")
        XCTAssertEqual(viewModel.category, salary)
        XCTAssertEqual(viewModel.date, transaction.date)
        XCTAssertEqual(viewModel.note, "Bonus")
        XCTAssertEqual(viewModel.currencyCode, "USD", "an edited transaction keeps its own currency")
        XCTAssertTrue(viewModel.isSaveEnabled)
        XCTAssertNil(viewModel.amountError)
        XCTAssertFalse(viewModel.hasUnsavedChanges)
    }

    func testEditSameAmountWrittenDifferentlyIsNotAChange() {
        let viewModel = makeViewModel(.edit(existing()))

        viewModel.amountChanged("1250.50")

        XCTAssertFalse(viewModel.hasUnsavedChanges)
    }

    func testSaveInEditModeUpdatesTheSameTransaction() {
        let transaction = existing()
        let repository = MockTransactionRepository(seed: [transaction])
        let viewModel = makeViewModel(.edit(transaction), repository: repository)
        let finished = expectation(description: "finished")
        viewModel.onFinish = { _ in finished.fulfill() }

        viewModel.amountChanged("99,99")
        viewModel.save()

        wait(for: [finished], timeout: 2)
        XCTAssertTrue(repository.added.isEmpty)
        XCTAssertEqual(repository.updated.count, 1)
        XCTAssertEqual(repository.updated.first?.id, transaction.id)
        XCTAssertEqual(repository.updated.first?.amount, decimal("99.99"))
        XCTAssertEqual(repository.updated.first?.currencyCode, "USD")
    }

    func testDeleteInEditModeDeletesAndFinishes() {
        let transaction = existing()
        let repository = MockTransactionRepository(seed: [transaction])
        let viewModel = makeViewModel(.edit(transaction), repository: repository)
        let finished = expectation(description: "finished")
        viewModel.onFinish = { result in
            XCTAssertEqual(result, .deleted)
            finished.fulfill()
        }

        viewModel.delete()

        wait(for: [finished], timeout: 2)
        XCTAssertEqual(repository.deletedIDs, [transaction.id])
    }

    func testDeleteFailureShowsMessage() {
        let transaction = existing()
        let repository = MockTransactionRepository(seed: [transaction])
        repository.deleteError = RepositoryError.notFound(transaction.id)
        let viewModel = makeViewModel(.edit(transaction), repository: repository)

        viewModel.delete()

        waitForValue(viewModel.$errorMessage) { $0 == "This item no longer exists." }
    }

    func testDeleteDoesNothingInAddMode() {
        let repository = MockTransactionRepository()
        let viewModel = makeViewModel(repository: repository)

        viewModel.delete()

        XCTAssertFalse(viewModel.isSaving)
        XCTAssertTrue(repository.deletedIDs.isEmpty)
    }

    func testCancelFinishesWithCancelled() {
        let viewModel = makeViewModel()
        var results: [TransactionFormResult] = []
        viewModel.onFinish = { results.append($0) }

        viewModel.cancel()

        XCTAssertEqual(results, [.cancelled])
    }

    func testDeallocatesWithSaveStillRunning() {
        let repository = MockTransactionRepository()
        weak var weakViewModel: TransactionFormViewModel?

        autoreleasepool {
            let viewModel = makeViewModel(repository: repository)
            viewModel.amountChanged("10")
            viewModel.didSelectCategory(groceries)
            viewModel.save()
            weakViewModel = viewModel
        }

        XCTAssertNil(weakViewModel)
        waitForValue(repository.changes) { $0.count == 1 }
    }
}
