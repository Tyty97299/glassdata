import Foundation

/// The words of every alert: a short title, one clear line, amounts to the KB.
enum NotificationText {
    static func limit(percent: Int, summary: PeriodSummary?) -> (String, String) {
        let title = percent >= 100 ? "Data cap reached" : "\(percent)% of your data used"
        guard let summary else {
            return (title, "You have passed \(percent)% of this period.")
        }
        if summary.isUnlimited {
            return (title, "GlassData counted \(percent)% of the amount you set for this period.")
        }
        let cap = ByteText.full(summary.capBytes ?? 0)
        let left = ByteText.full(summary.remainingBytes ?? 0)
        guard percent < 100 else {
            return (title, "All \(cap) is used. Counting carries on until the period resets.")
        }
        return (title, "\(left) left of \(cap), \(days(summary.daysLeft)).")
    }

    static func overage(hitDate: Date, overBytes: UInt64, capBytes: UInt64) -> (String, String) {
        let day = hitDate.formatted(.dateTime.day().month(.abbreviated))
        let over = ByteText.full(overBytes)
        return ("You may go over",
                "At this pace you pass \(ByteText.full(capBytes)) on \(day), about \(over) over.")
    }

    static func renewal(used: UInt64, cap: UInt64?, isUnlimited: Bool) -> (String, String) {
        if isUnlimited, let cap {
            return ("Your period ends today", "\(ByteText.full(used)) of \(ByteText.full(cap)) used. A new period starts tomorrow.")
        }
        return ("Your period ends today", "\(ByteText.full(used)) used. A new period starts tomorrow.")
    }

    static func newPeriod(previousBytes: UInt64) -> (String, String) {
        ("A new period started", "The total starts again at zero. Last period: \(ByteText.full(previousBytes)).")
    }

    static func daily(mobile: UInt64, wifi: UInt64, daysLeft: Int) -> (String, String) {
        let today = ByteText.full(mobile &+ wifi)
        return ("Today's data",
                "\(today) today: \(ByteText.full(mobile)) mobile, \(ByteText.full(wifi)) Wi-Fi. \(days(daysLeft)).")
    }

    static func weekly(thisWeek: UInt64, lastWeek: UInt64) -> (String, String) {
        let total = ByteText.full(thisWeek)
        guard lastWeek > 0 else {
            return ("This week", "\(total) this week. Last week had no data to compare.")
        }
        let change = (Double(thisWeek) - Double(lastWeek)) / Double(lastWeek)
        let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
        let direction = change >= 0 ? "more" : "less"
        return ("This week", "\(total) this week, \(percent) \(direction) than last week.")
    }

    static func spike(bytesPerSecond: Double, threshold: Double) -> (String, String) {
        ("Fast download",
         "\(ByteText.speed(bytesPerSecond)) right now, above your \(ByteText.speed(threshold * 1_000_000)) mark.")
    }

    static func lowDaily(safeBytes: UInt64, daysLeft: Int) -> (String, String) {
        ("Almost out of data",
         "Only \(ByteText.full(safeBytes)) a day left, with \(days(daysLeft)) in this period.")
    }

    static func unusual(todayBytes: UInt64, usualBytes: UInt64, factor: Double) -> (String, String) {
        let level = factor >= 3 ? "3×" : (factor >= 2 ? "2×" : "1.5×")
        return ("Unusual data use today",
                "You used \(ByteText.full(todayBytes)) so far today, about \(level) your usual \(ByteText.full(usualBytes)) by this time.")
    }

    static func dailyBudget(todayMobile: UInt64, budgetBytes: UInt64) -> (String, String) {
        ("Daily data budget reached",
         "You used \(ByteText.full(todayMobile)) of mobile data today, above your \(ByteText.full(budgetBytes)) daily budget.")
    }

    static func test(remaining: UInt64?, cap: UInt64?, used: UInt64?) -> (String, String) {
        if let remaining, let cap {
            return ("GlassData test", "This is how an alert looks. \(ByteText.full(remaining)) left of \(ByteText.full(cap)).")
        }
        if let used {
            return ("GlassData test", "This is how an alert looks. \(ByteText.full(used)) used this period.")
        }
        return ("GlassData test", "This is how an alert looks. Nothing leaves this iPhone.")
    }

    /// "4 days left", "1 day left", "last day".
    static func days(_ count: Int) -> String {
        switch count {
        case ..<0: return "the period is over"
        case 0: return "the last day"
        case 1: return "1 day left"
        default: return "\(count) days left"
        }
    }
}
