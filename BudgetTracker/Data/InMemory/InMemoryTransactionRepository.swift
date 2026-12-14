import Combine
import Foundation

/// `TransactionRepository` kept in memory: used for previews, tests and until Core Data lands.
final class InMemoryTransactionRepository: TransactionRepository {
    private let store: InMemoryStore<Transaction>

    init(seed: [Transaction] = []) {
        store = InMemoryStore(seed: seed, sortedBy: { $0.date > $1.date })
    }

    var changes: AnyPublisher<[Transaction], Never> { store.changes }

    func fetchAll() throws -> [Transaction] { store.all() }
    func fetch(id: UUID) throws -> Transaction? { store.item(id: id) }
    func add(_ transaction: Transaction) throws { try store.insert(transaction) }
    func update(_ transaction: Transaction) throws { try store.replace(transaction) }
    func delete(id: UUID) throws { try store.remove(id: id) }
    func deleteAll() throws { store.removeAll() }
}
