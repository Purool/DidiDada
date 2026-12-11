import Foundation

final class AppContext {
    static let shared = AppContext()

    let cookieStore = CookieStore()
    lazy var client = BiliClient(cookieStore: cookieStore)
    lazy var loginService = LoginService(session: client.session, cookieStore: cookieStore)
    weak var tabBarController: MainTabBarController?

    private init() {}
}
