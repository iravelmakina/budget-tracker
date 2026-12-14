import CoreData

// Converts between the Core models (plain structs) and Core Data records.
// Features never see `NSManagedObject`; only this Data layer does.

extension Transaction {
    /// Returns `nil` if the record is incomplete (should not happen; such records are skipped).
    init?(record: NSManagedObject) {
        guard
            let id = record.value(forKey: "id") as? UUID,
            let amount = record.value(forKey: "amount") as? NSDecimalNumber,
            let currencyCode = record.value(forKey: "currencyCode") as? String,
            let typeRaw = record.value(forKey: "type") as? String,
            let type = TransactionType(rawValue: typeRaw),
            let categoryID = record.value(forKey: "categoryID") as? UUID,
            let date = record.value(forKey: "date") as? Date
        else { return nil }

        self.init(
            id: id,
            amount: amount.decimalValue,
            currencyCode: currencyCode,
            type: type,
            categoryID: categoryID,
            date: date,
            note: record.value(forKey: "note") as? String ?? ""
        )
    }

    func write(to record: NSManagedObject) {
        record.setValue(id, forKey: "id")
        record.setValue(NSDecimalNumber(decimal: amount), forKey: "amount")
        record.setValue(currencyCode, forKey: "currencyCode")
        record.setValue(type.rawValue, forKey: "type")
        record.setValue(categoryID, forKey: "categoryID")
        record.setValue(date, forKey: "date")
        record.setValue(note, forKey: "note")
    }
}

extension Category {
    init?(record: NSManagedObject) {
        guard
            let id = record.value(forKey: "id") as? UUID,
            let name = record.value(forKey: "name") as? String,
            let iconName = record.value(forKey: "iconName") as? String,
            let colorHex = record.value(forKey: "colorHex") as? String
        else { return nil }

        self.init(
            id: id,
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            monthlyLimit: (record.value(forKey: "monthlyLimit") as? NSDecimalNumber)?.decimalValue
        )
    }

    func write(to record: NSManagedObject) {
        record.setValue(id, forKey: "id")
        record.setValue(name, forKey: "name")
        record.setValue(iconName, forKey: "iconName")
        record.setValue(colorHex, forKey: "colorHex")
        record.setValue(monthlyLimit.map { NSDecimalNumber(decimal: $0) }, forKey: "monthlyLimit")
    }
}
