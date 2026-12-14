import SwiftUI
import UIKit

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
            HStack(spacing: Theme.Space.tight) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(Theme.TypeScale.headline)
            }
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(Capsule().fill(Theme.primaryGradient))
            .overlay(Capsule().strokeBorder(Theme.glassEdgeTop, lineWidth: 0.8))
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
        HStack(spacing: Theme.Space.hair + 2) {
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
