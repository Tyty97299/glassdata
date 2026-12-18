import Foundation

/// The only input a brief gets: figures GlassData already counted and patterns it already found.
/// The same facts feed the on-device model and the deterministic fallback.
struct BriefFacts: Sendable {
    enum Kind: String, Sendable {
        case daily
        case weekly
    }

    var kind: Kind
    var prompt: String
    var fallbackHeadline: String
    var fallbackSummary: String
    var fallbackSuggestion: String

    var fallback: BriefDraft {
        BriefDraft(headline: fallbackHeadline, summary: fallbackSummary, suggestion: fallbackSuggestion)
    }

    /// Builds the facts and the deterministic words for one daily or weekly brief.
    static func make(kind: Kind,
                     summary: PeriodSummary?,
                     patterns: UsagePatterns,
                     now: Date,
                     calendar: Calendar = .current) -> BriefFacts {
        switch kind {
        case .daily: return daily(summary: summary, patterns: patterns, now: now, calendar: calendar)
        case .weekly: return weekly(summary: summary, patterns: patterns, now: now, calendar: calendar)
        }
    }

    // MARK: - Daily

    private static func daily(summary: PeriodSummary?,
                              patterns: UsagePatterns,
                              now: Date,
                              calendar: Calendar) -> BriefFacts {
        let today = patterns.today
        let weekdayName = name(for: calendar.component(.weekday, from: now), calendar: calendar)

        var facts: [String] = []
        facts.append("Today so far: \(ByteText.full(today.todayBytes)) total, made of \(ByteText.full(today.todayMobileBytes)) mobile and \(ByteText.full(today.todayWifiBytes)) Wi-Fi.")
        if let usual = today.usualFullDayBytes {
            facts.append("Usual full \(weekdayName): \(ByteText.full(usual)) (from \(today.weekdaySamples) past days).")
        } else {
            facts.append("Usual full \(weekdayName): still learning.")
        }
        if let usualByNow = today.usualByNowBytes {
            facts.append("Usual amount by this time of day: \(ByteText.full(usualByNow)) (from \(today.baselineDays) past days).")
        }
        if let predicted = today.predictedBytes {
            facts.append("Predicted total for today: \(ByteText.full(predicted)).")
        }
        if let factor = today.factorByNow {
            facts.append(String(format: "Today is running at %.1f times the usual pace by this time.", factor))
        }

        if let summary {
            if let cap = summary.capBytes {
                let percent = summary.fractionUsed.map(ByteText.percent) ?? "unknown"
                facts.append("This period: \(ByteText.full(summary.mobileBytes)) mobile of \(ByteText.full(cap)), \(percent) used, \(NotificationText.days(summary.daysLeft)).")
            } else {
                facts.append("This period: \(ByteText.full(summary.mobileBytes)) mobile used. The plan has no cap. \(NotificationText.days(summary.daysLeft)).")
            }
            if let hit = summary.capHitDate, summary.isOverCap == false {
                facts.append("At the current pace the cap is reached around \(shortDate(hit)).")
            } else if summary.isOverCap {
                facts.append("The cap is already reached.")
            } else if summary.isUnlimited == false {
                facts.append("At the current pace the cap is not reached this period. Projected mobile use: \(ByteText.full(summary.projectedMobileBytes)).")
            }
            if let safe = summary.safeDailyBytes {
                facts.append("Safe mobile amount for each day left: \(ByteText.full(safe)).")
            }
        }

        for line in patterns.leadingLines {
            facts.append(line)
        }
        let last7 = patterns.last30Days.suffix(7)
        let last7Total = last7.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
        if last7Total > 0 {
            facts.append("Last 7 days: \(ByteText.full(last7Total)) total.")
        }

        let prompt = """
        Write a daily brief for the owner of this iPhone.
        Use only these figures:
        \(facts.map { "- " + $0 }.joined(separator: "\n"))
        """

        // Deterministic fallback: only stored figures, in plain words.
        var sentences: [String] = []
        sentences.append("Today you used \(ByteText.full(today.todayBytes)): \(ByteText.full(today.todayMobileBytes)) mobile and \(ByteText.full(today.todayWifiBytes)) Wi-Fi.")
        if let usual = today.usualFullDayBytes {
            sentences.append("A usual \(weekdayName) is about \(ByteText.full(usual)).")
        } else if today.predictedBytes != nil {
            sentences.append("GlassData is still learning your \(weekdayName) pattern.")
        }
        if let predicted = today.predictedBytes {
            sentences.append("The prediction for today is \(ByteText.full(predicted)).")
        }

        if let summary {
            if let cap = summary.capBytes {
                let percent = summary.fractionUsed.map(ByteText.percent) ?? "0%"
                sentences.append("This period is at \(ByteText.full(summary.mobileBytes)) of \(ByteText.full(cap)), \(percent) used, with \(NotificationText.days(summary.daysLeft)).")
                if let hit = summary.capHitDate, summary.isOverCap == false {
                    sentences.append("At this pace the cap is reached around \(shortDate(hit)).")
                } else if summary.isOverCap {
                    sentences.append("The cap is already reached.")
                }
            } else {
                sentences.append("This period is at \(ByteText.full(summary.mobileBytes)) mobile, with \(NotificationText.days(summary.daysLeft)).")
            }
        }

        if let first = patterns.leadingLines.first {
            sentences.append(first)
        }
        if let month = patterns.currentMonth {
            sentences.append(month.summary)
        }

        let suggestion: String
        if let summary, let safe = summary.safeDailyBytes {
            suggestion = "Aim for about \(ByteText.full(safe)) a day to stay inside the cap."
        } else if let heaviest = patterns.weekdays.filter({ $0.sampleCount >= 2 && $0.meanBytes > 0 }).max(by: { $0.meanBytes < $1.meanBytes }) {
            suggestion = "On \(plural(for: heaviest.weekday, calendar: calendar)) you usually use the most: about \(ByteText.full(heaviest.meanUInt64)). Keep an eye on those days."
        } else {
            suggestion = "Keep counting for a few more days to learn your usual pattern."
        }

        return BriefFacts(kind: .daily,
                          prompt: prompt,
                          fallbackHeadline: "Today at a glance",
                          fallbackSummary: sentences.joined(separator: " "),
                          fallbackSuggestion: suggestion)
    }

