import Foundation

/// What the carrier showed, and what the app counted at that moment. The raw data stays as it is.
struct UsageAnchor: Codable, Equatable, Sendable {
    var date: Date
    var carrierBytes: UInt64
    var appBytes: UInt64

    var offset: Int64 {
        Int64(clamping: carrierBytes) - Int64(clamping: appBytes)
    }

    /// The total to show: the counted figure plus the difference to the carrier.
    func adjusted(_ counted: UInt64) -> UInt64 {
        UInt64(max(0, Int64(clamping: counted) + offset))
    }
}

/// Everything the app stores, saved as one JSON blob.
struct TrackerState: Codable, Sendable {
    var plan: Plan? = nil
    var current: UsagePeriod? = nil
    var history: [UsagePeriod] = []
    /// The last raw counter of every interface. Used to make deltas and to spot a reset.
    var lastReadings: [String: InterfaceReading]? = nil
    var lastReadAt: Date? = nil
    var isTrackingEnabled: Bool = true
    /// Every local alert and its switches.
    var notifications: NotificationSettings = NotificationSettings()
    /// The owner's carrier figure, with the time it was typed. Both totals stay visible.
    var anchor: UsageAnchor? = nil
    /// System, Light or Dark. System follows the iPhone.
    var appearance: Appearance = .system
    var isOnboardingComplete: Bool = false
    var installedAt: Date = Date()

    /// Today's per-minute traffic. Pruned when the day changes.
    var minutes: [MinuteSample] = []
    /// Hourly rollup, kept for about 35 days for the pattern engine.
    var hours: [HourSample] = []
    /// The owner's switch for the on-device Apple Intelligence briefs.
    var aiEnabled: Bool = true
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
         notifications: NotificationSettings = NotificationSettings(),
         anchor: UsageAnchor? = nil,
         appearance: Appearance = .system,
         isOnboardingComplete: Bool = false,
         installedAt: Date = Date(),
         aiEnabled: Bool = true) {
        self.plan = plan
        self.current = current
        self.history = history
        self.lastReadings = lastReadings
        self.lastReadAt = lastReadAt
        self.isTrackingEnabled = isTrackingEnabled
        self.notifications = notifications
        self.anchor = anchor
        self.appearance = appearance
        self.isOnboardingComplete = isOnboardingComplete
        self.installedAt = installedAt
        self.aiEnabled = aiEnabled
    }

    /// Keys from versions before the Notifications screen, read once to keep the owner's choice.
    private enum LegacyKeys: String, CodingKey {
        case alertsEnabled
        case alertThresholds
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

        if let saved = try container.decodeIfPresent(NotificationSettings.self, forKey: .notifications) {
            notifications = saved.normalized
        } else {
            // Older files kept one switch and a short list of percentages. Carry them over once.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let wasOn = try legacy.decodeIfPresent(Bool.self, forKey: .alertsEnabled) ?? true
            let old = try legacy.decodeIfPresent([Int].self, forKey: .alertThresholds) ?? [80, 100]
            var upgraded = NotificationSettings()
            upgraded.isEnabled = wasOn
            upgraded.limitEnabled = wasOn
            if old != [80, 100], old.isEmpty == false {
                upgraded.thresholds = old
            }
            notifications = upgraded.normalized
        }

        anchor = try container.decodeIfPresent(UsageAnchor.self, forKey: .anchor)
        appearance = try container.decodeIfPresent(Appearance.self, forKey: .appearance) ?? .system
        isOnboardingComplete = try container.decodeIfPresent(Bool.self, forKey: .isOnboardingComplete) ?? false
        installedAt = try container.decodeIfPresent(Date.self, forKey: .installedAt) ?? Date()
        minutes = try container.decodeIfPresent([MinuteSample].self, forKey: .minutes) ?? []
        hours = try container.decodeIfPresent([HourSample].self, forKey: .hours) ?? []
        aiEnabled = try container.decodeIfPresent(Bool.self, forKey: .aiEnabled) ?? true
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

    /// The old names stay out of the file; the settings above are the single source.
    private enum CodingKeys: String, CodingKey {
        case plan, current, history, lastReadings, lastReadAt, isTrackingEnabled
        case notifications, anchor, appearance, isOnboardingComplete, installedAt
        case minutes, hours, aiEnabled, sampleCount, foregroundSeconds, trackingStartedAt
        case lifetimeMobile, lifetimeWifi, lifetimeReceived, lifetimeSent
        case peakRateBytesPerSecond, peakRateDay
    }
}
