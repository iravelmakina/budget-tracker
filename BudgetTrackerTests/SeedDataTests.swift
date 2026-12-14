import XCTest
@testable import BudgetTracker

final class SeedDataTests: XCTestCase {
    func testEverySeedTransactionPointsToASeedCategory() {
        let categories = SeedData.categories()
        let categoryIDs = Set(categories.map(\.id))
        let transactions = SeedData.transactions(for: categories)

        XCTAssertFalse(transactions.isEmpty)
        XCTAssertTrue(transactions.allSatisfy { categoryIDs.contains($0.categoryID) })
        XCTAssertTrue(transactions.allSatisfy { $0.amount > 0 })
    }

    func testDecimalAmountsStayExact() {
        let categories = SeedData.categories()
        let transactions = SeedData.transactions(for: categories)

        XCTAssertTrue(transactions.contains { $0.amount == Decimal(string: "1250.50") })
    }
}
