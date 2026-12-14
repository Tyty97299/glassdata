import SwiftUI

// MARK: - Live speed

struct SpeedCard: View {
    var download: Double
    var upload: Double
    var peak: Double

    var body: some View {
        Card("Live speed") {
            HStack(spacing: 10) {
                SpeedTile(title: "Down", bytesPerSecond: download, symbol: "arrow.down", tint: Theme.accent)
                SpeedTile(title: "Up", bytesPerSecond: upload, symbol: "arrow.up", tint: Theme.accentDeep)
            }
            MetricRow(title: "Peak today",
                      value: ByteText.speed(peak),
                      systemImage: "bolt.fill")
            Text("Measured between two counter reads, about once a second.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }
}

struct SpeedTile: View {
    var title: String
    var bytesPerSecond: Double
    var symbol: String
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Text(ByteText.speed(bytesPerSecond))
                .font(Theme.TypeScale.figure(.title3))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.small)
        .chipSurface(cornerRadius: Theme.Radius.control)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Received and sent

struct TotalsCard: View {
    var stats: Statistics

    var body: some View {
        Card("Received and sent") {
            HStack(spacing: 10) {
                let inParts = ByteText.split(stats.mobileReceived)
                StatChip(value: inParts.value, unit: inParts.unit, label: "Mobile in")
                let outParts = ByteText.split(stats.mobileSent)
                StatChip(value: outParts.value, unit: outParts.unit, label: "Mobile out")
            }
            HStack(spacing: 10) {
                let inParts = ByteText.split(stats.wifiReceived)
                StatChip(value: inParts.value, unit: inParts.unit, label: "Wi-Fi in")
                let outParts = ByteText.split(stats.wifiSent)
                StatChip(value: outParts.value, unit: outParts.unit, label: "Wi-Fi out")
            }

            Divider().overlay(Theme.hairline)

            MetricRow(title: "Both received",
                      value: ByteText.full(stats.totalReceived),
                      systemImage: "arrow.down.circle")
            MetricRow(title: "Both sent",
                      value: ByteText.full(stats.totalSent),
                      systemImage: "arrow.up.circle")
            MetricRow(title: "Both, total",
                      value: ByteText.full(stats.total),
                      systemImage: "arrow.left.arrow.right")

            Text("Counted per interface, each direction on its own.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
    }
}
