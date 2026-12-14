import Combine
import Foundation

/// Placeholder view model for categories and budgets (owner: gangstapie).
@MainActor
final class CategoriesViewModel {
    @Published private(set) var summary = ""

    private let categoryRepository: CategoryRepository
    private var cancellables = Set<AnyCancellable>()

    init(categoryRepository: CategoryRepository) {
        self.categoryRepository = categoryRepository

        categoryRepository.changes
            .map { categories in
                let withBudget = categories.filter { $0.monthlyLimit != nil }.count
                return "\(categories.count) categories, \(withBudget) with a monthly budget"
            }
            .sink { [weak self] text in
                self?.summary = text
            }
            .store(in: &cancellables)
    }
}
