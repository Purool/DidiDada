import UIKit

enum AppearanceMode: String, CaseIterable {
    case system
    case light
    case dark

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var userInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Notification.Name {
    static let themeDidChange = Notification.Name("DidiDada.themeDidChange")
}

final class ThemeManager {
    static let shared = ThemeManager()
    private let defaultsKey = "appearanceMode"

    private(set) var mode: AppearanceMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: defaultsKey)
            apply()
        }
    }

    weak var window: UIWindow?

    private init() {
        let raw = UserDefaults.standard.string(forKey: defaultsKey) ?? AppearanceMode.system.rawValue
        mode = AppearanceMode(rawValue: raw) ?? .system
        configureBars()
    }

    func setMode(_ mode: AppearanceMode) {
        self.mode = mode
    }

    func apply() {
        window?.overrideUserInterfaceStyle = mode.userInterfaceStyle
        configureBars()
        NotificationCenter.default.post(name: .themeDidChange, object: nil)
    }

    func attach(window: UIWindow) {
        self.window = window
        apply()
    }

    private func configureBars() {
        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.backgroundColor = BiliColor.bgBase
        navigation.shadowColor = BiliColor.separator
        navigation.titleTextAttributes = [.foregroundColor: BiliColor.textPrimary]
        navigation.largeTitleTextAttributes = [.foregroundColor: BiliColor.textPrimary]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().scrollEdgeAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation
        UINavigationBar.appearance().tintColor = BiliColor.textPrimary

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = BiliColor.bgBase
        tab.shadowColor = BiliColor.separator
        UITabBar.appearance().standardAppearance = tab
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = tab
        }
        UITabBar.appearance().tintColor = BiliColor.brand
        UITabBar.appearance().unselectedItemTintColor = BiliColor.textTertiary
    }
}
