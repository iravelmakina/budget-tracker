import Foundation

/// Errors every repository implementation (in-memory, Core Data) throws the same way.
/// `LocalizedError` gives each case a readable message, so `error.localizedDescription` can be shown to users.
enum RepositoryError: Error, Equatable, LocalizedError {
    /// `update` or `delete` was given an id that is not stored.
    case notFound(UUID)
    /// `add` was given an id that is already stored.
    case duplicateID(UUID)
    /// The storage itself failed (e.g. a Core Data save error), with a readable reason.
    case storageFailure(String)

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "This item no longer exists."
        case .duplicateID:
            return "This item already exists."
        case .storageFailure(let reason):
            return "Storage error: \(reason)"
        }
    }
}
