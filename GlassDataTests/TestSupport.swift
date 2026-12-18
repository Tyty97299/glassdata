import XCTest
@testable import GlassData

func testCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? TimeZone(secondsFromGMT: 0)!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    return calendar
}

func testDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, calendar: Calendar) -> Date {
    let components = DateComponents(year: year, month: month, day: day, hour: hour)
    return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
}

/// A state with a wide fixed period that holds every supplied day and hour.
func makeTestState(days: [(Date, UInt64)],
                   hours: [(Date, UInt64)] = [],
                   now: Date,
                   calendar: Calendar) -> TrackerState {
    let startDate = calendar.date(byAdding: .day, value: -100, to: calendar.startOfDay(for: now))
        ?? now.addingTimeInterval(-100 * 86_400)
    let plan = Plan(cycle: .fixedDays,
                    capGigabytes: 50,
                    renewalDay: 1,
                    fixedDayCount: 365,
                    startDate: startDate)
    let window = PeriodCalculator.window(for: plan, at: now, calendar: calendar)
    var period = UsagePeriod(start: window.start, end: window.end)
    for item in days {
        let key = calendar.startOfDay(for: item.0)
        if let index = period.dayUsage.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: key) }) {
            period.dayUsage[index].mobileBytes &+= item.1
        } else {
            period.dayUsage.append(DayUsage(date: key, mobileBytes: item.1, wifiBytes: 0))
        }
        period.mobileBytes &+= item.1
    }
    period.dayUsage.sort { $0.date < $1.date }
    var state = TrackerState(plan: plan,
                             current: period,
                             notifications: NotificationSettings(),
                             isOnboardingComplete: true)
    state.hours = hours.map { HourSample(hour: $0.0, mobile: $0.1, wifi: 0) }
    state.trackingStartedAt = startDate
    return state
}
