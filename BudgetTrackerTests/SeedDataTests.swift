import XCTest
@testable import BudgetTracker

final class SeedDataTests: XCTestCase {
    func testEverySeedTransactionPointsToASeedCategory() {
        let categories = SeedData.categories()
        let categoryIDs = Set(categories.map(\.id))
        let transactions = SeedData.transactions(for: categories)

        XCTAssertFalse(transactions.isEmpty)
        XCTAssertTrue(transactions.allSatisfy { $0.categoryID.map(categoryIDs.contains) == true })
        XCTAssertTrue(transactions.allSatisfy { $0.amount > 0 })
    }

    func testDecimalAmountsStayExact() {
        let categories = SeedData.categories()
        let transactions = SeedData.transactions(for: categories)

        // 830.20 has no exact Double representation, so writing the seed amount as a Double literal
        // (instead of a string) would make this fail. 1250.50 alone would not catch that.
        XCTAssertTrue(transactions.contains { $0.amount == Decimal(string: "830.20") })
        XCTAssertTrue(transactions.contains { $0.amount == Decimal(string: "1250.50") })
    }
}
