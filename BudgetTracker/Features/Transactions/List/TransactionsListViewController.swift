import Combine
import UIKit

final class TransactionsListViewController: UIViewController {
    private let viewModel: TransactionsListViewModel
    private let haptics: Haptics
    private let rowFormatter: TransactionRowFormatter
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let filterControl = UISegmentedControl()
    private let emptyView = TransactionsEmptyStateView()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private lazy var dataSource = makeDataSource()
    private var sectionsByID: [Date: TransactionSection] = [:]
    private var rowsByID: [UUID: TransactionRow] = [:]
    private var hasShownRows = false
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: TransactionsListViewModel, haptics: Haptics, rowFormatter: TransactionRowFormatter = TransactionRowFormatter()) {
        self.viewModel = viewModel
        self.haptics = haptics
        self.rowFormatter = rowFormatter
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "Transactions", comment: "Transactions list title")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        navigationItem.largeTitleDisplayMode = .always

        let addButton = UIBarButtonItem(systemItem: .add, primaryAction: UIAction { [weak self] _ in
            self?.viewModel.didTapAdd()
        })
        addButton.accessibilityIdentifier = "transactions.add"
        addButton.accessibilityLabel = String(localized: "Add transaction", comment: "Add button")
        navigationItem.rightBarButtonItem = addButton

        configureTableView()
        configureFilter()
        configureOverlays()
        bind()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        let size = header.systemLayoutSizeFitting(
            CGSize(width: tableView.bounds.width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if header.frame.size != size {
            header.frame.size = size
            tableView.tableHeaderView = header
        }
    }

    private func configureTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.accessibilityIdentifier = "transactions.list"
        tableView.delegate = self
        tableView.register(TransactionCell.self, forCellReuseIdentifier: TransactionCell.reuseIdentifier)
        tableView.register(TransactionsSectionHeaderView.self, forHeaderFooterViewReuseIdentifier: TransactionsSectionHeaderView.reuseIdentifier)
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 44
        dataSource.defaultRowAnimation = .fade
        view.addSubview(tableView)
        setContentScrollView(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func configureFilter() {
        for filter in TransactionFilter.allCases {
            filterControl.insertSegment(withTitle: Self.title(for: filter), at: filter.rawValue, animated: false)
        }
        filterControl.selectedSegmentIndex = viewModel.filter.rawValue
        filterControl.accessibilityIdentifier = "transactions.filter"
        filterControl.translatesAutoresizingMaskIntoConstraints = false
        filterControl.addAction(UIAction { [weak self] action in
            guard let control = action.sender as? UISegmentedControl,
                  let filter = TransactionFilter(rawValue: control.selectedSegmentIndex) else { return }
            self?.viewModel.didSelectFilter(filter)
        }, for: .valueChanged)

        let header = UIView()
        header.addSubview(filterControl)
        NSLayoutConstraint.activate([
            filterControl.topAnchor.constraint(equalTo: header.topAnchor, constant: Spacing.small),
            filterControl.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -Spacing.small),
            filterControl.leadingAnchor.constraint(equalTo: header.layoutMarginsGuide.leadingAnchor),
            filterControl.trailingAnchor.constraint(equalTo: header.layoutMarginsGuide.trailingAnchor),
            filterControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 32)
        ])
        tableView.tableHeaderView = header
    }

    private func configureOverlays() {
        emptyView.translatesAutoresizingMaskIntoConstraints = false
        emptyView.isHidden = true
        emptyView.onAction = { [weak self] in
            self?.viewModel.didTapAdd()
        }
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.hidesWhenStopped = true
        view.addSubview(emptyView)
        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            emptyView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 60),
            emptyView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func bind() {
        viewModel.$state
            .sink { [weak self] state in
                self?.render(state)
            }
            .store(in: &cancellables)

        viewModel.$filter
            .sink { [weak self] filter in
                self?.filterControl.selectedSegmentIndex = filter.rawValue
            }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in
                self?.showError(message)
            }
            .store(in: &cancellables)

        viewModel.deleteSucceeded
            .sink { [weak self] in
                self?.haptics.success()
            }
            .store(in: &cancellables)
    }

    private func render(_ state: TransactionsListViewModel.State) {
        switch state {
        case .loading:
            loadingIndicator.startAnimating()
            emptyView.isHidden = true
            apply([])
        case .empty(let kind):
            loadingIndicator.stopAnimating()
            configureEmptyView(for: kind)
            emptyView.isHidden = false
            apply([])
        case .content(let sections):
            loadingIndicator.stopAnimating()
            emptyView.isHidden = true
            apply(sections)
        }
    }

    private func apply(_ sections: [TransactionSection]) {
        let previousRows = rowsByID
        sectionsByID = Dictionary(sections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        rowsByID = Dictionary(sections.flatMap(\.rows).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var snapshot = NSDiffableDataSourceSnapshot<Date, UUID>()
        snapshot.appendSections(sections.map(\.id))
        for section in sections {
            snapshot.appendItems(section.rows.map(\.id), toSection: section.id)
        }
        let changedIDs = rowsByID.compactMap { id, row in
            previousRows[id].flatMap { $0 == row ? nil : id }
        }
        snapshot.reconfigureItems(changedIDs)

        dataSource.apply(snapshot, animatingDifferences: hasShownRows && view.window != nil)
        hasShownRows = hasShownRows || !sections.isEmpty
        refreshVisibleHeaders()
    }

    private func refreshVisibleHeaders() {
        for index in 0..<tableView.numberOfSections {
            guard let header = tableView.headerView(forSection: index) as? TransactionsSectionHeaderView,
                  let id = dataSource.sectionIdentifier(for: index),
                  let section = sectionsByID[id] else { continue }
            header.configure(title: section.title, total: rowFormatter.totalText(for: section))
        }
    }

    private func configureEmptyView(for kind: TransactionsListViewModel.EmptyKind) {
        switch kind {
        case .noTransactions:
            emptyView.configure(
                systemImage: "list.bullet.rectangle",
                title: String(localized: "No transactions yet", comment: "Empty list title"),
                message: String(localized: "Add your first expense or income to see it here.", comment: "Empty list message"),
                showsAction: true
            )
        case .noExpenses:
            emptyView.configure(
                systemImage: "arrow.up.right.circle",
                title: String(localized: "No expenses yet", comment: "Empty filter title"),
                message: String(localized: "Expenses you add will appear here.", comment: "Empty filter message"),
                showsAction: false
            )
        case .noIncome:
            emptyView.configure(
                systemImage: "arrow.down.left.circle",
                title: String(localized: "No income yet", comment: "Empty filter title"),
                message: String(localized: "Income you add will appear here.", comment: "Empty filter message"),
                showsAction: false
            )
        }
    }

    private func showError(_ message: String) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(
            title: String(localized: "Something went wrong", comment: "Error alert title"),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "OK", comment: "Alert button"), style: .default) { [weak self] _ in
            self?.viewModel.didDismissError()
        })
        present(alert, animated: true)
    }

    private func makeDataSource() -> UITableViewDiffableDataSource<Date, UUID> {
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let cell = tableView.dequeueReusableCell(withIdentifier: TransactionCell.reuseIdentifier, for: indexPath)
            if let cell = cell as? TransactionCell, let self, let row = self.rowsByID[id] {
                cell.configure(with: self.rowFormatter.content(for: row))
            }
            return cell
        }
    }

    private static func title(for filter: TransactionFilter) -> String {
        switch filter {
        case .all: return String(localized: "All", comment: "Filter segment")
        case .expenses: return String(localized: "Expenses", comment: "Filter segment")
        case .income: return String(localized: "Income", comment: "Filter segment")
        }
    }
}

extension TransactionsListViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard let id = dataSource.sectionIdentifier(for: section),
              let model = sectionsByID[id],
              let header = tableView.dequeueReusableHeaderFooterView(withIdentifier: TransactionsSectionHeaderView.reuseIdentifier) as? TransactionsSectionHeaderView
        else { return nil }
        header.configure(title: model.title, total: rowFormatter.totalText(for: model))
        return header
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return }
        viewModel.didSelectTransaction(id: id)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(
            style: .destructive,
            title: String(localized: "Delete", comment: "Swipe action")
        ) { [weak self] _, _, completion in
            self?.viewModel.didDelete(id: id)
            completion(true)
        }
        delete.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [delete])
    }
}
