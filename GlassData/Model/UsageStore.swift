import Foundation
import WidgetKit
import Observation

/// The single source of truth. Views read it, actions call into it.
@MainActor
@Observable
final class UsageStore {
    private(set) var state: TrackerState
    private(set) var now: Date = Date()
    private(set) var lastSampleAt: Date = .distantPast
    /// The raw counters from the last read, shown on the Diagnostics screen.
    private(set) var lastSnapshot = CounterSnapshot()
    private(set) var countersReadable = false
    /// Live receive and send rate, in bytes per second, from the last two reads.
    private(set) var liveDownloadBytesPerSecond: Double = 0
    private(set) var liveUploadBytesPerSecond: Double = 0

    private let defaults: UserDefaults
    private let storageKey = "glassdata.state.v1"
    private var samplingLoop: Task<Void, Never>?
    private var lastWidgetPush = Date.distantPast
    private var lastSaveAt = Date.distantPast

    init(defaults: UserDefaults = WidgetSnapshot.sharedDefaults) {
        self.defaults = defaults
        #if targetEnvironment(simulator)
        if LaunchOptions.isDemo {
            self.state = DemoData.makeState(now: Date())
            return
        }
        #endif
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(TrackerState.self, from: data) {
            self.state = saved
        } else {
            self.state = TrackerState()
        }
    }

    // MARK: - Derived values

    var plan: Plan? { state.plan }

    var period: UsagePeriod? { state.current }

    /// The total the app shows: the counted figure, corrected by the carrier anchor when one is set.
    var mobileBytesShown: UInt64 {
        guard let period = state.current else { return 0 }
        guard let anchor = state.anchor else { return period.mobileBytes }
        return anchor.adjusted(period.mobileBytes)
    }

    var anchor: UsageAnchor? { state.anchor }

    /// Kept fresh by every sample; views calculate from it.
    var summary: PeriodSummary? {
        guard let plan = state.plan, let period = state.current else { return nil }
        var shown = period
        shown.mobileBytes = mobileBytesShown
        return UsageMath.summary(period: shown, plan: plan, now: max(now, period.start))
    }

    var analytics: PeriodAnalytics? {
        guard let period = state.current else { return nil }
        return UsageMath.analytics(period: period, history: state.history, now: now)
    }

    /// Every number the Statistics screen needs, from stored data only.
    var statistics: Statistics? {
        guard state.current != nil else { return nil }
        return Statistics.make(state: state, now: now)
    }

    /// Weekday, time-of-day and month patterns, today against usual, and predictions.
    var patterns: UsagePatterns {
        UsagePatterns.analyze(state: state,
                              now: now,
                              unusualFactor: state.notifications.unusualFactor)
    }

    var isAIEnabled: Bool { state.aiEnabled }

    /// The fastest combined rate seen today.
    var peakRateBytesPerSecond: Double {
        guard let day = state.peakRateDay, Calendar.current.isDateInToday(day) else { return 0 }
        return state.peakRateBytesPerSecond
    }

    var history: [UsagePeriod] { state.history }

    var isTrackingEnabled: Bool { state.isTrackingEnabled }

    var notifications: NotificationSettings { state.notifications }

    var appearance: Appearance { state.appearance }

    var hasPlan: Bool { state.plan != nil }

    var isOnboardingComplete: Bool { state.isOnboardingComplete }

    /// Drives the live background: more of the cap used, more energy.
    var backgroundIntensity: Double {
        guard let summary, let fraction = summary.fractionUsed else { return 0.35 }
        return 0.2 + fraction * 0.8
    }

    /// What the Diagnostics accuracy block shows.
    func accuracyReport() -> SamplerReport {
        DeviceSampler.shared.report(at: Date())
    }

    // MARK: - Lifecycle

    func start() {
        now = Date()
        reloadFromDisk()
        if state.plan != nil, state.current == nil {
            UsageEngine.preparePeriod(state: &state, at: now)
        }
        // One sample right away, so the gap since the last sample is credited at once.
        sample()
        startSamplingLoop()
        rescheduleNotifications()
        BackgroundWork.schedule()
    }

