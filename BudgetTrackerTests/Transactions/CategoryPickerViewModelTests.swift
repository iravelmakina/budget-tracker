import XCTest
@testable import BudgetTracker

@MainActor
final class CategoryPickerViewModelTests: XCTestCase {
    private let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
    private let salary = Category(name: "Salary", iconName: "banknote.fill", colorHex: "#30D158")

    func testListsAllCategoriesAndMarksTheSelectedOne() {
        let viewModel = CategoryPickerViewModel(
            categoryRepository: InMemoryCategoryRepository(seed: [salary, cafes]),
            selectedCategoryID: salary.id
        )

        XCTAssertEqual(viewModel.categories, [cafes, salary])
        XCTAssertFalse(viewModel.isSelected(at: 0))
        XCTAssertTrue(viewModel.isSelected(at: 1))
        XCTAssertFalse(viewModel.isSelected(at: 5))
    }

    func testSelectingPassesTheCategoryToTheCoordinator() {
        let viewModel = CategoryPickerViewModel(
            categoryRepository: InMemoryCategoryRepository(seed: [cafes, salary]),
            selectedCategoryID: nil
        )
        var selected: [BudgetTracker.Category] = []
        viewModel.onSelect = { selected.append($0) }

        viewModel.didSelectCategory(at: 1)
        viewModel.didSelectCategory(at: 9)

        XCTAssertEqual(selected, [salary])
    }

    func testFollowsRepositoryChanges() throws {
        let repository = InMemoryCategoryRepository()
        let viewModel = CategoryPickerViewModel(categoryRepository: repository, selectedCategoryID: nil)
        XCTAssertTrue(viewModel.categories.isEmpty)

        try repository.add(cafes)

        XCTAssertEqual(viewModel.categories, [cafes])
    }

    func testDeallocates() {
        let repository = InMemoryCategoryRepository(seed: [cafes])
        weak var weakViewModel: CategoryPickerViewModel?

        autoreleasepool {
            let viewModel = CategoryPickerViewModel(categoryRepository: repository, selectedCategoryID: nil)
            viewModel.onSelect = { _ in }
            weakViewModel = viewModel
        }

        XCTAssertNil(weakViewModel)
    }
}
