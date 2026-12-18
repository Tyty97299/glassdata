import Foundation

/// Launch arguments for simulator screenshots. The demo state is only built on the simulator.
enum LaunchOptions {
    static var isDemo: Bool {
        ProcessInfo.processInfo.arguments.contains("-glassdata.demo")
    }

    /// True inside the unit-test host, where no permission prompt should appear.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// 0 Data, 1 Stats, 2 History, 3 Insights, 4 Settings.
    static var initialTabIndex: Int {
        switch value(after: "-glassdata.tab") {
        case "stats": return 1
        case "history": return 2
        case "insights": return 3
        case "settings": return 4
        default: return 0
        }
    }

    static var opensNotifications: Bool {
        value(after: "-glassdata.open") == "notifications"
    }

    /// "patterns" or "bottom" for the Notifications screenshot runs.
    static var notificationsScrollTarget: String? {
        guard let target = value(after: "-glassdata.scroll"),
              target == "patterns" || target == "bottom" else { return nil }
        return target
    }

    /// "small" or "medium" for the widget preview screenshot runs.
    static var widgetPreviewSize: String? {
        guard let size = value(after: "-glassdata.widget"),
              size == "small" || size == "medium" else { return nil }
        return size
    }

    private static func value(after flag: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}

/// A fixed, realistic history for screenshots and simulator previews. Not used on a device.
enum DemoData {
    static func makeState(now: Date = Date(), calendar: Calendar = .current) -> TrackerState {
        let today = calendar.startOfDay(for: now)
        let dayCount = 30
        let historyPeriods = 14
        guard let startDate = calendar.date(byAdding: .day, value: -(historyPeriods * dayCount + 20), to: today) else {
            return TrackerState()
        }

        let plan = Plan(cycle: .fixedDays,
                        capGigabytes: 50,
                        renewalDay: 1,
                        fixedDayCount: dayCount,
                        startDate: startDate)
        let window = PeriodCalculator.window(for: plan, at: now, calendar: calendar)
        var state = TrackerState(plan: plan,
                                 current: UsagePeriod(start: window.start, end: window.end),
                                 history: [],
                                 lastReadAt: now,
                                 notifications: NotificationSettings(),
                                 appearance: .system,
                                 isOnboardingComplete: true,
                                 installedAt: startDate,
                                 aiEnabled: true)

        // Complete past periods, enough to cover the same month last year.
        for index in 0..<historyPeriods {
            guard let periodStart = calendar.date(byAdding: .day, value: index * dayCount, to: startDate),
                  let periodEnd = calendar.date(byAdding: .day, value: (index + 1) * dayCount, to: startDate) else { continue }
            var period = UsagePeriod(start: periodStart, end: periodEnd)
            for offset in 0..<dayCount {
                guard let date = calendar.date(byAdding: .day, value: offset, to: periodStart) else { continue }
                append(day: demoDay(date: date, today: today, calendar: calendar), to: &period, calendar: calendar)
            }
            state.history.append(period)
        }

        // The current period, from its start through today.
        let elapsed = calendar.dateComponents([.day],
                                              from: calendar.startOfDay(for: window.start),
                                              to: today).day ?? 0
        for offset in 0...max(0, elapsed) {
            guard let date = calendar.date(byAdding: .day, value: offset, to: window.start) else { continue }
            let day = calendar.startOfDay(for: date)
            if day > today { continue }
            guard var period = state.current else { continue }
            append(day: demoDay(date: day, today: today, calendar: calendar), to: &period, calendar: calendar)
            state.current = period
        }

        // Five weeks of hourly samples, with the same weekday rhythm.
        let weights: [Double] = [0.010, 0.008, 0.006, 0.005, 0.005, 0.008, 0.018, 0.032,
                                 0.050, 0.052, 0.050, 0.048, 0.060, 0.052, 0.048, 0.052,
                                 0.062, 0.078, 0.090, 0.095, 0.085, 0.065, 0.040, 0.020]
        let weightSum = max(1.0, weights.reduce(0.0, +))
        let currentHour = min(23, max(0, calendar.component(.hour, from: now)))
        for offset in stride(from: 34, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayTotal = Double(demoDay(date: date, today: today, calendar: calendar).totalBytes)
            let maxHour = offset == 0 ? currentHour : 23
            for hour in 0...maxHour {
                let part = dayTotal * (weights[hour] / weightSum)
                let mobile = part * 0.68
                let wifi = part - mobile
                guard let hourDate = calendar.date(byAdding: .hour, value: hour, to: date) else { continue }
                state.hours.append(HourSample(hour: hourDate,
                                              mobile: UInt64(max(0, mobile.rounded())),
                                              wifi: UInt64(max(0, wifi.rounded()))))
            }
        }

        // Fill the current period's hour buckets for the Statistics screen.
        if var period = state.current {
            for sample in state.hours where sample.hour >= period.start && sample.hour < period.end {
                let hour = calendar.component(.hour, from: sample.hour)
                if (0..<24).contains(hour) {
                    period.mobileHourBuckets[hour] &+= sample.mobile
                    period.wifiHourBuckets[hour] &+= sample.wifi
                }
            }
            state.current = period
        }

        state.trackingStartedAt = startDate
        state.sampleCount = 2_400
        state.foregroundSeconds = 9_000
        state.lifetimeMobile = (state.history + [state.current].compactMap { $0 }).reduce(UInt64(0)) { $0 &+ $1.mobileBytes }
        state.lifetimeWifi = (state.history + [state.current].compactMap { $0 }).reduce(UInt64(0)) { $0 &+ $1.wifiBytes }
        return state
    }

    private static func append(day: DayUsage, to period: inout UsagePeriod, calendar: Calendar) {
        let key = calendar.startOfDay(for: day.date)
        period.dayUsage.append(DayUsage(date: key, mobileBytes: day.mobileBytes, wifiBytes: day.wifiBytes))
        period.dayUsage.sort { $0.date < $1.date }
        period.mobileBytes &+= day.mobileBytes
        period.wifiBytes &+= day.wifiBytes
    }

    private static func demoDay(date: Date, today: Date, calendar: Calendar) -> DayUsage {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        // Sunday through Saturday. Tuesday is the heaviest day, Saturday the lightest.
        let factors: [Double] = [0.85, 1.00, 1.35, 0.95, 1.05, 1.20, 0.75]
        let factor = factors[min(max(weekday - 1, 0), 6)]
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: day) ?? 1
        let wave = 1.0 + 0.06 * sin(Double(dayOfYear) * 1.3)
        let daysAgo = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        let spike = daysAgo == 8 ? 2.4 : 1.0
        let total = 1_150_000_000.0 * factor * wave * spike
        let mobile = total * 0.68
        let wifi = total - mobile
        return DayUsage(date: day,
                        mobileBytes: UInt64(max(0, mobile.rounded())),
                        wifiBytes: UInt64(max(0, wifi.rounded())))
    }
}
