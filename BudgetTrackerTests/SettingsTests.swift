import Combine
import XCTest
@testable import BudgetTracker

/// A transaction repository whose `deleteAll` fails, to test the error path of "Clear all data".
private final class FailingDeleteTransactionRepository: TransactionRepository {
    private let wrapped = InMemoryTransactionRepository()
    var changes: AnyPublisher<[Transaction], Never> { wrapped.changes }
    func fetchAll() throws -> [Transaction] { try wrapped.fetchAll() }
    func fetch(id: UUID) throws -> Transaction? { try wrapped.fetch(id: id) }
    func add(_ transaction: Transaction) throws { try wrapped.add(transaction) }
    func update(_ transaction: Transaction) throws { try wrapped.update(transaction) }
    func delete(id: UUID) throws { try wrapped.delete(id: id) }
    func deleteAll() throws { throw RepositoryError.storageFailure("disk full") }
}

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private func makeViewModel(
        transactions: TransactionRepository? = nil,
        settings: SettingsRepository = InMemorySettingsRepository()
    ) -> (SettingsViewModel, InMemoryCategoryRepository) {
        let categories = SeedData.categories()
        let categoryRepository = InMemoryCategoryRepository(seed: categories)
        let transactionRepository = transactions ?? InMemoryTransactionRepository(seed: SeedData.transactions(for: categories))
        let viewModel = SettingsViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settings,
            exchangeRateService: FixedExchangeRateService()
        )
        return (viewModel, categoryRepository)
    }

    func testShowsStoredCountsAndBaseCurrency() {
        let (viewModel, _) = makeViewModel(settings: InMemorySettingsRepository(baseCurrencyCode: "EUR"))

        XCTAssertEqual(viewModel.baseCurrencyCode, "EUR")
        XCTAssertEqual(viewModel.storedDataText, "10 transactions, 5 categories")
        XCTAssertTrue(viewModel.canClearData)
        XCTAssertEqual(viewModel.clearDataConfirmationMessage, "This deletes 10 transactions, 5 categories from this device. It can't be undone.")
    }

    func testBaseCurrencyFollowsTheRepository() {
        let settings = InMemorySettingsRepository()
        let (viewModel, _) = makeViewModel(settings: settings)

        settings.setBaseCurrency("PLN")

        XCTAssertEqual(viewModel.baseCurrencyCode, "PLN")
    }

    func testClearAllDataEmptiesBothRepositories() throws {
        let (viewModel, categories) = makeViewModel()

        viewModel.clearAllData()

        XCTAssertEqual(viewModel.storedDataText, "0 transactions, 0 categories")
        XCTAssertFalse(viewModel.canClearData)
        XCTAssertTrue(try categories.fetchAll().isEmpty)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testClearAllDataFailureShowsErrorAndKeepsCategories() throws {
        let (viewModel, categories) = makeViewModel(transactions: FailingDeleteTransactionRepository())

        viewModel.clearAllData()

        XCTAssertEqual(viewModel.errorMessage, "Couldn't clear data: Storage error: disk full")
        // Transactions are deleted first; when that fails, categories must stay.
        XCTAssertEqual(try categories.fetchAll().count, 5)
        viewModel.errorShown()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testBaseCurrencyTapAsksCoordinatorToNavigate() {
        let (viewModel, _) = makeViewModel()
        var calls = 0
        viewModel.onSelectBaseCurrency = { calls += 1 }

        viewModel.baseCurrencyTapped()

        XCTAssertEqual(calls, 1)
    }

    func testViewModelsAreDeallocated() {
        let settings = InMemorySettingsRepository()
        let transactions = InMemoryTransactionRepository()
        let categories = InMemoryCategoryRepository()
        weak var weakSettings: SettingsViewModel?
        weak var weakPicker: CurrencyPickerViewModel?

        autoreleasepool {
            let settingsViewModel = SettingsViewModel(transactionRepository: transactions, categoryRepository: categories, settingsRepository: settings, exchangeRateService: FixedExchangeRateService())
            let pickerViewModel = CurrencyPickerViewModel(settingsRepository: settings)
            weakSettings = settingsViewModel
            weakPicker = pickerViewModel
        }

        XCTAssertNil(weakSettings)
        XCTAssertNil(weakPicker)
    }
}

@MainActor
final class CurrencyPickerViewModelTests: XCTestCase {
    func testListsSupportedCurrenciesWithCurrentOneSelected() {
        let viewModel = CurrencyPickerViewModel(
            settingsRepository: InMemorySettingsRepository(baseCurrencyCode: "USD"),
            locale: Locale(identifier: "en_US")
        )

        XCTAssertEqual(viewModel.options.map(\.code), ["UAH", "USD", "EUR", "GBP", "PLN"])
        XCTAssertEqual(viewModel.options.filter(\.isSelected).map(\.code), ["USD"])
        XCTAssertEqual(viewModel.options.first { $0.code == "EUR" }?.name, "Euro")
    }

    func testSelectSavesChoiceUpdatesCheckmarkAndFinishes() {
        let settings = InMemorySettingsRepository()
        let viewModel = CurrencyPickerViewModel(settingsRepository: settings)
        var finished = 0
        viewModel.onFinish = { finished += 1 }

        viewModel.select(code: "EUR")

        XCTAssertEqual(settings.baseCurrencyCode, "EUR")
        XCTAssertEqual(viewModel.options.filter(\.isSelected).map(\.code), ["EUR"])
        XCTAssertEqual(finished, 1)
    }
}

final class UserDefaultsSettingsRepositoryTests: XCTestCase {
    private let suiteName = "UserDefaultsSettingsRepositoryTests"
    private var defaults: UserDefaults!
    private var cancellables = Set<AnyCancellable>()

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        cancellables.removeAll()
        super.tearDown()
    }

    func testDefaultsToUAH() {
        XCTAssertEqual(UserDefaultsSettingsRepository(defaults: defaults).baseCurrencyCode, "UAH")
    }

    func testChoiceSurvivesANewInstance() {
        UserDefaultsSettingsRepository(defaults: defaults).setBaseCurrency("GBP")

        // A new instance reads the same storage, as the app does after a relaunch.
        XCTAssertEqual(UserDefaultsSettingsRepository(defaults: defaults).baseCurrencyCode, "GBP")
    }

    func testChangesSendCurrentValueThenEveryChange() {
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        var received: [String] = []
        repository.baseCurrencyChanges.sink { received.append($0) }.store(in: &cancellables)

        repository.setBaseCurrency("EUR")
        repository.setBaseCurrency("USD")

        XCTAssertEqual(received, ["UAH", "EUR", "USD"])
    }

    /// A background write queues its update for main; a newer choice made on main must still win.
    func testNewerChoiceIsNotOverwrittenByAQueuedBackgroundUpdate() {
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        var received: [String] = []
        repository.baseCurrencyChanges.sink { received.append($0) }.store(in: &cancellables)

        // A real background thread (plain `sync` could run on main); main waits, so EUR's send stays queued.
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            repository.setBaseCurrency("EUR")
            group.leave()
        }
        group.wait()
        repository.setBaseCurrency("USD") // sent immediately on main
        let drained = expectation(description: "queued main-thread work ran")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 2)

        XCTAssertEqual(received.last, "USD")
        XCTAssertEqual(repository.baseCurrencyCode, "USD")
    }

    func testInMemoryRepositoryAlsoDeliversOnMain() {
        let repository = InMemorySettingsRepository()
        let delivered = expectation(description: "delivered on main")
        repository.baseCurrencyChanges
            .dropFirst()
            .sink { code in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertEqual(code, "GBP")
                delivered.fulfill()
            }
            .store(in: &cancellables)

        DispatchQueue.global().async { repository.setBaseCurrency("GBP") }

        wait(for: [delivered], timeout: 2)
    }

    func testRepositoryErrorsHaveReadableMessages() {
        XCTAssertEqual(RepositoryError.notFound(UUID()).localizedDescription, "This item no longer exists.")
        XCTAssertEqual(RepositoryError.duplicateID(UUID()).localizedDescription, "This item already exists.")
        XCTAssertEqual(RepositoryError.storageFailure("disk full").localizedDescription, "Storage error: disk full")
    }

    func testChangeFromBackgroundThreadIsDeliveredOnMain() {
        let repository = UserDefaultsSettingsRepository(defaults: defaults)
        let delivered = expectation(description: "delivered on main")
        repository.baseCurrencyChanges
            .dropFirst()
            .sink { code in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertEqual(code, "PLN")
                delivered.fulfill()
            }
            .store(in: &cancellables)

        DispatchQueue.global().async { repository.setBaseCurrency("PLN") }

        wait(for: [delivered], timeout: 2)
    }
}
