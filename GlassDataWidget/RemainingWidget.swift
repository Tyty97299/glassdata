import WidgetKit
import SwiftUI

struct RemainingWidget: Widget {
    let kind = "GlassDataRemainingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotProvider()) { entry in
            RemainingWidgetView(entry: entry)
        }
        .configurationDisplayName("Data left")
        .description("Remaining mobile data and the days left in this period.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct RemainingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: SnapshotEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                WidgetBackground()
            }
    }

    @ViewBuilder
    private var content: some View {
        if entry.snapshot.hasPlan == false {
            WidgetEmptyView()
        } else if family == .systemSmall {
            small
        } else {
            medium
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "cellularbars")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetTheme.accent)
                Text(entry.snapshot.isUnlimited ? "USED" : "LEFT")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.65))
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            ZStack {
                DataRing(fraction: entry.snapshot.fraction, lineWidth: 10)
                VStack(spacing: 0) {
                    Text(entry.snapshot.headlineValue)
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                    Text(entry.snapshot.headlineUnit)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetTheme.accent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(entry.snapshot.daysLeft == 1 ? "1 day left" : "\(entry.snapshot.daysLeft) days left")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.7))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var medium: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.snapshot.isUnlimited ? "MOBILE DATA USED" : "MOBILE DATA LEFT")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.65))

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(entry.snapshot.headlineValue)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                    Text(entry.snapshot.headlineUnit)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(WidgetTheme.accent)
                }

                Text(entry.snapshot.caption)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))

                Spacer(minLength: 4)

                HStack(spacing: 10) {
                    Label("\(entry.snapshot.daysLeft)d", systemImage: "calendar")
                    Label(ByteText.full(entry.snapshot.dailyRateBytes) + "/d", systemImage: "chart.line.uptrend.xyaxis")
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))
                .labelStyle(.titleAndIcon)
            }

            DataRing(fraction: entry.snapshot.fraction, lineWidth: 9)
                .frame(width: 78, height: 78)
                .overlay {
                    Text(ByteText.percent(entry.snapshot.fraction))
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let snapshot = entry.snapshot
        let head = snapshot.isUnlimited
            ? "\(ByteText.full(snapshot.mobileBytes)) of mobile data used"
            : "\(ByteText.full(snapshot.remainingBytes ?? 0)) left of \(ByteText.full(snapshot.capBytes ?? 0))"
        return "\(head). \(snapshot.daysLeft) days left in this period."
    }
}
