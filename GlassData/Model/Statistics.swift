import Foundation

/// One hour of today, for the per-hour table.
struct HourRow: Identifiable, Sendable {
    var id: Int { hour }
    var hour: Int
    var mobile: UInt64
    var wifi: UInt64
    var total: UInt64 { mobile &+ wifi }
}

/// Every extra number the Statistics screen shows, calculated from stored data only.
struct Statistics: Sendable {
    var mobile: UInt64 = 0
    var wifi: UInt64 = 0
    var mobileReceived: UInt64 = 0
    var mobileSent: UInt64 = 0
    var wifiReceived: UInt64 = 0
    var wifiSent: UInt64 = 0

    var todayMobile: UInt64 = 0
    var todayWifi: UInt64 = 0
    var lastHourBytes: UInt64 = 0
    var last10MinutesBytes: UInt64 = 0
    var hoursToday: [UInt64] = Array(repeating: 0, count: 24)

    var dailyAverage: UInt64? = nil
    var last7DaysAverage: UInt64? = nil
    var medianDay: UInt64? = nil
    var busiestDay: DayUsage? = nil
    var quietestDay: DayUsage? = nil
    var busiestHour: Int? = nil
    var busiestHourBytes: UInt64 = 0
    var busiestHourToday: Int? = nil

    var weekdayAverage: UInt64? = nil
    var weekendAverage: UInt64? = nil
    var last7Days: [DayUsage] = []

    var previousTotal: UInt64? = nil
    var changeFromPrevious: Double? = nil

    var daysWithData: Int = 0
    var dayRows: [DayUsage] = []
    var hourRows: [HourRow] = []

    var sampleCount: Int = 0
    var trackingStartedAt: Date? = nil
    var lifetimeBytes: UInt64 = 0
    var readingSeconds: Double = 0

    var periodRunning: [RunningPoint] = []
    var previousRunning: [RunningPoint] = []

    var total: UInt64 { mobile &+ wifi }
    var totalReceived: UInt64 { mobileReceived &+ wifiReceived }
    var totalSent: UInt64 { mobileSent &+ wifiSent }
    var todayTotal: UInt64 { todayMobile &+ todayWifi }

    /// Averages and medians need at least two days of real data.
    var hasEnoughHistory: Bool { daysWithData >= 2 }

    var mobileFraction: Double? {
        guard total > 0 else { return nil }
        return Double(mobile) / Double(total)
    }

