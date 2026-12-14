import Combine
import UIKit

/// Placeholder settings screen (owner: Iryna).
final class SettingsViewController: UIViewController {
    private let viewModel: SettingsViewModel
    private let placeholderView = PlaceholderView(systemImage: "gearshape", title: "Settings")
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
        view = placeholderView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        placeholderView.messageLabel.accessibilityIdentifier = "settings.summary"

        viewModel.$summary
            .sink { [weak self] text in
                self?.placeholderView.messageLabel.text = text
            }
            .store(in: &cancellables)
    }
}
