import XCTest
@testable import BudgetTracker

final class InMemoryCategoryRepositoryTests: XCTestCase {
    func testFetchAllIsSortedByNameIgnoringCase() throws {
        let repository = InMemoryCategoryRepository(seed: [
            Category(name: "transport", iconName: "bus.fill", colorHex: "#0A84FF"),
            Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A"),
            Category(name: "Groceries", iconName: "cart.fill", colorHex: "#34C759")
        ])

        XCTAssertEqual(try repository.fetchAll().map(\.name), ["Cafes", "Groceries", "transport"])
    }

    func testCRUDRoundTrip() throws {
        let repository = InMemoryCategoryRepository()
        var category = Category(name: "Books", iconName: "book.fill", colorHex: "#FF375F")

        try repository.add(category)
        category.monthlyLimit = 500
        try repository.update(category)

        XCTAssertEqual(try repository.fetch(id: category.id)?.monthlyLimit, 500)

        try repository.delete(id: category.id)
        XCTAssertTrue(try repository.fetchAll().isEmpty)
    }

    func testUnknownIDThrowsNotFound() {
        let category = Category(name: "Books", iconName: "book.fill", colorHex: "#FF375F")
        let repository = InMemoryCategoryRepository()

        XCTAssertThrowsError(try repository.update(category)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(category.id))
        }
        XCTAssertThrowsError(try repository.delete(id: category.id)) { error in
            XCTAssertEqual(error as? RepositoryError, .notFound(category.id))
        }
    }

    func testDeleteAllEmptiesTheStore() throws {
        let repository = InMemoryCategoryRepository(seed: SeedData.categories())

        try repository.deleteAll()

        XCTAssertTrue(try repository.fetchAll().isEmpty)
    }
}
