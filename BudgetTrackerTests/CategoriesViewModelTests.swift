import XCTest
@testable import BudgetTracker

/// The three Categories view models and the money text helper (owner: Kristina).
@MainActor
final class CategoriesViewModelTests: XCTestCase {
    private typealias T = CategoriesTestSupport
    private let now = CategoriesTestSupport.date(2026, 12, 14)
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759", monthlyLimit: 1000)
    private let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")

    private func makeList(
        categories: CategoryRepository,
        transactions: InMemoryTransactionRepository = InMemoryTransactionRepository()
    ) -> CategoriesViewModel {
        CategoriesViewModel(
            categoryRepository: categories,
            transactionRepository: transactions,
            settingsRepository: InMemorySettingsRepository(),
            calculator: T.calculator,
            now: { [now] in now },
            moneyText: T.moneyText
        )
    }

    private func makeBudget(
        for category: Category,
        categories: CategoryRepository,
        transactions: InMemoryTransactionRepository = InMemoryTransactionRepository(),
        notifier: BudgetNotificationScheduling = MockBudgetNotifier()
    ) -> CategoryBudgetViewModel {
        CategoryBudgetViewModel(
            categoryID: category.id,
            categoryRepository: categories,
            transactionRepository: transactions,
            settingsRepository: InMemorySettingsRepository(),
            notifier: notifier,
            calculator: T.calculator,
            now: { [now] in now },
            moneyText: T.moneyText
        )
    }

    private func makeForm(_ mode: CategoryFormViewModel.Mode, categories: CategoryRepository) -> CategoryFormViewModel {
        CategoryFormViewModel(
            mode: mode,
            categoryRepository: categories,
            colorOptions: [
                .init(name: "Green", hex: "#34C759", alternateHexes: ["#30D158"]),
                .init(name: "Blue", hex: "#007AFF", alternateHexes: ["#0A84FF"])
            ]
        )
    }

    // MARK: List

    func testListShowsBudgetProgressAndPlainSpending() throws {
        let transactions = InMemoryTransactionRepository(seed: [
            T.expense("850", in: groceries, on: now),
            T.expense("120.50", in: cafes, on: now)
        ])
        let viewModel = makeList(categories: InMemoryCategoryRepository(seed: [groceries, cafes]), transactions: transactions)

        XCTAssertEqual(viewModel.rows.map(\.name), ["Cafes", "Groceries"], "sorted by name, like the repository")
        XCTAssertEqual(T.plain(viewModel.rows[0].detailText), "UAH 120.50 spent, no limit")
        XCTAssertNil(viewModel.rows[0].budget)

        let budget = try XCTUnwrap(viewModel.rows[1].budget)
        XCTAssertEqual(T.plain(budget.amountsText), "UAH 850 of UAH 1,000")
        XCTAssertEqual(T.plain(budget.statusText), "UAH 150 left")
        XCTAssertEqual(budget.percentText, "85% used")
        XCTAssertEqual(budget.level, .nearLimit)
        XCTAssertEqual(viewModel.summary, "2 categories, 1 with a monthly budget")
    }

    func testListUpdatesWhenSpendingIsAdded() throws {
        let transactions = InMemoryTransactionRepository()
        let viewModel = makeList(categories: InMemoryCategoryRepository(seed: [groceries]), transactions: transactions)
        XCTAssertEqual(viewModel.rows.first?.budget?.level, .underLimit)

        try transactions.add(T.expense("1200", in: groceries, on: now))

        XCTAssertEqual(T.plain(viewModel.rows.first?.budget?.statusText), "UAH 200 over")
        XCTAssertEqual(viewModel.rows.first?.budget?.isOverspent, true)
    }

    func testSummaryUsesSingularForOneCategory() {
        let viewModel = makeList(categories: InMemoryCategoryRepository(seed: [cafes]))
        XCTAssertEqual(viewModel.summary, "1 category, 0 with a monthly budget")
    }

    func testListRoutesThroughClosures() {
        let viewModel = makeList(categories: InMemoryCategoryRepository(seed: [groceries]))
        var events: [String] = []
        viewModel.onAddCategory = { events.append("add") }
        viewModel.onSelectCategory = { events.append("select \($0 == self.groceries.id)") }
        viewModel.onEditCategory = { events.append("edit \($0 == self.groceries.id)") }

        viewModel.addTapped()
        viewModel.select(id: groceries.id)
        viewModel.edit(id: groceries.id)

        XCTAssertEqual(events, ["add", "select true", "edit true"])
    }

