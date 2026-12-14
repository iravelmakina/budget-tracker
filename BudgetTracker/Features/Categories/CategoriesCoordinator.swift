import UIKit

/// Owns the Categories tab's navigation (owner: Kristina).
/// Every Categories screen is created and shown from here, so adding a screen only touches this folder.
@MainActor
final class CategoriesCoordinator {
    let navigationController: UINavigationController
    private let categoryRepository: CategoryRepository

    init(navigationController: UINavigationController, categoryRepository: CategoryRepository) {
        self.navigationController = navigationController
        self.categoryRepository = categoryRepository
    }

    func start() {
        let viewModel = CategoriesViewModel(categoryRepository: categoryRepository)
        navigationController.viewControllers = [CategoriesViewController(viewModel: viewModel)]
    }
}
