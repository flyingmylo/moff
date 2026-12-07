import SwiftUI
import UIKit

/// 色表（HANDOFF §3.5），深 / 浅跟随系统。
nonisolated enum Palette {
    static let bg = Color(uiBackground)
    static let label = Color(uiLabel)
    static let label2 = dynamic(0x8B929B, 0x60666E)
    static let label3 = dynamic(0xE6E4DF, 0x1C1C1E, alpha: 0.3)
    static let mute = dynamic(0x6B7280, 0x6B7280)
    static let fill = dynamic(0x6B7280, 0x6B7280, alphaDark: 0.3, alphaLight: 0.18)
    static let accent = Color(uiAccent)
    static let menu = dynamic(0x2A2B2E, 0xFFFFFF)
    static let sep = Color(uiSeparator)
    static let edge = dynamic(0x2E2E31, 0xD0D0D6)

    /// UIKit 外观（UINavigationBarAppearance）要用的 UIColor 版本。
    static let uiBackground = ui(0x141618, 0xF2F2F2)
    static let uiLabel = ui(0xE6E4DF, 0x1C1C1E)
    static let uiAccent = ui(0x76A67E, 0x3F7A4E)
    static let uiSeparator = ui(0x6B7280, 0x6B7280, alphaDark: 0.55, alphaLight: 0.32)

    private static func dynamic(
        _ dark: UInt32, _ light: UInt32,
        alphaDark: CGFloat = 1, alphaLight: CGFloat = 1, alpha: CGFloat? = nil
    ) -> Color {
        Color(ui(dark, light, alphaDark: alphaDark, alphaLight: alphaLight, alpha: alpha))
    }

    private static func ui(
        _ dark: UInt32, _ light: UInt32,
        alphaDark: CGFloat = 1, alphaLight: CGFloat = 1, alpha: CGFloat? = nil
    ) -> UIColor {
        UIColor { trait in
            let isDark = trait.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            let a = alpha ?? (isDark ? alphaDark : alphaLight)
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: a
            )
        }
    }
}
