import UIKit
import Kingfisher

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        AppContext.shared.client.ensureBuvid()
        let cache = ImageCache.default
        cache.memoryStorage.config.totalCostLimit = 80 * 1024 * 1024
        cache.memoryStorage.config.countLimit = 120
        cache.diskStorage.config.sizeLimit = 256 * 1024 * 1024
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}
