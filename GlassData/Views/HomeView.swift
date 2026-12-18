import SwiftUI

struct HomeView: View {
    @Environment(UsageStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                let patterns = store.patterns
                header

                if let summary = store.summary {
                    HeroCard(summary: summary,
                             thresholds: store.notifications.thresholds,
                             isLive: store.isTrackingEnabled)

                    UnusualNotice(patterns: patterns)
                    TodayGlanceCard(patterns: patterns)
                    SplitCard(summary: summary)

                    if summary.isUnlimited {
                        if let analytics = store.analytics {
                            AnalyticsCard(analytics: analytics, summary: summary)
                        }
                    } else {
                        ForecastCard(summary: summary,
                                     period: store.period,
                                     now: store.now)
                        if summary.isOverCap {
                            OverCapNotice(summary: summary)
                        }
                    }
                } else {
                    Card("No plan yet") {
                        Text("Add your plan in Settings to start the count.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                privateNote
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .refreshable { await MainActor.run { store.refreshNow() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center) {
                Text("GlassData")
                    .font(.system(.title2, design: .rounded, weight: .bold))

                Spacer()

                Button {
                    store.refreshNow()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .chipSurface(cornerRadius: 11)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Refresh the total now")

                LiveBadge(isLive: store.isTrackingEnabled)
            }

            if let summary = store.summary {
                Text(periodLabel(summary.window))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
    }

    private var privateNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill").font(.caption2)
            Text("Counted on this iPhone. Nothing leaves it.")
                .font(.caption2)
        }
        .foregroundStyle(.tertiary)
        .padding(.top, 4)
    }

    private func periodLabel(_ window: PeriodWindow) -> String {
        let start = window.start.formatted(.dateTime.day().month(.abbreviated))
        let end = window.end.addingTimeInterval(-1).formatted(.dateTime.day().month(.abbreviated))
        return "This period · \(start) – \(end)"
    }
}

/// Shown when the total is at or above the cap.
struct OverCapNotice: View {
    var summary: PeriodSummary

    private var overage: UInt64 {
        let cap = summary.capBytes ?? 0
        return summary.mobileBytes > cap ? summary.mobileBytes - cap : 0
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.warning)
            VStack(alignment: .leading, spacing: 3) {
                Text("Cap reached")
                    .font(.subheadline.weight(.semibold))
                Text("You are \(ByteText.full(overage)) over your plan. Check your carrier app before you keep going.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 22, tint: Theme.warning)
        .accessibilityElement(children: .combine)
    }
}
