import SwiftUI
import Charts

// MARK: - Weekday bars

/// Seven bars: the average total data for each weekday, with the all-day average as a dashed line.
struct WeekdayPatternChart: View {
    var weekdays: [WeekdayPattern]
    var overallAverage: Double

    private var symbols: [String] { Calendar.current.shortWeekdaySymbols }
    private var todayWeekday: Int { Calendar.current.component(.weekday, from: Date()) }

    private var peak: Double {
        max(weekdays.map(\.meanBytes).max() ?? 0, overallAverage)
    }

    private var labels: [String] { weekdays.map { label($0.weekday) } }

    var body: some View {
        Chart {
            ForEach(weekdays) { item in
                BarMark(x: .value("Day", label(item.weekday)),
                        y: .value("Average", item.meanBytes))
                    .foregroundStyle(item.weekday == todayWeekday ? Theme.accent : Theme.accentDeep.opacity(0.55))
                    .cornerRadius(5)
            }
            if overallAverage > 0 {
                RuleMark(y: .value("All-day average", overallAverage))
                    .foregroundStyle(Theme.warning.opacity(0.85))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
        }
        .chartYScale(domain: 0...max(1, peak * 1.15))
        .chartXAxis {
            AxisMarks(values: labels) { value in
                AxisValueLabel {
                    if let day = value.as(String.self) {
                        Text(day)
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Theme.gridLine)
                AxisValueLabel {
                    if let bytes = value.as(Double.self) {
                        Text(ByteText.full(UInt64(max(0, bytes))))
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .frame(height: 176)
        .accessibilityLabel("Average data by weekday")
        .accessibilityValue(accessibilityText)
    }

    private var accessibilityText: String {
        weekdays
            .filter { $0.sampleCount > 0 }
            .map { "\(fullWeekday($0.weekday)) \(ByteText.full($0.meanUInt64))" }
            .joined(separator: ", ")
    }

    private func label(_ weekday: Int) -> String {
        let index = weekday - 1
        return symbols.indices.contains(index) ? symbols[index] : "D\(weekday)"
    }

    private func fullWeekday(_ weekday: Int) -> String {
        let names = Calendar.current.weekdaySymbols
        let index = weekday - 1
        return names.indices.contains(index) ? names[index] : "Day \(weekday)"
    }
}

// MARK: - Hour of day

/// Twenty-four bars: the average total data in each hour, from the stored hourly rollup.
struct HourPatternChart: View {
    var hours: [HourPattern]

    private var peak: Double { max(hours.map(\.meanBytes).max() ?? 0, 1) }

    var body: some View {
        Chart(hours) { item in
            BarMark(x: .value("Hour", item.hour),
                    y: .value("Average", item.meanBytes))
                .foregroundStyle(Theme.barGradient)
                .cornerRadius(2)
        }
        .chartYScale(domain: 0...max(1, peak * 1.15))
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                AxisValueLabel {
                    if let hour = value.as(Int.self) {
                        Text(String(format: "%02d", hour))
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 2)) { value in
                AxisGridLine().foregroundStyle(Theme.gridLine)
                AxisValueLabel {
                    if let bytes = value.as(Double.self) {
                        Text(ByteText.full(UInt64(max(0, bytes))))
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .frame(height: 160)
        .accessibilityLabel("Average data by hour of the day")
    }
}

// MARK: - Thirty-day trend

struct TrendPoint: Identifiable {
    var id: Int
    var date: Date
    var bytes: Double
    var average: Double
}

/// Thirty days of daily totals with a seven-day rolling average.
struct ThirtyDayTrendChart: View {
    var days: [DayUsage]

    private var points: [TrendPoint] {
        days.enumerated().map { index, day in
            let start = max(0, index - 6)
            let window = days[start...index]
            let sum = window.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
            let average = Double(sum) / Double(max(1, window.count))
            return TrendPoint(id: index,
                              date: day.date,
                              bytes: Double(day.totalBytes),
                              average: average)
        }
    }

    var body: some View {
        Chart {
            ForEach(points) { point in
                LineMark(x: .value("Day", point.date),
                         y: .value("Data", point.bytes),
                         series: .value("Series", "Daily"))
                    .foregroundStyle(Theme.accent.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .interpolationMethod(.monotone)

                LineMark(x: .value("Day", point.date),
                         y: .value("Data", point.average),
                         series: .value("Series", "7-day average"))
                    .foregroundStyle(Theme.chart2)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.monotone)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date, format: .dateTime.day().month(.abbreviated))
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Theme.gridLine)
                AxisValueLabel {
                    if let bytes = value.as(Double.self) {
                        Text(ByteText.full(UInt64(max(0, bytes))))
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .frame(height: 172)
        .accessibilityLabel("Daily data for the last 30 days with a 7-day average")
    }
}

// MARK: - Cards

struct PatternWeekdayCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("Weekly rhythm") {
            if patterns.daysWithData < 2 {
                Text("Still learning. Two days with data start the weekday pattern.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                WeekdayPatternChart(weekdays: patterns.weekdays,
                                    overallAverage: patterns.overallDailyAverage)
                Text("Each bar is your average total data on that weekday. The dashed line is your all-day average. Today is highlighted.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct PatternHourCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("Time of day") {
            if patterns.hourDays < UsagePatterns.unusualMinimumDays {
                Text("Still learning. A few more days with hourly samples fill this chart.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HourPatternChart(hours: patterns.hours)
                if let peak = patterns.hours.max(by: { $0.meanBytes < $1.meanBytes }), peak.meanBytes > 0 {
                    Text("Your busiest hour is usually \(String(format: "%02d:00", peak.hour)), about \(ByteText.full(peak.meanUInt64)) a day in that hour.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct PatternTrendCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("Last 30 days") {
            let hasData = patterns.last30Days.contains { $0.totalBytes > 0 }
            if hasData {
                ThirtyDayTrendChart(days: patterns.last30Days)
                HStack(spacing: 14) {
                    legend("Daily", color: Theme.accent.opacity(0.55))
                    legend("7-day average", color: Theme.chart2)
                }
            } else {
                Text("No days with data yet. The trend starts after the first sample.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func legend(_ text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 3)
            Text(text)
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}

struct PatternMonthCard: View {
    var patterns: UsagePatterns

    var body: some View {
        Card("Month pattern") {
            if let month = patterns.currentMonth {
                Text(month.summary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                MetricRow(title: "This month, daily average",
                          value: ByteText.full(month.currentAverageBytes),
                          systemImage: "calendar")
                if let usual = month.usualBytes {
                    MetricRow(title: "Usual in this month",
                              value: ByteText.full(usual),
                              systemImage: "clock.arrow.circlepath")
                    if usual > 0 {
                        LiquidProgressBar(fraction: Double(month.currentAverageBytes) / Double(usual),
                                          height: 10)
                        Text("Month so far against the usual month, in proportion.")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                MetricRow(title: "Past days in this month's baseline",
                          value: "\(month.sampleCount) · \(month.confidence.label)",
                          systemImage: "checkmark.circle")
            }
        }
    }
}
