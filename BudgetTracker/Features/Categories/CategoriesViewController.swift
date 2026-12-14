import Combine
import UIKit

/// The category list with each budget's progress this month (owner: Kristina).
/// Tap a row for its budget, swipe or long-press it to edit or delete, "+" to add a category.
final class CategoriesViewController: UIViewController {
    private let viewModel: CategoriesViewModel
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let summaryLabel = UILabel(style: .subheadline, color: Palette.secondaryText)
    private let emptyView = PlaceholderView(systemImage: "square.grid.2x2", title: "No categories")
    private lazy var dataSource = makeDataSource()
    /// The rows being shown. `@Published` sends before the property changes, so cells read this, not `viewModel.rows`.
    private var rowsByID: [UUID: CategoriesViewModel.Row] = [:]
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: CategoriesViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Categories"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = tableView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(CategoryCell.self, forCellReuseIdentifier: CategoryCell.reuseIdentifier)
        tableView.delegate = self
        tableView.dataSource = dataSource
        tableView.accessibilityIdentifier = "categories.table"
        setUpHeader()

        emptyView.messageLabel.text = "Tap + to add your first category."
        emptyView.backgroundColor = .clear

        let addAction = UIAction { [weak self] _ in self?.viewModel.addTapped() }
        let addButton = UIBarButtonItem(systemItem: .add, primaryAction: addAction)
        addButton.accessibilityIdentifier = "categories.add"
        addButton.accessibilityLabel = "Add category"
        navigationItem.rightBarButtonItem = addButton

        bind()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // A new month may have started since the list was built.
        viewModel.refresh()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sizeHeaderToFit()
    }

    private func bind() {
        viewModel.$rows
            .sink { [weak self] rows in self?.apply(rows) }
            .store(in: &cancellables)

        viewModel.$summary
            .sink { [weak self] text in
                self?.summaryLabel.text = text
                self?.view.setNeedsLayout()
            }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in self?.showError(message) }
            .store(in: &cancellables)
    }

    private func makeDataSource() -> UITableViewDiffableDataSource<Int, UUID> {
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let cell = tableView.dequeueReusableCell(withIdentifier: CategoryCell.reuseIdentifier, for: indexPath)
            if let row = self?.rowsByID[id] {
                (cell as? CategoryCell)?.configure(with: row)
            }
            return cell
        }
    }

    private func apply(_ rows: [CategoriesViewModel.Row]) {
        rowsByID = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        var snapshot = NSDiffableDataSourceSnapshot<Int, UUID>()
        snapshot.appendSections([0])
        snapshot.appendItems(rows.map(\.id))
        // Amounts change without the id changing, so every visible row is redrawn too.
        snapshot.reconfigureItems(rows.map(\.id))
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        tableView.backgroundView = rows.isEmpty ? emptyView : nil
    }

    // MARK: Header

    private func setUpHeader() {
        summaryLabel.accessibilityIdentifier = "categories.summary"
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false
        let header = UIView()
        header.addSubview(summaryLabel)
        NSLayoutConstraint.activate([
            summaryLabel.topAnchor.constraint(equalTo: header.topAnchor, constant: Spacing.small),
            summaryLabel.leadingAnchor.constraint(equalTo: header.layoutMarginsGuide.leadingAnchor),
            summaryLabel.trailingAnchor.constraint(equalTo: header.layoutMarginsGuide.trailingAnchor),
            summaryLabel.bottomAnchor.constraint(equalTo: header.bottomAnchor)
        ])
        header.preservesSuperviewLayoutMargins = true
        tableView.tableHeaderView = header
    }

    /// Table header views don't size themselves, so fit it to the label (it grows with Dynamic Type).
    private func sizeHeaderToFit() {
        guard let header = tableView.tableHeaderView else { return }
        let size = header.systemLayoutSizeFitting(
            CGSize(width: tableView.bounds.width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if header.frame.height != size.height {
            header.frame.size.height = size.height
            tableView.tableHeaderView = header
        }
    }

    // MARK: Alerts

    private func confirmDelete(id: UUID) {
        let alert = UIAlertController(
            title: "Delete category?",
            message: viewModel.deleteConfirmationMessage(for: id),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.viewModel.delete(id: id)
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

extension CategoriesViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return }
        viewModel.select(id: id)
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            self?.confirmDelete(id: id)
            done(false) // the row stays until the user confirms
        }
        delete.image = UIImage(systemName: "trash")
        let edit = UIContextualAction(style: .normal, title: "Edit") { [weak self] _, _, done in
            self?.viewModel.edit(id: id)
            done(true)
        }
        edit.image = UIImage(systemName: "pencil")
        edit.backgroundColor = Palette.accent
        let configuration = UISwipeActionsConfiguration(actions: [delete, edit])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            UIMenu(children: [
                UIAction(title: "Edit", image: UIImage(systemName: "pencil")) { _ in self?.viewModel.edit(id: id) },
                UIAction(title: "Delete", image: UIImage(systemName: "trash"), attributes: .destructive) { _ in
                    self?.confirmDelete(id: id)
                }
            ])
        }
    }
}
