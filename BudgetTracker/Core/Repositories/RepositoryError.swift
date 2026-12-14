import Foundation

/// Errors every repository implementation (in-memory, Core Data) throws the same way.
enum RepositoryError: Error, Equatable {
    /// `update` or `delete` was given an id that is not stored.
    case notFound(UUID)
    /// `add` was given an id that is already stored.
    case duplicateID(UUID)
    /// The storage itself failed (e.g. a Core Data save error), with a readable reason.
    case storageFailure(String)
}
