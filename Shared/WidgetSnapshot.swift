import Foundation

/// A small, flat copy of the plan state. The app writes it, the widget reads it,
/// so the widget never has to run the tracking code.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    var hasPlan: Bool = false
    var capBytes: UInt64?
    var mobileBytes: UInt64 = 0
    var wifiBytes: UInt64 = 0
    var daysLeft: Int = 0
    var periodEnd: Date = Date()
    var dailyRateBytes: UInt64 = 0
    var updatedAt: Date = .distantPast
    /// Today's total data, for the "Today vs usual" widget. Optional so old snapshots still load.
    var todayBytes: UInt64? = nil
    var todayUsualBytes: UInt64? = nil
    var todayPredictedBytes: UInt64? = nil
    var insightLine: String? = nil

    /// Both targets carry the App Group entitlement, so both see this store.
    static let appGroupID = "group.com.tyty97299.glassdata"
    static let storageKey = "glassdata.widget.snapshot.v1"

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    var isUnlimited: Bool { capBytes == nil }

    var remainingBytes: UInt64? {
        guard let capBytes else { return nil }
        return capBytes > mobileBytes ? capBytes - mobileBytes : 0
    }

    /// 0...1, clamped, for progress rings and bars.
    var fraction: Double {
        guard let capBytes, capBytes > 0 else { return 0 }
        return min(1, Double(mobileBytes) / Double(capBytes))
    }

    static func load() -> WidgetSnapshot {
        guard let data = sharedDefaults.data(forKey: storageKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return WidgetSnapshot()
        }
        return snapshot
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.sharedDefaults.set(data, forKey: Self.storageKey)
    }

    /// Sample content for the widget gallery.
    static var preview: WidgetSnapshot {
        WidgetSnapshot(
            hasPlan: true,
            capBytes: 30_000_000_000,
            mobileBytes: 12_400_000_000,
            wifiBytes: 4_800_000_000,
            daysLeft: 9,
            periodEnd: Date().addingTimeInterval(9 * 86_400),
            dailyRateBytes: 1_240_000_000,
            updatedAt: Date(),
            todayBytes: 1_860_000_000,
            todayUsualBytes: 1_240_000_000,
            todayPredictedBytes: 1_320_000_000,
            insightLine: "Running above your usual pace"
        )
    }
}
