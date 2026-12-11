import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        }
    }
}

enum BiliColor {
    static let brand = UIColor.dynamic(light: 0xFB7299, dark: 0xFF85A9)
    static let brandSoft = UIColor.dynamic(light: 0xFFE8EF, dark: 0x3A2029)
    static let bgBase = UIColor.dynamic(light: 0xF6F7F8, dark: 0x0F0F0F)
    static let bgCard = UIColor.dynamic(light: 0xFFFFFF, dark: 0x1A1A1A)
    static let bgElevated = UIColor.dynamic(light: 0xFFFFFF, dark: 0x222222)
    static let textPrimary = UIColor.dynamic(light: 0x18191C, dark: 0xF1F2F3)
    static let textSecondary = UIColor.dynamic(light: 0x61666D, dark: 0xA0A4A8)
    static let textTertiary = UIColor.dynamic(light: 0x9499A0, dark: 0x6D7278)
    static let separator = UIColor.dynamic(light: 0xE3E5E7, dark: 0x2F3134)
    static let blue = UIColor.dynamic(light: 0x00AEEC, dark: 0x33BEF2)
    static let danger = UIColor.dynamic(light: 0xF56C6C, dark: 0xFF7B7B)
    static let overlay = UIColor { traits in
        UIColor.black.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.6 : 0.4)
    }
    static let skeleton = UIColor.dynamic(light: 0xECEEF0, dark: 0x2A2A2A)
}
