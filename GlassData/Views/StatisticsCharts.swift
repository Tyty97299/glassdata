import SwiftUI
import Charts

/// One bar per hour of today.
struct HourBar: Identifiable {
    var id: Int { hour }
    var hour: Int
    var bytes: UInt64
}

struct HourBarChart: View {
    var hours: [UInt64]

    private var bars: [HourBar] {
        hours.enumerated().map { HourBar(hour: $0.offset, bytes: $0.element) }
    }

    private var peak: UInt64 { bars.map(\.bytes).max() ?? 0 }

    var body: some View {
        Chart(bars) { bar in
            BarMark(x: .value("Hour", bar.hour),
                    y: .value("Bytes", Double(bar.bytes)))
                .cornerRadius(4)
                .foregroundStyle(Theme.barGradient)
        }
        .chartYScale(domain: 0...max(1, Double(peak) * 1.2))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisValueLabel {
                    if let hour = value.as(Int.self) {
                        Text("\(hour)")
                            .font(.caption2)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 118)
        .accessibilityLabel("Mobile and Wi-Fi data for each hour of today")
    }
}

/// Seven days as a strip, newest on the right.
struct WeekStrip: View {
    var days: [DayUsage]

    private var maximum: UInt64 {
        max(1, days.map(\.totalBytes).max() ?? 1)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(days) { day in
                VStack(spacing: 6) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Theme.accent.opacity(0.8))
                        .frame(height: max(3, 54 * CGFloat(Double(day.totalBytes) / Double(maximum))))
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption2)
                        .foregroundStyle(day.totalBytes > 0 ? Theme.textSecondary : Theme.textTertiary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mobile and Wi-Fi for each of the last seven days")
    }
}

/// A ring that shows how much of the traffic was mobile data.
struct SplitRing: View {
    var fraction: Double
    var size: CGFloat = 104
    private let lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.chipFill, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: 1)
                .stroke(Theme.accentDeep.opacity(0.45), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: 0, to: max(0.002, min(1, fraction)))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(ByteText.percent(min(max(fraction, 0), 1)))
                .font(Theme.TypeScale.figure(.headline))
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mobile share of all traffic")
        .accessibilityValue(ByteText.percent(min(max(fraction, 0), 1)))
    }
}

/// This period and the last one on the same axis.
struct TwoPeriodRunningChart: View {
    var current: [RunningPoint]
    var previous: [RunningPoint]

    var body: some View {
        Chart {
            ForEach(previous) { point in
                LineMark(x: .value("Day", point.date),
                         y: .value("Total", Double(point.total)),
                         series: .value("Period", "last"))
                    .foregroundStyle(Theme.accentDeep.opacity(0.65))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
                    .interpolationMethod(.monotone)
            }

            ForEach(current) { point in
                LineMark(x: .value("Day", point.date),
                         y: .value("Total", Double(point.total)),
                         series: .value("Period", "this"))
                    .foregroundStyle(Theme.accent)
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
        .chartYAxis(.hidden)
        .frame(height: 150)
        .accessibilityLabel("Running total for this period and the last one")
    }
}
