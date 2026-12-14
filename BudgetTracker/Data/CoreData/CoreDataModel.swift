import CoreData

/// The Core Data schema, built in code instead of an `.xcdatamodeld` file:
/// the whole schema is readable in one place, and there is no XML model file to merge-conflict on.
///
/// Records are plain `NSManagedObject`s read and written by key (see `CoreDataMapping.swift`),
/// so no generated subclasses are needed.
enum CoreDataModel {
    enum Entity {
        static let transaction = "TransactionRecord"
        static let category = "CategoryRecord"
    }

    /// One model per process. Loading the same entities from several model instances confuses Core Data.
    static let shared: NSManagedObjectModel = makeModel()

    private static func makeModel() -> NSManagedObjectModel {
        let transaction = NSEntityDescription()
        transaction.name = Entity.transaction
        transaction.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        transaction.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("amount", .decimalAttributeType),        // Decimal, stored exactly
            attribute("currencyCode", .stringAttributeType),
            attribute("type", .stringAttributeType),           // TransactionType.rawValue
            attribute("categoryID", .UUIDAttributeType, optional: true),  // nil = no category
            attribute("date", .dateAttributeType),
            attribute("note", .stringAttributeType)
        ]

        let category = NSEntityDescription()
        category.name = Entity.category
        category.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        category.properties = [
            attribute("id", .UUIDAttributeType),
            attribute("name", .stringAttributeType),
            attribute("iconName", .stringAttributeType),
            attribute("colorHex", .stringAttributeType),
            attribute("monthlyLimit", .decimalAttributeType, optional: true)  // nil = no budget
        ]

        let model = NSManagedObjectModel()
        model.entities = [transaction, category]
        return model
    }

    private static func attribute(_ name: String, _ type: NSAttributeType, optional: Bool = false) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = optional
        return attribute
    }
}