    static func make(state: TrackerState, now: Date, calendar: Calendar = .current) -> Statistics {
        var stats = Statistics()
        stats.sampleCount = state.sampleCount
        stats.lifetimeBytes = state.lifetimeMobile &+ state.lifetimeWifi
        stats.readingSeconds = state.foregroundSeconds
        stats.trackingStartedAt = state.trackingStartedAt ?? state.current?.start

        guard let period = state.current else { return stats }

        stats.mobile = period.mobileBytes
        stats.wifi = period.wifiBytes
        stats.mobileReceived = period.mobileReceived
        stats.mobileSent = period.mobileSent
        stats.wifiReceived = period.wifiReceived
        stats.wifiSent = period.wifiSent

        // MARK: Period days

        let days = period.denseDays(until: now, calendar: calendar)
        stats.dayRows = days
        let daysWithData = days.filter { $0.totalBytes > 0 }
        stats.daysWithData = daysWithData.count

        if days.isEmpty == false {
            stats.dailyAverage = UInt64((Double(period.totalBytes) / Double(days.count)).rounded())
        }
        if daysWithData.count >= 2 {
            stats.medianDay = median(daysWithData.map(\.totalBytes))
        }
        if let busiest = daysWithData.max(by: { $0.totalBytes < $1.totalBytes }) {
            stats.busiestDay = busiest
        }
        if let quietest = daysWithData.min(by: { $0.totalBytes < $1.totalBytes }) {
            stats.quietestDay = quietest
        }

        // MARK: Busiest hour of the period

        var hourTotals = Array(repeating: UInt64(0), count: 24)
        for hour in 0..<24 {
            let mobileBucket = hour < period.mobileHourBuckets.count ? period.mobileHourBuckets[hour] : 0
            let wifiBucket = hour < period.wifiHourBuckets.count ? period.wifiHourBuckets[hour] : 0
            hourTotals[hour] = mobileBucket &+ wifiBucket
        }
        if let peak = hourTotals.max(), peak > 0 {
            stats.busiestHour = hourTotals.firstIndex(of: peak)
            stats.busiestHourBytes = peak
        }

        // MARK: Weekday and weekend

        let weekdayDays = days.filter { isWeekend($0.date, calendar: calendar) == false }
        let weekendDays = days.filter { isWeekend($0.date, calendar: calendar) }
        if weekdayDays.isEmpty == false {
            let sum = weekdayDays.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
            stats.weekdayAverage = sum / UInt64(weekdayDays.count)
        }
        if weekendDays.isEmpty == false {
            let sum = weekendDays.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
            stats.weekendAverage = sum / UInt64(weekendDays.count)
        }

        // MARK: Last seven days, across periods

        var byDay: [Date: DayUsage] = [:]
        for past in state.history {
            for day in past.dayUsage {
                byDay[calendar.startOfDay(for: day.date)] = day
            }
        }
        for day in period.dayUsage {
            byDay[calendar.startOfDay(for: day.date)] = day
        }
        let startOfToday = calendar.startOfDay(for: now)
        var last7: [DayUsage] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: startOfToday) else { continue }
            let key = calendar.startOfDay(for: date)
            last7.append(byDay[key] ?? DayUsage(date: key))
        }
        stats.last7Days = last7

        let daysTracked = trackingDays(state: state, now: now, calendar: calendar)
        if last7.filter({ $0.totalBytes > 0 }).count >= 2 {
            let sum = last7.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
            let divisor = UInt64(min(7, max(1, daysTracked)))
            stats.last7DaysAverage = sum / divisor
        }

        // MARK: Today, from the minute samples

        let today = startOfToday
        let todaysMinutes = state.minutes.filter { calendar.isDate($0.minute, inSameDayAs: today) }
        stats.todayMobile = todaysMinutes.reduce(UInt64(0)) { $0 &+ $1.mobile }
        stats.todayWifi = todaysMinutes.reduce(UInt64(0)) { $0 &+ $1.wifi }
        if todaysMinutes.isEmpty {
            let dayRow = period.dayUsage.first { calendar.isDate($0.date, inSameDayAs: today) }
            stats.todayMobile = dayRow?.mobileBytes ?? 0
            stats.todayWifi = dayRow?.wifiBytes ?? 0
        }

        // Windows that cross midnight use the kept tail of yesterday too.
        let hourAgo = now.addingTimeInterval(-3_600)
        let tenMinutesAgo = now.addingTimeInterval(-600)
        stats.lastHourBytes = state.minutes
            .filter { $0.minute >= hourAgo }
            .reduce(UInt64(0)) { $0 &+ $1.total }
        stats.last10MinutesBytes = state.minutes
            .filter { $0.minute >= tenMinutesAgo }
            .reduce(UInt64(0)) { $0 &+ $1.total }

        var hourRows: [HourRow] = []
        for hour in 0..<24 {
            let rows = todaysMinutes.filter { calendar.component(.hour, from: $0.minute) == hour }
            let mobileBytes = rows.reduce(UInt64(0)) { $0 &+ $1.mobile }
            let wifiBytes = rows.reduce(UInt64(0)) { $0 &+ $1.wifi }
            hourRows.append(HourRow(hour: hour, mobile: mobileBytes, wifi: wifiBytes))
            stats.hoursToday[hour] = mobileBytes &+ wifiBytes
        }
        stats.hourRows = hourRows
        if let peakToday = stats.hoursToday.max(), peakToday > 0 {
            stats.busiestHourToday = stats.hoursToday.firstIndex(of: peakToday)
        }

        // MARK: Comparison with the last period

        if let previous = state.history.last {
            stats.previousTotal = previous.totalBytes
            if previous.totalBytes > 0 {
                stats.changeFromPrevious = (Double(period.totalBytes) - Double(previous.totalBytes)) / Double(previous.totalBytes)
            }
        }

        // MARK: Charts

        stats.periodRunning = period.cumulativeTotal(until: now, calendar: calendar)
        if let previous = state.history.last {
            stats.previousRunning = previous.cumulativeTotal(until: previous.end.addingTimeInterval(-1), calendar: calendar)
        }

        return stats
    }

    private static func isWeekend(_ date: Date, calendar: Calendar) -> Bool {
        let component = calendar.component(.weekday, from: date)
        return component == 1 || component == 7
    }

    private static func median(_ values: [UInt64]) -> UInt64 {
        guard values.isEmpty == false else { return 0 }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count % 2 == 0 {
            return (sorted[middle - 1] &+ sorted[middle]) / 2
        }
        return sorted[middle]
    }

    /// Whole days since tracking started, at least 1.
    private static func trackingDays(state: TrackerState, now: Date, calendar: Calendar) -> Int {
        guard let start = state.trackingStartedAt else { return 1 }
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        return max(1, days + 1)
    }
}
