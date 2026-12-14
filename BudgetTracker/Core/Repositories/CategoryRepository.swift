import Combine
import Foundation

/// Storage of categories. Same contract as `TransactionRepository`, except lists are sorted by `name`.
///
/// Deleting a category does not delete its transactions; screens should show them as "Uncategorised".
protocol CategoryRepository: AnyObject {
    var changes: AnyPublisher<[Category], Never> { get }

    func fetchAll() throws -> [Category]
    func fetch(id: UUID) throws -> Category?
    /// Throws `RepositoryError.duplicateID` if a category with this id already exists.
    func add(_ category: Category) throws
    /// Throws `RepositoryError.notFound` if no category has this id.
    func update(_ category: Category) throws
    /// Throws `RepositoryError.notFound` if no category has this id.
    func delete(id: UUID) throws
    /// Removes every category (used by Settings → Clear all data).
    func deleteAll() throws
}
