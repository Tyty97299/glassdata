import SwiftUI
import UIKit

/// One accent colour, one calm canvas, for both light and dark.
enum Theme {
    static let accent = Color(light: 0x00A88E, dark: 0x35E6C3)
    static let accentDeep = Color(light: 0x0A84C8, dark: 0x38B6FF)
    static let accentSoft = Color(light: 0x8FE3D6, dark: 0x7CF0DA)
    static let warning = Color(light: 0xB25E00, dark: 0xFFB340)
    static let danger = Color(light: 0xC0273A, dark: 0xFF6B7A)

    static let canvasTop = Color(light: 0xF5F8FC, dark: 0x05070C)
    static let canvasBottom = Color(light: 0xE2E9F4, dark: 0x0A1420)

    /// Text drawn on top of the accent gradient.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x03120F)

    static var primaryGradient: LinearGradient {
        LinearGradient(colors: [accentDeep, accent], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var barGradient: LinearGradient {
        LinearGradient(colors: [accent, accentDeep], startPoint: .bottom, endPoint: .top)
    }
}

extension Color {
    /// A colour that follows the system appearance, written as 0xRRGGBB.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255,
                           alpha: 1)
        })
    }
}
