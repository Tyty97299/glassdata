import WidgetKit
import SwiftUI

/// The widget palette. It stays dark on purpose, so the glass ring reads on any wallpaper.
enum WidgetTheme {
    static let accent = Color(red: 0.21, green: 0.90, blue: 0.76)
    static let accentDeep = Color(red: 0.22, green: 0.71, blue: 1.0)
    static let gradient = LinearGradient(colors: [accentDeep, accent],
                                         startPoint: .topLeading,
                                         endPoint: .bottomTrailing)
    static let inkTop = Color(red: 0.05, green: 0.08, blue: 0.13)
    static let inkBottom = Color(red: 0.02, green: 0.13, blue: 0.15)
}

struct SnapshotEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot
    var isPreview = false
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: .preview, isPreview: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(),
                                 snapshot: context.isPreview ? .preview : .load(),
                                 isPreview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: .load())
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
            ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

/// The gradient card used behind both home screen sizes.
struct WidgetBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [WidgetTheme.inkTop, WidgetTheme.inkBottom],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            Circle()
                .fill(WidgetTheme.accent.opacity(0.28))
                .blur(radius: 44)
                .offset(x: 70, y: -60)
        }
    }
}

/// The glass ring that carries the remaining data.
struct DataRing: View {
    var fraction: Double
    var lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(WidgetTheme.gradient,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
        }
    }
}

/// What the widget shows before the app has written a plan.
struct WidgetEmptyView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "gauge.with.dots.needle.50percent")
                .font(.title2)
                .foregroundStyle(WidgetTheme.accent)
            Text("Open GlassData")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
            Text("Set your plan to see the count here.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension WidgetSnapshot {
    /// Text for the amount that matters: left when there is a cap, used when unlimited.
    var headlineValue: String {
        if let remainingBytes {
            return ByteText.split(remainingBytes).value
        }
        return ByteText.split(mobileBytes).value
    }

    var headlineUnit: String {
        if let remainingBytes {
            return ByteText.split(remainingBytes).unit
        }
        return ByteText.split(mobileBytes).unit
    }

    var caption: String {
        isUnlimited
            ? "\(ByteText.full(mobileBytes)) used"
            : "of \(ByteText.full(capBytes ?? 0))"
    }
}
