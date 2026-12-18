import Foundation

/// How much data stands behind one pattern. Fewer samples mean a softer claim.
enum PatternConfidence: String, Sendable, Equatable {
    case learning
    case early
    case established

    var label: String {
        switch self {
        case .learning: return "Learning"
        case .early: return "Early"
        case .established: return "Established"
        }
    }

    /// A weekday needs two days to count as early, and four to count as established.
    static func from(samples: Int) -> PatternConfidence {
        if samples >= 4 { return .established }
        if samples >= 2 { return .early }
        return .learning
    }
}

/// One weekday and the average total data on that weekday.
struct WeekdayPattern: Identifiable, Equatable, Sendable {
    var id: Int { weekday }
    var weekday: Int
    var meanBytes: Double
    var sampleCount: Int
    var confidence: PatternConfidence
    var isWeekend: Bool

    var meanUInt64: UInt64 { UInt64(max(0, meanBytes).rounded()) }
}

/// One hour of the day and the average data in that hour on a past day.
struct HourPattern: Identifiable, Equatable, Sendable {
    var id: Int { hour }
    var hour: Int
    var meanBytes: Double
    var sampleCount: Int

    var meanUInt64: UInt64 { UInt64(max(0, meanBytes).rounded()) }
}

/// One month of the year and the average data for each day with data in that month.
struct MonthPattern: Identifiable, Equatable, Sendable {
    var id: Int { month }
    var month: Int
    var meanBytes: Double
    var sampleCount: Int
    var confidence: PatternConfidence

    var meanUInt64: UInt64 { UInt64(max(0, meanBytes).rounded()) }
}

/// The current month against the same month in past data.
struct MonthInsight: Equatable, Sendable {
    var month: Int
    var currentAverageBytes: UInt64
    var usualBytes: UInt64?
    var overallAverageBytes: UInt64?
    var sampleCount: Int
    var confidence: PatternConfidence
    var changeVsUsual: Double?
    var isPartial: Bool = true
    var summary: String
}

/// Today against the usual day, the usual amount by this hour, and the prediction.
struct TodayPattern: Equatable, Sendable {
    var date: Date
    var todayBytes: UInt64 = 0
    var todayMobileBytes: UInt64 = 0
    var todayWifiBytes: UInt64 = 0
    /// Average total by the end of the current hour, from past days.
    var usualByNowBytes: UInt64? = nil
    /// Average total for a full weekday like today.
    var usualFullDayBytes: UInt64? = nil
    /// Predicted total for the full day.
    var predictedBytes: UInt64? = nil
    /// Days in the hour baseline.
    var baselineDays: Int = 0
    /// Today so far divided by the usual amount by this hour.
    var factorByNow: Double? = nil
    /// 1.5, 2 or 3 when today is clearly above the usual pace.
    var unusualLevel: Double? = nil
    /// True when the factor passes the threshold chosen in Notifications.
    var isUnusual: Bool = false
    /// Weekday sample count behind `usualFullDayBytes`.
    var weekdaySamples: Int = 0
}

/// One future day and its predicted total.
struct DayForecast: Identifiable, Equatable, Sendable {
    var id: Date { date }
    var date: Date
    var predictedBytes: UInt64
    var basis: String
}

/// A past day that ran well above the usual for that weekday.
struct UnusualDay: Identifiable, Equatable, Sendable {
    var id: Date { date }
    var date: Date
    var bytes: UInt64
    var usualBytes: UInt64
    var factor: Double
}

/// Everything the pattern engine learns from stored days and hours. Pure and on-device.
struct UsagePatterns: Equatable, Sendable {
    /// Days with data, including today when it has data.
    var daysWithData: Int = 0
    /// Past days with hourly samples.
    var hourDays: Int = 0
    var confidence: PatternConfidence = .learning

    var overallDailyAverage: Double = 0
    var recentDailyAverage: Double = 0
    var weekdayAverage: Double? = nil
    var weekendAverage: Double? = nil
    /// Always seven entries. Sunday is index 0.
    var weekdays: [WeekdayPattern] = []
    /// Always 24 entries, midnight to 23:00.
    var hours: [HourPattern] = []
    var months: [MonthPattern] = []
    var currentMonth: MonthInsight? = nil
    var today: TodayPattern
    /// The next seven days, starting today, when a baseline exists.
    var weekForecast: [DayForecast] = []
    var monthForecastBytes: UInt64? = nil
    var unusualDays: [UnusualDay] = []
    /// Thirty days ending today, with empty days filled in.
    var last30Days: [DayUsage] = []
    /// Plain sentences for the Insights list and the AI prompt.
    var leadingLines: [String] = []

