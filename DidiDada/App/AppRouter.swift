import UIKit
import SnapKit

enum Route {
    case video(bvid: String)
    case user(mid: Int64)
    case comments(oid: String, type: Int)
    case settings
    case favorites
    case history
    case watchLater
    case followings(mid: Int64)
    case followers(mid: Int64)
    case article(cvid: Int64)
    case search(scope: SearchType)
    case messages
    case live(roomID: Int)
    case bangumi(seasonID: Int64)
}

final class AppRouter {
    static let shared = AppRouter()

    weak var tabBarController: UITabBarController?

    private init() {}

    func push(_ route: Route) {
        guard let navigation = tabBarController?.selectedViewController as? UINavigationController else { return }
        let viewController = makeViewController(for: route)
        viewController.hidesBottomBarWhenPushed = true
        navigation.pushViewController(viewController, animated: true)
    }

    func presentLogin(from viewController: UIViewController? = nil) {
        let presenter = viewController ?? AppRouter.topViewController
        guard let presenter else { return }
        let login = LoginViewController()
        let navigation = UINavigationController(rootViewController: login)
        navigation.modalPresentationStyle = .pageSheet
        presenter.present(navigation, animated: true)
    }

    func makeViewController(for route: Route) -> UIViewController {
        switch route {
        case .video(let bvid):
            return VideoDetailViewController(bvid: bvid)
        case .user(let mid):
            return UserViewController(mid: mid)
        case .comments(let oid, let type):
            return CommentsViewController(oid: oid, type: type)
        case .settings:
            return SettingsViewController()
        case .favorites:
            return FavoriteFoldersViewController()
        case .history:
            return P1VideoListViewController(mode: .history)
        case .watchLater:
            return P1VideoListViewController(mode: .watchLater)
        case .followings(let mid):
            return FollowListViewController(mid: mid, kind: .followings)
        case .followers(let mid):
            return FollowListViewController(mid: mid, kind: .followers)
        case .article(let cvid):
            return ArticleViewController(cvid: cvid)
        case .search(let scope):
            return SearchViewController(initialScope: scope)
        case .messages:
            return MessageListViewController()
        case .live(let roomID):
            return PlaceholderViewController(title: "直播间 \(roomID)", message: "直播功能将在 P1 阶段接入")
        case .bangumi(let seasonID):
            return BangumiDetailViewController(seasonID: seasonID)
        }
    }

    private static var topViewController: UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        return top(from: window?.rootViewController)
    }

    private static func top(from root: UIViewController?) -> UIViewController? {
        if let navigation = root as? UINavigationController {
            return top(from: navigation.visibleViewController)
        }
        if let tab = root as? UITabBarController {
            return top(from: tab.selectedViewController)
        }
        if let presented = root?.presentedViewController {
            return top(from: presented)
        }
        return root
    }
}

final class PlaceholderViewController: BaseViewController {
    private let titleText: String
    private let message: String

    init(title: String, message: String) {
        self.titleText = title
        self.message = message
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func setupUI() {
        let label = UILabel()
        label.text = message
        label.font = BiliFont.body(15)
        label.textColor = BiliColor.textSecondary
        label.textAlignment = .center
        label.numberOfLines = 0
        view.addSubview(label)
        label.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.leading.greaterThanOrEqualToSuperview().offset(32)
            make.trailing.lessThanOrEqualToSuperview().offset(-32)
        }
    }
}
