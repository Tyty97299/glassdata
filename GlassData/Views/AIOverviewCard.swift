import SwiftUI

/// A short, plain overview of the owner's own numbers. On-device when the phone allows it.
struct AIOverviewCard: View {
    @Environment(UsageStore.self) private var store

    @State private var hasAsked = false

    private var service: OverviewService { .shared }

    var body: some View {
        Card("AI Overview") {
            if service.text.isEmpty {
                if service.isGenerating {
                    HStack(spacing: Theme.Space.tight) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Writing the overview…")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text("The overview appears here in a moment.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                Text(service.text)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }

            HStack(alignment: .bottom, spacing: Theme.Space.tight) {
                Text(service.note)
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: Theme.Space.tight)

                Button {
                    Haptics.tap()
                    Task { await service.generate(facts: facts, force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 30, height: 30)
                        .chipSurface(cornerRadius: 10)
                }
                .buttonStyle(PressableStyle())
                .disabled(service.isGenerating)
                .accessibilityLabel("Write the overview again")
            }
        }
        .task {
            service.prepare()
            guard hasAsked == false else { return }
            hasAsked = true
            await service.generate(facts: facts)
        }
    }

    /// Only the numbers the app already computed, written as text.
    private var facts: OverviewFacts {
        let summary = store.summary
        let stats = store.statistics
        let todayMobile = stats?.todayMobile ?? 0
        let todayWifi = stats?.todayWifi ?? 0
        let periodMobile = summary?.mobileBytes ?? 0
        let periodWifi = summary?.wifiBytes ?? 0

        let comparison: String
        if let change = stats?.changeFromPrevious {
            comparison = StatsText.signedPercent(change)
        } else {
            comparison = "no last period to compare yet"
        }

        let forecast: String
        if let summary {
            if summary.isUnlimited {
                forecast = "there is no cap on this plan"
            } else if let hit = summary.capHitDate {
                forecast = "the cap is reached around \(StatsText.shortDate(hit))"
            } else {
                forecast = "the cap is not reached this period, with \(ByteText.full(summary.projectedMobileBytes)) projected"
            }
        } else {
            forecast = "there is no forecast yet"
        }

        return OverviewFacts(todayTotal: ByteText.full(todayMobile &+ todayWifi),
                             todayMobile: ByteText.full(todayMobile),
                             todayWifi: ByteText.full(todayWifi),
                             periodTotal: ByteText.full(periodMobile &+ periodWifi),
                             periodMobile: ByteText.full(periodMobile),
                             periodWifi: ByteText.full(periodWifi),
                             capText: summary?.capBytes.map(ByteText.full) ?? "no cap",
                             percentUsed: summary?.fractionUsed.map(ByteText.percent) ?? "unknown",
                             daysLeft: summary.map { NotificationText.days($0.daysLeft) } ?? "unknown",
                             dailyAverage: summary.map { ByteText.full(UInt64(max(0, $0.dailyRate))) } ?? "not yet",
                             forecast: forecast,
                             busiestHour: stats?.busiestHour.map { StatsText.hourLabel($0) } ?? "not yet",
                             busiestDay: stats?.busiestDay.map { StatsText.shortDate($0.date) } ?? "not yet",
                             comparison: comparison)
    }
}
