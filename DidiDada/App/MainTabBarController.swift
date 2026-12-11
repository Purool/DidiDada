import UIKit

final class MainTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = BiliColor.bgBase

        viewControllers = [
            makeNavigation(root: HomeViewController(), title: "推荐", image: "sparkles"),
            makeNavigation(root: DynamicViewController(), title: "动态", image: "rectangle.stack"),
            makeNavigation(root: RankingsViewController(), title: "排行", image: "chart.bar"),
            makeNavigation(root: SearchViewController(), title: "搜索", image: "magnifyingglass"),
            makeNavigation(root: ProfileViewController(), title: "我的", image: "person")
        ]
        selectedIndex = 0
    }

    private func makeNavigation(root: UIViewController, title: String, image: String) -> UINavigationController {
        root.title = title
        let navigation = UINavigationController(rootViewController: root)
        navigation.navigationBar.prefersLargeTitles = false
        navigation.tabBarItem = UITabBarItem(
            title: title,
            image: UIImage(systemName: image),
            selectedImage: UIImage(systemName: image + ".fill")
        )
        return navigation
    }
}

