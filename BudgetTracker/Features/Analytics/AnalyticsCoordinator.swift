import UIKit

@MainActor
final class AnalyticsCoordinator {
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
        let viewModel = AnalyticsDashboardViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settingsRepository
        )
        viewModel.onShowTrends = { [weak self, weak viewModel] in
            guard let self, let viewModel else { return }
            self.showTrends(viewModel: viewModel)
        }
        navigationController.viewControllers = [AnalyticsViewController(viewModel: viewModel)]
    }

    func showTrends(viewModel: AnalyticsDashboardViewModel) {
        navigationController.pushViewController(AnalyticsTrendsViewController(viewModel: viewModel), animated: true)
    }
}
