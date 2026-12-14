import Combine
import UIKit

/// Placeholder transaction list (owner: Kseniia). Shows how a view controller binds to its view model.
final class TransactionsViewController: UIViewController {
    private let viewModel: TransactionsViewModel
    private let placeholderView = PlaceholderView(systemImage: "list.bullet.rectangle", title: "Transactions")
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: TransactionsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Transactions"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = placeholderView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        placeholderView.messageLabel.accessibilityIdentifier = "transactions.summary"

        let addAction = UIAction { [weak self] _ in self?.viewModel.addTapped() }
        let addButton = UIBarButtonItem(systemItem: .add, primaryAction: addAction)
        addButton.accessibilityIdentifier = "transactions.add"
        navigationItem.rightBarButtonItem = addButton

        bind()
    }

    private func bind() {
        // `$summary` is the publisher behind the `@Published` property; it sends the current value first.
        viewModel.$summary
            .sink { [weak self] text in
                self?.placeholderView.messageLabel.text = text
            }
            .store(in: &cancellables)
    }
}
