import Foundation

/// The calendar alerts: renewal, the note after the reset, the daily and the weekly summary.
extension NotificationScheduler {
    struct PlannedNote: Sendable {
        var id: String
        var title: String
        var body: String
        var fireDate: Date
    }

    /// Every alert that should be waiting in iOS for this state. Pure: it only reads.
    func plan(state: TrackerState, now: Date, calendar: Calendar = .current) -> [PlannedNote] {
        var notes: [PlannedNote] = []
        let settings = state.notifications
        guard let plan = state.plan, let period = state.current else { return notes }
        let summary = UsageMath.summary(period: period, plan: plan, now: now, calendar: calendar)
        let window = period.window

        // The renewal day, then a short note after the total resets.
        if let reminder = moment(on: window.end, hour: settings.renewalHour, minute: settings.renewalMinute, calendar: calendar),
           reminder > now {
            if settings.renewalEnabled, settings.isQuiet(reminder, calendar: calendar) == false {
                let text = NotificationText.renewal(used: summary.mobileBytes,
                                                    cap: summary.capBytes,
                                                    isUnlimited: plan.isUnlimited)
                notes.append(PlannedNote(id: "\(prefix)renewal.\(Int(window.end.timeIntervalSince1970))",
                                         title: text.0,
                                         body: text.1,
                                         fireDate: reminder))
            }

            let after = reminder.addingTimeInterval(12 * 60)
            if settings.newPeriodEnabled, after > now, settings.isQuiet(after, calendar: calendar) == false {
                let text = NotificationText.newPeriod(previousBytes: summary.mobileBytes)
                notes.append(PlannedNote(id: "\(prefix)newperiod.\(Int(window.end.timeIntervalSince1970))",
                                         title: text.0,
                                         body: text.1,
                                         fireDate: after))
            }
        }

        // The next three daily summaries, at the chosen time.
        if settings.dailyEnabled {
            var added = 0
            for offset in 0..<4 where added < 3 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                      let candidate = moment(on: day, hour: settings.dailyHour, minute: settings.dailyMinute, calendar: calendar),
                      candidate > now.addingTimeInterval(30),
                      settings.isQuiet(candidate, calendar: calendar) == false
                else { continue }
                let text = NotificationText.daily(mobile: summary.todayMobileBytes,
                                                  wifi: todayWifi(period: period, now: now, calendar: calendar),
                                                  daysLeft: daysLeft(from: candidate, to: window.end, calendar: calendar))
                notes.append(PlannedNote(id: "\(prefix)daily.\(stamp(candidate, calendar: calendar))",
                                         title: text.0,
                                         body: text.1,
                                         fireDate: candidate))
                added += 1
            }
        }

        // The next three weekly summaries, on the chosen weekday.
        if settings.weeklyEnabled,
           let first = nextWeekday(settings.weeklyWeekday,
                                   hour: settings.weeklyHour,
                                   minute: settings.weeklyMinute,
                                   after: now,
                                   calendar: calendar) {
            var candidate: Date? = first
            while let date = candidate, notes.filter({ $0.id.hasPrefix("\(prefix)weekly.") }).count < 3 {
                if settings.isQuiet(date, calendar: calendar) == false {
                    let totals = weekTotals(state: state, endingAt: date, calendar: calendar)
                    let text = NotificationText.weekly(thisWeek: totals.0, lastWeek: totals.1)
                    notes.append(PlannedNote(id: "\(prefix)weekly.\(stamp(date, calendar: calendar))",
                                             title: text.0,
                                             body: text.1,
                                             fireDate: date))
                }
                candidate = calendar.date(byAdding: .weekOfYear, value: 1, to: date)
            }
        }

        return notes
    }

    // MARK: - Date helpers

    private func moment(on day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    private func nextWeekday(_ weekday: Int, hour: Int, minute: Int, after date: Date, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        components.second = 0
        guard var candidate = calendar.date(from: components) else { return nil }
        let target = min(max(weekday, 1), 7)
        for _ in 0..<9 {
            if candidate > date, calendar.component(.weekday, from: candidate) == target {
                return candidate
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: candidate) else { return nil }
            candidate = next
        }
        return nil
    }

    private func daysLeft(from date: Date, to end: Date, calendar: Calendar) -> Int {
        let from = calendar.startOfDay(for: date)
        let to = calendar.startOfDay(for: end)
        return max(0, calendar.dateComponents([.day], from: from, to: to).day ?? 0)
    }

    private func todayWifi(period: UsagePeriod, now: Date, calendar: Calendar) -> UInt64 {
        period.dayUsage.first { calendar.isDate($0.date, inSameDayAs: now) }?.wifiBytes ?? 0
    }

    private func stamp(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// This week against the week before, as byte totals.
    private func weekTotals(state: TrackerState, endingAt date: Date, calendar: Calendar) -> (UInt64, UInt64) {
        var totals: [Date: UInt64] = [:]
        for past in state.history {
            for day in past.dayUsage {
                totals[calendar.startOfDay(for: day.date)] = day.mobileBytes &+ day.wifiBytes
            }
        }
        if let current = state.current {
            for day in current.dayUsage {
                totals[calendar.startOfDay(for: day.date)] = day.mobileBytes &+ day.wifiBytes
            }
        }
        let end = calendar.startOfDay(for: date)
        func sum(_ range: ClosedRange<Int>) -> UInt64 {
            var total: UInt64 = 0
            for offset in range {
                guard let day = calendar.date(byAdding: .day, value: -offset, to: end) else { continue }
                total &+= totals[calendar.startOfDay(for: day)] ?? 0
            }
            return total
        }
        return (sum(0...6), sum(7...13))
    }
}
