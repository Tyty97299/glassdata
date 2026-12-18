import SwiftUI

/// A short, plain overview of the owner's own numbers and patterns.
/// Written by Apple Intelligence on the iPhone when it is ready; otherwise a template.
struct AIOverviewCard: View {
    @Environment(UsageStore.self) private var store

    private var service: BriefService { .daily }

    var body: some View {
        Card("AI Overview") {
            if service.hasBrief == false {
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
                VStack(alignment: .leading, spacing: Theme.Space.tight) {
                    Text(service.headline)
                        .font(Theme.TypeScale.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(service.summaryText)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                    if service.suggestion.isEmpty == false {
                        HStack(alignment: .top, spacing: Theme.Space.tight) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.accent)
                            Text(service.suggestion)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(Theme.Space.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chipSurface(cornerRadius: Theme.Radius.control)
                    }
                }
            }

            HStack(alignment: .bottom, spacing: Theme.Space.tight) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(service.note)
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("What the AI sees: \(BriefService.whatAISees)")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: Theme.Space.tight)

                Button {
                    Haptics.tap()
                    Task { await service.generate(facts: facts, allowAI: store.isAIEnabled, force: true) }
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
        .task(id: store.isAIEnabled) {
            let needs = service.prepare(allowAI: store.isAIEnabled)
            if needs || service.hasBrief == false {
                await service.generate(facts: facts, allowAI: store.isAIEnabled)
            }
        }
    }

    /// Only figures the app already computed, plus the local pattern lines.
    private var facts: BriefFacts {
        BriefFacts.make(kind: .daily,
                        summary: store.summary,
                        patterns: store.patterns,
                        now: store.now)
    }
}
