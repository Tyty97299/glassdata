import Foundation

struct SampleOutcome: Sendable {
    var addedMobile: UInt64 = 0
    var addedWifi: UInt64 = 0
    var addedReceived: UInt64 = 0
    var addedSent: UInt64 = 0
    var crossedThresholds: [Int] = []
    var startedNewPeriod = false

    var hasNewData: Bool { addedMobile > 0 || addedWifi > 0 }
}

/// Turns the shared samples into per-period, per-day, per-minute totals.
enum UsageEngine {
    /// Credits one accepted sample from the shared sampler. The sampler owns the raw counters;
    /// this only writes the result into the period, day, minute and hour storage.
    static func sample(state: inout TrackerState,
                       sampler: SamplerSample,
                       at now: Date,
                       calendar: Calendar = .current) -> SampleOutcome {
        var outcome = SampleOutcome()

        state.sampleCount &+= 1
        if let last = state.lastReadAt {
            let gap = now.timeIntervalSince(last)
            // Only time the app was really open counts; long gaps are not reading time.
            if gap > 0, gap < 10, state.isTrackingEnabled {
                state.foregroundSeconds += gap
            }
        }
        state.lastReadAt = now

        guard state.isTrackingEnabled, state.plan != nil, sampler.accepted else { return outcome }

        outcome.startedNewPeriod = preparePeriod(state: &state, at: now, calendar: calendar)
        if state.trackingStartedAt == nil, sampler.interfacesSeen.isEmpty == false {
            state.trackingStartedAt = now
        }

        guard sampler.hasNewData, var period = state.current else {
            outcome.crossedThresholds = recordThresholds(state: &state)
            return outcome
        }

        let from = min(sampler.previous == .distantPast ? now : sampler.previous, now)
        // A gap since the last sample is spread over the days it covers, so closing the app
        // for a week does not put a week of data on today's bar.
        spread(sampler.mobileReceived, sampler.mobileSent,
               from: from, to: now, mobile: true, period: &period, calendar: calendar)
        spread(sampler.wifiReceived, sampler.wifiSent,
               from: from, to: now, mobile: false, period: &period, calendar: calendar)
        period.dayUsage.sort { $0.date < $1.date }
        state.current = period

        outcome.addedMobile = sampler.mobileBytes
        outcome.addedWifi = sampler.wifiBytes
        outcome.addedReceived = sampler.mobileReceived &+ sampler.wifiReceived
        outcome.addedSent = sampler.mobileSent &+ sampler.wifiSent

        state.lifetimeMobile &+= sampler.mobileBytes
        state.lifetimeWifi &+= sampler.wifiBytes
        state.lifetimeReceived &+= outcome.addedReceived
        state.lifetimeSent &+= outcome.addedSent

        recordSamples(state: &state,
                      mobile: sampler.mobileBytes,
                      wifi: sampler.wifiBytes,
                      at: now,
                      calendar: calendar)
        recordPeak(state: &state,
                   bytes: outcome.addedReceived &+ outcome.addedSent,
                   since: sampler.previous == .distantPast ? nil : sampler.previous,
                   at: now,
                   calendar: calendar)

        outcome.crossedThresholds = recordThresholds(state: &state)
        return outcome
    }

    /// Starts a new period when the plan window rolls over. Returns true when it did.
    @discardableResult
    static func preparePeriod(state: inout TrackerState, at now: Date, calendar: Calendar = .current) -> Bool {
        guard let plan = state.plan else { return false }
        let window = PeriodCalculator.window(for: plan, at: now, calendar: calendar)

        guard let current = state.current else {
            state.current = UsagePeriod(start: window.start, end: window.end)
            return true
        }
        if current.start == window.start {
            if current.end != window.end, var refreshed = state.current {
                refreshed.end = window.end
                state.current = refreshed
            }
            return false
        }

        archive(current, in: &state)
        state.current = UsagePeriod(start: window.start, end: window.end)
        return true
    }

    /// Manual reset: keep the window, clear the totals. The sampler is re-based by the caller.
    static func reset(state: inout TrackerState, at now: Date) {
        guard let current = state.current else { return }
        state.current = UsagePeriod(start: current.start, end: current.end)
        state.lastReadAt = now
    }

    // MARK: - Internals

    private static func archive(_ period: UsagePeriod, in state: inout TrackerState) {
        guard period.mobileBytes > 0 || period.wifiBytes > 0 else { return }
        state.history.append(period)
        if state.history.count > 24 {
            state.history.removeFirst(state.history.count - 24)
        }
    }

