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

/// Turns raw per-interface counters into per-period, per-day, per-minute totals.
enum UsageEngine {
    static func sample(state: inout TrackerState,
                       snapshot: CounterSnapshot,
                       at now: Date,
                       calendar: Calendar = .current) -> SampleOutcome {
        var outcome = SampleOutcome()
        let readings = snapshot.readingsByName

        state.sampleCount &+= 1
        if let last = state.lastReadAt {
            let gap = now.timeIntervalSince(last)
            // Only time the app was really open counts; long gaps are not reading time.
            if gap > 0, gap < 10, state.isTrackingEnabled {
                state.foregroundSeconds += gap
            }
        }

        guard state.isTrackingEnabled else {
            // Tracking off: move the baseline forward so paused traffic is not counted later.
            baseline(state: &state, snapshot: snapshot, at: now)
            return outcome
        }
        guard state.plan != nil else { return outcome }

        outcome.startedNewPeriod = preparePeriod(state: &state, at: now, calendar: calendar)
        if state.trackingStartedAt == nil, readings.isEmpty == false {
            state.trackingStartedAt = now
        }

        if let previous = state.lastReadings, readings.isEmpty == false, var period = state.current {
            var mobileReceived: UInt64 = 0
            var mobileSent: UInt64 = 0
            var wifiReceived: UInt64 = 0
            var wifiSent: UInt64 = 0

            // Each interface is compared on its own, so one resetting bearer can not
            // swallow the increase of another one. Received and sent are compared apart.
            for reading in readings.values {
                let before = previous[reading.name]
                let received = counterDelta(current: reading.received, previous: before?.received)
                let sent = counterDelta(current: reading.sent, previous: before?.sent)
                guard received > 0 || sent > 0 else { continue }
                if reading.isCellular {
                    mobileReceived &+= received
                    mobileSent &+= sent
                } else if reading.isWifi {
                    wifiReceived &+= received
                    wifiSent &+= sent
                }
            }

            let addedMobile = mobileReceived &+ mobileSent
            let addedWifi = wifiReceived &+ wifiSent
            let previousReadAt = state.lastReadAt

            if addedMobile > 0 || addedWifi > 0 {
                let from = min(previousReadAt ?? now, now)
                // A gap since the last sample is spread over the days it covers, so closing the
                // app for a week does not put a week of data on today's bar.
                spread(mobileReceived, mobileSent,
                       from: from, to: now, mobile: true, period: &period, calendar: calendar)
                spread(wifiReceived, wifiSent,
                       from: from, to: now, mobile: false, period: &period, calendar: calendar)
                period.dayUsage.sort { $0.date < $1.date }
                state.current = period

                outcome.addedMobile = addedMobile
                outcome.addedWifi = addedWifi
                outcome.addedReceived = mobileReceived &+ wifiReceived
                outcome.addedSent = mobileSent &+ wifiSent

                state.lifetimeMobile &+= addedMobile
                state.lifetimeWifi &+= addedWifi
                state.lifetimeReceived &+= outcome.addedReceived
                state.lifetimeSent &+= outcome.addedSent

                recordSamples(state: &state,
                              mobile: addedMobile,
                              wifi: addedWifi,
                              at: now,
                              calendar: calendar)
                recordPeak(state: &state,
                           bytes: outcome.addedReceived &+ outcome.addedSent,
                           since: previousReadAt,
                           at: now,
                           calendar: calendar)
            }
        }

        baseline(state: &state, snapshot: snapshot, at: now)
        outcome.crossedThresholds = recordThresholds(state: &state)
        return outcome
    }

    /// Remembers the raw counters without adding anything to a period.
    static func baseline(state: inout TrackerState, snapshot: CounterSnapshot, at now: Date) {
        state.lastReadings = snapshot.readingsByName
        state.lastReadAt = now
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

    /// Manual reset: keep the window, clear the totals, and re-baseline the counters.
    static func reset(state: inout TrackerState,
                      snapshot: CounterSnapshot,
                      at now: Date,
                      calendar: Calendar = .current) {
        guard let current = state.current else { return }
        state.current = UsagePeriod(start: current.start, end: current.end)
        baseline(state: &state, snapshot: snapshot, at: now)
    }

    /// Overwrites the mobile total, for the one-time correction against the carrier.
    static func correctMobileTotal(state: inout TrackerState,
                                   to bytes: UInt64,
                                   at now: Date,
                                   calendar: Calendar = .current) {
        guard var period = state.current, period.mobileBytes != bytes else { return }
        let difference = Int64(clamping: bytes) - Int64(clamping: period.mobileBytes)
        period.mobileBytes = bytes

        if difference > 0 {
            adjustDay(&period, date: now, delta: difference, calendar: calendar)
        } else {
            var remaining = -difference
            for index in period.dayUsage.indices.sorted(by: { period.dayUsage[$0].date > period.dayUsage[$1].date }) {
                if remaining <= 0 { break }
                let available = Int64(clamping: period.dayUsage[index].mobileBytes)
                let take = min(available, remaining)
                if take > 0 {
                    period.dayUsage[index].mobileBytes -= UInt64(take)
                    remaining -= take
                }
            }
            period.dayUsage.removeAll { $0.mobileBytes == 0 && $0.wifiBytes == 0 }
        }

        // Thresholds the corrected total already passed stay marked, so alerts do not fire twice.
        if let cap = state.plan?.capBytes, cap > 0 {
            let percent = Double(bytes) / Double(cap) * 100
            period.alertedThresholds = period.alertedThresholds.filter { Double($0) <= percent }
        }
        state.current = period
    }

    // MARK: - Internals

    /// A counter that drops restarted (reboot or interface reset). Add only the new value,
    /// never a negative delta.
    private static func counterDelta(current: UInt64, previous: UInt64?) -> UInt64 {
        guard let previous else { return 0 }   // First read of an interface is a baseline.
        return current >= previous ? current - previous : current
    }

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
        let cutoff = now.addingTimeInterval(-14 * 86_400)
        if state.hours.contains(where: { $0.hour < cutoff }) {
            state.hours.removeAll { $0.hour < cutoff }
        }
        if state.minutes.count > 3_200 {
            state.minutes.removeFirst(state.minutes.count - 3_200)
        }
        if state.hours.count > 400 {
            state.hours.removeFirst(state.hours.count - 400)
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

    private static func adjustDay(_ period: inout UsagePeriod, date: Date, delta: Int64, calendar: Calendar) {
        let target = calendar.startOfDay(for: date)
        if let index = period.dayUsage.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: target) }) {
            let updated = max(0, Int64(clamping: period.dayUsage[index].mobileBytes) + delta)
            period.dayUsage[index].mobileBytes = UInt64(updated)
        } else if delta > 0 {
            period.dayUsage.append(DayUsage(date: target, mobileBytes: UInt64(delta)))
        }
        period.dayUsage.sort { $0.date < $1.date }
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
