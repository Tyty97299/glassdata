import SwiftUI
import Foundation

/// Real numbers from the stored samples: totals by direction, speeds, averages,
/// the busiest and quietest day, the forecast, and two tables.
struct StatisticsView: View {
    @Environment(UsageStore.self) private var store

    private var stats: Statistics? { store.statistics }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                if let stats {
                    SpeedCard(download: store.liveDownloadBytesPerSecond,
                              upload: store.liveUploadBytesPerSecond,
                              peak: store.peakRateBytesPerSecond)
                    TotalsCard(stats: stats)
                    TodayCard(stats: stats)
                    AveragesCard(stats: stats)
                    WeekCard(stats: stats)
                    ComparisonCard(stats: stats)
                    StatsForecastCard(summary: store.summary)
                    RunningCard(stats: stats)
                    SplitShareCard(stats: stats)
                    CountsCard(stats: stats)
                    HourTableCard(stats: stats)
                    DayTableCard(stats: stats)
                } else {
                    Card("Statistics") {
                        Text("Add your plan in Settings to start the count.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .refreshable { await MainActor.run { store.refreshNow() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Statistics")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Spacer()
                LiveBadge(isLive: store.isTrackingEnabled)
            }
            Text("Read from this iPhone's own counters.")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 6)
    }
}

/// The short strings every Statistics card shares.
enum StatsText {
    static let needsTwoDays = "Not enough data yet — needs 2 days"

    static func bytes(_ value: UInt64?) -> String {
        value.map(ByteText.full) ?? "—"
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d:00", hour)
    }

    static func signedPercent(_ change: Double) -> String {
        let value = abs(change).formatted(.percent.precision(.fractionLength(0)))
        return (change >= 0 ? "+" : "−") + value
    }

    static func capHitText(_ summary: PeriodSummary) -> String {
        if summary.isOverCap { return "Reached" }
        guard let date = summary.capHitDate else { return "Not this period" }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
