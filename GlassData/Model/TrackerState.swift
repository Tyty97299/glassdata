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
    /// System, Light or Dark. System follows the iPhone.
    var appearance: Appearance = .system
    var isOnboardingComplete: Bool = false
    var installedAt: Date = Date()

    /// Today's per-minute traffic. Pruned when the day changes.
    var minutes: [MinuteSample] = []
    /// Hourly rollup, kept for about 14 days.
    var hours: [HourSample] = []
    /// How many counter reads the app has logged.
    var sampleCount: Int = 0
    /// Seconds the app has been open and reading.
    var foregroundSeconds: Double = 0
    var trackingStartedAt: Date? = nil
    /// Everything added since install, kept even when old periods are dropped.
    var lifetimeMobile: UInt64 = 0
    var lifetimeWifi: UInt64 = 0
    var lifetimeReceived: UInt64 = 0
    var lifetimeSent: UInt64 = 0
    /// The fastest combined rate seen today.
    var peakRateBytesPerSecond: Double = 0
    var peakRateDay: Date? = nil

    init(plan: Plan? = nil,
         current: UsagePeriod? = nil,
         history: [UsagePeriod] = [],
         lastReadings: [String: InterfaceReading]? = nil,
         lastReadAt: Date? = nil,
         isTrackingEnabled: Bool = true,
         alertsEnabled: Bool = true,
         alertThresholds: [Int] = [80, 100],
         appearance: Appearance = .system,
         isOnboardingComplete: Bool = false,
         installedAt: Date = Date()) {
        self.plan = plan
        self.current = current
        self.history = history
        self.lastReadings = lastReadings
        self.lastReadAt = lastReadAt
        self.isTrackingEnabled = isTrackingEnabled
        self.alertsEnabled = alertsEnabled
        self.alertThresholds = alertThresholds
        self.appearance = appearance
        self.isOnboardingComplete = isOnboardingComplete
        self.installedAt = installedAt
    }

    /// Every key is optional on read, so a file saved by an older version still loads.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plan = try container.decodeIfPresent(Plan.self, forKey: .plan)
        current = try container.decodeIfPresent(UsagePeriod.self, forKey: .current)
        history = try container.decodeIfPresent([UsagePeriod].self, forKey: .history) ?? []
        lastReadings = try container.decodeIfPresent([String: InterfaceReading].self, forKey: .lastReadings)
        lastReadAt = try container.decodeIfPresent(Date.self, forKey: .lastReadAt)
        isTrackingEnabled = try container.decodeIfPresent(Bool.self, forKey: .isTrackingEnabled) ?? true
        alertsEnabled = try container.decodeIfPresent(Bool.self, forKey: .alertsEnabled) ?? true
        alertThresholds = try container.decodeIfPresent([Int].self, forKey: .alertThresholds) ?? [80, 100]
        appearance = try container.decodeIfPresent(Appearance.self, forKey: .appearance) ?? .system
        isOnboardingComplete = try container.decodeIfPresent(Bool.self, forKey: .isOnboardingComplete) ?? false
        installedAt = try container.decodeIfPresent(Date.self, forKey: .installedAt) ?? Date()
        minutes = try container.decodeIfPresent([MinuteSample].self, forKey: .minutes) ?? []
        hours = try container.decodeIfPresent([HourSample].self, forKey: .hours) ?? []
        sampleCount = try container.decodeIfPresent(Int.self, forKey: .sampleCount) ?? 0
        foregroundSeconds = try container.decodeIfPresent(Double.self, forKey: .foregroundSeconds) ?? 0
        trackingStartedAt = try container.decodeIfPresent(Date.self, forKey: .trackingStartedAt)
        lifetimeMobile = try container.decodeIfPresent(UInt64.self, forKey: .lifetimeMobile) ?? 0
        lifetimeWifi = try container.decodeIfPresent(UInt64.self, forKey: .lifetimeWifi) ?? 0
        lifetimeReceived = try container.decodeIfPresent(UInt64.self, forKey: .lifetimeReceived) ?? 0
        lifetimeSent = try container.decodeIfPresent(UInt64.self, forKey: .lifetimeSent) ?? 0
        peakRateBytesPerSecond = try container.decodeIfPresent(Double.self, forKey: .peakRateBytesPerSecond) ?? 0
        peakRateDay = try container.decodeIfPresent(Date.self, forKey: .peakRateDay)
    }
}
