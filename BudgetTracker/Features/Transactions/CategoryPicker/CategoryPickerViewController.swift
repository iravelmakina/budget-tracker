import Combine
import UIKit

final class CategoryPickerViewController: UIViewController {
    private let viewModel: CategoryPickerViewModel
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var categories: [Category] = []
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: CategoryPickerViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "Category", comment: "Category picker title")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    override func loadView() {
        view = tableView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")

        viewModel.$categories
            .sink { [weak self] categories in
                guard let self else { return }
                self.categories = categories
                self.tableView.reloadData()
            }
            .store(in: &cancellables)
    }
}

extension CategoryPickerViewController: UITableViewDataSource {
    private static let noCategorySection = 0

    func numberOfSections(in tableView: UITableView) -> Int {
        categories.isEmpty ? 1 : 2
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == Self.noCategorySection ? 1 : categories.count
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard section == Self.noCategorySection, categories.isEmpty else { return nil }
        return String(localized: "No categories yet. Add one in the Categories tab.", comment: "Category picker empty state")
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = UIListContentConfiguration.cell()
        let isSelected: Bool
        if indexPath.section == Self.noCategorySection {
            isSelected = viewModel.selectedCategoryID == nil
            content.text = String(localized: "No Category", comment: "Category picker option")
            content.image = UIImage(systemName: "circle.slash")
            content.imageProperties.tintColor = .systemGray
            cell.accessibilityIdentifier = "categoryPicker.none"
        } else {
            let category = categories[indexPath.row]
            isSelected = category.id == viewModel.selectedCategoryID
            content.text = category.name
            content.image = UIImage(systemName: category.iconName)
            content.imageProperties.tintColor = UIColor(hex: category.colorHex) ?? .systemGray
            cell.accessibilityIdentifier = "categoryPicker.\(category.name)"
        }
        cell.contentConfiguration = content
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.accessibilityTraits = isSelected ? [.button, .selected] : .button
        return cell
    }
}

extension CategoryPickerViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == Self.noCategorySection {
            viewModel.didSelectNoCategory()
        } else {
            viewModel.didSelectCategory(at: indexPath.row)
        }
    }
}
