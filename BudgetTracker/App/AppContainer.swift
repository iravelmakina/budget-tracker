import Foundation

/// Dependency-injection container: builds each shared dependency once and hands it out.
/// It is created in `SceneDelegate` and passed down, never reached through a global (no singletons).
///
/// To switch storage (in-memory → Core Data), change only `makeDefault()`; features see the protocols.
final class AppContainer {
    let transactionRepository: TransactionRepository
    let categoryRepository: CategoryRepository

    init(transactionRepository: TransactionRepository, categoryRepository: CategoryRepository) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
    }

    /// The container the running app uses. Phase 0: in-memory repositories with seed data.
    static func makeDefault() -> AppContainer {
        let categories = SeedData.categories()
        return AppContainer(
            transactionRepository: InMemoryTransactionRepository(seed: SeedData.transactions(for: categories)),
            categoryRepository: InMemoryCategoryRepository(seed: categories)
        )
    }
}
