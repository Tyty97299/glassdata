import Foundation

/// The user's plan. The period window, the cap and every forecast comes from here.
struct Plan: Codable, Equatable, Sendable {
    enum Cycle: String, Codable, Sendable {
        /// Renews on a day of the month, e.g. the 18th.
        case monthly
        /// A travel eSIM: a fixed number of days from a start date.
        case fixedDays
    }

    var cycle: Cycle
    var capGigabytes: Double?
    var renewalDay: Int
    var fixedDayCount: Int
    var startDate: Date

    init(cycle: Cycle = .monthly,
         capGigabytes: Double? = 20,
         renewalDay: Int = 1,
         fixedDayCount: Int = 30,
         startDate: Date = Date()) {
        self.cycle = cycle
        self.capGigabytes = capGigabytes
        self.renewalDay = renewalDay
        self.fixedDayCount = fixedDayCount
        self.startDate = startDate
    }

    /// Carriers count 1 GB as 10^9 bytes.
    var capBytes: UInt64? {
        guard let capGigabytes, capGigabytes > 0 else { return nil }
        return UInt64((capGigabytes * 1_000_000_000).rounded())
    }

    var isUnlimited: Bool { capBytes == nil }

    var capText: String {
        guard let capGigabytes else { return "Unlimited" }
        return "\(ByteText.decimal(capGigabytes, places: capGigabytes < 10 ? 1 : 0)) GB"
    }
}