    /// Adds one read to the current minute and hour. Old minutes and hours are pruned here.
    private static func recordSamples(state: inout TrackerState,
                                      mobile: UInt64,
                                      wifi: UInt64,
                                      at now: Date,
                                      calendar: Calendar) {
        let minuteStart = calendar.date(from: calendar.dateComponents([.year, .month, .day, .hour, .minute],
                                                                     from: now)) ?? now
        if let index = state.minutes.firstIndex(where: { $0.minute == minuteStart }) {
            state.minutes[index].mobile &+= mobile
            state.minutes[index].wifi &+= wifi
        } else {
            state.minutes.append(MinuteSample(minute: minuteStart, mobile: mobile, wifi: wifi))
        }

        let hourStart = calendar.date(from: calendar.dateComponents([.year, .month, .day, .hour],
                                                                   from: now)) ?? now
        if let index = state.hours.firstIndex(where: { $0.hour == hourStart }) {
            state.hours[index].mobile &+= mobile
            state.hours[index].wifi &+= wifi
        } else {
            state.hours.append(HourSample(hour: hourStart, mobile: mobile, wifi: wifi))
        }

        // Keep a little more than a day, so a window that crosses midnight stays honest.
        let minuteCutoff = calendar.startOfDay(for: now).addingTimeInterval(-86_400)
        if state.minutes.contains(where: { $0.minute < minuteCutoff }) {
            state.minutes.removeAll { $0.minute < minuteCutoff }
        }
        // Keep five weeks of hours, so the pattern engine has a wider baseline.
        let cutoff = now.addingTimeInterval(-35 * 86_400)
        if state.hours.contains(where: { $0.hour < cutoff }) {
            state.hours.removeAll { $0.hour < cutoff }
        }
        if state.minutes.count > 3_200 {
            state.minutes.removeFirst(state.minutes.count - 3_200)
        }
        if state.hours.count > 1_000 {
            state.hours.removeFirst(state.hours.count - 1_000)
        }
    }

    /// The fastest rate today, in bytes per second.
    private static func recordPeak(state: inout TrackerState,
                                   bytes: UInt64,
                                   since: Date?,
                                   at now: Date,
                                   calendar: Calendar) {
        guard let since else { return }
        let seconds = now.timeIntervalSince(since)
        guard seconds > 0.2, seconds < 30 else { return }
        let rate = Double(bytes) / seconds
        let day = calendar.startOfDay(for: now)
        if let peakDay = state.peakRateDay, calendar.isDate(peakDay, inSameDayAs: day) == false {
            state.peakRateBytesPerSecond = 0
        }
        state.peakRateDay = day
        if rate > state.peakRateBytesPerSecond {
            state.peakRateBytesPerSecond = rate
        }
    }

    private static func spread(_ received: UInt64,
                               _ sent: UInt64,
                               from: Date,
                               to: Date,
                               mobile: Bool,
                               period: inout UsagePeriod,
                               calendar: Calendar) {
        guard received > 0 || sent > 0 else { return }
        let hour = calendar.component(.hour, from: to)
        let startDay = calendar.startOfDay(for: from)
        let endDay = calendar.startOfDay(for: to)

        if startDay == endDay {
            add(received, sent, on: endDay, hour: hour, mobile: mobile, period: &period, calendar: calendar)
            return
        }

        var days: [Date] = []
        var cursor = startDay
        while cursor <= endDay, days.count < 400 {
            days.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        guard days.isEmpty == false else { return }

        let count = UInt64(days.count)
        var receivedLeft = received % count
        var sentLeft = sent % count
        for day in days {
            var receivedPart = received / count
            var sentPart = sent / count
            if receivedLeft > 0 { receivedPart += 1; receivedLeft -= 1 }
            if sentLeft > 0 { sentPart += 1; sentLeft -= 1 }
            add(receivedPart, sentPart, on: day, hour: hour, mobile: mobile, period: &period, calendar: calendar)
        }
    }

    private static func add(_ received: UInt64,
                            _ sent: UInt64,
                            on day: Date,
                            hour: Int,
                            mobile: Bool,
                            period: inout UsagePeriod,
                            calendar: Calendar) {
        let bytes = received &+ sent
        guard bytes > 0 else { return }
        // Bytes from before the window opened belong to the first day.
        let periodStartDay = calendar.startOfDay(for: period.start)
        let target = max(day, periodStartDay)

        if let index = period.dayUsage.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: target) }) {
            if mobile {
                period.dayUsage[index].mobileBytes &+= bytes
            } else {
                period.dayUsage[index].wifiBytes &+= bytes
            }
        } else {
            period.dayUsage.append(DayUsage(date: target,
                                            mobileBytes: mobile ? bytes : 0,
                                            wifiBytes: mobile ? 0 : bytes))
        }

        if mobile {
            period.mobileBytes &+= bytes
            period.mobileReceived &+= received
            period.mobileSent &+= sent
            if (0..<24).contains(hour) {
                period.mobileHourBuckets[hour] &+= bytes
            }
        } else {
            period.wifiBytes &+= bytes
            period.wifiReceived &+= received
            period.wifiSent &+= sent
            if (0..<24).contains(hour) {
                period.wifiHourBuckets[hour] &+= bytes
            }
        }
    }

    private static func recordThresholds(state: inout TrackerState) -> [Int] {
        guard state.alertsEnabled,
              let cap = state.plan?.capBytes, cap > 0,
              var period = state.current else { return [] }

        let percent = Double(period.mobileBytes) / Double(cap) * 100
        var crossed: [Int] = []
        for threshold in state.alertThresholds.sorted()
        where percent >= Double(threshold) && period.alertedThresholds.contains(threshold) == false {
            period.alertedThresholds.append(threshold)
            crossed.append(threshold)
        }
        if crossed.isEmpty == false {
            state.current = period
        }
        return crossed
    }
}
