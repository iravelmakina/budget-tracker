import XCTest
@testable import BudgetTracker

final class AppContainerTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suiteName = "AppContainerTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    func testUITestingLaunchUsesSeededCoreDataInMemory() throws {
        let container = AppContainer.makeDefault(arguments: [AppContainer.uiTestingArgument], environment: [:], defaults: defaults)

        XCTAssertTrue(container.transactionRepository is CoreDataTransactionRepository)
        XCTAssertTrue(container.categoryRepository is CoreDataCategoryRepository)
        XCTAssertEqual(try container.categoryRepository.fetchAll().count, SeedData.categories().count)
        XCTAssertEqual(try container.transactionRepository.fetchAll().count, 10)
        // Test runs never mark the real on-device store as seeded.
        XCTAssertFalse(defaults.bool(forKey: AppContainer.seededDefaultsKey))
    }

    func testEachTestingContainerStartsFromFreshData() throws {
        let first = AppContainer.makeDefault(arguments: [AppContainer.uiTestingArgument], environment: [:], defaults: defaults)
        try first.transactionRepository.deleteAll()

        let second = AppContainer.makeDefault(arguments: [AppContainer.uiTestingArgument], environment: [:], defaults: defaults)

        XCTAssertEqual(try second.transactionRepository.fetchAll().count, 10)
    }

    func testInMemoryFallbackHasSeedData() throws {
        let container = AppContainer.makeInMemory()

        XCTAssertTrue(container.transactionRepository is InMemoryTransactionRepository)
        XCTAssertEqual(try container.transactionRepository.fetchAll().count, 10)
    }
}
