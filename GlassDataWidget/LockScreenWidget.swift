import WidgetKit
import SwiftUI

struct LockScreenWidget: Widget {
    let kind = "GlassDataLockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotProvider()) { entry in
            LockScreenView(entry: entry)
        }
        .configurationDisplayName("Data left, Lock Screen")
        .description("Data left or days left, under the clock.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenView: View {
    @Environment(\.widgetFamily) private var family
    var entry: SnapshotEntry

    var body: some View {
        Group {
            if entry.snapshot.hasPlan == false {
                Text("Open GlassData")
                    .font(.caption2)
            } else {
                switch family {
                case .accessoryCircular:
                    circular
                case .accessoryRectangular:
                    rectangular
                default:
                    Text("\(entry.snapshot.headlineValue) \(entry.snapshot.headlineUnit) · \(entry.snapshot.daysLeft)d")
                        .font(.caption)
                }
            }
        }
    }

    private var circular: some View {
        Gauge(value: entry.snapshot.fraction) {
            Text("Data")
        } currentValueLabel: {
            Text("\(entry.snapshot.daysLeft)d")
                .font(.system(.body, design: .rounded, weight: .bold))
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(WidgetTheme.accent)
        .accessibilityLabel("\(entry.snapshot.headlineValue) \(entry.snapshot.headlineUnit) left, \(entry.snapshot.daysLeft) days to go")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "cellularbars")
                    .font(.caption2.weight(.bold))
                Text(entry.snapshot.isUnlimited ? "\(entry.snapshot.headlineValue) \(entry.snapshot.headlineUnit) used"
                                                : "\(entry.snapshot.headlineValue) \(entry.snapshot.headlineUnit) left")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text("\(entry.snapshot.daysLeft) days left in this period")
                .font(.caption2)
            ProgressView(value: entry.snapshot.fraction)
                .tint(WidgetTheme.accent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.snapshot.headlineValue) \(entry.snapshot.headlineUnit), \(entry.snapshot.daysLeft) days left")
    }
}