    func testDeleteKeepsTransactionsAndSaysSo() throws {
        let categories = InMemoryCategoryRepository(seed: [groceries, cafes])
        let transactions = InMemoryTransactionRepository(seed: [
            T.expense("1", in: groceries, on: now),
            T.expense("2", in: groceries, on: now)
        ])
        let viewModel = makeList(categories: categories, transactions: transactions)

        XCTAssertEqual(
            viewModel.deleteConfirmationMessage(for: groceries.id),
            "Its 2 transactions will stay, shown as Uncategorised. This can't be undone."
        )
        XCTAssertEqual(viewModel.deleteConfirmationMessage(for: cafes.id), "\"Cafes\" has no transactions. This can't be undone.")

        viewModel.delete(id: groceries.id)

        XCTAssertEqual(viewModel.rows.map(\.name), ["Cafes"])
        XCTAssertEqual(try transactions.fetchAll().count, 2)
    }

    func testFailedDeleteShowsAnError() {
        let viewModel = makeList(categories: FailingCategoryRepository(seed: [groceries]))

        viewModel.delete(id: groceries.id)
        XCTAssertEqual(viewModel.errorMessage, "Couldn't delete the category: Storage error: disk full")

        viewModel.errorShown()
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: Form

    func testAddingACategory() throws {
        let categories = InMemoryCategoryRepository()
        let viewModel = makeForm(.add, categories: categories)
        var finished = 0
        viewModel.onFinish = { finished += 1 }
        XCTAssertFalse(viewModel.canSave, "an empty name can't be saved")
        XCTAssertFalse(viewModel.hasChanges)

        viewModel.setName("  Pets  ")
        viewModel.selectIcon("pawprint.fill")
        viewModel.selectColor(viewModel.colorOptions[1])
        XCTAssertTrue(viewModel.hasChanges)
        viewModel.save()

        let saved = try XCTUnwrap(categories.fetchAll().first)
        XCTAssertEqual(saved.name, "Pets", "trimmed")
        XCTAssertEqual(saved.iconName, "pawprint.fill")
        XCTAssertEqual(saved.colorHex, "#007AFF")
        XCTAssertNil(saved.monthlyLimit)
        XCTAssertEqual(finished, 1)
    }

    func testDuplicateNamesAreRejectedIgnoringCase() {
        let viewModel = makeForm(.add, categories: InMemoryCategoryRepository(seed: [groceries]))

        viewModel.setName("groceries ")

        XCTAssertFalse(viewModel.canSave)
        XCTAssertEqual(viewModel.validationMessage, "A category named \"groceries\" already exists.")
        viewModel.save()
        XCTAssertEqual(viewModel.validationMessage, "A category named \"groceries\" already exists.")

        viewModel.setName("   ")
        XCTAssertNil(viewModel.validationMessage, "don't nag about an empty field")
        XCTAssertFalse(viewModel.canSave)
    }

    func testNameIsCappedInLength() {
        let viewModel = makeForm(.add, categories: InMemoryCategoryRepository())
        viewModel.setName(String(repeating: "a", count: 100))
        XCTAssertEqual(viewModel.name.count, CategoryFormViewModel.maxNameLength)
    }

    func testEditingKeepsIdAndLimitAndAllowsTheSameName() throws {
        // Seed data stores the dark-mode hex of green; the form must still show green as chosen.
        let stored = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#30D158", monthlyLimit: 1000)
        let categories = InMemoryCategoryRepository(seed: [stored])
        let viewModel = makeForm(.edit(stored), categories: categories)

        XCTAssertEqual(viewModel.title, "Edit category")
        XCTAssertTrue(viewModel.isSelected(viewModel.colorOptions[0]))
        XCTAssertTrue(viewModel.canSave, "its own name isn't a duplicate")

        viewModel.selectColor(viewModel.colorOptions[0]) // already chosen: the stored value must not change
        XCTAssertFalse(viewModel.hasChanges)
        viewModel.setName("Food")
        viewModel.save()

        let saved = try XCTUnwrap(categories.fetch(id: stored.id))
        XCTAssertEqual(saved.name, "Food")
        XCTAssertEqual(saved.colorHex, "#30D158")
        XCTAssertEqual(saved.monthlyLimit, 1000)
    }

    func testEditingACategoryWithAnUnknownIconKeepsItPickable() {
        let custom = Category(name: "Odd", iconName: "star.fill", colorHex: "#123456")
        let viewModel = makeForm(.edit(custom), categories: InMemoryCategoryRepository(seed: [custom]))

        XCTAssertEqual(viewModel.iconOptions.first?.symbolName, "star.fill")
        XCTAssertEqual(viewModel.selectedIconName, "Current icon")
        XCTAssertFalse(viewModel.colorOptions.contains { viewModel.isSelected($0) })
    }

    func testFailedSaveShowsAnErrorAndStaysOpen() {
        let viewModel = makeForm(.add, categories: FailingCategoryRepository())
        var finished = false
        viewModel.onFinish = { finished = true }

        viewModel.setName("Pets")
        viewModel.save()

        XCTAssertEqual(viewModel.errorMessage, "Couldn't save the category: Storage error: disk full")
        XCTAssertFalse(finished)
        viewModel.errorShown()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testCancelFinishes() {
        let viewModel = makeForm(.add, categories: InMemoryCategoryRepository())
        var finished = false
        viewModel.onFinish = { finished = true }
        viewModel.cancel()
        XCTAssertTrue(finished)
    }

    // MARK: Budget screen

    func testBudgetScreenShowsThisMonth() throws {
        let transactions = InMemoryTransactionRepository(seed: [
            T.expense("250", in: groceries, on: now),
            T.expense("999", in: groceries, on: T.date(2026, 11, 30))
        ])
        let viewModel = makeBudget(for: groceries, categories: InMemoryCategoryRepository(seed: [groceries]), transactions: transactions)

        let state = try XCTUnwrap(viewModel.state)
        XCTAssertEqual(state.name, "Groceries")
        XCTAssertEqual(state.monthTitle, "December 2026")
        XCTAssertEqual(T.plain(state.spentText), "UAH 250 spent this month")
        XCTAssertEqual(T.plain(state.budget?.statusText), "UAH 750 left")
        XCTAssertEqual(state.budget?.percentText, "25% used")
        XCTAssertEqual(viewModel.limitInput, "1000", "the editable value has no grouping")
        XCTAssertTrue(viewModel.hasLimit)
    }

    func testSavingALimitParsesBothDecimalSeparatorsAndAsksForNotifications() async throws {
        let categories = InMemoryCategoryRepository(seed: [cafes])
        let notifier = MockBudgetNotifier()
        let viewModel = makeBudget(for: cafes, categories: categories, notifier: notifier)
        XCTAssertNil(viewModel.state?.budget)
        XCTAssertEqual(viewModel.limitInput, "")

        viewModel.setLimitInput("1 500,50")
        viewModel.saveLimit()
        await viewModel.authorizationTask?.value

        XCTAssertEqual(try categories.fetch(id: cafes.id)?.monthlyLimit, T.money("1500.50"))
        XCTAssertEqual(viewModel.limitInput, "1500.5")
        XCTAssertEqual(T.plain(viewModel.state?.budget?.statusText), "UAH 1,500.50 left")
        XCTAssertEqual(notifier.authorizationRequests, 1)
        XCTAssertNil(viewModel.limitError)
    }

    func testZeroLimitIsAllowed() throws {
        let categories = InMemoryCategoryRepository(seed: [cafes])
        let viewModel = makeBudget(for: cafes, categories: categories)

        viewModel.setLimitInput("0")
        viewModel.saveLimit()

        XCTAssertEqual(try categories.fetch(id: cafes.id)?.monthlyLimit, 0)
        XCTAssertEqual(T.plain(viewModel.state?.budget?.statusText), "UAH 0 left")
    }

    func testInvalidLimitsAreRejected() throws {
        let categories = InMemoryCategoryRepository(seed: [groceries])
        let viewModel = makeBudget(for: groceries, categories: categories)

        for text in ["", "abc", "-5", "1.234", "1.2.3", "12e3"] {
            viewModel.setLimitInput(text)
            viewModel.saveLimit()
            XCTAssertEqual(viewModel.limitError, "Enter an amount like 1500 or 1500.50.", "accepted \"\(text)\"")
        }
        XCTAssertEqual(try categories.fetch(id: groceries.id)?.monthlyLimit, 1000, "nothing was saved")

        viewModel.setLimitInput("2")
        XCTAssertNil(viewModel.limitError, "typing clears the error")
    }

    func testRemovingTheLimit() throws {
        let categories = InMemoryCategoryRepository(seed: [groceries])
        let viewModel = makeBudget(for: groceries, categories: categories)

        viewModel.removeLimit()

        XCTAssertNil(try categories.fetch(id: groceries.id)?.monthlyLimit)
        XCTAssertNil(viewModel.state?.budget)
        XCTAssertEqual(viewModel.limitInput, "")
        XCTAssertFalse(viewModel.hasLimit)
    }

    func testFailedLimitSaveShowsAnError() {
        let viewModel = makeBudget(for: groceries, categories: FailingCategoryRepository(seed: [groceries]))

        viewModel.setLimitInput("5")
        viewModel.saveLimit()

        XCTAssertEqual(viewModel.errorMessage, "Couldn't save the limit: Storage error: disk full")
    }

    func testDeletingClosesTheScreenOnce() {
        let categories = InMemoryCategoryRepository(seed: [groceries])
        let viewModel = makeBudget(for: groceries, categories: categories)
        var closed = 0
        viewModel.onClose = { closed += 1 }
        var edited: UUID?
        viewModel.onEdit = { edited = $0 }

        viewModel.editTapped()
        XCTAssertEqual(edited, groceries.id)
        XCTAssertEqual(viewModel.deleteConfirmationMessage, "\"Groceries\" has no transactions. This can't be undone.")

        viewModel.delete()
        viewModel.refresh()

        XCTAssertEqual(closed, 1)
        XCTAssertNil(viewModel.state)
    }

    func testFailedDeleteOnBudgetScreenShowsAnError() {
        let viewModel = makeBudget(for: groceries, categories: FailingCategoryRepository(seed: [groceries]))
        viewModel.delete()
        XCTAssertEqual(viewModel.errorMessage, "Couldn't delete the category: Storage error: disk full")
        viewModel.errorShown()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testViewModelsAreDeallocatedWhileRepositoriesLive() {
        let categories = InMemoryCategoryRepository(seed: [groceries])
        weak var weakList: CategoriesViewModel?
        weak var weakForm: CategoryFormViewModel?
        weak var weakBudget: CategoryBudgetViewModel?

        autoreleasepool {
            let list = makeList(categories: categories)
            let form = makeForm(.add, categories: categories)
            let budget = makeBudget(for: groceries, categories: categories)
            weakList = list
            weakForm = form
            weakBudget = budget
        }

        XCTAssertNil(weakList)
        XCTAssertNil(weakForm)
        XCTAssertNil(weakBudget)
    }

    // MARK: MoneyText

    func testParsingAmounts() {
        let text = MoneyText(locale: Locale(identifier: "uk_UA"))
        XCTAssertEqual(text.parse("1500"), 1500)
        XCTAssertEqual(text.parse("1500.5"), T.money("1500.5"))
        XCTAssertEqual(text.parse("1500,50"), T.money("1500.50"))
        XCTAssertEqual(text.parse(" 1\u{00A0}500 "), 1500)
        XCTAssertEqual(text.parse("12."), 12)
        XCTAssertNil(text.parse(""))
        XCTAssertNil(text.parse("1,5,0"))
        XCTAssertNil(text.parse("-1"))
        XCTAssertNil(text.parse("0.001"))
        XCTAssertNil(text.parse("1234567890123"), "13 digits is not a budget")
    }

    func testFormattingAmountsAndPercentages() {
        let text = T.moneyText
        XCTAssertEqual(text.display(T.money("1250.5"), currencyCode: "USD"), "$1,250.50", "cents always have two digits")
        XCTAssertEqual(text.display(6000, currencyCode: "USD"), "$6,000")
        XCTAssertEqual(text.editable(T.money("1250.50")), "1250.5")
        XCTAssertEqual(text.percent(T.money("99.9")), "99%", "rounded down: not yet 100%")
        XCTAssertEqual(text.percent(150), "150%")
        XCTAssertEqual(MoneyText(locale: Locale(identifier: "uk_UA")).editable(T.money("1250.5")), "1250,5")
    }

    func testDeletionTextForOneTransaction() {
        XCTAssertEqual(
            CategoryDeletionText.message(name: "X", transactionCount: 1),
            "Its 1 transaction will stay, shown as Uncategorised. This can't be undone."
        )
    }
}
