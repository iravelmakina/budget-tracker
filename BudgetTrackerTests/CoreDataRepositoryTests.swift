import Combine
import XCTest
@testable import BudgetTracker

/// Core Data repositories on an in-memory store: same contract as the in-memory repositories,
/// plus Core Data specifics (Decimal round trip, background saves, data surviving a relaunch).
final class CoreDataRepositoryTests: XCTestCase {
    private var stack: CoreDataStack!
    private var transactions: CoreDataTransactionRepository!
    private var categories: CoreDataCategoryRepository!
    private var cancellables = Set<AnyCancellable>()
    private let categoryID = UUID()

    override func setUpWithError() throws {
        try super.setUpWithError()
        stack = try CoreDataStack(storeURL: nil)
        transactions = CoreDataTransactionRepository(stack: stack)
        categories = CoreDataCategoryRepository(stack: stack)
    }

    override func tearDown() {
        cancellables.removeAll()
        transactions = nil
        categories = nil
        stack = nil
        super.tearDown()
    }

    private func makeTransaction(amount: String = "10", daysAgo: Int = 0, note: String = "") -> Transaction {
        Transaction(
            amount: Decimal(string: amount)!,
            currencyCode: "UAH",
            type: .expense,
            categoryID: categoryID,
            date: Date(timeIntervalSince1970: 1_800_000_000 - Double(daysAgo * 86_400)),
            note: note
        )
    }

    // MARK: - Transactions

    func testAddThenFetchKeepsEveryFieldAndExactDecimal() throws {
        let transaction = makeTransaction(amount: "1250.50", note: "Silpo")

        try transactions.add(transaction)

        XCTAssertEqual(try transactions.fetch(id: transaction.id), transaction)
        XCTAssertEqual(try transactions.fetchAll().first?.amount, Decimal(string: "1250.50"))
    }

    func testFetchAllIsSortedNewestFirst() throws {
        let old = makeTransaction(daysAgo: 5)
        let new = makeTransaction(daysAgo: 0)
        let middle = makeTransaction(daysAgo: 2)
        for transaction in [old, new, middle] { try transactions.add(transaction) }

        XCTAssertEqual(try transactions.fetchAll().map(\.id), [new.id, middle.id, old.id])
    }

