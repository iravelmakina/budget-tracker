import Combine
import Foundation

/// A thread-safe, in-memory table of items keyed by id, shared by both in-memory repositories.
///
/// - `NSLock` guards `items`, so writes from any thread are safe (like `sync.Mutex` in Go).
/// - `CurrentValueSubject` holds the latest sorted list and replays it to every new subscriber.
/// - After every write, subscribers receive the new list on the main thread (see `publish()`).
///   The current value sent on subscribe arrives on the subscribing thread, so subscribe from main.
final class InMemoryStore<Item: Identifiable> where Item.ID == UUID {
    private var items: [UUID: Item]
    private let lock = NSLock()
    private let areInIncreasingOrder: (Item, Item) -> Bool
    private let subject: CurrentValueSubject<[Item], Never>

    init(seed: [Item], sortedBy areInIncreasingOrder: @escaping (Item, Item) -> Bool) {
        self.items = Dictionary(seed.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        self.areInIncreasingOrder = areInIncreasingOrder
        self.subject = CurrentValueSubject(items.values.sorted(by: areInIncreasingOrder))
    }

    var changes: AnyPublisher<[Item], Never> {
        subject.eraseToAnyPublisher()
    }

    func all() -> [Item] {
        lock.withLock { items.values.sorted(by: areInIncreasingOrder) }
    }

    func item(id: UUID) -> Item? {
        lock.withLock { items[id] }
    }

    func insert(_ item: Item) throws {
        try lock.withLock {
            guard items[item.id] == nil else { throw RepositoryError.duplicateID(item.id) }
            items[item.id] = item
        }
        publish()
    }

    func replace(_ item: Item) throws {
        try lock.withLock {
            guard items[item.id] != nil else { throw RepositoryError.notFound(item.id) }
            items[item.id] = item
        }
        publish()
    }

    func remove(id: UUID) throws {
        try lock.withLock {
            guard items.removeValue(forKey: id) != nil else { throw RepositoryError.notFound(id) }
        }
        publish()
    }

    func removeAll() {
        lock.withLock { items.removeAll() }
        publish()
    }

    /// Sends the current list on the main thread.
    /// On main we send immediately, so a write is visible to subscribers before the call returns.
    /// From a background thread we hop to main; reading `all()` at send time (not a captured copy)
    /// means the last value delivered is always the latest state, even if writes race.
    private func publish() {
        if Thread.isMainThread {
            subject.send(all())
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.subject.send(self.all())
            }
        }
    }
}
