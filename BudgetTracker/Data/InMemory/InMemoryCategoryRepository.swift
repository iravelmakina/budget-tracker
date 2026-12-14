import Combine
import Foundation

/// `CategoryRepository` kept in memory: used for previews, tests and until Core Data lands.
final class InMemoryCategoryRepository: CategoryRepository {
    private let store: InMemoryStore<Category>

    init(seed: [Category] = []) {
        store = InMemoryStore(seed: seed, sortedBy: {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        })
    }

    var changes: AnyPublisher<[Category], Never> { store.changes }

    func fetchAll() throws -> [Category] { store.all() }
    func fetch(id: UUID) throws -> Category? { store.item(id: id) }
    func add(_ category: Category) throws { try store.insert(category) }
    func update(_ category: Category) throws { try store.replace(category) }
    func delete(id: UUID) throws { try store.remove(id: id) }
    func deleteAll() throws { store.removeAll() }
}
