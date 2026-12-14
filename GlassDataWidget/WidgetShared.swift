import WidgetKit
import SwiftUI

/// The widget palette, in both appearances, so the glass ring reads on any wallpaper.
enum WidgetTheme {
    static let accent = Color(light: 0x009E86, dark: 0x35E6C3)
    static let accentDeep = Color(light: 0x0A7BC4, dark: 0x38B6FF)
    static let gradient = LinearGradient(colors: [accentDeep, accent],
                                         startPoint: .topLeading,
                                         endPoint: .bottomTrailing)
    static let inkTop = Color(light: 0xF8FBFF, dark: 0x0D1520)
    static let inkBottom = Color(light: 0xE2ECF9, dark: 0x02201F)
    static let textPrimary = Color(light: 0x0C1622, dark: 0xFFFFFF)
    static let textSecondary = Color(light: 0x46556D, dark: 0xFFFFFF)
    static let ringTrack = Color(light: 0x0C1622, lightAlpha: 0.10, dark: 0xFFFFFF, darkAlpha: 0.12)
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
        if context.isPreview {
            completion(SnapshotEntry(date: Date(), snapshot: .preview, isPreview: true))
            return
        }
        // The widget uses the same sampler as the app, so its wake is counted too.
        completion(SnapshotEntry(date: Date(), snapshot: sampleNow()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: sampleNow())
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())
            ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    /// Takes one sample through the shared sampler and adds what it saw to the stored snapshot.
    private func sampleNow() -> WidgetSnapshot {
        let sample = DeviceSampler.shared.sample(at: Date(), source: .widget)
        var snapshot = WidgetSnapshot.load()
        guard sample.hasNewData else { return snapshot }
        snapshot.mobileBytes &+= sample.mobileBytes
        snapshot.wifiBytes &+= sample.wifiBytes
        snapshot.updatedAt = Date()
        snapshot.save()
        return snapshot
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
                .fill(WidgetTheme.accent.opacity(0.22))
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
                .stroke(WidgetTheme.ringTrack, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(WidgetTheme.gradient,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .strokeBorder(WidgetTheme.ringTrack, lineWidth: 0.8)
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
                .foregroundStyle(WidgetTheme.textPrimary)
            Text("Set your plan to see the count here.")
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary.opacity(0.85))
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
