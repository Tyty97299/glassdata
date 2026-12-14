import Foundation

/// One calendar day of traffic. Mobile and Wi-Fi are kept apart on purpose.
struct DayUsage: Codable, Identifiable, Equatable, Sendable {
    var id: Date { date }
    var date: Date
    var mobileBytes: UInt64
    var wifiBytes: UInt64

    init(date: Date, mobileBytes: UInt64 = 0, wifiBytes: UInt64 = 0) {
        self.date = date
        self.mobileBytes = mobileBytes
        self.wifiBytes = wifiBytes
    }

    var totalBytes: UInt64 { mobileBytes &+ wifiBytes }
}

/// One plan period: the window plus everything measured inside it.
struct UsagePeriod: Codable, Identifiable, Equatable, Sendable {
    var id: Date { start }
    var start: Date
    var end: Date
    var mobileBytes: UInt64 = 0
    var wifiBytes: UInt64 = 0
    var dayUsage: [DayUsage] = []
    /// Mobile bytes per hour of the day, summed over the period. Used for "busiest hour".
    var mobileHourBuckets: [UInt64] = Array(repeating: 0, count: 24)
    var alertedThresholds: [Int] = []

    var window: PeriodWindow { PeriodWindow(start: start, end: end) }

    var totalBytes: UInt64 { mobileBytes &+ wifiBytes }
}

/// A point on the running-total chart.
struct RunningPoint: Identifiable, Equatable, Sendable {
    var id: Date { date }
    var date: Date
    var total: UInt64
}

extension UsagePeriod {
    /// Days in the window up to `limit`, with empty days filled in so charts keep an even axis.
    func denseDays(until limit: Date, calendar: Calendar = .current) -> [DayUsage] {
        let windowLastDay = calendar.startOfDay(for: end.addingTimeInterval(-1))
        let last = min(calendar.startOfDay(for: limit), windowLastDay)
        var cursor = calendar.startOfDay(for: start)
        var result: [DayUsage] = []
        while cursor <= last, result.count < 400 {
            if let match = dayUsage.first(where: { calendar.isDate($0.date, inSameDayAs: cursor) }) {
                result.append(DayUsage(date: cursor, mobileBytes: match.mobileBytes, wifiBytes: match.wifiBytes))
            } else {
                result.append(DayUsage(date: cursor))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    /// Running mobile total, day by day, for the line chart.
    func cumulativeMobile(until limit: Date, calendar: Calendar = .current) -> [RunningPoint] {
        var total: UInt64 = 0
        return denseDays(until: limit, calendar: calendar).map { day in
            total &+= day.mobileBytes
            return RunningPoint(date: day.date, total: total)
        }
    }
}
