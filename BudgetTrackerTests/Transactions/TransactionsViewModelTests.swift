import XCTest
@testable import BudgetTracker

@MainActor
final class TransactionsViewModelTests: XCTestCase {
    func testSummaryFollowsRepository() throws {
        let repository = InMemoryTransactionRepository()
        let viewModel = TransactionsViewModel(transactionRepository: repository)
        XCTAssertEqual(viewModel.summary, "0 transactions")

        try repository.add(Transaction(amount: 5, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: Date()))

        XCTAssertEqual(viewModel.summary, "1 transactions")
    }

    func testAddTappedCallsCoordinatorClosure() {
        let viewModel = TransactionsViewModel(transactionRepository: InMemoryTransactionRepository())
        var calls = 0
        viewModel.onAddTransaction = { calls += 1 }

        viewModel.addTapped()

        XCTAssertEqual(calls, 1)
    }

    func testViewModelIsDeallocatedWhileRepositoryLives() {
        let categories = SeedData.categories()
        let repository = InMemoryTransactionRepository(seed: SeedData.transactions(for: categories))
        weak var weakViewModel: TransactionsViewModel?

        autoreleasepool {
            let viewModel = TransactionsViewModel(transactionRepository: repository)
            weakViewModel = viewModel
        }

        XCTAssertNil(weakViewModel)
    }
}
