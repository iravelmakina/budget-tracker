import UIKit

/// Owns the Categories tab's navigation (owner: Kristina).
/// Every Categories screen is created and shown from here, so adding a screen only touches this folder.
///
/// It also keeps the `BudgetAlertMonitor` alive for the whole session, since spending is added on other tabs.
@MainActor
final class CategoriesCoordinator {
    let navigationController: UINavigationController
    private let categoryRepository: CategoryRepository
    private let transactionRepository: TransactionRepository
    private let settingsRepository: SettingsRepository
    private let notifier: BudgetNotificationScheduling
    private(set) var alertMonitor: BudgetAlertMonitor?

    init(
        navigationController: UINavigationController,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        settingsRepository: SettingsRepository,
        notifier: BudgetNotificationScheduling
    ) {
        self.navigationController = navigationController
        self.categoryRepository = categoryRepository
        self.transactionRepository = transactionRepository
        self.settingsRepository = settingsRepository
        self.notifier = notifier
    }

    func start() {
        alertMonitor = BudgetAlertMonitor(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settingsRepository,
            notifier: notifier
        )

        let viewModel = CategoriesViewModel(
            categoryRepository: categoryRepository,
            transactionRepository: transactionRepository,
            settingsRepository: settingsRepository
        )
        // `[weak self]`: the view model stores these closures (see TransactionsCoordinator for the cycle).
        viewModel.onAddCategory = { [weak self] in
            self?.showCategoryForm(editing: nil)
        }
        viewModel.onSelectCategory = { [weak self] id in
            self?.showBudget(categoryID: id)
        }
        viewModel.onEditCategory = { [weak self] id in
            self?.showCategoryForm(editing: id)
        }
        navigationController.viewControllers = [CategoriesViewController(viewModel: viewModel)]
    }

    /// Internal (not private) so unit tests can drive the route.
    func showBudget(categoryID: UUID) {
        let viewModel = CategoryBudgetViewModel(
            categoryID: categoryID,
            categoryRepository: categoryRepository,
            transactionRepository: transactionRepository,
            settingsRepository: settingsRepository,
            notifier: notifier
        )
        let screen = CategoryBudgetViewController(viewModel: viewModel)
        viewModel.onEdit = { [weak self] id in
            self?.showCategoryForm(editing: id)
        }
        // The category is gone: take this screen off the stack, wherever it is.
        viewModel.onClose = { [weak self, weak screen] in
            guard let self, let screen else { return }
            let remaining = self.navigationController.viewControllers.filter { $0 !== screen }
            self.navigationController.setViewControllers(remaining, animated: true)
        }
        navigationController.pushViewController(screen, animated: true)
    }

    /// Presents the form as a sheet: `nil` adds a category, an id edits that one.
    func showCategoryForm(editing categoryID: UUID?) {
        let mode: CategoryFormViewModel.Mode
        if let categoryID {
            guard let category = try? categoryRepository.fetch(id: categoryID) else { return }
            mode = .edit(category)
        } else {
            mode = .add
        }
        let viewModel = CategoryFormViewModel(
            mode: mode,
            categoryRepository: categoryRepository,
            colorOptions: Palette.categoryColors.map {
                CategoryFormViewModel.ColorOption(name: $0.name, hex: $0.hex, alternateHexes: [$0.darkHex])
            }
        )
        let sheet = UINavigationController(rootViewController: CategoryFormViewController(viewModel: viewModel))
        viewModel.onFinish = { [weak sheet] in
            sheet?.dismiss(animated: true)
        }
        navigationController.present(sheet, animated: true)
    }
}
