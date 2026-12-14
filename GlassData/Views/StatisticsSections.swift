import SwiftUI

// MARK: - Today

struct TodayCard: View {
    var stats: Statistics

    var body: some View {
        Card("Today") {
            HStack(spacing: 8) {
                let totalParts = ByteText.split(stats.todayTotal)
                StatChip(value: totalParts.value, unit: totalParts.unit, label: "Today")
                let hourParts = ByteText.split(stats.lastHourBytes)
                StatChip(value: hourParts.value, unit: hourParts.unit, label: "Last hour")
                let tenParts = ByteText.split(stats.last10MinutesBytes)
                StatChip(value: tenParts.value, unit: tenParts.unit, label: "Last 10 min")
            }

            if stats.todayTotal > 0 {
                HourBarChart(hours: stats.hoursToday)
                Text("Mobile and Wi-Fi, hour by hour.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                Text("No traffic counted today yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Averages

struct AveragesCard: View {
    var stats: Statistics

    var body: some View {
        Card("Averages") {
            if stats.hasEnoughHistory {
                MetricRow(title: "Daily average, this period",
                          value: StatsText.bytes(stats.dailyAverage),
                          systemImage: "calendar")
                MetricRow(title: "Daily average, last 7 days",
                          value: StatsText.bytes(stats.last7DaysAverage),
                          systemImage: "calendar.badge.clock")
                MetricRow(title: "Median day",
                          value: StatsText.bytes(stats.medianDay),
                          systemImage: "chart.bar")
            } else {
                Text(StatsText.needsTwoDays)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let busiest = stats.busiestDay {
                MetricRow(title: "Busiest day",
                          value: "\(ByteText.full(busiest.totalBytes)) · \(StatsText.shortDate(busiest.date))",
                          systemImage: "flame")
            }
            if let quietest = stats.quietestDay {
                MetricRow(title: "Quietest day",
                          value: "\(ByteText.full(quietest.totalBytes)) · \(StatsText.shortDate(quietest.date))",
                          systemImage: "leaf")
            }
            if let hour = stats.busiestHourToday {
                MetricRow(title: "Busiest hour today",
                          value: StatsText.hourLabel(hour),
                          systemImage: "clock")
            } else if let hour = stats.busiestHour {
                MetricRow(title: "Busiest hour, this period",
                          value: "\(StatsText.hourLabel(hour)) · \(ByteText.full(stats.busiestHourBytes))",
                          systemImage: "clock")
            }
        }
    }
}
