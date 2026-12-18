import WidgetKit
import SwiftUI

/// Today's total data against the usual day. Uses the shared snapshot only.
struct TodayWidget: Widget {
    let kind = "GlassDataTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today vs usual")
        .description("Today's data against your usual day and the prediction.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var environmentFamily
    var entry: SnapshotEntry
    /// Set only by the in-app preview screen, so a screenshot can show each size.
    var familyOverride: WidgetFamily? = nil
    /// In the app the widget background is drawn directly; on the Home Screen WidgetKit does it.
    var previewMode: Bool = false

    private var family: WidgetFamily { familyOverride ?? environmentFamily }

    @ViewBuilder
    var body: some View {
        if previewMode {
            content
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WidgetBackground())
        } else {
            content
                .containerBackground(for: .widget) {
                    WidgetBackground()
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if entry.snapshot.hasPlan == false || entry.snapshot.todayBytes == nil {
            WidgetEmptyView()
        } else if family == .systemSmall {
            small
        } else {
            medium
        }
    }

    private var todayBytes: UInt64 { entry.snapshot.todayBytes ?? 0 }

    private var fraction: Double {
        guard let usual = entry.snapshot.todayUsualBytes, usual > 0 else { return 0 }
        return min(1, Double(todayBytes) / Double(usual))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetTheme.accent)
                Text("TODAY")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(WidgetTheme.textSecondary.opacity(0.85))
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                let parts = ByteText.split(todayBytes)
                Text(parts.value)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .foregroundStyle(WidgetTheme.textPrimary)
                Text(parts.unit)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(WidgetTheme.accent)
            }

            if let usual = entry.snapshot.todayUsualBytes {
                Text("Usual \(ByteText.full(usual))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(WidgetTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                ComparisonBar(fraction: fraction)
            } else if let predicted = entry.snapshot.todayPredictedBytes {
                Text("Predicted \(ByteText.full(predicted))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(WidgetTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 0)

            if let line = entry.snapshot.insightLine {
                Text(line)
                    .font(.caption2)
                    .foregroundStyle(WidgetTheme.textSecondary.opacity(0.9))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            } else {
                Text("Open GlassData to learn your usual day.")
                    .font(.caption2)
                    .foregroundStyle(WidgetTheme.textSecondary.opacity(0.9))
                    .lineLimit(2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var medium: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WidgetTheme.accent)
                    Text("TODAY VS USUAL")
                        .font(.caption2.weight(.bold))
                        .tracking(1)
                        .foregroundStyle(WidgetTheme.textSecondary.opacity(0.85))
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    let parts = ByteText.split(todayBytes)
                    Text(parts.value)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(WidgetTheme.textPrimary)
                    Text(parts.unit)
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(WidgetTheme.accent)
                }

                if let usual = entry.snapshot.todayUsualBytes {
                    Text("Usual \(ByteText.full(usual))")
                        .font(.caption2)
                        .foregroundStyle(WidgetTheme.textSecondary.opacity(0.9))
                    ComparisonBar(fraction: fraction)
                } else {
                    Text("Still learning your usual day.")
                        .font(.caption2)
                        .foregroundStyle(WidgetTheme.textSecondary.opacity(0.9))
                }

                Spacer(minLength: 2)

                if let line = entry.snapshot.insightLine {
                    Text(line)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(WidgetTheme.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }

            if let predicted = entry.snapshot.todayPredictedBytes {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("PREDICTED")
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(WidgetTheme.textSecondary.opacity(0.85))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    let parts = ByteText.split(predicted)
                    Text(parts.value)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(WidgetTheme.textPrimary)
                    Text(parts.unit)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetTheme.accent)
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let snapshot = entry.snapshot
        var parts = ["Today \(ByteText.full(snapshot.todayBytes ?? 0)) of data."]
        if let usual = snapshot.todayUsualBytes {
            parts.append("Usual day \(ByteText.full(usual)).")
        }
        if let predicted = snapshot.todayPredictedBytes {
            parts.append("Predicted \(ByteText.full(predicted)).")
        }
        if let line = snapshot.insightLine {
            parts.append(line + ".")
        }
        return parts.joined(separator: " ")
    }
}

/// A small capsule bar, so the widget never depends on a system progress style.
struct ComparisonBar: View {
    var fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let clamped = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(WidgetTheme.ringTrack)
                Capsule()
                    .fill(WidgetTheme.gradient)
                    .frame(width: max(4, proxy.size.width * clamped))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
