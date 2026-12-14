import Foundation
import UserNotifications

/// Local alerts only. Nothing is sent anywhere, and no server is involved.
@MainActor
final class AlertCenter {
    static let shared = AlertCenter()

    private let center = UNUserNotificationCenter.current()
    private let delegate = AlertDelegate()

    private init() {
        center.delegate = delegate
    }

    func requestAuthorizationIfNeeded() {
        Task {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .notDetermined else { return }
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Fires once per threshold per period. The engine marks the threshold as spent.
    func notifyThreshold(percent: Int, remainingBytes: UInt64?, isUnlimited: Bool) {
        let content = UNMutableNotificationContent()
        content.title = percent >= 100 ? "Data cap reached" : "\(percent)% of your data used"
        if let remainingBytes, isUnlimited == false {
            content.body = remainingBytes > 0
                ? "\(ByteText.full(remainingBytes)) left in this period."
                : "You have used your whole data cap."
        } else {
            content.body = "GlassData counted \(percent)% of your plan this period."
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "glassdata.threshold.\(percent).\(Int(Date().timeIntervalSince1970))",
                                            content: content,
                                            trigger: trigger)
        center.add(request)
    }

    /// A reminder on the last evening of the period, when a new plan starts the next day.
    func scheduleRenewalReminder(for plan: Plan?, window: PeriodWindow?) {
        guard let plan, let window else { return }
        let identifier = "glassdata.renewal"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard let reminderDay = Calendar.current.date(byAdding: .day, value: -1, to: window.end) else { return }
        var components = Calendar.current.dateComponents([.year, .month, .day], from: reminderDay)
        components.hour = 9
        guard let fireDate = Calendar.current.date(from: components), fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "New plan period"
        content.body = plan.isUnlimited
            ? "Your period ends today. GlassData starts a fresh total tomorrow."
            : "Your period ends today. Take a last look at what is left of your \(plan.capText)."
        content.sound = .default

        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))

        // A second reminder on the day itself, so the count visibly starts over.
        var startComponents = Calendar.current.dateComponents([.year, .month, .day], from: window.end)
        startComponents.hour = 9
        let startContent = UNMutableNotificationContent()
        startContent.title = "Your new period started"
        startContent.body = "The data total in GlassData starts again from zero today."
        startContent.sound = .default
        center.add(UNNotificationRequest(identifier: "glassdata.renewal.day",
                                         content: startContent,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: startComponents, repeats: false)))
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }
}

/// Lets banners show while the app is in the foreground.
private final class AlertDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
