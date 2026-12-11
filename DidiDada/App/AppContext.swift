import Foundation

final class AppContext {
    static let shared = AppContext()

    let cookieStore = CookieStore()
    lazy var client = BiliClient(cookieStore: cookieStore)
    lazy var loginService = LoginService(session: client.session, cookieStore: cookieStore)
    lazy var p1Service = P1Service(client: client)
    lazy var messageService = MessageService(client: client)
    weak var tabBarController: MainTabBarController?

    private init() {}
}
