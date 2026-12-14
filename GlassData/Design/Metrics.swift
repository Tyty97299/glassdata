import SwiftUI

/// One spacing scale, one set of radii, one type scale. Every screen uses these.
extension Theme {
    enum Space {
        static let hair: CGFloat = 4
        static let tight: CGFloat = 8
        static let small: CGFloat = 12
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let huge: CGFloat = 32
        /// The screen margin and the card inset.
        static let screen: CGFloat = 20
        static let card: CGFloat = 20
        /// The space between two cards.
        static let gutter: CGFloat = 16
    }

    enum Radius {
        /// Cards, panels and sheets.
        static let card: CGFloat = 26
        /// Buttons, chips, fields and small controls.
        static let control: CGFloat = 14
    }

    enum TypeScale {
        static let display = Font.system(.largeTitle, design: .rounded, weight: .bold)
        static let title = Font.system(.title2, design: .rounded, weight: .bold)
        static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
        static let body = Font.body
        static let caption = Font.caption
        static let label = Font.caption2.weight(.semibold)

        /// A figure with rounded digits, so columns line up.
        static func figure(_ style: Font.TextStyle = .title3) -> Font {
            .system(style, design: .rounded, weight: .semibold).monospacedDigit()
        }

        static func hero(_ size: CGFloat) -> Font {
            .system(size: size, weight: .bold, design: .rounded)
        }
    }
}