    func testDuplicateAndMissingIDsThrowRepositoryErrors() throws {
        let transaction = makeTransaction()
        try transactions.add(transaction)

        XCTAssertThrowsError(try transactions.add(transaction)) { error in
            XCTAssertEqual(error as? RepositoryError, .duplicateID(transaction.id))
        }
        let missing = makeTransaction()
        XCTAssertThrowsError(try transactions.update(missing)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(missing.id))
        }
        XCTAssertThrowsError(try transactions.delete(id: missing.id)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(missing.id))
        }
    }

    func testUpdateDeleteAndDeleteAll() throws {
        var transaction = makeTransaction(amount: "10")
        try transactions.add(transaction)
        try transactions.add(makeTransaction())

        transaction.amount = Decimal(string: "99.99")!
        transaction.type = .income
        try transactions.update(transaction)
        XCTAssertEqual(try transactions.fetch(id: transaction.id), transaction)

        try transactions.delete(id: transaction.id)
        XCTAssertNil(try transactions.fetch(id: transaction.id))

        try transactions.deleteAll()
        XCTAssertTrue(try transactions.fetchAll().isEmpty)
    }

    func testChangesSendsCurrentValueThenEveryWrite() throws {
        let first = makeTransaction()
        try transactions.add(first)
        var received: [[UUID]] = []

        transactions.changes
            .sink { received.append($0.map(\.id)) }
            .store(in: &cancellables)

        let second = makeTransaction(daysAgo: 1)
        try transactions.add(second)
        try transactions.delete(id: first.id)

        XCTAssertEqual(received, [[first.id], [first.id, second.id], [second.id]])
    }

    func testBackgroundSaveReachesSubscriberOnMainThread() {
        let transaction = makeTransaction()
        let delivered = expectation(description: "change delivered on main")

        transactions.changes
            .dropFirst() // skip the value sent on subscribe
            .sink { list in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertEqual(list.map(\.id), [transaction.id])
                delivered.fulfill()
            }
            .store(in: &cancellables)

        let repository = transactions!
        DispatchQueue.global(qos: .userInitiated).async {
            XCTAssertFalse(Thread.isMainThread)
            do { try repository.add(transaction) } catch { XCTFail("add failed: \(error)") }
        }

        wait(for: [delivered], timeout: 5)
    }

    func testConcurrentWritesAreAllSaved() throws {
        let repository = transactions!
        let items = (0..<50).map { _ in makeTransaction() }

        DispatchQueue.concurrentPerform(iterations: items.count) { index in
            do { try repository.add(items[index]) } catch { XCTFail("add failed: \(error)") }
        }

        XCTAssertEqual(try transactions.fetchAll().count, 50)
    }

    // MARK: - Categories

    func testCategoriesRoundTripOptionalLimitAndSortByName() throws {
        let books = Category(name: "books", iconName: "book.fill", colorHex: "#FF375F")
        let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A", monthlyLimit: Decimal(string: "2000.50"))
        try categories.add(cafes)
        try categories.add(books)

        XCTAssertEqual(try categories.fetchAll().map(\.name), ["books", "Cafes"])
        XCTAssertNil(try categories.fetch(id: books.id)?.monthlyLimit)
        XCTAssertEqual(try categories.fetch(id: cafes.id)?.monthlyLimit, Decimal(string: "2000.50"))
    }

    func testCategoryUpdateDeleteAndErrors() throws {
        var category = Category(name: "Books", iconName: "book.fill", colorHex: "#FF375F")
        try categories.add(category)
        XCTAssertThrowsError(try categories.add(category)) { error in
            XCTAssertEqual(error as? RepositoryError, .duplicateID(category.id))
        }

        category.monthlyLimit = 500
        try categories.update(category)
        XCTAssertEqual(try categories.fetch(id: category.id)?.monthlyLimit, 500)

        try categories.delete(id: category.id)
        XCTAssertThrowsError(try categories.delete(id: category.id)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(category.id))
        }
        try categories.add(category)
        try categories.deleteAll()
        XCTAssertTrue(try categories.fetchAll().isEmpty)
    }

    // MARK: - Persistence

    /// Writes to an SQLite file, drops the stack, opens a new one on the same file: data is still there.
    func testDataSurvivesReopeningTheSQLiteStore() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Test.sqlite")
        let transaction = makeTransaction(amount: "42.42", note: "kept")
        let category = Category(name: "Kept", iconName: "star", colorHex: "#FFD60A", monthlyLimit: 100)

        do {
            let firstLaunch = try CoreDataStack(storeURL: url)
            try CoreDataTransactionRepository(stack: firstLaunch).add(transaction)
            try CoreDataCategoryRepository(stack: firstLaunch).add(category)
        }

        let secondLaunch = try CoreDataStack(storeURL: url)
        XCTAssertEqual(try CoreDataTransactionRepository(stack: secondLaunch).fetchAll(), [transaction])
        XCTAssertEqual(try CoreDataCategoryRepository(stack: secondLaunch).fetchAll(), [category])
    }

    /// Two threads adding the same id at once: exactly one wins, every other attempt gets `.duplicateID`.
    /// Without the store's write lock, both "does this id exist?" checks could pass and the record would be saved twice.
    func testConcurrentAddsOfTheSameIDStoreItOnce() throws {
        let repository = transactions!
        let transaction = makeTransaction()
        let attempts = 20
        let counterLock = NSLock()
        var succeeded = 0
        var duplicates = 0

        DispatchQueue.concurrentPerform(iterations: attempts) { _ in
            do {
                try repository.add(transaction)
                counterLock.withLock { succeeded += 1 }
            } catch RepositoryError.duplicateID {
                counterLock.withLock { duplicates += 1 }
            } catch {
                XCTFail("unexpected error: \(error)")
            }
        }

        XCTAssertEqual(succeeded, 1)
        XCTAssertEqual(duplicates, attempts - 1)
        XCTAssertEqual(try transactions.fetchAll().map(\.id), [transaction.id])
    }

    /// A background write leaves a "send on main" block queued. That block captures the store weakly,
    /// so releasing the store right away must free it. With a strong `self` capture this test fails.
    func testStoreIsReleasedWhileItsMainThreadUpdateIsStillQueued() {
        weak var weakStore: CoreDataStore<Transaction>?
        let item = makeTransaction()

        autoreleasepool {
            let store = CoreDataStore<Transaction>(
                stack: stack,
                entityName: CoreDataModel.Entity.transaction,
                sortDescriptors: [],
                makeItem: { Transaction(record: $0) },
                writeItem: { transaction, record in transaction.write(to: record) }
            )
            weakStore = store
            // Write on a real background thread while main waits (main is blocked, so the queued
            // "send on main" block can't run yet). Plain `sync` could run the block on main itself.
            // The block holds `store` weakly: GCD frees a block only after it returns, which can be
            // after `leave()` has woken main, so a strong capture could still be alive at the check
            // below and fail the test by timing. Main keeps `store` alive during the insert.
            let group = DispatchGroup()
            group.enter()
            DispatchQueue.global().async { [weak store] in
                XCTAssertNotNil(store, "main still holds the store while it waits")
                do { try store?.insert(item) } catch { XCTFail("insert failed: \(error)") }
                group.leave()
            }
            group.wait()
        }

        XCTAssertNil(weakStore, "the queued main-thread update keeps the store alive")
    }
}
