import SwiftUI

/// A slow, fluid backdrop. Its energy follows how much of the plan is used,
/// and it holds still when Reduce Motion is on.
struct FluidBackground: View {
    /// 0...1. More data used, more colour and movement.
    var intensity: Double = 0.4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.canvasTop, Theme.canvasBottom],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)

            if reduceMotion {
                blobs(time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
                    blobs(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }

            RadialGradient(colors: [.clear, .black.opacity(colorScheme == .dark ? 0.55 : 0.08)],
                           center: .center, startRadius: 190, endRadius: 640)
                .blendMode(.multiply)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }

    private func blobs(time: Double) -> some View {
        Canvas { context, size in
            context.addFilter(.blur(radius: size.width * 0.18))
            let energy = 0.35 + min(max(intensity, 0), 1) * 0.65

            for index in 0..<3 {
                let phase = time * (0.045 + Double(index) * 0.015) + Double(index) * 2.3
                let radius = size.width * (0.42 + 0.1 * sin(phase * 0.8 + Double(index)))
                let x = size.width * (0.5 + 0.36 * sin(phase))
                let y = size.height * (0.3 + 0.2 * cos(phase * 0.7 + Double(index) * 1.4))
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(blobColor(index).opacity(0.5 * energy)))
            }
        }
        .blur(radius: 24)
        .opacity(0.9)
        .allowsHitTesting(false)
    }

    private func blobColor(_ index: Int) -> Color {
        let dark = colorScheme == .dark
        switch index {
        case 0:
            return dark ? Theme.accent.opacity(0.5) : Theme.accent.opacity(0.3)
        case 1:
            return dark ? Theme.accentDeep.opacity(0.42) : Theme.accentDeep.opacity(0.26)
        default:
            return dark ? Color(red: 0.36, green: 0.22, blue: 0.78).opacity(0.32)
                        : Color(red: 0.56, green: 0.46, blue: 1).opacity(0.2)
        }
    }
}
