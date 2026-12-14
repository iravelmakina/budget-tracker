import Combine
import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionsListViewModelTests: XCTestCase {
    private let kyiv = calendar(timeZone: "Europe/Kyiv")
    private let groceries = Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
    private var cancellables = Set<AnyCancellable>()

    private func transaction(_ amount: String, _ type: TransactionType = .expense, day: Int = 14) -> Transaction {
        Transaction(amount: decimal(amount), currencyCode: "UAH", type: type, categoryID: groceries.id, date: kyiv.date(2026, 12, day))
    }

    private func makeViewModel(_ repository: TransactionRepository) -> TransactionsListViewModel {
        TransactionsListViewModel(
            transactionRepository: repository,
            categoryRepository: InMemoryCategoryRepository(seed: [groceries]),
            grouper: TransactionGrouper(
                calendar: kyiv,
                dateProvider: FixedDateProvider(now: kyiv.date(2026, 12, 14, 18)),
                locale: Locale(identifier: "en_GB")
            )
        )
    }

    private func waitForState(_ viewModel: TransactionsListViewModel, where predicate: @escaping (TransactionsListViewModel.State) -> Bool) {
        waitForValue(viewModel.$state, where: predicate)
    }

    private func rows(_ state: TransactionsListViewModel.State) -> [UUID] {
        guard case .content(let sections) = state else { return [] }
        return sections.flatMap { $0.rows.map(\.id) }
    }

    func testStartsLoadingThenShowsSections() {
        let today = transaction("10")
        let yesterday = transaction("20", day: 13)
        let viewModel = makeViewModel(MockTransactionRepository(seed: [today, yesterday]))

        XCTAssertEqual(viewModel.state, .loading)

        waitForState(viewModel) { self.rows($0) == [today.id, yesterday.id] }
        guard case .content(let sections) = viewModel.state else { return XCTFail("expected content") }
        XCTAssertEqual(sections.map(\.title), ["Today", "Yesterday"])
    }

    func testEmptyRepositoryShowsNoTransactions() {
        let viewModel = makeViewModel(MockTransactionRepository())

        waitForState(viewModel) { $0 == .empty(.noTransactions) }
    }

    func testFilterWithNoMatchesShowsItsOwnEmptyState() {
        let viewModel = makeViewModel(MockTransactionRepository(seed: [transaction("10", .expense)]))
        waitForState(viewModel) { !self.rows($0).isEmpty }

        viewModel.didSelectFilter(.income)
        waitForState(viewModel) { $0 == .empty(.noIncome) }

        let incomeOnly = makeViewModel(MockTransactionRepository(seed: [transaction("10", .income)]))
        incomeOnly.didSelectFilter(.expenses)
        waitForState(incomeOnly) { $0 == .empty(.noExpenses) }
    }

    func testFilterSwitchingShowsOnlyThatType() {
        let salary = transaction("1000", .income)
        let coffee = transaction("80", .expense)
        let viewModel = makeViewModel(MockTransactionRepository(seed: [salary, coffee]))
        waitForState(viewModel) { Set(self.rows($0)) == [salary.id, coffee.id] }

        viewModel.didSelectFilter(.expenses)
        XCTAssertEqual(viewModel.filter, .expenses)
        waitForState(viewModel) { self.rows($0) == [coffee.id] }

        viewModel.didSelectFilter(.income)
        waitForState(viewModel) { self.rows($0) == [salary.id] }

        viewModel.didSelectFilter(.all)
        waitForState(viewModel) { self.rows($0).count == 2 }
    }

    func testReactsToRepositoryChanges() throws {
        let repository = InMemoryTransactionRepository()
        let viewModel = makeViewModel(repository)
        waitForState(viewModel) { $0 == .empty(.noTransactions) }

        let added = transaction("42")
        try repository.add(added)
        waitForState(viewModel) { self.rows($0) == [added.id] }

        try repository.delete(id: added.id)
        waitForState(viewModel) { $0 == .empty(.noTransactions) }
    }

    func testDeleteCallsRepositoryAndSignalsSuccess() {
        let item = transaction("10")
        let repository = MockTransactionRepository(seed: [item])
        let viewModel = makeViewModel(repository)
        let deleted = expectation(description: "delete succeeded")
        viewModel.deleteSucceeded.sink { deleted.fulfill() }.store(in: &cancellables)

        viewModel.didDelete(id: item.id)

        wait(for: [deleted], timeout: 2)
        XCTAssertEqual(repository.deletedIDs, [item.id])
        waitForState(viewModel) { $0 == .empty(.noTransactions) }
        XCTAssertNil(viewModel.errorMessage)
    }

    func testDeleteFailureShowsMessageAndKeepsRows() {
        let item = transaction("10")
        let repository = MockTransactionRepository(seed: [item])
        repository.deleteError = RepositoryError.notFound(item.id)
        let viewModel = makeViewModel(repository)
        waitForState(viewModel) { self.rows($0) == [item.id] }

        viewModel.didDelete(id: item.id)

        waitForValue(viewModel.$errorMessage) { $0 == "This item no longer exists." }
        XCTAssertEqual(rows(viewModel.state), [item.id])

        viewModel.didDismissError()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testAddAndSelectAskTheCoordinator() {
        let item = transaction("10")
        let viewModel = makeViewModel(MockTransactionRepository(seed: [item]))
        waitForState(viewModel) { self.rows($0) == [item.id] }
        var addCalls = 0
        var edited: Transaction?
        viewModel.onAddTransaction = { addCalls += 1 }
        viewModel.onEditTransaction = { edited = $0 }

        viewModel.didTapAdd()
        viewModel.didSelectTransaction(id: item.id)
        viewModel.didSelectTransaction(id: UUID())

        XCTAssertEqual(addCalls, 1)
        XCTAssertEqual(edited, item)
    }

    func testDeallocatesWithDeleteStillRunning() {
        let item = transaction("10")
        let repository = MockTransactionRepository(seed: [item])
        weak var weakViewModel: TransactionsListViewModel?

        autoreleasepool {
            let viewModel = makeViewModel(repository)
            viewModel.didDelete(id: item.id)
            weakViewModel = viewModel
        }

        XCTAssertNil(weakViewModel)
        waitForValue(repository.changes) { $0.isEmpty }
    }
}
