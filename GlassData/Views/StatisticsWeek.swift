import SwiftUI

// MARK: - Weekday and weekend

struct WeekCard: View {
    var stats: Statistics

    var body: some View {
        Card("Weekday and weekend") {
            if stats.hasEnoughHistory, let weekday = stats.weekdayAverage, let weekend = stats.weekendAverage {
                MetricRow(title: "Weekday average",
                          value: ByteText.full(weekday),
                          systemImage: "briefcase")
                MetricRow(title: "Weekend average",
                          value: ByteText.full(weekend),
                          systemImage: "sofa")
            } else {
                Text(StatsText.needsTwoDays)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            WeekStrip(days: stats.last7Days)
            Text("The last 7 days, one bar each.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Comparison

struct ComparisonCard: View {
    var stats: Statistics

    var body: some View {
        Card("This period and the last") {
            if let change = stats.changeFromPrevious, let previous = stats.previousTotal {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.headline)
                        .foregroundStyle(change >= 0 ? Theme.warning : Theme.accent)
                    Text(StatsText.signedPercent(change))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(change >= 0 ? "more than last period" : "less than last period")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                MetricRow(title: "Last period",
                          value: ByteText.full(previous),
                          systemImage: "clock.arrow.circlepath")
                MetricRow(title: "This period",
                          value: ByteText.full(stats.total),
                          systemImage: "calendar")
            } else {
                Text(StatsText.needsTwoDays)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Forecast

struct StatsForecastCard: View {
    var summary: PeriodSummary?

    var body: some View {
        if let summary {
            Card("Forecast") {
                let parts = ByteText.split(summary.projectedMobileBytes)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(parts.value)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text("\(parts.unit) at renewal")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                MetricRow(title: "Days left",
                          value: "\(summary.daysLeft)",
                          systemImage: "calendar")

                if summary.capBytes != nil {
                    MetricRow(title: "Safe each day",
                              value: summary.safeDailyBytes.map(ByteText.full) ?? "—",
                              systemImage: "speedometer")
                    MetricRow(title: "Cap reached",
                              value: StatsText.capHitText(summary),
                              systemImage: "exclamationmark.triangle")
                } else {
                    Text("Unlimited plan: the projection is the only forecast.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Text("At the pace since \(summary.window.start.formatted(.dateTime.day().month(.abbreviated))).")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}
