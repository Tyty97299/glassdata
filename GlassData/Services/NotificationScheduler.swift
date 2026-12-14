import Foundation
import Observation
import UIKit
import UserNotifications

/// The one place that owns local notifications: permission, the calendar plan, delivery and the
/// tap route. Every request is local, so nothing leaves the iPhone.
@MainActor
@Observable
final class NotificationScheduler {
    static let shared = NotificationScheduler()

    struct ScheduledNote: Identifiable, Sendable {
        var id: String
        var title: String
        var body: String
        var fireDate: Date?
    }

    private(set) var authorization: UNAuthorizationStatus = .notDetermined
    /// What is waiting in iOS right now, soonest first.
    private(set) var scheduled: [ScheduledNote] = []
    /// Raised on every tap, so the root screen can open the Statistics tab.
    private(set) var openTick: Int = 0

    private let center = UNUserNotificationCenter.current()
    private let delegate = AlertCenterDelegate()
    let prefix = "glassdata."

    private var lastBuild = Date.distantPast
    private var lastFingerprint = ""
    private var lastTick = Date.distantPast
    private var lastSpikeAt = Date.distantPast

    private init() {
        delegate.onOpen = { [weak self] in
            Task { @MainActor in self?.openTick &+= 1 }
        }
        center.delegate = delegate
    }

    // MARK: - Permission

    var isAllowed: Bool {
        switch authorization {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    func refreshAuthorization() async {
        authorization = await center.notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorization()
        return granted
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Live alerts

    /// Sends one alert now, a moment later so the banner is seen. The identifier replaces any twin.
    func deliverLive(id: String, title: String, body: String, urgent: Bool) {
        let content = makeContent(title: title, body: body, urgent: urgent)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
        Task {
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            await refreshScheduled()
        }
    }

    func deliverTest(state: TrackerState) {
        let now = Date()
        let summary = state.plan.flatMap { plan in
            state.current.map { UsageMath.summary(period: $0, plan: plan, now: now) }
        }
        let text = NotificationText.test(remaining: summary?.remainingBytes,
                                         cap: summary?.capBytes,
                                         used: summary?.mobileBytes)
        deliverLive(id: "\(prefix)test.\(Int(now.timeIntervalSince1970))",
                    title: text.0,
                    body: text.1,
                    urgent: true)
    }

    /// Called from every sample. The live checks run each second; the plan is rebuilt at most once a minute.
    func tick(state: TrackerState, now: Date, downloadBytesPerSecond: Double) {
        checkSpike(state: state, now: now, bytesPerSecond: downloadBytesPerSecond)
        guard now.timeIntervalSince(lastTick) > 55 else { return }
        lastTick = now
        Task { await reschedule(state: state, now: now) }
    }

    private func checkSpike(state: TrackerState, now: Date, bytesPerSecond: Double) {
        let settings = state.notifications
        guard settings.isEnabled, settings.spikeEnabled else { return }
        guard bytesPerSecond >= settings.spikeMegabytesPerSecond * 1_000_000 else { return }
        guard now.timeIntervalSince(lastSpikeAt) > 1_800 else { return }
        guard settings.isQuiet(now) == false else { return }
        lastSpikeAt = now
        let text = NotificationText.spike(bytesPerSecond: bytesPerSecond, threshold: settings.spikeMegabytesPerSecond)
        deliverLive(id: "\(prefix)spike.\(Int(now.timeIntervalSince1970 / 60))",
                    title: text.0,
                    body: text.1,
                    urgent: true)
    }

    // MARK: - The plan

    /// Rebuilds every pending request from one state. Requests that are no longer valid are
    /// cancelled, and an alert already waiting is replaced instead of doubled.
    func reschedule(state: TrackerState, now: Date, force: Bool = false) async {
        await refreshAuthorization()

        guard state.notifications.isEnabled, isAllowed else {
            center.removePendingNotificationRequests(withIdentifiers: await ownedIdentifiers())
            scheduled = []
            lastFingerprint = ""
            return
        }

        let planned = plan(state: state, now: now)
        let ids = Set(planned.map(\.id))
        let fingerprint = planned
            .map { "\($0.id)@\(Int($0.fireDate.timeIntervalSince1970))" }
            .joined(separator: ",")
        if force == false, fingerprint == lastFingerprint, now.timeIntervalSince(lastBuild) < 300 {
            return
        }

        let existing = await center.pendingNotificationRequests()
        let stale = existing.map(\.identifier).filter { $0.hasPrefix(prefix) && ids.contains($0) == false }
        if stale.isEmpty == false {
            center.removePendingNotificationRequests(withIdentifiers: stale)
        }

        let calendar = Calendar.current
        for note in planned {
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: note.fireDate)
            components.second = 0
            let content = makeContent(title: note.title, body: note.body, urgent: false)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: note.id, content: content, trigger: trigger))
        }

        lastFingerprint = fingerprint
        lastBuild = now
        await refreshScheduled()
    }

    /// Reads back what iOS holds, so the screen can list it.
    func refreshScheduled() async {
        let requests = await center.pendingNotificationRequests()
        let calendar = Calendar.current
        scheduled = requests
            .filter { $0.identifier.hasPrefix(prefix) }
            .compactMap { request in
                var date: Date?
                if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                    date = calendar.date(from: trigger.dateComponents)
                } else if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
                    date = Date().addingTimeInterval(trigger.timeInterval)
                }
                return ScheduledNote(id: request.identifier,
                                     title: request.content.title,
                                     body: request.content.body,
                                     fireDate: date)
            }
            .sorted { ($0.fireDate ?? .distantFuture) < ($1.fireDate ?? .distantFuture) }
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
        scheduled = []
        lastFingerprint = ""
    }

    // MARK: - Internals

    private func ownedIdentifiers() async -> [String] {
        await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
    }

    /// Short title, one clear line, and the right sound for a warning or a summary.
    private func makeContent(title: String, body: String, urgent: Bool) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = urgent ? NotificationSounds.warning : NotificationSounds.summary
        content.interruptionLevel = urgent ? .timeSensitive : .active
        content.threadIdentifier = "glassdata"
        content.userInfo = ["route": "statistics"]
        return content
    }
}
