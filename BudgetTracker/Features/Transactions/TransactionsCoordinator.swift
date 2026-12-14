import UIKit

/// Owns the Transactions tab's navigation (owner: Kseniia).
/// Every Transactions screen is created and shown from here, so adding a screen only touches this folder.
@MainActor
final class TransactionsCoordinator {
    let navigationController: UINavigationController
    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let settingsRepository: SettingsRepository

    init(
        navigationController: UINavigationController,
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository
    ) {
        self.navigationController = navigationController
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        self.settingsRepository = settingsRepository
    }

    func start() {
        let viewModel = TransactionsViewModel(transactionRepository: transactionRepository)
        // The view model stores this closure and this coordinator owns the navigation stack that owns the
        // view model, so a strong `self` would be a retain cycle.
        viewModel.onAddTransaction = { [weak self] in
            self?.showAddTransaction()
        }
        navigationController.viewControllers = [TransactionsViewController(viewModel: viewModel)]
    }

    /// Placeholder until the add/edit transaction screen exists (Kseniia replaces this).
    /// Internal (not private) so unit tests can drive the route.
    func showAddTransaction() {
        let screen = PlaceholderViewController(
            title: "Add transaction",
            systemImage: "plus.circle",
            message: "The add/edit form goes here.",
            accessibilityIdentifier: "addTransaction.placeholder"
        )
        navigationController.pushViewController(screen, animated: true)
    }
}
