import SwiftUI
import UIKit

// MARK: - Card

/// The rounded, layered glass card used on every screen.
struct Card<Content: View>: View {
    private let title: String?
    private let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            if let title {
                Text(title)
                    .font(.caption2.weight(.bold))
                    .textCase(.uppercase)
                    .tracking(1.2)
                    .foregroundStyle(Theme.textTertiary)
            }
            content
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: Theme.Radius.card)
    }
}

/// A small header that groups cards inside a long screen.
struct SectionHeader: View {
    var title: String

    var body: some View {
        HStack(spacing: Theme.Space.tight) {
            Text(title)
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.3)
                .foregroundStyle(Theme.textTertiary)
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .padding(.top, Theme.Space.tight)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Chips

struct StatChip: View {
    var value: String
    var unit: String = ""
    var label: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.hair) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(Theme.TypeScale.figure(.title3))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                if unit.isEmpty == false {
                    Text(unit)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Text(label)
                .font(.caption2.weight(.medium))
                .textCase(.uppercase)
                .tracking(0.4)
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.small)
        .padding(.horizontal, Theme.Space.small)
        .chipSurface(cornerRadius: Theme.Radius.control)
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value) \(unit)")
    }
}

struct LiveBadge: View {
    var isLive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: Theme.Space.hair + 2) {
            Circle()
                .fill(isLive ? Theme.accent : Theme.textTertiary)
                .frame(width: 7, height: 7)
                .scaleEffect(pulse ? 1.35 : 1)
                .opacity(pulse ? 0.55 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
            Text(isLive ? "Live" : "Paused")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .chipSurface(cornerRadius: Theme.Radius.control)
        .onAppear { pulse = isLive }
        .onChange(of: isLive) { _, live in pulse = live }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLive ? "Tracking is on" : "Tracking is paused")
    }
}

// MARK: - Progress

/// A liquid fill bar with gradient, shine and optional alert ticks.
struct LiquidProgressBar: View {
    var fraction: Double
    var thresholds: [Int] = []
    var height: CGFloat = 14

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let clamped = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Theme.chipFill)
                    .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.6))

                Capsule(style: .continuous)
                    .fill(Theme.primaryGradient)
                    .frame(width: max(0, width * clamped))
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(Theme.glassEdgeTop.opacity(0.5))
                            .frame(height: max(2, height * 0.26))
                            .padding(.horizontal, height * 0.45)
                            .padding(.top, height * 0.16)
                    }
                    .shadow(color: Theme.accent.opacity(0.45), radius: 10, x: 0, y: 3)

                ForEach(thresholds, id: \.self) { value in
                    Rectangle()
                        .fill(Theme.textPrimary.opacity(0.25))
                        .frame(width: 1)
                        .offset(x: width * min(1, Double(value) / 100))
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: fraction)
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Data used")
        .accessibilityValue(ByteText.percent(min(max(fraction, 0), 1)))
    }
}

// MARK: - Rows

struct MetricRow: View {
    var title: String
    var value: String
    var systemImage: String?
    var tint: Color = Theme.accent

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Space.small) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(tint.opacity(0.14)))
            }
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Space.tight)
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: value)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Share sheet

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}
