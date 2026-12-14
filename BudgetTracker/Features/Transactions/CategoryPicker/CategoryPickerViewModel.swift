import Combine
import Foundation

@MainActor
final class CategoryPickerViewModel {
    @Published private(set) var categories: [Category] = []
    let selectedCategoryID: UUID?

    var onSelect: ((Category?) -> Void)?

    private var cancellables = Set<AnyCancellable>()

    init(categoryRepository: CategoryRepository, selectedCategoryID: UUID?) {
        self.selectedCategoryID = selectedCategoryID
        categoryRepository.changes
            .sink { [weak self] categories in
                self?.categories = categories
            }
            .store(in: &cancellables)
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    func didSelectNoCategory() {
        onSelect?(nil)
    }

    func didSelectCategory(at index: Int) {
        guard categories.indices.contains(index) else { return }
        onSelect?(categories[index])
    }
}
