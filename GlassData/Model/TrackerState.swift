import Foundation

/// Everything the app stores, saved as one JSON blob.
struct TrackerState: Codable, Sendable {
    var plan: Plan? = nil
    var current: UsagePeriod? = nil
    var history: [UsagePeriod] = []
    /// The last raw counter of every interface. Used to make deltas and to spot a reset.
    var lastReadings: [String: InterfaceReading]? = nil
    var lastReadAt: Date? = nil
    var isTrackingEnabled: Bool = true
    var alertsEnabled: Bool = true
    var alertThresholds: [Int] = [80, 100]
    var isOnboardingComplete: Bool = false
    var installedAt: Date = Date()
}