    /// The smallest usual-by-now figure that can raise an unusual-use alert. 50 MB.
    static let unusualFloorBytes: UInt64 = 50_000_000
    /// Sets the floor for the "past days with hourly samples" needed for an alert.
    static let unusualMinimumDays = 3

    static func empty(now: Date, calendar: Calendar = .current) -> UsagePatterns {
        let weekdays = (1...7).map { weekday in
            WeekdayPattern(weekday: weekday,
                           meanBytes: 0,
                           sampleCount: 0,
                           confidence: .learning,
                           isWeekend: weekday == 1 || weekday == 7)
        }
        let hours = (0..<24).map { HourPattern(hour: $0, meanBytes: 0, sampleCount: 0) }
        return UsagePatterns(weekdays: weekdays,
                             hours: hours,
                             today: TodayPattern(date: calendar.startOfDay(for: now)))
    }

    /// Reads only stored data. No network, no clock other than `now`.
    static func analyze(state: TrackerState,
                        now: Date,
                        calendar: Calendar = .current,
                        unusualFactor: Double = 2.0) -> UsagePatterns {
        let todayKey = calendar.startOfDay(for: now)
        var patterns = empty(now: now, calendar: calendar)

        // MARK: Merge days from past periods and the current period

        var byDay: [Date: DayUsage] = [:]
        for past in state.history {
            for day in past.dayUsage {
                let key = calendar.startOfDay(for: day.date)
                byDay[key] = DayUsage(date: key, mobileBytes: day.mobileBytes, wifiBytes: day.wifiBytes)
            }
        }
        if let current = state.current {
            for day in current.dayUsage {
                let key = calendar.startOfDay(for: day.date)
                byDay[key] = DayUsage(date: key, mobileBytes: day.mobileBytes, wifiBytes: day.wifiBytes)
            }
        }

        let todayUsage = byDay[todayKey]
        let todayTotal = todayUsage?.totalBytes ?? 0
        let prior = byDay.values
            .filter { calendar.startOfDay(for: $0.date) < todayKey && $0.totalBytes > 0 }
            .sorted { $0.date < $1.date }

        patterns.daysWithData = prior.count + (todayTotal > 0 ? 1 : 0)
        patterns.confidence = overallConfidence(days: patterns.daysWithData)

        // MARK: Last thirty days, for the trend chart

        var dense: [DayUsage] = []
        for offset in stride(from: 29, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: todayKey) else { continue }
            let key = calendar.startOfDay(for: date)
            if let match = byDay[key] {
                dense.append(DayUsage(date: key, mobileBytes: match.mobileBytes, wifiBytes: match.wifiBytes))
            } else {
                dense.append(DayUsage(date: key))
            }
        }
        patterns.last30Days = dense

        // MARK: Daily averages and the recent trend

        let priorTotals = prior.map { Double($0.totalBytes) }
        let overall = mean(priorTotals)
        patterns.overallDailyAverage = overall

        let recentStart = calendar.date(byAdding: .day, value: -13, to: todayKey) ?? todayKey
        let earlierStart = calendar.date(byAdding: .day, value: -27, to: todayKey) ?? todayKey
        let earlierEnd = calendar.date(byAdding: .day, value: -14, to: todayKey) ?? todayKey
        let recentDays = prior.filter { $0.date >= recentStart }
        let earlierDays = prior.filter { $0.date >= earlierStart && $0.date < earlierEnd }
        let recentMean = mean(recentDays.map { Double($0.totalBytes) })
        let earlierMean = mean(earlierDays.map { Double($0.totalBytes) })
        patterns.recentDailyAverage = recentDays.isEmpty ? overall : recentMean

        var trend = 1.0
        if recentDays.count >= 3, earlierDays.count >= 3, earlierMean > 0 {
            trend = min(1.2, max(0.8, recentMean / earlierMean))
        }

        // MARK: Weekday baselines

        var weekdayPatterns: [WeekdayPattern] = []
        for weekday in 1...7 {
            let samples = prior.filter { calendar.component(.weekday, from: $0.date) == weekday }
            weekdayPatterns.append(WeekdayPattern(weekday: weekday,
                                                  meanBytes: mean(samples.map { Double($0.totalBytes) }),
                                                  sampleCount: samples.count,
                                                  confidence: PatternConfidence.from(samples: samples.count),
                                                  isWeekend: weekday == 1 || weekday == 7))
        }
        patterns.weekdays = weekdayPatterns

