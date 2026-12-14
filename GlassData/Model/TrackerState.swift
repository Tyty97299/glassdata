import Foundation

/// Everything the app stores, saved as one JSON blob.
struct TrackerState: Codable, Sendable {
    var plan: Plan? = nil
    var current: UsagePeriod? = nil
    var history: [UsagePeriod] = []
    var lastCounter: CounterReading? = nil
    var isTrackingEnabled: Bool = true
    var alertsEnabled: Bool = true
    var alertThresholds: [Int] = [80, 100]
    var isOnboardingComplete: Bool = false
    var installedAt: Date = Date()
}

/// The interface totals at the moment of the last sample.
struct CounterReading: Codable, Equatable, Sendable {
    var wifiBytes: UInt64
    var cellularBytes: UInt64
    var takenAt: Date
}
