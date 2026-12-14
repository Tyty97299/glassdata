import Foundation

enum CSVExport {
    /// One row per day, plus a period summary line. Columns are stable for spreadsheets.
    static func write(state: TrackerState, calendar: Calendar = .current) -> URL? {
        var lines = ["period_start,period_end,date,mobile_bytes,wifi_bytes,total_bytes"]

        var periods: [UsagePeriod] = state.history
        if let current = state.current { periods.append(current) }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        for period in periods {
            let start = formatter.string(from: period.start)
            let end = formatter.string(from: period.end)
            if period.dayUsage.isEmpty {
                lines.append("\(start),\(end),,\(period.mobileBytes),\(period.wifiBytes),\(period.totalBytes)")
                continue
            }
            for day in period.dayUsage.sorted(by: { $0.date < $1.date }) {
                lines.append("\(start),\(end),\(formatter.string(from: day.date)),\(day.mobileBytes),\(day.wifiBytes),\(day.totalBytes)")
            }
        }

        let stamp = formatter.string(from: Date())
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GlassData-\(stamp).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
