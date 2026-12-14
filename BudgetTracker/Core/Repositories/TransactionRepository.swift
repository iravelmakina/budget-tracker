import Combine
import Foundation

/// Storage of transactions. Features depend on this protocol only, never on a concrete store,
/// so tests can pass a fake and the app can swap in-memory for Core Data in one place (`AppContainer`).
///
/// Contract shared by every implementation:
/// - Lists are sorted by `date`, newest first.
/// - `changes` sends the current list as soon as you subscribe, then the full list again after
///   every successful write. Values after a write are delivered on the main thread, so a view model can update UI state directly.
///   The first value (sent on subscribe) arrives on the subscribing thread, so subscribe from main, as view models do.
/// - Methods are synchronous and may be called from any thread.
protocol TransactionRepository: AnyObject {
    var changes: AnyPublisher<[Transaction], Never> { get }

    func fetchAll() throws -> [Transaction]
    func fetch(id: UUID) throws -> Transaction?
    /// Throws `RepositoryError.duplicateID` if a transaction with this id already exists.
    func add(_ transaction: Transaction) throws
    /// Throws `RepositoryError.notFound` if no transaction has this id.
    func update(_ transaction: Transaction) throws
    /// Throws `RepositoryError.notFound` if no transaction has this id.
    func delete(id: UUID) throws
    /// Removes every transaction (used by Settings → Clear all data).
    func deleteAll() throws
}
