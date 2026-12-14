import SwiftUI

// MARK: - Per hour

struct HourTableCard: View {
    var stats: Statistics

    private var rows: [HourRow] {
        stats.hourRows.filter { $0.total > 0 }
    }

    var body: some View {
        Card("Today, by hour") {
            StatsTableHeader(firstColumn: "Hour")
            if rows.isEmpty {
                Text("No traffic counted today yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(rows) { row in
                    StatsTableRow(label: StatsText.hourLabel(row.hour),
                                  mobile: row.mobile,
                                  wifi: row.wifi,
                                  total: row.total)
                }
            }
        }
    }
}

// MARK: - Per day

struct DayTableCard: View {
    var stats: Statistics

    var body: some View {
        Card("This period, by day") {
            StatsTableHeader(firstColumn: "Day")
            ForEach(stats.dayRows) { day in
                StatsTableRow(label: StatsText.shortDate(day.date),
                              mobile: day.mobileBytes,
                              wifi: day.wifiBytes,
                              total: day.totalBytes)
            }
            Text("Mobile and Wi-Fi added together in the total, exact to the KB.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }
}
