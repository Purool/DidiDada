import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let tabBar = MainTabBarController()
        window.rootViewController = tabBar
        self.window = window
        ThemeManager.shared.attach(window: window)
        window.makeKeyAndVisible()
        AppRouter.shared.tabBarController = tabBar
        AppContext.shared.tabBarController = tabBar
    }
}
