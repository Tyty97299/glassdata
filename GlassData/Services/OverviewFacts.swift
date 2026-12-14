import Foundation

/// The only input the overview gets: the app's own numbers, already written as text.
struct OverviewFacts: Sendable {
    var todayTotal: String
    var todayMobile: String
    var todayWifi: String
    var periodTotal: String
    var periodMobile: String
    var periodWifi: String
    var capText: String
    var percentUsed: String
    var daysLeft: String
    var dailyAverage: String
    var forecast: String
    var busiestHour: String
    var busiestDay: String
    var comparison: String

    var hasCap: Bool { capText != "no cap" }

    /// The whole prompt. Short, and only figures the app already computed.
    var prompt: String {
        """
        Figures for one phone plan.
        Today's total: \(todayTotal). Mobile today: \(todayMobile). Wi-Fi today: \(todayWifi).
        This period: \(periodTotal), made of \(periodMobile) mobile and \(periodWifi) Wi-Fi.
        Cap: \(capText). Used so far: \(percentUsed). Days left: \(daysLeft).
        Daily average: \(dailyAverage). Forecast: \(forecast).
        Against the last period: \(comparison).
        Busiest hour: \(busiestHour). Busiest day: \(busiestDay).
        """
    }

    /// Used when the on-device model is not available. Same numbers, plain words.
    var template: String {
        var sentences: [String] = []
        sentences.append("Today you used \(todayTotal): \(todayMobile) on mobile and \(todayWifi) on Wi-Fi.")

        if hasCap {
            sentences.append("This period is at \(periodTotal) of \(capText), \(percentUsed) of the cap, with \(daysLeft) left.")
        } else {
            sentences.append("This period is at \(periodTotal), with \(daysLeft) left.")
        }

        sentences.append("At the current pace \(forecast).")
        sentences.append("The busiest hour was \(busiestHour), and the busiest day \(busiestDay).")

        if hasCap {
            sentences.append("Aim for about \(dailyAverage) a day to stay inside the cap.")
        } else {
            sentences.append("Aim for about \(dailyAverage) a day to keep the pace steady.")
        }

        return sentences.joined(separator: " ")
    }
}
