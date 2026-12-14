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

/// One minute of traffic, kept for about a day so the short windows are real.
struct MinuteSample: Codable, Identifiable, Equatable, Sendable {
    var id: Date { minute }
    var minute: Date
    var mobile: UInt64
    var wifi: UInt64

    init(minute: Date, mobile: UInt64 = 0, wifi: UInt64 = 0) {
        self.minute = minute
        self.mobile = mobile
        self.wifi = wifi
    }

    var total: UInt64 { mobile &+ wifi }
}

/// One hour of traffic, rolled up from the minutes and kept for about 14 days.
struct HourSample: Codable, Identifiable, Equatable, Sendable {
    var id: Date { hour }
    var hour: Date
    var mobile: UInt64
    var wifi: UInt64

    init(hour: Date, mobile: UInt64 = 0, wifi: UInt64 = 0) {
        self.hour = hour
        self.mobile = mobile
        self.wifi = wifi
    }

    var total: UInt64 { mobile &+ wifi }
}

/// One plan period: the window plus everything measured inside it.
struct UsagePeriod: Codable, Identifiable, Equatable, Sendable {
    var id: Date { start }
    var start: Date
    var end: Date
    var mobileBytes: UInt64 = 0
    var wifiBytes: UInt64 = 0
    var dayUsage: [DayUsage] = []
    /// Bytes per hour of the day, summed over the period. Used for "busiest hour".
    var mobileHourBuckets: [UInt64] = Array(repeating: 0, count: 24)
    var wifiHourBuckets: [UInt64] = Array(repeating: 0, count: 24)
    /// Direction split. The totals above stay the source of truth.
    var mobileReceived: UInt64 = 0
    var mobileSent: UInt64 = 0
    var wifiReceived: UInt64 = 0
    var wifiSent: UInt64 = 0
    var alertedThresholds: [Int] = []

    init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }

    var window: PeriodWindow { PeriodWindow(start: start, end: end) }

    var totalBytes: UInt64 { mobileBytes &+ wifiBytes }

    /// Old saved JSON has no direction split and no Wi-Fi buckets, so every field is optional here.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        start = try container.decode(Date.self, forKey: .start)
        end = try container.decode(Date.self, forKey: .end)
        mobileBytes = try container.decodeIfPresent(UInt64.self, forKey: .mobileBytes) ?? 0
        wifiBytes = try container.decodeIfPresent(UInt64.self, forKey: .wifiBytes) ?? 0
        dayUsage = try container.decodeIfPresent([DayUsage].self, forKey: .dayUsage) ?? []
        mobileHourBuckets = try container.decodeIfPresent([UInt64].self, forKey: .mobileHourBuckets) ?? Array(repeating: 0, count: 24)
        wifiHourBuckets = try container.decodeIfPresent([UInt64].self, forKey: .wifiHourBuckets) ?? Array(repeating: 0, count: 24)
        mobileReceived = try container.decodeIfPresent(UInt64.self, forKey: .mobileReceived) ?? 0
        mobileSent = try container.decodeIfPresent(UInt64.self, forKey: .mobileSent) ?? 0
        wifiReceived = try container.decodeIfPresent(UInt64.self, forKey: .wifiReceived) ?? 0
        wifiSent = try container.decodeIfPresent(UInt64.self, forKey: .wifiSent) ?? 0
        alertedThresholds = try container.decodeIfPresent([Int].self, forKey: .alertedThresholds) ?? []
        if mobileHourBuckets.count != 24 {
            mobileHourBuckets = Array(repeating: 0, count: 24)
        }
        if wifiHourBuckets.count != 24 {
            wifiHourBuckets = Array(repeating: 0, count: 24)
        }
    }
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

    /// Running mobile plus Wi-Fi total, day by day.
    func cumulativeTotal(until limit: Date, calendar: Calendar = .current) -> [RunningPoint] {
        var total: UInt64 = 0
        return denseDays(until: limit, calendar: calendar).map { day in
            total &+= day.totalBytes
            return RunningPoint(date: day.date, total: total)
        }
    }
}
