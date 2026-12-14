import Foundation

/// The half-open window `[start, end)` of one plan period.
struct PeriodWindow: Equatable, Sendable {
    var start: Date
    var end: Date

    func dayCount(calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: end)
        return max(1, calendar.dateComponents([.day], from: from, to: to).day ?? 1)
    }

    func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    var lastMoment: Date {
        end.addingTimeInterval(-1)
    }
}

enum PeriodCalculator {
    static func window(for plan: Plan, at date: Date, calendar: Calendar = .current) -> PeriodWindow {
        switch plan.cycle {
        case .monthly:
            return monthlyWindow(renewalDay: plan.renewalDay, at: date, calendar: calendar)
        case .fixedDays:
            return fixedWindow(startDate: plan.startDate, dayCount: plan.fixedDayCount, at: date, calendar: calendar)
        }
    }

    /// A renewal day of 31 is clipped to the last day of shorter months.
    private static func monthlyWindow(renewalDay: Int, at date: Date, calendar: Calendar) -> PeriodWindow {
        let day = min(max(renewalDay, 1), 31)
        let today = calendar.startOfDay(for: date)
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart
        let previousMonthStart = calendar.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart

        let thisRenewal = renewalDate(inMonthStarting: monthStart, day: day, calendar: calendar) ?? monthStart
        let nextRenewal = renewalDate(inMonthStarting: nextMonthStart, day: day, calendar: calendar) ?? nextMonthStart
        let previousRenewal = renewalDate(inMonthStarting: previousMonthStart, day: day, calendar: calendar) ?? previousMonthStart

        if today >= thisRenewal {
            return PeriodWindow(start: thisRenewal, end: nextRenewal)
        }
        return PeriodWindow(start: previousRenewal, end: thisRenewal)
    }

    private static func renewalDate(inMonthStarting monthStart: Date, day: Int, calendar: Calendar) -> Date? {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return nil }
        var components = calendar.dateComponents([.year, .month], from: monthStart)
        components.day = min(day, range.count)
        return calendar.date(from: components)
    }

    private static func fixedWindow(startDate: Date, dayCount: Int, at date: Date, calendar: Calendar) -> PeriodWindow {
        let count = min(max(dayCount, 1), 365)
        let anchor = calendar.startOfDay(for: startDate)
        let today = calendar.startOfDay(for: date)
        let elapsed = calendar.dateComponents([.day], from: anchor, to: today).day ?? 0
        let index = max(0, elapsed / count)
        let start = calendar.date(byAdding: .day, value: index * count, to: anchor) ?? anchor
        let end = calendar.date(byAdding: .day, value: count, to: start) ?? start.addingTimeInterval(Double(count) * 86_400)
        return PeriodWindow(start: start, end: end)
    }
}
