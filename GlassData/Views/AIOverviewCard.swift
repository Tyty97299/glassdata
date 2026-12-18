import SwiftUI

/// A compact one-line link from Stats to the daily brief on the Insights tab.
/// The full brief lives in one place only: Insights.
struct AIOverviewLinkCard: View {
    @Environment(UsageStore.self) private var store
    var openInsights: () -> Void

    private var service: BriefService { .daily }

    var body: some View {
        Button {
            Haptics.tap()
            openInsights()
        } label: {
            HStack(spacing: Theme.Space.small) {
                Image(systemName: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Theme.accent.opacity(0.14)))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Daily brief")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    Text(oneLine)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: Theme.Space.tight)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(Theme.Space.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel(cornerRadius: 22)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Daily brief. \(oneLine). Opens Insights.")
        .task(id: store.isAIEnabled) {
            let needs = service.prepare(allowAI: store.isAIEnabled)
            if needs || service.hasBrief == false {
                await service.generate(facts: facts, allowAI: store.isAIEnabled)
            }
        }
    }

    private var oneLine: String {
        if service.hasBrief, service.headline.isEmpty == false {
            return service.headline
        }
        return service.isGenerating ? "Writing your daily brief…" : "Open Insights for your daily brief"
    }

    /// Only figures the app already computed.
    private var facts: BriefFacts {
        BriefFacts.make(kind: .daily,
                        summary: store.summary,
                        patterns: store.patterns,
                        now: store.now)
    }
}
