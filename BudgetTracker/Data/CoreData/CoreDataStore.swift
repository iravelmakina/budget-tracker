import Combine
import CoreData

/// Core Data counterpart of `InMemoryStore`: one entity, CRUD by id, and a `changes` publisher.
///
/// Threading:
/// - Every read and write uses a fresh background context and runs inside `performAndWait`,
///   so Core Data work happens on that context's private queue, never on the main queue.
///   `performAndWait` makes the call synchronous, which keeps the repository API simple (`throws`, no callbacks).
/// - After a successful save, the new list is sent on the main thread (same rule as `InMemoryStore`).
final class CoreDataStore<Item: Identifiable> where Item.ID == UUID {
    private let stack: CoreDataStack
    private let entityName: String
    private let sortDescriptors: [NSSortDescriptor]
    private let makeItem: (NSManagedObject) -> Item?
    private let writeItem: (Item, NSManagedObject) -> Void
    private let subject = CurrentValueSubject<[Item], Never>([])

    init(
        stack: CoreDataStack,
        entityName: String,
        sortDescriptors: [NSSortDescriptor],
        makeItem: @escaping (NSManagedObject) -> Item?,
        writeItem: @escaping (Item, NSManagedObject) -> Void
    ) {
        self.stack = stack
        self.entityName = entityName
        self.sortDescriptors = sortDescriptors
        self.makeItem = makeItem
        self.writeItem = writeItem
        subject.value = (try? all()) ?? []
    }

    var changes: AnyPublisher<[Item], Never> {
        subject.eraseToAnyPublisher()
    }

    func all() throws -> [Item] {
        try read { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: self.entityName)
            request.sortDescriptors = self.sortDescriptors
            return try context.fetch(request).compactMap(self.makeItem)
        }
    }

    func item(id: UUID) throws -> Item? {
        try read { context in
            try self.record(id: id, in: context).flatMap(self.makeItem)
        }
    }

    func insert(_ item: Item) throws {
        try write { context in
            guard try self.record(id: item.id, in: context) == nil else {
                throw RepositoryError.duplicateID(item.id)
            }
            let record = NSEntityDescription.insertNewObject(forEntityName: self.entityName, into: context)
            self.writeItem(item, record)
        }
    }

    func replace(_ item: Item) throws {
        try write { context in
            guard let record = try self.record(id: item.id, in: context) else {
                throw RepositoryError.notFound(item.id)
            }
            self.writeItem(item, record)
        }
    }

    func remove(id: UUID) throws {
        try write { context in
            guard let record = try self.record(id: id, in: context) else {
                throw RepositoryError.notFound(id)
            }
            context.delete(record)
        }
    }

    func removeAll() throws {
        try write { context in
            // Fetch-and-delete rather than NSBatchDeleteRequest: batch deletes don't work on in-memory stores.
            let request = NSFetchRequest<NSManagedObject>(entityName: self.entityName)
            try context.fetch(request).forEach(context.delete)
        }
    }

    // MARK: - Private

    private func record(id: UUID, in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: entityName)
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private func read<T>(_ body: @escaping (NSManagedObjectContext) throws -> T) throws -> T {
        let context = stack.newBackgroundContext()
        return try context.performAndWait {
            try Self.mapErrors { try body(context) }
        }
    }

    /// Runs `change` on a background context, saves, then publishes the new list on the main thread.
    private func write(_ change: @escaping (NSManagedObjectContext) throws -> Void) throws {
        let context = stack.newBackgroundContext()
        try context.performAndWait {
            try Self.mapErrors {
                try change(context)
                if context.hasChanges {
                    try context.save()
                }
            }
        }
        publish()
    }

    /// Keeps `RepositoryError`s as they are and turns any Core Data error into `.storageFailure`.
    private static func mapErrors<T>(_ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch let error as RepositoryError {
            throw error
        } catch {
            throw RepositoryError.storageFailure(error.localizedDescription)
        }
    }

    /// Same rule as `InMemoryStore.publish()`: send now if on main, otherwise hop to main.
    /// Reading the list at send time means the last value delivered is always the latest state.
    private func publish() {
        if Thread.isMainThread {
            subject.send((try? all()) ?? subject.value)
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.subject.send((try? self.all()) ?? self.subject.value)
            }
        }
    }
}
