import UIKit

/// Owns the Analytics tab's navigation (owner: Kiril).
/// Every Analytics screen is created and shown from here, so adding a screen only touches this folder.
@MainActor
final class AnalyticsCoordinator {
    let navigationController: UINavigationController
    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository

    init(
        navigationController: UINavigationController,
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository
    ) {
        self.navigationController = navigationController
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
    }

    func start() {
        let viewModel = AnalyticsViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository
        )
        navigationController.viewControllers = [AnalyticsViewController(viewModel: viewModel)]
    }
}
