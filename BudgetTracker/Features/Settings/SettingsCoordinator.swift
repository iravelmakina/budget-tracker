import UIKit

/// Owns the Settings tab's navigation (owner: Iryna): the settings list and the currency picker.
@MainActor
final class SettingsCoordinator {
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
        let viewModel = SettingsViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settingsRepository,
            exchangeRateService: exchangeRateService
        )
        // `[weak self]`: the view model stores this closure (see TransactionsCoordinator for the cycle).
        viewModel.onSelectBaseCurrency = { [weak self] in
            self?.showCurrencyPicker()
        }
        navigationController.viewControllers = [SettingsViewController(viewModel: viewModel)]
    }

    /// Internal (not private) so unit tests can drive the route.
    func showCurrencyPicker() {
        let viewModel = CurrencyPickerViewModel(settingsRepository: settingsRepository)
        // After a choice, go back to Settings.
        viewModel.onFinish = { [weak self] in
            self?.navigationController.popViewController(animated: true)
        }
        navigationController.pushViewController(CurrencyPickerViewController(viewModel: viewModel), animated: true)
    }
}
