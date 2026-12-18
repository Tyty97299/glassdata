import Foundation

/// Every local alert the owner can turn on. Saved inside TrackerState, so it travels
/// with the rest of the data and needs no account.
struct NotificationSettings: Codable, Equatable, Sendable {
    /// The master switch. Off means nothing is scheduled at all.
    var isEnabled: Bool = true

    // MARK: Data limit

    var limitEnabled: Bool = true
    /// Percentages of the cap that send a warning. Each one fires once per period.
    var thresholds: [Int] = [50, 80, 90, 100]

    // MARK: Forecast

    var overageEnabled: Bool = true

    // MARK: Renewal

    var renewalEnabled: Bool = true
    var renewalHour: Int = 9
    var renewalMinute: Int = 0
    var newPeriodEnabled: Bool = true

    // MARK: Summaries

    var dailyEnabled: Bool = true
    var dailyHour: Int = 20
    var dailyMinute: Int = 0

    var weeklyEnabled: Bool = true
    /// Calendar weekday: 1 is Sunday, 2 is Monday.
    var weeklyWeekday: Int = 2
    var weeklyHour: Int = 20
    var weeklyMinute: Int = 0

    // MARK: Live checks

    var spikeEnabled: Bool = false
    var spikeMegabytesPerSecond: Double = 2
    var lowDailyEnabled: Bool = true
    var lowDailyMegabytes: Double = 100

    // MARK: Patterns (v2.0.0)

    /// Warns while the app is open when today runs well above the usual pace.
    var unusualEnabled: Bool = true
    /// Today must reach this many times the usual amount by now. 1.5, 2 or 3.
    var unusualFactor: Double = 2

    // MARK: Daily mobile budget (v2.0.0)

    /// Warns once a day when today's mobile data reaches the budget.
    var dailyBudgetEnabled: Bool = false
    var dailyBudgetMegabytes: Double = 1_000

    // MARK: Quiet hours

    var quietEnabled: Bool = true
    var quietStartHour: Int = 22
    var quietStartMinute: Int = 0
    var quietEndHour: Int = 7
    var quietEndMinute: Int = 0

    /// Identifiers already sent, with the moment. This is what keeps one alert per period.
    var fired: [String: Date] = [:]

    init() {}

    /// Every key is optional on read, so a file saved by an older version still loads.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true

        limitEnabled = try container.decodeIfPresent(Bool.self, forKey: .limitEnabled) ?? true
        thresholds = try container.decodeIfPresent([Int].self, forKey: .thresholds) ?? [50, 80, 90, 100]
        overageEnabled = try container.decodeIfPresent(Bool.self, forKey: .overageEnabled) ?? true

        renewalEnabled = try container.decodeIfPresent(Bool.self, forKey: .renewalEnabled) ?? true
        renewalHour = try container.decodeIfPresent(Int.self, forKey: .renewalHour) ?? 9
        renewalMinute = try container.decodeIfPresent(Int.self, forKey: .renewalMinute) ?? 0
        newPeriodEnabled = try container.decodeIfPresent(Bool.self, forKey: .newPeriodEnabled) ?? true

        dailyEnabled = try container.decodeIfPresent(Bool.self, forKey: .dailyEnabled) ?? true
        dailyHour = try container.decodeIfPresent(Int.self, forKey: .dailyHour) ?? 20
        dailyMinute = try container.decodeIfPresent(Int.self, forKey: .dailyMinute) ?? 0

        weeklyEnabled = try container.decodeIfPresent(Bool.self, forKey: .weeklyEnabled) ?? true
        weeklyWeekday = try container.decodeIfPresent(Int.self, forKey: .weeklyWeekday) ?? 2
        weeklyHour = try container.decodeIfPresent(Int.self, forKey: .weeklyHour) ?? 20
        weeklyMinute = try container.decodeIfPresent(Int.self, forKey: .weeklyMinute) ?? 0

        spikeEnabled = try container.decodeIfPresent(Bool.self, forKey: .spikeEnabled) ?? false
        spikeMegabytesPerSecond = try container.decodeIfPresent(Double.self, forKey: .spikeMegabytesPerSecond) ?? 2
        lowDailyEnabled = try container.decodeIfPresent(Bool.self, forKey: .lowDailyEnabled) ?? true
        lowDailyMegabytes = try container.decodeIfPresent(Double.self, forKey: .lowDailyMegabytes) ?? 100

