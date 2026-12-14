import Combine
import CoreData

/// `CategoryRepository` stored with Core Data. Same contract as `InMemoryCategoryRepository`.
final class CoreDataCategoryRepository: CategoryRepository {
    private let store: CoreDataStore<Category>

    init(stack: CoreDataStack) {
        store = CoreDataStore(
            stack: stack,
            entityName: CoreDataModel.Entity.category,
            sortDescriptors: [
                NSSortDescriptor(key: "name", ascending: true, selector: #selector(NSString.localizedCaseInsensitiveCompare(_:)))
            ],
            makeItem: { Category(record: $0) },
            writeItem: { category, record in category.write(to: record) }
        )
    }

    var changes: AnyPublisher<[Category], Never> { store.changes }

    func fetchAll() throws -> [Category] { try store.all() }
    func fetch(id: UUID) throws -> Category? { try store.item(id: id) }
    func add(_ category: Category) throws { try store.insert(category) }
    func update(_ category: Category) throws { try store.replace(category) }
    func delete(id: UUID) throws { try store.remove(id: id) }
    func deleteAll() throws { try store.removeAll() }
}
