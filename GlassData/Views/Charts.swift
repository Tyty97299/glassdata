import SwiftUI
import Charts

/// Day bars for mobile data, rounded and gradient-filled.
struct DayBarChart: View {
    var days: [DayUsage]

    private var stride: Int {
        max(1, days.count / 5)
    }

    var body: some View {
        Chart(days) { day in
            BarMark(x: .value("Day", day.date, unit: .day),
                    y: .value("Mobile", Double(day.mobileBytes)))
                .cornerRadius(5)
                .foregroundStyle(Theme.barGradient)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: stride)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date, format: .dateTime.day())
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(.white.opacity(0.08))
                AxisValueLabel {
                    if let bytes = value.as(Double.self) {
                        Text(ByteText.full(UInt64(max(0, bytes))))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(height: 168)
        .accessibilityLabel("Mobile data for each day of this period")
    }
}

/// The running total for this period.
struct RunningTotalChart: View {
    var points: [RunningPoint]

    var body: some View {
        Chart(points) { point in
            AreaMark(x: .value("Day", point.date), y: .value("Total", Double(point.total)))
                .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.35), Theme.accent.opacity(0.02)],
                                                startPoint: .top,
                                                endPoint: .bottom))
                .interpolationMethod(.monotone)

            LineMark(x: .value("Day", point.date), y: .value("Total", Double(point.total)))
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .interpolationMethod(.monotone)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date, format: .dateTime.day().month(.abbreviated))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 140)
        .accessibilityLabel("Running total of mobile data this period")
    }
}

/// Solid line to today, dashed line to the projected total at period end.
struct ProjectionChart: View {
    var actual: [RunningPoint]
    var projection: [RunningPoint]

    var body: some View {
        Chart {
            ForEach(actual) { point in
                AreaMark(x: .value("Day", point.date), y: .value("Used", Double(point.total)))
                    .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.3), Theme.accent.opacity(0.02)],
                                                    startPoint: .top,
                                                    endPoint: .bottom))
                    .interpolationMethod(.monotone)

                LineMark(x: .value("Day", point.date), y: .value("Used", Double(point.total)))
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.monotone)
            }

            ForEach(projection) { point in
                LineMark(x: .value("Day", point.date),
                         y: .value("Used", Double(point.total)),
                         series: .value("Kind", "projection"))
                    .foregroundStyle(Theme.accent.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 4]))
            }

            ForEach(projection.suffix(1)) { end in
                PointMark(x: .value("Day", end.date), y: .value("Used", Double(end.total)))
                    .foregroundStyle(Theme.accent)
                    .symbolSize(26)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 92)
        .accessibilityHidden(true)
    }
}

/// A compact bar strip for a past period.
struct MiniBars: View {
    var days: [DayUsage]

    var body: some View {
        GeometryReader { proxy in
            let maximum = max(1, days.map(\.mobileBytes).max() ?? 1)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(days) { day in
                    Capsule()
                        .fill(Theme.accent.opacity(0.75))
                        .frame(height: max(2, proxy.size.height * CGFloat(Double(day.mobileBytes) / Double(maximum))))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}
