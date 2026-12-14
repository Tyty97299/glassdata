import SwiftUI

// MARK: - Running total

struct RunningCard: View {
    var stats: Statistics

    var body: some View {
        Card("Running total") {
            TwoPeriodRunningChart(current: stats.periodRunning, previous: stats.previousRunning)
            HStack(spacing: 16) {
                legend("This period", color: Theme.accent)
                if stats.previousRunning.isEmpty == false {
                    legend("Last period", color: Theme.accentDeep)
                }
            }
            if stats.previousRunning.isEmpty {
                Text("The last period appears here after your first renewal.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private func legend(_ text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 3)
            Text(text)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Mobile and Wi-Fi split

struct SplitShareCard: View {
    var stats: Statistics

    var body: some View {
        Card("Mobile and Wi-Fi") {
            HStack(spacing: 18) {
                SplitRing(fraction: stats.mobileFraction ?? 0)
                VStack(alignment: .leading, spacing: 12) {
                    splitLine("Mobile",
                              bytes: stats.mobile,
                              fraction: stats.mobileFraction ?? 0,
                              tint: Theme.accent)
                    splitLine("Wi-Fi",
                              bytes: stats.wifi,
                              fraction: 1 - (stats.mobileFraction ?? 0),
                              tint: Theme.accentDeep)
                }
            }
        }
    }

    private func splitLine(_ title: String, bytes: UInt64, fraction: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(tint).frame(width: 7, height: 7)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(ByteText.percent(min(max(fraction, 0), 1)))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            Text(ByteText.full(bytes))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
