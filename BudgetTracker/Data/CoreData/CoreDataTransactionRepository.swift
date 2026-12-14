import Combine
import CoreData

/// `TransactionRepository` stored with Core Data. Same contract as `InMemoryTransactionRepository`.
final class CoreDataTransactionRepository: TransactionRepository {
    private let store: CoreDataStore<Transaction>

    init(stack: CoreDataStack) {
        store = CoreDataStore(
            stack: stack,
            entityName: CoreDataModel.Entity.transaction,
            sortDescriptors: [NSSortDescriptor(key: "date", ascending: false)],
            makeItem: { Transaction(record: $0) },
            writeItem: { transaction, record in transaction.write(to: record) }
        )
    }

    var changes: AnyPublisher<[Transaction], Never> { store.changes }

    func fetchAll() throws -> [Transaction] { try store.all() }
    func fetch(id: UUID) throws -> Transaction? { try store.item(id: id) }
    func add(_ transaction: Transaction) throws { try store.insert(transaction) }
    func update(_ transaction: Transaction) throws { try store.replace(transaction) }
    func delete(id: UUID) throws { try store.remove(id: id) }
    func deleteAll() throws { try store.removeAll() }
}
