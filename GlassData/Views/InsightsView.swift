import SwiftUI

/// Personal patterns from stored data only: daily and weekly briefs, today against usual,
/// predictions, charts, unusual days and learning status.
struct InsightsView: View {
    @Environment(UsageStore.self) private var store

    var body: some View {
        let patterns = store.patterns
        return ScrollView {
            VStack(spacing: Theme.Space.gutter) {
                header(patterns)

                if store.hasPlan {
                    AIBriefCard(title: "Daily brief",
                                service: .daily,
                                facts: BriefFacts.make(kind: .daily,
                                                       summary: store.summary,
                                                       patterns: patterns,
                                                       now: store.now))
                    AIBriefCard(title: "Weekly report",
                                service: .weekly,
                                facts: BriefFacts.make(kind: .weekly,
                                                       summary: store.summary,
                                                       patterns: patterns,
                                                       now: store.now))

                    SectionHeader(title: "Today")
                    TodayGlanceCard(patterns: patterns)
                    UnusualNotice(patterns: patterns)

                    SectionHeader(title: "Predictions")
                    PredictionsCard(patterns: patterns)

                    SectionHeader(title: "Patterns")
                    PatternsListCard(patterns: patterns)
                    PatternWeekdayCard(patterns: patterns)
                    PatternHourCard(patterns: patterns)
                    PatternTrendCard(patterns: patterns)
                    PatternMonthCard(patterns: patterns)

                    SectionHeader(title: "Unusual days")
                    UnusualDaysCard(patterns: patterns)

                    SectionHeader(title: "Learning")
                    LearningStatusCard(patterns: patterns)

                    privacyNote
                } else {
                    Card("Insights") {
                        Text("Add your plan in Settings to start the count and learn your patterns.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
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

    private func header(_ patterns: UsagePatterns) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.hair) {
            HStack(alignment: .center) {
                Text("Insights")
                    .font(Theme.TypeScale.title)
                Spacer()
                Text(patterns.confidence.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .chipSurface(cornerRadius: Theme.Radius.control)
                    .accessibilityLabel("Pattern confidence: \(patterns.confidence.label)")
            }
            Text("Patterns from this iPhone, built from your stored days and hours.")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
    }

    private var privacyNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill").font(.caption2)
            Text("Patterns and briefs stay on this iPhone. Apple Intelligence runs on the device.")
                .font(.caption2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.textTertiary)
        .padding(.top, 4)
    }
}
