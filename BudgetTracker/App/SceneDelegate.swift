import UIKit

/// Creates the window and hands it to `AppCoordinator`. This is where the app is wired together.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    /// Kept strongly here: nothing else owns the coordinator, so without this it would be deallocated right away.
    private var appCoordinator: AppCoordinator?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        let container = AppContainer.makeDefault()
        let coordinator = AppCoordinator(window: window, screenFactory: ScreenFactory(container: container))
        coordinator.start()

        self.window = window
        self.appCoordinator = coordinator
    }
}
