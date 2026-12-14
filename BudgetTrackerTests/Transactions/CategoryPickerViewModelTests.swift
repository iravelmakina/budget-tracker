import XCTest
@testable import BudgetTracker

@MainActor
final class CategoryPickerViewModelTests: XCTestCase {
    private let cafes = Category(name: "Cafes", iconName: "cup.and.saucer.fill", colorHex: "#FF9F0A")
    private let salary = Category(name: "Salary", iconName: "banknote.fill", colorHex: "#30D158")

    func testSelectingPassesTheCategoryOrNoneToTheCoordinator() {
        let viewModel = CategoryPickerViewModel(
            categoryRepository: InMemoryCategoryRepository(seed: [cafes, salary]),
            selectedCategoryID: nil
        )
        var selected: [BudgetTracker.Category?] = []
        viewModel.onSelect = { selected.append($0) }

        viewModel.didSelectCategory(at: 1)
        viewModel.didSelectCategory(at: 9)
        viewModel.didSelectNoCategory()

        XCTAssertEqual(selected, [salary, nil])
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
