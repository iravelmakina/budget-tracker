import Combine
import Foundation
@testable import BudgetTracker

final class MockTransactionRepository: TransactionRepository {
    var addError: Error?
    var updateError: Error?
    var deleteError: Error?

    private let lock = NSLock()
    private var items: [Transaction]
    private var addedItems: [Transaction] = []
    private var updatedItems: [Transaction] = []
    private var deletedItemIDs: [UUID] = []
    private let subject: CurrentValueSubject<[Transaction], Never>

    init(seed: [Transaction] = []) {
        items = seed
        subject = CurrentValueSubject(seed)
    }

    var added: [Transaction] { lock.withLock { addedItems } }
    var updated: [Transaction] { lock.withLock { updatedItems } }
    var deletedIDs: [UUID] { lock.withLock { deletedItemIDs } }

    var changes: AnyPublisher<[Transaction], Never> { subject.eraseToAnyPublisher() }

    func fetchAll() throws -> [Transaction] { lock.withLock { items } }

    func fetch(id: UUID) throws -> Transaction? { lock.withLock { items.first { $0.id == id } } }

    func add(_ transaction: Transaction) throws {
        try lock.withLock {
            if let addError { throw addError }
            addedItems.append(transaction)
            items.append(transaction)
        }
        publish()
    }

    func update(_ transaction: Transaction) throws {
        try lock.withLock {
            if let updateError { throw updateError }
            updatedItems.append(transaction)
            items = items.map { $0.id == transaction.id ? transaction : $0 }
        }
        publish()
    }

    func delete(id: UUID) throws {
        try lock.withLock {
            if let deleteError { throw deleteError }
            deletedItemIDs.append(id)
            items.removeAll { $0.id == id }
        }
        publish()
    }

    func deleteAll() throws {
        lock.withLock { items.removeAll() }
        publish()
    }

    private func publish() {
        let snapshot = lock.withLock { items.sorted { $0.date > $1.date } }
        if Thread.isMainThread {
            subject.send(snapshot)
        } else {
            DispatchQueue.main.async { [subject] in subject.send(snapshot) }
        }
    }
}
