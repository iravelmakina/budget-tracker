import Combine
import UIKit

/// Settings screen (owner: Iryna): a grouped table like the system Settings app.
/// Pull down to reload the exchange rates.
final class SettingsViewController: UIViewController {
    private enum Row {
        case baseCurrency
        case rate(SettingsViewModel.RateRow)
        /// "Loading…" or an error, shown instead of the rate rows.
        case ratesStatus(String)
        case storedData
        case clearData
    }

    /// Built from the view model each time, because the rate rows change.
    private var sections: [(title: String?, footer: String?, rows: [Row])] {
        let rates: (footer: String?, rows: [Row])
        switch viewModel.ratesState {
        case .loading:
            rates = (nil, [.ratesStatus("Loading…")])
        case .loaded(let rateRows, let source):
            rates = ("\(source). Pull down to refresh.", rateRows.map(Row.rate))
        case .failed(let message):
            rates = ("Pull down to try again.", [.ratesStatus(message)])
        }
        return [
            ("General", "Your preferred currency, saved on this device.", [.baseCurrency]),
            ("Exchange rates in \(viewModel.baseCurrencyCode)", rates.footer, rates.rows),
            ("Data", "Deletes every transaction and category on this device.", [.storedData, .clearData])
        ]
    }

    private let viewModel: SettingsViewModel
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let refreshControl = UIRefreshControl()
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: SettingsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Settings"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = tableView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.accessibilityIdentifier = "settings.table"
        refreshControl.addAction(UIAction { [weak self] _ in self?.viewModel.loadRates() }, for: .valueChanged)
        tableView.refreshControl = refreshControl
        bind()
    }

    private func bind() {
        // Any change to the shown values redraws the (tiny) table.
        Publishers.CombineLatest4(viewModel.$baseCurrencyCode, viewModel.$transactionCount, viewModel.$categoryCount, viewModel.$ratesState)
            .sink { [weak self] _ in self?.tableView.reloadData() }
            .store(in: &cancellables)

        viewModel.$isLoadingRates
            .filter { !$0 }
            .sink { [weak self] _ in self?.refreshControl.endRefreshing() }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in self?.showError(message) }
            .store(in: &cancellables)
    }

    private func confirmClearData() {
        let alert = UIAlertController(
            title: "Clear all data?",
            message: viewModel.clearDataConfirmationMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { [weak self] _ in
            self?.viewModel.clearAllData()
        })
        present(alert, animated: true)
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.viewModel.errorShown()
        })
        present(alert, animated: true)
    }
}

extension SettingsViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].rows.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        sections[section].footer
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = UIListContentConfiguration.valueCell()

        // Cells are reused between rows, so every case sets every property it uses (nothing carries over).
        // VoiceOver reads `accessibilityLabel`, then `accessibilityValue`, once each: "Base currency, UAH".
        switch sections[indexPath.section].rows[indexPath.row] {
        case .baseCurrency:
            content.text = "Base currency"
            content.secondaryText = viewModel.baseCurrencyCode
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .default
            cell.accessibilityIdentifier = "settings.baseCurrency"
            cell.accessibilityTraits = .button
        case .rate(let rate):
            content.text = rate.title
            content.secondaryText = rate.value
            cell.accessoryType = .none
            cell.selectionStyle = .none
            cell.accessibilityIdentifier = "settings.rate.\(rate.code)"
            cell.accessibilityTraits = .none
        case .ratesStatus(let text):
            content = UIListContentConfiguration.cell()
            content.text = text
            content.textProperties.color = .secondaryLabel
            cell.accessoryType = .none
            cell.selectionStyle = .none
            cell.accessibilityIdentifier = "settings.ratesStatus"
            cell.accessibilityTraits = .none
        case .storedData:
            content.text = "Stored"
            content.secondaryText = viewModel.storedDataText
            cell.accessoryType = .none
            cell.selectionStyle = .none
            cell.accessibilityIdentifier = "settings.storedData"
            cell.accessibilityTraits = .none // plain row; a .staticText trait would also hide it from UI tests as a cell
        case .clearData:
            content = UIListContentConfiguration.cell()
            content.text = "Clear all data"
            content.textProperties.color = viewModel.canClearData ? .systemRed : .secondaryLabel
            cell.accessoryType = .none
            cell.selectionStyle = viewModel.canClearData ? .default : .none
            cell.accessibilityIdentifier = "settings.clearData"
            cell.accessibilityTraits = viewModel.canClearData ? .button : [.button, .notEnabled]
        }
        cell.contentConfiguration = content
        cell.accessibilityLabel = content.text
        cell.accessibilityValue = content.secondaryText
        return cell
    }
}

extension SettingsViewController: UITableViewDelegate {
    /// Only rows that do something highlight when touched.
    func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch sections[indexPath.section].rows[indexPath.row] {
        case .baseCurrency: return true
        case .rate, .ratesStatus, .storedData: return false
        case .clearData: return viewModel.canClearData
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section].rows[indexPath.row] {
        case .baseCurrency:
            viewModel.baseCurrencyTapped()
        case .clearData where viewModel.canClearData:
            confirmClearData()
        default:
            break
        }
    }
}
