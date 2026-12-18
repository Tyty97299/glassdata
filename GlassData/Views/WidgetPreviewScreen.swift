import SwiftUI
import WidgetKit

/// Shows the real "Today vs usual" widget view at its Home Screen size.
/// Used only by the simulator screenshot runs, through `-glassdata.widget small|medium`.
struct WidgetPreviewScreen: View {
    var size: String

    private var family: WidgetFamily {
        size == "small" ? .systemSmall : .systemMedium
    }

    private var side: CGFloat {
        size == "small" ? 170 : 364
    }

    private var height: CGFloat {
        size == "small" ? 170 : 170
    }

    private var entry: SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: .preview, isPreview: true)
    }

    var body: some View {
        VStack(spacing: Theme.Space.medium) {
            VStack(spacing: 4) {
                Text("Today vs usual")
                    .font(Theme.TypeScale.title)
                Text(size == "small" ? "Small Home Screen widget" : "Medium Home Screen widget")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }

            TodayWidgetView(entry: entry,
                            familyOverride: family,
                            previewMode: true)
                .frame(width: side, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.12), radius: 18, y: 8)

            Text("Preview with sample data. On the Home Screen the widget reads your own count.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Theme.Space.screen)
    }
}
