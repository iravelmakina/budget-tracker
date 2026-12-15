import UIKit

@MainActor
final class AnalyticsCoordinator {
    let navigationController: UINavigationController
    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let settingsRepository: SettingsRepository
    private let exchangeRateService: ExchangeRateService

    init(
        navigationController: UINavigationController,
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        exchangeRateService: ExchangeRateService
    ) {
        self.navigationController = navigationController
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        self.settingsRepository = settingsRepository
        self.exchangeRateService = exchangeRateService
    }

    func start() {
        let viewModel = AnalyticsDashboardViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settingsRepository,
            exchangeRateService: exchangeRateService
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
