import CoreData
import XCTest
@testable import BudgetTracker

final class CoreDataOptionalCategoryTests: XCTestCase {
    private var storeURL: URL!

    override func setUp() {
        super.setUp()
        storeURL = FileManager.default.temporaryDirectory.appendingPathComponent("optional-category-\(UUID().uuidString).sqlite")
    }

    override func tearDown() {
        let directory = storeURL.deletingLastPathComponent()
        let name = storeURL.lastPathComponent
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name + suffix))
        }
        super.tearDown()
    }

    private func modelWithRequiredCategory() throws -> NSManagedObjectModel {
        let model = try XCTUnwrap(CoreDataModel.shared.copy() as? NSManagedObjectModel)
        let attribute = try XCTUnwrap(model.entitiesByName[CoreDataModel.Entity.transaction]?.propertiesByName["categoryID"] as? NSAttributeDescription)
        attribute.isOptional = false
        return model
    }

    func testStoreSavedBeforeCategoryBecameOptionalStillOpensWithItsRows() throws {
        let old = Transaction(amount: 42, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: Date(), note: "old")
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: try modelWithRequiredCategory())
        let store = try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: storeURL)
        let context = NSManagedObjectContext(concurrencyType: .privateQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        try context.performAndWait {
            old.write(to: NSEntityDescription.insertNewObject(forEntityName: CoreDataModel.Entity.transaction, into: context))
            try context.save()
        }
        try coordinator.remove(store)

        let repository = CoreDataTransactionRepository(stack: try CoreDataStack(storeURL: storeURL))

        XCTAssertEqual(try repository.fetchAll(), [old])
    }

    func testTransactionWithoutACategoryIsStoredAndReadBack() throws {
        let uncategorised = Transaction(amount: 80, currencyCode: "UAH", type: .expense, categoryID: nil, date: Date())
        try CoreDataTransactionRepository(stack: try CoreDataStack(storeURL: storeURL)).add(uncategorised)

        let reopened = CoreDataTransactionRepository(stack: try CoreDataStack(storeURL: storeURL))

        XCTAssertEqual(try reopened.fetchAll(), [uncategorised])
    }
}
