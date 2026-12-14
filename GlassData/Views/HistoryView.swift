import SwiftUI

struct HistoryView: View {
    @Environment(UsageStore.self) private var store
    @State private var showsPast = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack {
                    Text("History")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Spacer()
                }
                .padding(.top, 6)

                Picker("Range", selection: $showsPast) {
                    Text("This period").tag(false)
                    Text("Past periods").tag(true)
                }
                .pickerStyle(.segmented)

                if showsPast {
                    pastPeriods
                } else {
                    currentPeriod
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var currentPeriod: some View {
        if let period = store.period, let summary = store.summary {
            let days = period.denseDays(until: store.now)

            Card("Mobile data by day") {
                if days.allSatisfy({ $0.mobileBytes == 0 }) {
                    Text("No mobile traffic counted yet in this period.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    DayBarChart(days: days)
                }
                Text("\(summary.window.start.formatted(.dateTime.day().month(.abbreviated))) – \(summary.window.end.addingTimeInterval(-1).formatted(.dateTime.day().month(.abbreviated)))  ·  \(days.count) days shown")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Card("Running total") {
                RunningTotalChart(points: period.cumulativeMobile(until: store.now))
                HStack(spacing: 6) {
                    Circle().fill(Theme.accent).frame(width: 7, height: 7)
                    Text("Mobile data from the start of this period")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Card("This period") {
                MetricRow(title: "Mobile", value: ByteText.full(period.mobileBytes), systemImage: "antenna.radiowaves.left.and.right")
                MetricRow(title: "Wi-Fi", value: ByteText.full(period.wifiBytes), systemImage: "wifi")
                MetricRow(title: "Average per day",
                          value: ByteText.full(UInt64(max(0, summary.dailyRate))),
                          systemImage: "chart.line.uptrend.xyaxis")
                MetricRow(title: "Busiest day",
                          value: busiestDayText(days),
                          systemImage: "flame")
            }
        } else {
            Card("This period") {
                Text("No plan yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var pastPeriods: some View {
        if store.history.isEmpty {
            Card("Past periods") {
                Text("Past periods appear here after your first renewal. GlassData keeps the last 24.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            ForEach(Array(store.history.reversed())) { period in
                PastPeriodCard(period: period)
            }
        }
    }

    private func busiestDayText(_ days: [DayUsage]) -> String {
        guard let busiest = days.max(by: { $0.mobileBytes < $1.mobileBytes }), busiest.mobileBytes > 0 else {
            return "—"
        }
        return busiest.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
}

struct PastPeriodCard: View {
    var period: UsagePeriod

    private var days: [DayUsage] {
        period.denseDays(until: period.end.addingTimeInterval(-1))
    }

    var body: some View {
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(period.start.formatted(.dateTime.day().month(.abbreviated))) – \(period.end.addingTimeInterval(-1).formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.subheadline.weight(.semibold))
                    Text("\(days.count) days · \(ByteText.full(period.wifiBytes)) on Wi-Fi")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(ByteText.split(period.mobileBytes).value)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .monospacedDigit()
                    Text("\(ByteText.split(period.mobileBytes).unit) mobile")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if days.isEmpty == false {
                MiniBars(days: days)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
