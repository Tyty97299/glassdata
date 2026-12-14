import SwiftUI

/// Every colour role in the app, in both palettes. Views use these names only.
enum Theme {
    // MARK: Canvas and surfaces

    static let background = Color(light: 0xF5F8FD, dark: 0x05070C)
    static let backgroundDeep = Color(light: 0xE3EAF6, dark: 0x0A1420)
    static let surface = Color(light: 0xFFFFFF, dark: 0x0E1722)

    // MARK: Text, three levels

    static let textPrimary = Color(light: 0x0C1622, dark: 0xF2F7FF)
    static let textSecondary = Color(light: 0x4E5D75, dark: 0xA6B5CD)
    static let textTertiary = Color(light: 0x7E8CA3, dark: 0x78879F)

    // MARK: Accent

    static let accent = Color(light: 0x009E86, dark: 0x35E6C3)
    static let accentDeep = Color(light: 0x0A7BC4, dark: 0x38B6FF)
    static let accentSoft = Color(light: 0xB6EFE4, dark: 0x7CF0DA)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x03120F)

    // MARK: Status

    static let warning = Color(light: 0xA85B00, dark: 0xFFB340)
    static let danger = Color(light: 0xBE2A3C, dark: 0xFF6B7A)
    static let success = Color(light: 0x0B7A5C, dark: 0x4CE3B8)

    // MARK: Glass

    static let glassEdgeTop = Color(light: 0xFFFFFF, lightAlpha: 0.95, dark: 0xFFFFFF, darkAlpha: 0.30)
    static let glassEdgeSoft = Color(light: 0x18314F, lightAlpha: 0.05, dark: 0xFFFFFF, darkAlpha: 0.04)
    static let glassFill = Color(light: 0xFFFFFF, lightAlpha: 0.62, dark: 0xFFFFFF, darkAlpha: 0.05)
    static let glassShadow = Color(light: 0x14263F, lightAlpha: 0.12, dark: 0x000000, darkAlpha: 0.55)

    // MARK: Dividers and chips

    static let hairline = Color(light: 0x0C1622, lightAlpha: 0.10, dark: 0xFFFFFF, darkAlpha: 0.12)
    static let chipFill = Color(light: 0x0B1B2E, lightAlpha: 0.05, dark: 0xFFFFFF, darkAlpha: 0.07)
    static let chipStroke = Color(light: 0xFFFFFF, lightAlpha: 0.9, dark: 0xFFFFFF, darkAlpha: 0.14)

    // MARK: Charts

    static let chart1 = accent
    static let chart2 = accentDeep
    static let chart3 = Color(light: 0x6F55E8, dark: 0xB39DFF)
    static let chart4 = Color(light: 0xE0762A, dark: 0xFFB27A)
    static let gridLine = Color(light: 0x0C1622, lightAlpha: 0.07, dark: 0xFFFFFF, darkAlpha: 0.08)

    // MARK: Gradients

    static var primaryGradient: LinearGradient {
        LinearGradient(colors: [accentDeep, accent], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var barGradient: LinearGradient {
        LinearGradient(colors: [accent, accentDeep], startPoint: .bottom, endPoint: .top)
    }

    /// The soft fill under a line chart.
    static var lineFill: LinearGradient {
        LinearGradient(colors: [accent.opacity(0.26), accent.opacity(0.02)],
                       startPoint: .top,
                       endPoint: .bottom)
    }
}

/// The three choices of the Theme switch. System follows the iPhone.
enum Appearance: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
