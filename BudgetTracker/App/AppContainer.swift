import Foundation

/// Dependency-injection container: builds each shared dependency once and hands it out.
/// It is created in `SceneDelegate` and passed down, never reached through a global (no singletons).
///
/// Storage is chosen here and only here; features see the repository protocols from `Core`.
final class AppContainer {
    /// Pass this launch argument (UI tests do) to start from a fresh in-memory store with seed data.
    static let uiTestingArgument = "-uiTesting"
    /// Set once the demo data has been written to the on-device store, so it isn't added again after "Clear all data".
    static let seededDefaultsKey = "didSeedDemoData"

    let transactionRepository: TransactionRepository
    let categoryRepository: CategoryRepository
    let settingsRepository: SettingsRepository
    let exchangeRateService: ExchangeRateService
    /// Budget alerts at 80% / 100%. The real one only on device: under tests a permission prompt would block the UI.
    let budgetNotifier: BudgetNotificationScheduling

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository = InMemorySettingsRepository(),
        exchangeRateService: ExchangeRateService = FixedExchangeRateService(),
        budgetNotifier: BudgetNotificationScheduling = NoBudgetNotifications()
    ) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        self.settingsRepository = settingsRepository
        self.exchangeRateService = exchangeRateService
        self.budgetNotifier = budgetNotifier
    }

    /// The container the running app uses: Core Data.
    /// - On a device or simulator: an SQLite store in Application Support, seeded with demo data on first launch.
    /// - Under UI tests (`-uiTesting`) or unit tests: an in-memory store, seeded every time, so runs don't affect each other.
    /// Settings: UserDefaults on device, in memory under tests (a test picking EUR must not change the real setting).
    /// Exchange rates: the NBU API on device; fixed rates under tests, so no test depends on the network.
    static func makeDefault(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        defaults: UserDefaults = .standard
    ) -> AppContainer {
        let isTesting = arguments.contains(uiTestingArgument) || environment["XCTestConfigurationFilePath"] != nil

        do {
            let stack = try CoreDataStack(storeURL: isTesting ? nil : CoreDataStack.defaultStoreURL())
            let container = AppContainer(
                transactionRepository: CoreDataTransactionRepository(stack: stack),
                categoryRepository: CoreDataCategoryRepository(stack: stack),
                settingsRepository: isTesting ? InMemorySettingsRepository() : UserDefaultsSettingsRepository(defaults: defaults),
                exchangeRateService: isTesting ? FixedExchangeRateService() : NBUExchangeRateService(defaults: defaults),
                budgetNotifier: isTesting ? NoBudgetNotifications() : UserNotificationBudgetScheduler.live()
            )
            if isTesting {
                try container.seedDemoData()
            } else if !defaults.bool(forKey: seededDefaultsKey) {
                try container.seedDemoData()
                defaults.set(true, forKey: seededDefaultsKey)
            }
            return container
        } catch {
            // The store could not be opened. Keep the app usable with in-memory data instead of crashing.
            assertionFailure("Core Data store failed to load: \(error)")
            return makeInMemory()
        }
    }

    /// In-memory repositories with demo data. Used as a fallback and handy for previews.
    static func makeInMemory() -> AppContainer {
        let categories = SeedData.categories()
        return AppContainer(
            transactionRepository: InMemoryTransactionRepository(seed: SeedData.transactions(for: categories)),
            categoryRepository: InMemoryCategoryRepository(seed: categories)
        )
    }

    /// Adds the demo categories and transactions through the repositories.
    func seedDemoData() throws {
        let categories = SeedData.categories()
        for category in categories {
            try categoryRepository.add(category)
        }
        for transaction in SeedData.transactions(for: categories) {
            try transactionRepository.add(transaction)
        }
    }
}
