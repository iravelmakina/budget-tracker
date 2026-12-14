import Combine
import UIKit

/// Placeholder category list (owner: gangstapie).
final class CategoriesViewController: UIViewController {
    private let viewModel: CategoriesViewModel
    private let placeholderView = PlaceholderView(systemImage: "square.grid.2x2", title: "Categories")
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
        view = placeholderView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        placeholderView.messageLabel.accessibilityIdentifier = "categories.summary"

        viewModel.$summary
            .sink { [weak self] text in
                self?.placeholderView.messageLabel.text = text
            }
            .store(in: &cancellables)
    }
}
