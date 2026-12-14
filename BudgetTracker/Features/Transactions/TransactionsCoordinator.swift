import UIKit

@MainActor
final class TransactionsCoordinator {
    let navigationController: UINavigationController
    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let settingsRepository: SettingsRepository
    private let dateProvider: DateProvider
    private let haptics: Haptics

    init(
        navigationController: UINavigationController,
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        dateProvider: DateProvider = SystemDateProvider(),
        haptics: Haptics? = nil
    ) {
        self.navigationController = navigationController
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        self.settingsRepository = settingsRepository
        self.dateProvider = dateProvider
        self.haptics = haptics ?? SystemHaptics()
    }

    func start() {
        let viewModel = TransactionsListViewModel(
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            grouper: TransactionGrouper(dateProvider: dateProvider)
        )
        viewModel.onAddTransaction = { [weak self] in
            self?.showAddTransaction()
        }
        viewModel.onEditTransaction = { [weak self] transaction in
            self?.showEditTransaction(transaction)
        }
        navigationController.viewControllers = [TransactionsListViewController(viewModel: viewModel, haptics: haptics)]
    }

    func showAddTransaction() {
        showForm(.add)
    }

    func showEditTransaction(_ transaction: Transaction) {
        showForm(.edit(transaction))
    }

    private func showForm(_ mode: TransactionFormViewModel.Mode) {
        let viewModel = TransactionFormViewModel(
            mode: mode,
            transactionRepository: transactionRepository,
            categoryRepository: categoryRepository,
            settingsRepository: settingsRepository,
            dateProvider: dateProvider
        )
        let formViewController = TransactionFormViewController(viewModel: viewModel)
        let formNavigation = UINavigationController(rootViewController: formViewController)

        viewModel.onFinish = { [weak self, weak formNavigation] result in
            self?.finishForm(formNavigation, result: result)
        }
        viewModel.onSelectCategory = { [weak self, weak viewModel, weak formNavigation] current in
            guard let viewModel, let formNavigation else { return }
            self?.showCategoryPicker(in: formNavigation, selected: current, form: viewModel)
        }

        formNavigation.presentationController?.delegate = formViewController
        navigationController.present(formNavigation, animated: true)
    }

    private func showCategoryPicker(in formNavigation: UINavigationController, selected: Category?, form: TransactionFormViewModel) {
        let viewModel = CategoryPickerViewModel(categoryRepository: categoryRepository, selectedCategoryID: selected?.id)
        viewModel.onSelect = { [weak form, weak formNavigation] category in
            form?.didSelectCategory(category)
            formNavigation?.popViewController(animated: true)
        }
        formNavigation.pushViewController(CategoryPickerViewController(viewModel: viewModel), animated: true)
    }

    private func finishForm(_ formNavigation: UINavigationController?, result: TransactionFormResult) {
        if result != .cancelled {
            haptics.success()
        }
        formNavigation?.dismiss(animated: true)
    }
}