        let weekdaySamples = prior.filter { isWeekend($0.date, calendar: calendar) == false }
        let weekendSamples = prior.filter { isWeekend($0.date, calendar: calendar) }
        if weekdaySamples.isEmpty == false {
            patterns.weekdayAverage = mean(weekdaySamples.map { Double($0.totalBytes) })
        }
        if weekendSamples.isEmpty == false {
            patterns.weekendAverage = mean(weekendSamples.map { Double($0.totalBytes) })
        }

        // MARK: Hour-of-day profile

        let hourSamples = state.hours.filter { calendar.startOfDay(for: $0.hour) < todayKey && $0.total > 0 }
        let hourDates = Set(hourSamples.map { calendar.startOfDay(for: $0.hour) })
        let hourDays = hourDates.count
        patterns.hourDays = hourDays

        var hourPatterns: [HourPattern] = []
        for hour in 0..<24 {
            let total = hourSamples
                .filter { calendar.component(.hour, from: $0.hour) == hour }
                .reduce(UInt64(0)) { $0 &+ $1.total }
            let average = hourDays > 0 ? Double(total) / Double(hourDays) : 0
            hourPatterns.append(HourPattern(hour: hour,
                                            meanBytes: average,
                                            sampleCount: hourDays))
        }
        patterns.hours = hourPatterns

        // MARK: Today

        let weekday = calendar.component(.weekday, from: now)
        let weekdayBaseline = weekdayPatterns[weekday - 1]
        let usualFullDay: UInt64? = weekdayBaseline.sampleCount > 0
            ? UInt64(max(0, weekdayBaseline.meanBytes).rounded())
            : nil

        let currentHour = min(23, max(0, calendar.component(.hour, from: now)))
        let usualByNow: UInt64? = hourDays > 0
            ? UInt64(max(0, hourPatterns[0...currentHour].reduce(0.0) { $0 + $1.meanBytes }).rounded())
            : nil

        var predictedToday: Double?
        var todayBasis = "still learning"
        if weekdayBaseline.sampleCount > 0 {
            predictedToday = weekdayBaseline.meanBytes * trend
            todayBasis = "your \(weekdayName(weekday, calendar: calendar)) average"
        } else if patterns.recentDailyAverage > 0 {
            predictedToday = patterns.recentDailyAverage * trend
            todayBasis = "your recent days"
        } else if overall > 0 {
            predictedToday = overall * trend
            todayBasis = "your overall average"
        }

        var todayPattern = TodayPattern(date: todayKey,
                                        todayBytes: todayTotal,
                                        todayMobileBytes: todayUsage?.mobileBytes ?? 0,
                                        todayWifiBytes: todayUsage?.wifiBytes ?? 0,
                                        usualByNowBytes: usualByNow,
                                        usualFullDayBytes: usualFullDay,
                                        predictedBytes: predictedToday.map { UInt64(max(0, $0).rounded()) },
                                        baselineDays: hourDays,
                                        weekdaySamples: weekdayBaseline.sampleCount)

        if hourDays >= unusualMinimumDays,
           let usualByNow, usualByNow >= unusualFloorBytes, todayTotal > 0 {
            let factor = Double(todayTotal) / Double(usualByNow)
            todayPattern.factorByNow = factor
            todayPattern.unusualLevel = unusualLevel(for: factor)
            let threshold = min(3.0, max(1.5, unusualFactor))
            todayPattern.isUnusual = factor >= threshold
        }
        patterns.today = todayPattern

        // MARK: Seven-day forecast

