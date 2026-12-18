import SwiftUI
import Foundation

/// Real numbers from the stored samples: totals by direction, speeds, averages,
/// the busiest and quietest day, the forecast, and two tables.
struct StatisticsView: View {
    @Environment(UsageStore.self) private var store
    @Binding var selection: Int

    private var stats: Statistics? { store.statistics }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.gutter) {
                let patterns = store.patterns
                header

                if let stats {
                    AIOverviewLinkCard { selection = 3 }

                    SectionHeader(title: "Live")
                    SpeedCard(download: store.liveDownloadBytesPerSecond,
                              upload: store.liveUploadBytesPerSecond,
                              peak: store.peakRateBytesPerSecond)

                    SectionHeader(title: "Today")
                    TodayCard(stats: stats)

                    SectionHeader(title: "Patterns")
                    PatternWeekdayCard(patterns: patterns)
                    PatternHourCard(patterns: patterns)
                    PatternTrendCard(patterns: patterns)
                    PatternMonthCard(patterns: patterns)

                    SectionHeader(title: "This period")
                    TotalsCard(stats: stats)
                    SplitShareCard(stats: stats)
                    AveragesCard(stats: stats)
                    WeekCard(stats: stats)
                    ComparisonCard(stats: stats)
                    StatsForecastCard(summary: store.summary)
                    RunningCard(stats: stats)

                    SectionHeader(title: "Tables")
                    HourTableCard(stats: stats)
                    DayTableCard(stats: stats)

                    SectionHeader(title: "App")
                    CountsCard(stats: stats)
                } else {
                    Card("Statistics") {
                        Text("Add your plan in Settings to start the count.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, 6)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .refreshable { await MainActor.run { store.refreshNow() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.hair) {
            HStack {
                Text("Statistics")
                    .font(Theme.TypeScale.title)
                Spacer()
                LiveBadge(isLive: store.isTrackingEnabled)
            }
            Text("Read from this iPhone's own counters.")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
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
