import Foundation

/// Everything the home screen needs to show, calculated from one period.
struct PeriodSummary: Sendable, Equatable {
    var window: PeriodWindow
    var mobileBytes: UInt64
    var wifiBytes: UInt64
    var capBytes: UInt64?
    var daysInPeriod: Int
    var daysLeft: Int
    var daysElapsed: Double
    var dailyRate: Double
    var remainingBytes: UInt64?
    var fractionUsed: Double?
    var projectedMobileBytes: UInt64
    var capHitDate: Date?
    var safeDailyBytes: UInt64?
    var todayMobileBytes: UInt64

    var isUnlimited: Bool { capBytes == nil }
    var isOverCap: Bool {
        guard let capBytes else { return false }
        return mobileBytes >= capBytes
    }
}

/// The extra numbers an unlimited plan gets instead of a cap warning.
struct PeriodAnalytics: Sendable, Equatable {
    var dailyAverage: Double
    var busiestDay: DayUsage?
    var busiestHour: Int?
    var busiestHourBytes: UInt64
    var weekdayAverage: Double
    var weekendAverage: Double
    var streakDays: Int
    var activeDays: Int
    var previousPeriodBytes: UInt64?
    var changeFromPrevious: Double?
}

enum UsageMath {
    static func summary(period: UsagePeriod,
                        plan: Plan,
                        now: Date,
                        calendar: Calendar = .current) -> PeriodSummary {
        let window = period.window
        let daysInPeriod = window.dayCount(calendar: calendar)
        let startOfToday = calendar.startOfDay(for: now)
        let elapsed = max(0, now.timeIntervalSince(window.start))
        // A quarter of a day is the floor for the rate, so the first hours do not show a wild pace.
        let daysElapsed = min(Double(daysInPeriod), max(0.25, elapsed / 86_400))
        let daysLeft = max(0, calendar.dateComponents([.day],
                                                    from: startOfToday,
                                                    to: calendar.startOfDay(for: window.end)).day ?? 0)
        let dailyRate = Double(period.mobileBytes) / daysElapsed
        let projected = period.mobileBytes + UInt64(max(0, dailyRate) * Double(daysLeft))

        let cap = plan.capBytes
        var remaining: UInt64?
        var fraction: Double?
        var hitDate: Date?
        var safeDaily: UInt64?

        if let cap, cap > 0 {
            remaining = cap > period.mobileBytes ? cap - period.mobileBytes : 0
            fraction = min(1, Double(period.mobileBytes) / Double(cap))
            if period.mobileBytes >= cap {
                hitDate = startOfToday
            } else if dailyRate > 0 {
                let secondsToCap = Double(cap - period.mobileBytes) / dailyRate * 86_400
                let candidate = now.addingTimeInterval(secondsToCap)
                // Only warn about a date inside this period.
                if candidate <= window.end { hitDate = candidate }
            }
            safeDaily = (remaining ?? 0) / UInt64(max(1, daysLeft))
        }

        let todayMobile = period.dayUsage
            .first { calendar.isDate($0.date, inSameDayAs: now) }?
            .mobileBytes ?? 0

        return PeriodSummary(window: window,
                             mobileBytes: period.mobileBytes,
                             wifiBytes: period.wifiBytes,
                             capBytes: cap,
                             daysInPeriod: daysInPeriod,
                             daysLeft: daysLeft,
                             daysElapsed: daysElapsed,
                             dailyRate: dailyRate,
                             remainingBytes: remaining,
                             fractionUsed: fraction,
                             projectedMobileBytes: projected,
                             capHitDate: hitDate,
                             safeDailyBytes: safeDaily,
                             todayMobileBytes: todayMobile)
    }

    static func analytics(period: UsagePeriod,
                          history: [UsagePeriod],
                          now: Date,
                          calendar: Calendar = .current) -> PeriodAnalytics {
        let days = period.denseDays(until: now, calendar: calendar)
        let active = days.filter { $0.totalBytes > 0 }
        let dailyAverage = Double(period.mobileBytes) / Double(max(1, days.count))

        var weekdayTotal: UInt64 = 0
        var weekdayCount = 0
        var weekendTotal: UInt64 = 0
        var weekendCount = 0
        for day in days {
            let component = calendar.component(.weekday, from: day.date)
            let isWeekend = component == 1 || component == 7
            if isWeekend {
                weekendTotal &+= day.mobileBytes
                weekendCount += 1
            } else {
                weekdayTotal &+= day.mobileBytes
                weekdayCount += 1
            }
        }

        let busiestHourValue = period.mobileHourBuckets.max() ?? 0
        let busiestHour = busiestHourValue > 0
            ? period.mobileHourBuckets.firstIndex(of: busiestHourValue)
            : nil

        var streak = 0
        for day in days.reversed() {
            if day.totalBytes > 0 {
                streak += 1
            } else if calendar.isDate(day.date, inSameDayAs: now) {
                continue // Today may simply not have traffic yet.
            } else {
                break
            }
        }

        let previous = history.last
        var change: Double?
        if let previous, previous.mobileBytes > 0 {
            change = (Double(period.mobileBytes) - Double(previous.mobileBytes)) / Double(previous.mobileBytes)
        }

        return PeriodAnalytics(dailyAverage: dailyAverage,
                               busiestDay: days.max { $0.mobileBytes < $1.mobileBytes }.flatMap { $0.mobileBytes > 0 ? $0 : nil },
                               busiestHour: busiestHour,
                               busiestHourBytes: busiestHourValue,
                               weekdayAverage: weekdayCount > 0 ? Double(weekdayTotal) / Double(weekdayCount) : 0,
                               weekendAverage: weekendCount > 0 ? Double(weekendTotal) / Double(weekendCount) : 0,
                               streakDays: streak,
                               activeDays: active.count,
                               previousPeriodBytes: previous?.mobileBytes,
                               changeFromPrevious: change)
    }
}
