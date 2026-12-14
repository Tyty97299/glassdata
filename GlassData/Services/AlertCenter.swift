import Foundation
import UserNotifications

/// A firmer sound for a warning, a soft chime for a summary. Both files are local.
@MainActor
enum NotificationSounds {
    static let warning = UNNotificationSound(named: UNNotificationSoundName("GlassDataWarning.wav"))
    static let summary = UNNotificationSound(named: UNNotificationSoundName("GlassDataSummary.wav"))
}

/// Shows banners while the app is open, and reports a tap back to the scheduler.
final class AlertCenterDelegate: NSObject, UNUserNotificationCenterDelegate {
    /// Set once, before any notification can arrive.
    nonisolated(unsafe) var onOpen: (() -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        onOpen?()
    }
}
