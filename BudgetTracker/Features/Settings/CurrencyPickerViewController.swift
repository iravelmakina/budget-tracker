import Combine
import UIKit

/// Pick the base currency from a short list; the current one has a checkmark (owner: Iryna).
final class CurrencyPickerViewController: UITableViewController {
    private let viewModel: CurrencyPickerViewModel
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: CurrencyPickerViewModel) {
        self.viewModel = viewModel
        super.init(style: .insetGrouped)
        title = "Base currency"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.accessibilityIdentifier = "currencyPicker.table"

        viewModel.$options
            .sink { [weak self] _ in self?.tableView.reloadData() }
            .store(in: &cancellables)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        viewModel.options.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let option = viewModel.options[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        content.text = option.code
        content.secondaryText = option.name
        cell.contentConfiguration = content
        cell.accessoryType = option.isSelected ? .checkmark : .none
        cell.accessibilityIdentifier = "currency.\(option.code)"
        cell.accessibilityTraits = option.isSelected ? [.button, .selected] : .button
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        viewModel.select(code: viewModel.options[indexPath.row].code)
    }
}
