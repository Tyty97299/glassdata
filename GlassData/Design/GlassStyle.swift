import SwiftUI

// MARK: - Glass panel

extension View {
    /// Layered glass surface. Real Liquid Glass on iOS 26, a frosted material below that.
    func glassPanel(cornerRadius: CGFloat = Theme.Radius.card, tint: Color? = nil, shadow: Bool = true) -> some View {
        modifier(GlassPanelModifier(cornerRadius: cornerRadius, tint: tint, shadow: shadow))
    }

    /// A small surface for chips and fields inside a glass panel.
    func chipSurface(cornerRadius: CGFloat = Theme.Radius.control) -> some View {
        modifier(ChipSurfaceModifier(cornerRadius: cornerRadius))
    }
}

struct GlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color?
    var shadow: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if #available(iOS 26.0, *) {
                if let tint {
                    content.glassEffect(.regular.tint(tint.opacity(0.35)), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            } else {
                content.background { fill(shape) }
            }
        }
        .overlay { edge(shape) }
        .clipShape(shape)
        .compositingGroup()
        .shadow(color: shadow ? Theme.glassShadow : .clear, radius: 20, x: 0, y: 12)
        .scrollTransition(.interactive, axis: .vertical) { view, phase in
            // A restrained highlight that shifts a little as the card scrolls.
            view.brightness(reduceMotion || phase.isIdentity ? 0 : 0.03)
        }
    }

    /// Frosted backdrop, a light tint and a soft top sheen.
    private func fill(_ shape: RoundedRectangle) -> some View {
        ZStack {
            shape.fill(.ultraThinMaterial)
            shape.fill((tint ?? Theme.accent).opacity(colorScheme == .dark ? 0.07 : 0.05))
            shape.fill(LinearGradient(colors: [Theme.glassFill, .clear],
                                      startPoint: .top,
                                      endPoint: .center))
        }
    }

    /// A one pixel light edge on top, softer on the sides and the bottom.
    private func edge(_ shape: RoundedRectangle) -> some View {
        shape.strokeBorder(
            LinearGradient(colors: [Theme.glassEdgeTop, Theme.glassEdgeSoft, Theme.glassEdgeSoft],
                           startPoint: .top,
                           endPoint: .bottom),
            lineWidth: 1)
            .allowsHitTesting(false)
    }
}

struct ChipSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(shape.fill(Theme.chipFill))
            .overlay(shape.strokeBorder(Theme.chipStroke, lineWidth: 0.7))
    }
}
