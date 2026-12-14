import Combine
import XCTest
@testable import BudgetTracker

final class InMemoryTransactionRepositoryTests: XCTestCase {
    private var cancellables = Set<AnyCancellable>()
    private let categoryID = UUID()

    override func tearDown() {
        cancellables.removeAll()
        super.tearDown()
    }

    private func makeTransaction(amount: String = "10", daysAgo: Int = 0) -> Transaction {
        Transaction(
            amount: Decimal(string: amount)!,
            currencyCode: "UAH",
            type: .expense,
            categoryID: categoryID,
            date: Date().addingTimeInterval(TimeInterval(-daysAgo * 86_400))
        )
    }

    func testAddThenFetchReturnsTheTransaction() throws {
        let repository = InMemoryTransactionRepository()
        let transaction = makeTransaction(amount: "1250.50")

        try repository.add(transaction)

        XCTAssertEqual(try repository.fetchAll(), [transaction])
        XCTAssertEqual(try repository.fetch(id: transaction.id)?.amount, Decimal(string: "1250.50"))
    }

    func testFetchAllIsSortedNewestFirst() throws {
        let old = makeTransaction(daysAgo: 5)
        let new = makeTransaction(daysAgo: 0)
        let middle = makeTransaction(daysAgo: 2)
        let repository = InMemoryTransactionRepository(seed: [old, new, middle])

        XCTAssertEqual(try repository.fetchAll().map(\.id), [new.id, middle.id, old.id])
    }

    func testAddWithExistingIDThrowsDuplicate() throws {
        let transaction = makeTransaction()
        let repository = InMemoryTransactionRepository(seed: [transaction])

        XCTAssertThrowsError(try repository.add(transaction)) { error in
            XCTAssertEqual(error as? RepositoryError, .duplicateID(transaction.id))
        }
    }

    func testUpdateReplacesStoredValue() throws {
        var transaction = makeTransaction(amount: "10")
        let repository = InMemoryTransactionRepository(seed: [transaction])

        transaction.amount = 99
        transaction.note = "edited"
        try repository.update(transaction)

        XCTAssertEqual(try repository.fetch(id: transaction.id), transaction)
    }

    func testUpdateUnknownIDThrowsNotFound() {
        let transaction = makeTransaction()
        let repository = InMemoryTransactionRepository()

        XCTAssertThrowsError(try repository.update(transaction)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(transaction.id))
        }
    }

    func testDeleteRemovesAndUnknownIDThrows() throws {
        let transaction = makeTransaction()
        let repository = InMemoryTransactionRepository(seed: [transaction])

        try repository.delete(id: transaction.id)

        XCTAssertNil(try repository.fetch(id: transaction.id))
        XCTAssertThrowsError(try repository.delete(id: transaction.id)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(transaction.id))
        }
    }

    func testDeleteAllEmptiesTheStore() throws {
        let repository = InMemoryTransactionRepository(seed: [makeTransaction(), makeTransaction()])

        try repository.deleteAll()

        XCTAssertTrue(try repository.fetchAll().isEmpty)
    }

    func testChangesSendsCurrentValueThenEveryWrite() throws {
        let first = makeTransaction()
        let repository = InMemoryTransactionRepository(seed: [first])
        var received: [[UUID]] = []

        repository.changes
            .sink { received.append($0.map(\.id)) }
            .store(in: &cancellables)

        let second = makeTransaction(daysAgo: 1)
        try repository.add(second)
        try repository.delete(id: first.id)

        XCTAssertEqual(received, [[first.id], [first.id, second.id], [second.id]])
    }

    func testWriteFromBackgroundThreadIsDeliveredOnMainThread() {
        let repository = InMemoryTransactionRepository()
        let transaction = makeTransaction()
        let delivered = expectation(description: "change delivered on main")

        repository.changes
            .dropFirst() // skip the value sent on subscribe
            .sink { transactions in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertEqual(transactions.map(\.id), [transaction.id])
                delivered.fulfill()
            }
            .store(in: &cancellables)

        DispatchQueue.global(qos: .userInitiated).async {
            try? repository.add(transaction)
        }

        wait(for: [delivered], timeout: 2)
    }

    func testConcurrentWritesAreAllStored() throws {
        let repository = InMemoryTransactionRepository()

        // 100 writes from many threads at once; the lock must keep every one of them.
        DispatchQueue.concurrentPerform(iterations: 100) { _ in
            try? repository.add(makeTransaction())
        }

        XCTAssertEqual(try repository.fetchAll().count, 100)
    }
}
