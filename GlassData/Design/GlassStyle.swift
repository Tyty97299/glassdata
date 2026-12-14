import SwiftUI

// MARK: - Glass panel

extension View {
    /// Layered glass surface. Real Liquid Glass on iOS 26, a frosted material below that.
    func glassPanel(cornerRadius: CGFloat = 28, tint: Color? = nil, shadow: Bool = true) -> some View {
        modifier(GlassPanelModifier(cornerRadius: cornerRadius, tint: tint, shadow: shadow))
    }

    /// A small tinted surface for chips and fields inside a glass panel.
    func chipSurface(cornerRadius: CGFloat = 16) -> some View {
        modifier(ChipSurfaceModifier(cornerRadius: cornerRadius))
    }
}

struct GlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color?
    var shadow: Bool

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if #available(iOS 26.0, *) {
                if let tint {
                    content.glassEffect(.regular.tint(tint.opacity(0.4)), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            } else {
                content
                    .background(shape.fill(.ultraThinMaterial))
                    .background(shape.fill((tint ?? Theme.accent).opacity(colorScheme == .dark ? 0.08 : 0.05)))
                    .shadow(color: .black.opacity(shadow ? (colorScheme == .dark ? 0.5 : 0.10) : 0),
                            radius: 24, x: 0, y: 14)
            }
        }
        .overlay { specular(shape) }
        .clipShape(shape)
    }

    /// The thin bright edge that sells the glass.
    private func specular(_ shape: RoundedRectangle) -> some View {
        shape.strokeBorder(
            LinearGradient(colors: [
                .white.opacity(colorScheme == .dark ? 0.32 : 0.9),
                .white.opacity(0.03),
                (tint ?? Theme.accent).opacity(0.28)
            ], startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: 0.9)
            .allowsHitTesting(false)
    }
}

struct ChipSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(shape.fill(.white.opacity(colorScheme == .dark ? 0.07 : 0.55)))
            .overlay(shape.strokeBorder(.white.opacity(colorScheme == .dark ? 0.12 : 0.8), lineWidth: 0.7))
    }
}

// MARK: - Buttons

/// A soft press effect for every tappable surface.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    var title: String
    var systemImage: String?
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.commit()
            action()
        } label: {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage).font(.subheadline.weight(.semibold))
                }
                Text(title).font(.headline)
            }
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(Capsule().fill(Theme.primaryGradient))
            .overlay(Capsule().strokeBorder(.white.opacity(0.4), lineWidth: 0.8))
            .shadow(color: Theme.accent.opacity(0.35), radius: 18, x: 0, y: 8)
        }
        .buttonStyle(PressableStyle())
        .disabled(isEnabled == false)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

/// Secondary glass control: uses the system Liquid Glass button style on iOS 26.
struct SecondaryButton: View {
    var title: String
    var systemImage: String?
    var action: () -> Void

    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                label
            }
            .buttonStyle(.glass)
            .tint(Theme.accent)
        } else {
            Button(action: action) {
                label
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            if let systemImage { Image(systemName: systemImage) }
            Text(title).font(.subheadline.weight(.semibold))
        }
    }
}

// MARK: - Haptics

@MainActor
enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func commit() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.9)
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