        unusualEnabled = try container.decodeIfPresent(Bool.self, forKey: .unusualEnabled) ?? true
        unusualFactor = try container.decodeIfPresent(Double.self, forKey: .unusualFactor) ?? 2
        dailyBudgetEnabled = try container.decodeIfPresent(Bool.self, forKey: .dailyBudgetEnabled) ?? false
        dailyBudgetMegabytes = try container.decodeIfPresent(Double.self, forKey: .dailyBudgetMegabytes) ?? 1_000

        quietEnabled = try container.decodeIfPresent(Bool.self, forKey: .quietEnabled) ?? true
        quietStartHour = try container.decodeIfPresent(Int.self, forKey: .quietStartHour) ?? 22
        quietStartMinute = try container.decodeIfPresent(Int.self, forKey: .quietStartMinute) ?? 0
        quietEndHour = try container.decodeIfPresent(Int.self, forKey: .quietEndHour) ?? 7
        quietEndMinute = try container.decodeIfPresent(Int.self, forKey: .quietEndMinute) ?? 0

        fired = try container.decodeIfPresent([String: Date].self, forKey: .fired) ?? [:]
    }

    // MARK: - Rules

    /// Sorted, unique percentages inside 1 to 100.
    var normalized: NotificationSettings {
        var copy = self
        copy.thresholds = Array(Set(thresholds.filter { $0 > 0 && $0 <= 100 })).sorted()
        if copy.thresholds.isEmpty { copy.thresholds = [100] }
        copy.renewalHour = min(max(renewalHour, 0), 23)
        copy.renewalMinute = min(max(renewalMinute, 0), 59)
        copy.dailyHour = min(max(dailyHour, 0), 23)
        copy.dailyMinute = min(max(dailyMinute, 0), 59)
        copy.weeklyHour = min(max(weeklyHour, 0), 23)
        copy.weeklyMinute = min(max(weeklyMinute, 0), 59)
        copy.weeklyWeekday = min(max(weeklyWeekday, 1), 7)
        copy.quietStartHour = min(max(quietStartHour, 0), 23)
        copy.quietEndHour = min(max(quietEndHour, 0), 23)
        copy.spikeMegabytesPerSecond = min(max(spikeMegabytesPerSecond, 0.1), 200)
        copy.lowDailyMegabytes = min(max(lowDailyMegabytes, 1), 5_000)
        copy.unusualFactor = min(max(unusualFactor, 1.5), 3)
        copy.dailyBudgetMegabytes = min(max(dailyBudgetMegabytes, 50), 100_000)
        return copy
    }

    func hasFired(_ id: String) -> Bool { fired[id] != nil }

    /// Remembers one delivery and drops anything older than sixty days.
    mutating func markFired(_ id: String, at date: Date) {
        fired[id] = date
        let cutoff = date.addingTimeInterval(-60 * 86_400)
        fired = fired.filter { $0.value > cutoff }
    }

    /// True inside the quiet window. The 100% warning may still fire.
    func isQuiet(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard quietEnabled else { return false }
        let start = quietStartHour * 60 + quietStartMinute
        let end = quietEndHour * 60 + quietEndMinute
        guard start != end else { return false }
        let minutes = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        if start < end {
            return minutes >= start && minutes < end
        }
        return minutes >= start || minutes < end
    }

    /// The moment quiet hours end, when `date` falls inside them.
    func quietEnd(after date: Date, calendar: Calendar = .current) -> Date? {
        guard isQuiet(date, calendar: calendar) else { return nil }
        let day = calendar.startOfDay(for: date)
        for offset in 0...2 {
            guard let candidateDay = calendar.date(byAdding: .day, value: offset, to: day),
                  let end = calendar.date(bySettingHour: quietEndHour, minute: quietEndMinute, second: 0, of: candidateDay)
            else { continue }
            if end > date { return end }
        }
        return nil
    }
}

/// The counting engine reads these two names only, so the settings stay the single source.
extension TrackerState {
    var alertsEnabled: Bool {
        get { notifications.isEnabled && notifications.limitEnabled }
        set {
            notifications.limitEnabled = newValue
            if newValue { notifications.isEnabled = true }
        }
    }

    var alertThresholds: [Int] {
        get { notifications.thresholds }
        set { notifications.thresholds = newValue.sorted() }
    }
}
