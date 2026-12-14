import Combine
import UIKit

/// Placeholder dashboard (owner: Kiril).
final class AnalyticsViewController: UIViewController {
    private let viewModel: AnalyticsViewModel
    private let placeholderView = PlaceholderView(systemImage: "chart.pie", title: "Analytics")
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: AnalyticsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = "Analytics"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = placeholderView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        placeholderView.messageLabel.accessibilityIdentifier = "analytics.summary"

        viewModel.$summary
            .sink { [weak self] text in
                self?.placeholderView.messageLabel.text = text
            }
            .store(in: &cancellables)
    }
}
