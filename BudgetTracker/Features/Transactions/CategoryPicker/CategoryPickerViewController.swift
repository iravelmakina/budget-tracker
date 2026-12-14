import Combine
import UIKit

final class CategoryPickerViewController: UIViewController {
    private let viewModel: CategoryPickerViewModel
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyLabel = UILabel()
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
        tableView.accessibilityIdentifier = "categoryPicker.table"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")

        emptyLabel.text = String(localized: "No categories yet. Add one in the Categories tab.", comment: "Category picker empty state")
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.accessibilityIdentifier = "categoryPicker.empty"

        viewModel.$categories
            .sink { [weak self] categories in
                guard let self else { return }
                self.categories = categories
                self.tableView.backgroundView = categories.isEmpty ? self.emptyLabel : nil
                self.tableView.reloadData()
            }
            .store(in: &cancellables)
    }
}

extension CategoryPickerViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        categories.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let category = categories[indexPath.row]
        let isSelected = category.id == viewModel.selectedCategoryID
        var content = UIListContentConfiguration.cell()
        content.text = category.name
        content.image = UIImage(systemName: category.iconName)
        content.imageProperties.tintColor = UIColor(hex: category.colorHex) ?? .systemGray
        cell.contentConfiguration = content
        cell.accessoryType = isSelected ? .checkmark : .none
        cell.accessibilityTraits = isSelected ? [.button, .selected] : .button
        cell.accessibilityIdentifier = "categoryPicker.\(category.name)"
        return cell
    }
}

extension CategoryPickerViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        viewModel.didSelectCategory(at: indexPath.row)
    }
}