        var forecasts: [DayForecast] = []
        for offset in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: todayKey) else { continue }
            let key = calendar.startOfDay(for: date)
            let basis: String
            let value: UInt64?
            if offset == 0 {
                value = todayPattern.predictedBytes
                basis = todayBasis
            } else {
                let futureWeekday = calendar.component(.weekday, from: key)
                let pattern = weekdayPatterns[futureWeekday - 1]
                if pattern.sampleCount > 0 {
                    value = UInt64(max(0, pattern.meanBytes * trend).rounded())
                    basis = "your \(weekdayName(futureWeekday, calendar: calendar)) average"
                } else if patterns.recentDailyAverage > 0 {
                    value = UInt64(max(0, patterns.recentDailyAverage * trend).rounded())
                    basis = "your recent average"
                } else {
                    value = nil
                    basis = "still learning"
                }
            }
            if let value {
                forecasts.append(DayForecast(date: key, predictedBytes: value, basis: basis))
            }
        }
        patterns.weekForecast = forecasts

        // MARK: Month baselines and this month

        // The current month is left out of its own baseline, so "usual" means past years only.
        let currentMonth = calendar.component(.month, from: now)
        let currentYear = calendar.component(.year, from: now)
        var byMonth: [Int: [DayUsage]] = [:]
        for day in prior {
            let isThisMonth = calendar.component(.month, from: day.date) == currentMonth
                && calendar.component(.year, from: day.date) == currentYear
            if isThisMonth == false {
                byMonth[calendar.component(.month, from: day.date), default: []].append(day)
            }
        }
        let monthPatterns = byMonth.keys.sorted().map { month -> MonthPattern in
            let samples = byMonth[month] ?? []
            return MonthPattern(month: month,
                                meanBytes: mean(samples.map { Double($0.totalBytes) }),
                                sampleCount: samples.count,
                                confidence: PatternConfidence.from(samples: samples.count))
        }
        patterns.months = monthPatterns

        let currentMonthDays = byDay.values.filter {
            $0.totalBytes > 0 &&
            calendar.component(.month, from: $0.date) == currentMonth &&
            calendar.component(.year, from: $0.date) == currentYear
        }
        let currentMonthAverage = mean(currentMonthDays.map { Double($0.totalBytes) })
        let sameMonth = monthPatterns.filter { $0.month == currentMonth }
        let sameMonthSamples = sameMonth.reduce(0) { $0 + $1.sampleCount }
        let sameMonthWeighted = sameMonth.reduce(0.0) { $0 + $1.meanBytes * Double($1.sampleCount) }
        let usualSameMonth: Double? = sameMonthSamples > 0 ? sameMonthWeighted / Double(sameMonthSamples) : nil
        let change: Double? = {
            guard let usualSameMonth, usualSameMonth > 0, currentMonthDays.isEmpty == false else { return nil }
            return currentMonthAverage / usualSameMonth - 1
        }()
        let monthTitle = monthName(currentMonth, calendar: calendar)
        let monthSummary: String
        if let usualSameMonth, sameMonthSamples >= 4, let change {
            let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
            let direction = change >= 0 ? "higher" : "lower"
            monthSummary = "This month is \(percent) \(direction) than your usual \(monthTitle): \(ByteText.full(UInt64(currentMonthAverage.rounded()))) a day so far, against \(ByteText.full(UInt64(usualSameMonth.rounded())))."
        } else if sameMonthSamples > 0 {
            monthSummary = "This month averages \(ByteText.full(UInt64(currentMonthAverage.rounded()))) a day. Your \(monthTitle) baseline is still learning (\(sameMonthSamples) past days)."
        } else {
            monthSummary = "This month averages \(ByteText.full(UInt64(currentMonthAverage.rounded()))) a day. No past \(monthTitle) yet, so the month baseline is still learning."
        }
        patterns.currentMonth = MonthInsight(month: currentMonth,
                                              currentAverageBytes: UInt64(max(0, currentMonthAverage).rounded()),
                                              usualBytes: usualSameMonth.map { UInt64(max(0, $0).rounded()) },
                                              overallAverageBytes: prior.isEmpty ? nil : UInt64(max(0, overall).rounded()),
                                              sampleCount: sameMonthSamples,
                                              confidence: PatternConfidence.from(samples: sameMonthSamples),
                                              changeVsUsual: change,
                                              summary: monthSummary)

        // MARK: This month forecast

        if let dayRange = calendar.range(of: .day, in: .month, for: now), prior.isEmpty == false {
            let todayDay = calendar.component(.day, from: now)
            var projected = 0.0
            var canProject = true
            for dayNumber in dayRange {
                guard let date = calendar.date(byAdding: .day, value: dayNumber - todayDay, to: todayKey) else { continue }
                let key = calendar.startOfDay(for: date)
                if dayNumber < todayDay {
                    projected += Double(byDay[key]?.totalBytes ?? 0)
                } else if dayNumber == todayDay {
                    projected += Double(max(todayTotal, todayPattern.predictedBytes ?? 0))
                } else {
                    let futureWeekday = calendar.component(.weekday, from: key)
                    let pattern = weekdayPatterns[futureWeekday - 1]
                    if pattern.sampleCount > 0 {
                        projected += pattern.meanBytes * trend
                    } else if patterns.recentDailyAverage > 0 {
                        projected += patterns.recentDailyAverage * trend
                    } else {
                        canProject = false
                        break
                    }
                }
            }
            if canProject {
                patterns.monthForecastBytes = UInt64(max(0, projected).rounded())
            }
        }

        // MARK: Unusual days in the last thirty days

        let windowStart = calendar.date(byAdding: .day, value: -29, to: todayKey) ?? todayKey
        var unusual: [UnusualDay] = []
        for day in prior where day.date >= windowStart && day.totalBytes >= unusualFloorBytes {
            let dayWeekday = calendar.component(.weekday, from: day.date)
            let earlierSameWeekday = prior.filter {
                $0.date < day.date && calendar.component(.weekday, from: $0.date) == dayWeekday
            }
            guard earlierSameWeekday.count >= 2 else { continue }
            let baseline = mean(earlierSameWeekday.map { Double($0.totalBytes) })
            guard baseline > 0 else { continue }
            let factor = Double(day.totalBytes) / baseline
            guard factor >= 1.5 else { continue }
            unusual.append(UnusualDay(date: day.date,
                                      bytes: day.totalBytes,
                                      usualBytes: UInt64(baseline.rounded()),
                                      factor: factor))
        }
        unusual.sort { $0.date > $1.date }
        patterns.unusualDays = Array(unusual.prefix(5))

        // MARK: Plain pattern lines

        var lines: [String] = []
        let learnedWeekdays = weekdayPatterns.filter { $0.sampleCount >= 2 && $0.meanBytes > 0 }
        if let heaviest = learnedWeekdays.max(by: { $0.meanBytes < $1.meanBytes }) {
            lines.append("On \(weekdayPlural(heaviest.weekday, calendar: calendar)) you usually use about \(ByteText.full(heaviest.meanUInt64)).")
        }
        if let weekdayAverage = patterns.weekdayAverage,
           let weekendAverage = patterns.weekendAverage,
           weekdaySamples.count >= 2, weekendSamples.count >= 2 {
            let direction = weekendAverage >= weekdayAverage ? "more" : "less"
            let percent = weekdayAverage > 0
                ? abs(weekendAverage / weekdayAverage - 1).formatted(.percent.precision(.fractionLength(0)))
                : "—"
            lines.append("Weekdays average \(ByteText.full(UInt64(weekdayAverage.rounded()))), weekends \(ByteText.full(UInt64(weekendAverage.rounded()))): \(percent) \(direction) on weekends.")
        }
        if hourDays >= 3, let peak = hourPatterns.max(by: { $0.meanBytes < $1.meanBytes }), peak.meanBytes > 0 {
            lines.append("Your busiest hour is usually \(String(format: "%02d:00", peak.hour)), about \(ByteText.full(peak.meanUInt64)) a day in that hour.")
        }
        for monthLine in [patterns.currentMonth?.summary].compactMap({ $0 }) {
            lines.append(monthLine)
        }
        patterns.leadingLines = lines

        return patterns
    }

    /// 1.5, 2 or 3 when a ratio reaches those marks. Nil below 1.5.
    static func unusualLevel(for factor: Double?) -> Double? {
        guard let factor else { return nil }
        if factor >= 3 { return 3 }
        if factor >= 2 { return 2 }
        if factor >= 1.5 { return 1.5 }
        return nil
    }

    // MARK: - Helpers

    private static func overallConfidence(days: Int) -> PatternConfidence {
        if days >= 7 { return .established }
        if days >= 3 { return .early }
        return .learning
    }

    private static func mean(_ values: [Double]) -> Double {
        guard values.isEmpty == false else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    private static func isWeekend(_ date: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return weekday == 1 || weekday == 7
    }

    private static func weekdayName(_ weekday: Int, calendar: Calendar) -> String {
        let symbols = calendar.weekdaySymbols
        let index = weekday - 1
        guard symbols.indices.contains(index) else { return "day" }
        return symbols[index]
    }

    private static func weekdayPlural(_ weekday: Int, calendar: Calendar) -> String {
        let name = weekdayName(weekday, calendar: calendar)
        if name.hasSuffix("s") { return name }
        return name + "s"
    }

    private static func monthName(_ month: Int, calendar: Calendar) -> String {
        let symbols = calendar.monthSymbols
        let index = month - 1
        guard symbols.indices.contains(index) else { return "month" }
        return symbols[index]
    }
}