    func resume() {
        // A background task may have written samples while the app was asleep.
        reloadFromDisk()
        sample()
        startSamplingLoop()
        rescheduleNotifications()
    }

    func suspend() {
        samplingLoop?.cancel()
        samplingLoop = nil
        sample(reloadWidgets: true)
        save()
        rescheduleNotifications()
        BackgroundWork.schedule()
    }

    /// Used by the background tasks: read what is stored, then take one sample at once.
    func catchUpSample(source: DeviceSampler.Source) {
        reloadFromDisk()
        sample(reloadWidgets: true, source: source)
    }

    private func startSamplingLoop() {
        guard samplingLoop == nil else { return }
        samplingLoop = Task { [weak self] in
            // Once a second while the app is in the foreground.
            while Task.isCancelled == false {
                try? await Task.sleep(for: .seconds(1))
                guard Task.isCancelled == false else { break }
                self?.sample()
            }
        }
    }

    // MARK: - Tracking

    func sample(reloadWidgets: Bool = false, source: DeviceSampler.Source = .app) {
        now = Date()
        let snapshot = NetworkCounters.read(at: now)
        lastSnapshot = snapshot
        countersReadable = snapshot.relevant.isEmpty == false

        let previousSample = lastSampleAt
        let shared = DeviceSampler.shared.sample(at: now, source: source)
        let outcome = UsageEngine.sample(state: &state, sampler: shared, at: now)
        lastSampleAt = now

        if previousSample > .distantPast {
            let gap = now.timeIntervalSince(previousSample)
            if gap >= 0.4, gap <= 30 {
                liveDownloadBytesPerSecond = Double(outcome.addedReceived) / gap
                liveUploadBytesPerSecond = Double(outcome.addedSent) / gap
            } else if gap > 30 {
                liveDownloadBytesPerSecond = 0
                liveUploadBytesPerSecond = 0
            }
        }

        if outcome.crossedThresholds.isEmpty == false {
            sendLimitAlerts(outcome.crossedThresholds)
        }

        // Saved whenever the counters move, and at least every 10 seconds.
        if outcome.hasNewData || now.timeIntervalSince(lastSaveAt) > 10 {
            save()
        }

        checkLiveAlerts()
        NotificationScheduler.shared.tick(state: state,
                                          now: now,
                                          downloadBytesPerSecond: liveDownloadBytesPerSecond)

        if reloadWidgets || now.timeIntervalSince(lastWidgetPush) > 60 {
            pushWidgetSnapshot()
            lastWidgetPush = now
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func refreshNow() {
        Haptics.tap()
        sample(reloadWidgets: true)
    }

    /// Reads the saved state again. Background work writes to the same file.
    func reloadFromDisk() {
        guard let data = defaults.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(TrackerState.self, from: data) else { return }
        state = saved
    }

    // MARK: - Alerts

    /// Limit warnings come from the engine, which marks each percentage once per period.
    private func sendLimitAlerts(_ thresholds: [Int]) {
        let settings = state.notifications
        guard settings.isEnabled, settings.limitEnabled else { return }
        let currentSummary = summary
        let periodStamp = Int(currentSummary?.window.start.timeIntervalSince1970 ?? 0)
        for threshold in thresholds {
            // Quiet hours silence everything except the cap itself.
            if settings.isQuiet(now), threshold < 100 { continue }
            let text = NotificationText.limit(percent: threshold, summary: currentSummary)
            NotificationScheduler.shared.deliverLive(id: "\(NotificationScheduler.shared.prefix)limit.\(threshold).\(periodStamp)",
                                                     title: text.0,
                                                     body: text.1,
                                                     urgent: threshold >= 90)
        }
    }

    /// The two alerts that follow the forecast rather than a clock.
    private func checkLiveAlerts() {
        guard state.notifications.isEnabled,
              let plan = state.plan,
              let currentSummary = summary else { return }
        var settings = state.notifications
        guard settings.isQuiet(now) == false else { return }

        let periodStamp = Int(currentSummary.window.start.timeIntervalSince1970)

        if settings.overageEnabled,
           let cap = plan.capBytes,
           let hit = currentSummary.capHitDate,
           hit < currentSummary.window.end,
           currentSummary.mobileBytes < cap {
            let id = "overage.\(periodStamp)"
            if settings.hasFired(id) == false {
                let over = currentSummary.projectedMobileBytes > cap
                    ? currentSummary.projectedMobileBytes - cap
                    : 0
                let text = NotificationText.overage(hitDate: hit, overBytes: over, capBytes: cap)
                NotificationScheduler.shared.deliverLive(id: "\(NotificationScheduler.shared.prefix)\(id)",
                                                         title: text.0,
                                                         body: text.1,
                                                         urgent: true)
                settings.markFired(id, at: now)
                state.notifications = settings
                save()
            }
        }

        if settings.lowDailyEnabled,
           let safe = currentSummary.safeDailyBytes,
           (currentSummary.remainingBytes ?? 0) > 0 {
            let limit = UInt64(settings.lowDailyMegabytes * 1_000_000)
            let id = "lowdaily.\(periodStamp)"
            if safe < limit, settings.hasFired(id) == false {
                let text = NotificationText.lowDaily(safeBytes: safe, daysLeft: currentSummary.daysLeft)
                NotificationScheduler.shared.deliverLive(id: "\(NotificationScheduler.shared.prefix)\(id)",
                                                         title: text.0,
                                                         body: text.1,
                                                         urgent: true)
                settings.markFired(id, at: now)
                state.notifications = settings
                save()
            }
        }

        // Unusual use: today runs well above the usual pace by this hour. Once a day.
        let dayStamp = dayStamp(now)
        if settings.unusualEnabled {
            let patterns = UsagePatterns.analyze(state: state,
                                                 now: now,
                                                 unusualFactor: settings.unusualFactor)
            if patterns.today.isUnusual,
               let usual = patterns.today.usualByNowBytes,
               let level = patterns.today.unusualLevel {
                let id = "unusual.\(dayStamp).\(Int(level * 10))"
                if settings.hasFired(id) == false {
                    let text = NotificationText.unusual(todayBytes: patterns.today.todayBytes,
                                                        usualBytes: usual,
                                                        factor: level)
                    NotificationScheduler.shared.deliverLive(id: "\(NotificationScheduler.shared.prefix)\(id)",
                                                             title: text.0,
                                                             body: text.1,
                                                             urgent: true)
                    settings.markFired(id, at: now)
                    state.notifications = settings
                    save()
                }
            }
        }

        // Daily mobile budget: a soft reminder when today's mobile use reaches the mark.
        if settings.dailyBudgetEnabled {
            let limit = UInt64(settings.dailyBudgetMegabytes * 1_000_000)
            let id = "dailybudget.\(dayStamp)"
            if currentSummary.todayMobileBytes >= limit, settings.hasFired(id) == false {
                let text = NotificationText.dailyBudget(todayMobile: currentSummary.todayMobileBytes,
                                                        budgetBytes: limit)
                NotificationScheduler.shared.deliverLive(id: "\(NotificationScheduler.shared.prefix)\(id)",
                                                         title: text.0,
                                                         body: text.1,
                                                         urgent: false)
                settings.markFired(id, at: now)
                state.notifications = settings
                save()
            }
        }
    }

    private func dayStamp(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: - Setup and settings

    func completeOnboarding() {
        state.isOnboardingComplete = true
        save()
    }

    func setAppearance(_ mode: Appearance) {
        state.appearance = mode
        save()
    }

    func setAIEnabled(_ enabled: Bool) {
        state.aiEnabled = enabled
        save()
    }

    func savePlan(_ plan: Plan, carrierUsageBytes: UInt64? = nil) {
        let window = PeriodCalculator.window(for: plan, at: Date())
        state.plan = plan

        if var current = state.current {
            current.start = window.start
            current.end = window.end
            current.dayUsage.removeAll { $0.date < window.start }
            state.current = current
        } else {
            state.current = UsagePeriod(start: window.start, end: window.end)
        }

        // The counters at this moment become the baseline, so nothing counted before is repeated.
        DeviceSampler.shared.rebase(at: Date())
        if let carrierUsageBytes {
            setAnchor(carrierBytes: carrierUsageBytes, at: Date())
        }
        now = Date()
        save()
        pushWidgetSnapshot()
        rescheduleNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setTracking(_ enabled: Bool) {
        state.isTrackingEnabled = enabled
        if enabled {
            DeviceSampler.shared.rebase(at: Date())
            sample()
        } else {
            DeviceSampler.shared.rebase(at: Date())
            state.lastReadings = nil
            state.lastReadAt = nil
        }
        save()
        pushWidgetSnapshot()
    }

    func setNotifications(_ settings: NotificationSettings) {
        state.notifications = settings.normalized
        save()
        rescheduleNotifications()
    }

    @discardableResult
    func requestNotifications() async -> Bool {
        let granted = await NotificationScheduler.shared.requestAuthorization()
        await refreshNotifications()
        return granted
    }

    func refreshNotifications() async {
        await NotificationScheduler.shared.reschedule(state: state, now: Date(), force: true)
    }

    func sendTestNotification() {
        Task {
            if NotificationScheduler.shared.isAllowed == false {
                _ = await requestNotifications()
            }
            NotificationScheduler.shared.deliverTest(state: state)
        }
    }

    /// The honest correction: the carrier figure is kept beside the counted one, not on top of it.
    func setAnchor(carrierBytes: UInt64, at date: Date) {
        let counted = state.current?.mobileBytes ?? 0
        state.anchor = UsageAnchor(date: date, carrierBytes: carrierBytes, appBytes: counted)
        now = Date()
        save()
        pushWidgetSnapshot()
        rescheduleNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func clearAnchor() {
        state.anchor = nil
        now = Date()
        save()
        pushWidgetSnapshot()
        rescheduleNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func resetPeriod() {
        UsageEngine.reset(state: &state, at: Date())
        DeviceSampler.shared.rebase(at: Date())
        state.anchor = nil
        now = Date()
        save()
        pushWidgetSnapshot()
        rescheduleNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func clearAllData() {
        state = TrackerState(appearance: state.appearance,
                             isOnboardingComplete: state.isOnboardingComplete,
                             installedAt: state.installedAt,
                             aiEnabled: state.aiEnabled)
        save()
        BriefService.clearCaches()
        WidgetSnapshot().save()
        DeviceSampler.shared.rebase(at: Date())
        WidgetCenter.shared.reloadAllTimelines()
        NotificationScheduler.shared.cancelAll()
    }

    private func rescheduleNotifications(force: Bool = true) {
        Task { await NotificationScheduler.shared.reschedule(state: state, now: Date(), force: force) }
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: storageKey)
        lastSaveAt = Date()
    }

    private func pushWidgetSnapshot() {
        guard let summary else {
            WidgetSnapshot().save()
            return
        }
        let pattern = UsagePatterns.analyze(state: state, now: now)
        let today = pattern.today
        let usual = today.usualFullDayBytes ?? today.usualByNowBytes
        let insight: String?
        if today.unusualLevel != nil {
            insight = "Running above your usual pace"
        } else if let usual {
            let names = Calendar.current.weekdaySymbols
            let index = Calendar.current.component(.weekday, from: now) - 1
            let dayName = names.indices.contains(index) ? names[index] : "day"
            insight = "Usual \(dayName): \(ByteText.full(usual))"
        } else {
            insight = nil
        }
        WidgetSnapshot(hasPlan: true,
                       capBytes: summary.capBytes,
                       mobileBytes: summary.mobileBytes,
                       wifiBytes: summary.wifiBytes,
                       daysLeft: summary.daysLeft,
                       periodEnd: summary.window.end,
                       dailyRateBytes: UInt64(max(0, summary.dailyRate)),
                       updatedAt: now,
                       todayBytes: today.todayBytes,
                       todayUsualBytes: usual,
                       todayPredictedBytes: today.predictedBytes,
                       insightLine: insight).save()
    }

    /// Writes the CSV next to the app's temporary files and returns it for sharing.
    func exportCSV() -> URL? {
        CSVExport.write(state: state)
    }
}
