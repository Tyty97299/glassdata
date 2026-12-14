import Foundation

enum CSVExport {
    /// One row per minute sample, per hour sample and per day, plus one row per period.
    /// Columns are stable for spreadsheets; empty cells mean "not measured".
    static func write(state: TrackerState, calendar: Calendar = .current) -> URL? {
        let header = [
            "type", "period_start", "period_end", "time",
            "mobile_bytes", "wifi_bytes", "total_bytes",
            "mobile_received_bytes", "mobile_sent_bytes",
            "wifi_received_bytes", "wifi_sent_bytes"
        ]
        var lines = [header.joined(separator: ",")]

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.dateFormat = "yyyy-MM-dd"

        let minuteFormatter = DateFormatter()
        minuteFormatter.locale = Locale(identifier: "en_US_POSIX")
        minuteFormatter.dateFormat = "yyyy-MM-dd HH:mm"

        let hourFormatter = DateFormatter()
        hourFormatter.locale = Locale(identifier: "en_US_POSIX")
        hourFormatter.dateFormat = "yyyy-MM-dd HH:00"

        var periods: [UsagePeriod] = state.history
        if let current = state.current { periods.append(current) }

        for period in periods {
            let start = dayFormatter.string(from: period.start)
            let end = dayFormatter.string(from: period.end)

            // Period summary row: the only row with the received and sent counts.
            lines.append(row(["period", start, end, "",
                              String(period.mobileBytes), String(period.wifiBytes), String(period.totalBytes),
                              String(period.mobileReceived), String(period.mobileSent),
                              String(period.wifiReceived), String(period.wifiSent)]))

            for day in period.dayUsage.sorted(by: { $0.date < $1.date }) {
                lines.append(row(["day", start, end, dayFormatter.string(from: day.date),
                                  String(day.mobileBytes), String(day.wifiBytes), String(day.totalBytes),
                                  "", "", "", ""]))
            }
        }

        for hour in state.hours.sorted(by: { $0.hour < $1.hour }) {
            lines.append(row(["hour", "", "", hourFormatter.string(from: hour.hour),
                              String(hour.mobile), String(hour.wifi), String(hour.total),
                              "", "", "", ""]))
        }

        for minute in state.minutes.sorted(by: { $0.minute < $1.minute }) {
            lines.append(row(["minute", "", "", minuteFormatter.string(from: minute.minute),
                              String(minute.mobile), String(minute.wifi), String(minute.total),
                              "", "", "", ""]))
        }

        let stamp = dayFormatter.string(from: Date())
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GlassData-\(stamp).csv")
        do {
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private static func row(_ cells: [String]) -> String {
        cells.joined(separator: ",")
    }
}