    // MARK: - Weekly

    private static func weekly(summary: PeriodSummary?,
                               patterns: UsagePatterns,
                               now: Date,
                               calendar: Calendar) -> BriefFacts {
        let days = patterns.last30Days
        let thisWeek = Array(days.suffix(7))
        let lastWeek = Array(days.dropLast(7).suffix(7))
        let thisTotal = thisWeek.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
        let lastTotal = lastWeek.reduce(UInt64(0)) { $0 &+ $1.totalBytes }
        let activeDays = thisWeek.filter { $0.totalBytes > 0 }
        let dailyAverage = activeDays.isEmpty ? 0 : thisTotal / UInt64(activeDays.count)
        let busiest = thisWeek.max(by: { $0.totalBytes < $1.totalBytes }).flatMap { $0.totalBytes > 0 ? $0 : nil }

        var facts: [String] = []
        facts.append("Last 7 days: \(ByteText.full(thisTotal)) total over \(thisWeek.count) days.")
        facts.append("The 7 days before that: \(ByteText.full(lastTotal)) total.")
        if lastTotal > 0 {
            let change = Double(thisTotal) / Double(lastTotal) - 1
            let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
            facts.append("Change from the week before: \(percent) \(change >= 0 ? "more" : "less").")
        } else {
            facts.append("No data for the week before, so there is no comparison.")
        }
        if activeDays.isEmpty == false {
            facts.append("Daily average on days with data this week: \(ByteText.full(dailyAverage)).")
        }
        if let busiest {
            facts.append("Busiest day this week: \(name(for: calendar.component(.weekday, from: busiest.date), calendar: calendar)), \(shortDate(busiest.date)), \(ByteText.full(busiest.totalBytes)).")
        }
        if let summary {
            if let cap = summary.capBytes {
                let percent = summary.fractionUsed.map(ByteText.percent) ?? "unknown"
                facts.append("This period: \(ByteText.full(summary.mobileBytes)) mobile of \(ByteText.full(cap)), \(percent) used, \(NotificationText.days(summary.daysLeft)).")
            } else {
                facts.append("This period: \(ByteText.full(summary.mobileBytes)) mobile used. No cap on the plan.")
            }
        }
        for line in patterns.leadingLines {
            facts.append(line)
        }

        let prompt = """
        Write a weekly report for the owner of this iPhone.
        Use only these figures:
        \(facts.map { "- " + $0 }.joined(separator: "\n"))
        """

        var sentences: [String] = []
        if activeDays.isEmpty {
            sentences.append("No data was counted in the last 7 days.")
        } else {
            sentences.append("Over the last 7 days you used \(ByteText.full(thisTotal)), about \(ByteText.full(dailyAverage)) a day on days with data.")
        }
        if lastTotal > 0 {
            let change = Double(thisTotal) / Double(lastTotal) - 1
            let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
            sentences.append("That is \(percent) \(change >= 0 ? "more" : "less") than the 7 days before (\(ByteText.full(lastTotal))).")
        } else {
            sentences.append("The 7 days before had no data to compare.")
        }
        if let busiest {
            let dayName = name(for: calendar.component(.weekday, from: busiest.date), calendar: calendar)
            sentences.append("Your busiest day was \(dayName), \(shortDate(busiest.date)), with \(ByteText.full(busiest.totalBytes)).")
        }
        if let first = patterns.leadingLines.first {
            sentences.append(first)
        }
        if let month = patterns.currentMonth {
            sentences.append(month.summary)
        }

        let suggestion: String
        if let summary, let safe = summary.safeDailyBytes {
            suggestion = "Aim for about \(ByteText.full(safe)) a day to stay inside the cap."
        } else if patterns.leadingLines.first != nil {
            suggestion = "Use this pattern to plan the week ahead."
        } else {
            suggestion = "Keep counting for a few more days to learn your usual week."
        }

        return BriefFacts(kind: .weekly,
                          prompt: prompt,
                          fallbackHeadline: "Your week in data",
                          fallbackSummary: sentences.joined(separator: " "),
                          fallbackSuggestion: suggestion)
    }

    // MARK: - Helpers

    private static func name(for weekday: Int, calendar: Calendar) -> String {
        let symbols = calendar.weekdaySymbols
        let index = weekday - 1
        guard symbols.indices.contains(index) else { return "day" }
        return symbols[index]
    }

    private static func plural(for weekday: Int, calendar: Calendar) -> String {
        let value = name(for: weekday, calendar: calendar)
        if value.hasSuffix("s") { return value }
        return value + "s"
    }

    private static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }
}
