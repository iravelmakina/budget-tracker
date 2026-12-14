import CoreData

/// Owns the persistent container and hands out contexts.
///
/// - Writes and reads go through `newBackgroundContext()`: each runs on that context's private queue,
///   never on the main thread's `viewContext`.
/// - Pass `storeURL: nil` for an in-memory store (tests, UI tests); data is gone when the stack is released.
final class CoreDataStack {
    let container: NSPersistentContainer

    init(storeURL: URL?) throws {
        container = NSPersistentContainer(name: "BudgetTracker", managedObjectModel: CoreDataModel.shared)

        let description = NSPersistentStoreDescription()
        if let storeURL {
            description.type = NSSQLiteStoreType
            description.url = storeURL
        } else {
            description.type = NSInMemoryStoreType
        }
        // Load synchronously so the stack is ready (or has failed) when init returns.
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]

        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError {
            throw RepositoryError.storageFailure(loadError.localizedDescription)
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    /// A fresh context bound to a private background queue. Use it inside `perform`/`performAndWait` only.
    func newBackgroundContext() -> NSManagedObjectContext {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return context
    }

    /// Where the app keeps its data on the device: Application Support/BudgetTracker.sqlite.
    static func defaultStoreURL(fileManager: FileManager = .default) throws -> URL {
        let directory = try fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return directory.appendingPathComponent("BudgetTracker.sqlite")
    }
}
