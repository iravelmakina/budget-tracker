import UIKit

/// Builds each screen: creates its view model with dependencies from `AppContainer`,
/// then the view controller around it. Coordinators ask the factory; features never build each other.
@MainActor
final class ScreenFactory {
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
    }

    func makeTransactionsScreen(onAddTransaction: @escaping () -> Void) -> UIViewController {
        let viewModel = TransactionsViewModel(transactionRepository: container.transactionRepository)
        viewModel.onAddTransaction = onAddTransaction
        return TransactionsViewController(viewModel: viewModel)
    }

    /// Placeholder until the add/edit transaction screen exists (Transactions owner replaces this).
    func makeAddTransactionScreen() -> UIViewController {
        PlaceholderViewController(
            title: "Add transaction",
            systemImage: "plus.circle",
            message: "The add/edit form goes here.",
            accessibilityIdentifier: "addTransaction.placeholder"
        )
    }

    func makeCategoriesScreen() -> UIViewController {
        let viewModel = CategoriesViewModel(categoryRepository: container.categoryRepository)
        return CategoriesViewController(viewModel: viewModel)
    }

    func makeAnalyticsScreen() -> UIViewController {
        let viewModel = AnalyticsViewModel(
            transactionRepository: container.transactionRepository,
            categoryRepository: container.categoryRepository
        )
        return AnalyticsViewController(viewModel: viewModel)
    }

    func makeSettingsScreen(onSelectBaseCurrency: @escaping () -> Void) -> UIViewController {
        let viewModel = SettingsViewModel(
            transactionRepository: container.transactionRepository,
            categoryRepository: container.categoryRepository,
            settingsRepository: container.settingsRepository
        )
        viewModel.onSelectBaseCurrency = onSelectBaseCurrency
        return SettingsViewController(viewModel: viewModel)
    }

    func makeCurrencyPickerScreen(onFinish: @escaping () -> Void) -> UIViewController {
        let viewModel = CurrencyPickerViewModel(settingsRepository: container.settingsRepository)
        viewModel.onFinish = onFinish
        return CurrencyPickerViewController(viewModel: viewModel)
    }
}
