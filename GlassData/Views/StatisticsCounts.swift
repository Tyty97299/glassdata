import SwiftUI

// MARK: - Counts

struct CountsCard: View {
    var stats: Statistics

    var body: some View {
        Card("Counts") {
            MetricRow(title: "Reads logged",
                      value: ByteText.raw(UInt64(max(0, stats.sampleCount))),
                      systemImage: "arrow.triangle.2.circlepath")
            MetricRow(title: "Tracking started",
                      value: stats.trackingStartedAt.map { $0.formatted(.dateTime.day().month(.abbreviated).year()) } ?? "—",
                      systemImage: "calendar.badge.clock")
            MetricRow(title: "Total since install",
                      value: ByteText.full(stats.lifetimeBytes),
                      systemImage: "internaldrive")
            MetricRow(title: "Open and reading",
                      value: ByteText.duration(stats.readingSeconds),
                      systemImage: "timer")
        }
    }
}

// MARK: - Table parts

struct StatsTableHeader: View {
    var firstColumn: String

    var body: some View {
        HStack {
            Text(firstColumn)
                .frame(width: 62, alignment: .leading)
            Text("Mobile")
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text("Wi-Fi")
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text("Total")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.caption2.weight(.semibold))
        .textCase(.uppercase)
        .foregroundStyle(.secondary)
    }
}

struct StatsTableRow: View {
    var label: String
    var mobile: UInt64
    var wifi: UInt64
    var total: UInt64

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 62, alignment: .leading)
            Text(ByteText.full(mobile))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(ByteText.full(wifi))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(ByteText.full(total))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.caption.monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }
}
