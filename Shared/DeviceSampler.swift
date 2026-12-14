import Darwin
import Foundation
import Network

/// One raw reading of one interface.
struct SamplerInterface: Codable, Sendable, Equatable {
    var name: String
    var received: UInt64
    var sent: UInt64
    var isCellular: Bool
    var isWifi: Bool
    var lastSeen: Date

    var total: UInt64 { received &+ sent }
}

/// One counter reset: the interface name and the moment it was seen.
struct CounterResetEvent: Codable, Sendable, Identifiable, Equatable {
    var id: Date { time }
    var name: String
    var time: Date
}

/// One accepted sample: what the counters added since the previous accepted one.
struct SamplerSample: Sendable {
    var at: Date
    var previous: Date
    var accepted: Bool
    var mobileReceived: UInt64 = 0
    var mobileSent: UInt64 = 0
    var wifiReceived: UInt64 = 0
    var wifiSent: UInt64 = 0
    var resets: [CounterResetEvent] = []
    var interfacesSeen: [String] = []
    var activeInterface: String?
    var isCellularActive: Bool = false

    var mobileBytes: UInt64 { mobileReceived &+ mobileSent }
    var wifiBytes: UInt64 { wifiReceived &+ wifiSent }
    var hasNewData: Bool { mobileBytes > 0 || wifiBytes > 0 }
    var gap: TimeInterval { accepted ? at.timeIntervalSince(previous) : 0 }
}

/// The numbers the accuracy block shows.
struct SamplerReport: Sendable {
    var samplesToday: Int = 0
    var longestGapToday: Double = 0
    var resetsToday: Int = 0
    var resetsTotal: Int = 0
    var missingToday: Int = 0
    var lastAcceptedAt: Date = .distantPast
    var lastWidgetSampleAt: Date?
    var lastBackgroundSampleAt: Date?
    var activeInterfaces: Int = 0
}

private struct SamplerStore: Codable, Sendable {
    var interfaces: [String: SamplerInterface] = [:]
    var lastAcceptedAt: Date = .distantPast
    var day: Date = .distantPast
    var samplesToday: Int = 0
    var resetsToday: Int = 0
    var resetsTotal: Int = 0
    var missingToday: Int = 0
    var longestGapToday: Double = 0
    var lastWidgetSampleAt: Date?
    var lastBackgroundSampleAt: Date?
    var resets: [CounterResetEvent] = []
}

/// The one sampler. The app, the widget and the background tasks all call this, and every
/// sample is written to the shared App Group store under one lock.
final class DeviceSampler: @unchecked Sendable {
    static let shared = DeviceSampler()

    /// Which caller took the sample. Only the widget and the background tasks record it.
    enum Source: String, Sendable {
        case app
        case widget
        case background
        case processing
    }

    private let lock = NSLock()
    private let defaults = WidgetSnapshot.sharedDefaults
    private let storageKey = "glassdata.sampler.v1"
    private let monitor = NWPathMonitor()
    private var activeInterface: String?
    private var cellularActive = false

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let cellular = path.usesInterfaceType(.cellular)
            let wifi = path.usesInterfaceType(.wifi)
            self.lock.lock()
            self.cellularActive = cellular
            self.activeInterface = cellular ? "cellular" : (wifi ? "wifi" : nil)
            self.lock.unlock()
        }
        monitor.start(queue: DispatchQueue(label: "com.tyty97299.glassdata.path"))
    }

    // MARK: - Sampling

    /// Reads the counters and credits what changed since the last accepted sample.
    func sample(at now: Date, source: Source) -> SamplerSample {
        lock.lock()
        defer { lock.unlock() }

        var store = load()
        rollDay(&store, at: now)
        switch source {
        case .widget: store.lastWidgetSampleAt = now
        case .background, .processing: store.lastBackgroundSampleAt = now
        case .app: break
        }

        let readings = Self.readInterfaces(at: now)
        var sample = SamplerSample(at: now,
                                   previous: store.lastAcceptedAt,
                                   accepted: false,
                                   activeInterface: activeInterface,
                                   isCellularActive: cellularActive)

        // A sample older than the stored one is refused, so two callers can never count
        // the same traffic twice.
        guard now > store.lastAcceptedAt else {
            save(store)
            return sample
        }
        sample.accepted = true

        if store.lastAcceptedAt != .distantPast {
            let gap = now.timeIntervalSince(store.lastAcceptedAt)
            if gap > 30 * 60 { store.missingToday += 1 }
            store.longestGapToday = max(store.longestGapToday, gap)
        }

        var seen = Set<String>()
        for reading in readings {
            seen.insert(reading.name)
            sample.interfacesSeen.append(reading.name)
            if let before = store.interfaces[reading.name] {
                let received = added(current: reading.received,
                                     previous: before.received,
                                     name: reading.name,
                                     at: now,
                                     store: &store,
                                     sample: &sample)
                let sent = added(current: reading.sent,
                                 previous: before.sent,
                                 name: reading.name,
                                 at: now,
                                 store: &store,
                                 sample: &sample)
                if reading.isCellular {
                    sample.mobileReceived &+= received
                    sample.mobileSent &+= sent
                } else if reading.isWifi {
                    sample.wifiReceived &+= received
                    sample.wifiSent &+= sent
                }
            }
            store.interfaces[reading.name] = reading
        }

        // An interface that is gone is forgotten, so its next appearance starts from a clean
        // baseline. The moment it was last seen stays in its saved reading and in the reset log.
        let gone = store.interfaces.keys.filter { seen.contains($0) == false }
        for name in gone {
            store.interfaces.removeValue(forKey: name)
        }

        store.samplesToday += 1
        store.resetsToday += sample.resets.count
        store.resetsTotal += sample.resets.count
        store.lastAcceptedAt = now
        if store.resets.count > 60 {
            store.resets.removeFirst(store.resets.count - 60)
        }
        save(store)
        return sample
    }

    /// Moves the baseline forward without counting anything. Used when the plan changes,
    /// when the owner resets the period and when counting is paused.
    func rebase(at now: Date) {
        lock.lock()
        defer { lock.unlock() }
        var store = load()
        var fresh: [String: SamplerInterface] = [:]
        for reading in Self.readInterfaces(at: now) {
            fresh[reading.name] = reading
        }
        store.interfaces = fresh
        store.lastAcceptedAt = now
        save(store)
    }

    func report(at now: Date) -> SamplerReport {
        lock.lock()
        defer { lock.unlock() }
        var store = load()
        rollDay(&store, at: now)
        return SamplerReport(samplesToday: store.samplesToday,
                             longestGapToday: store.longestGapToday,
                             resetsToday: store.resetsToday,
                             resetsTotal: store.resetsTotal,
                             missingToday: store.missingToday,
                             lastAcceptedAt: store.lastAcceptedAt,
                             lastWidgetSampleAt: store.lastWidgetSampleAt,
                             lastBackgroundSampleAt: store.lastBackgroundSampleAt,
                             activeInterfaces: store.interfaces.count)
    }

    // MARK: - Internals

    /// A counter that drops restarted. Add the new value only, and keep the moment.
    private func added(current: UInt64,
                       previous: UInt64,
                       name: String,
                       at now: Date,
                       store: inout SamplerStore,
                       sample: inout SamplerSample) -> UInt64 {
        if current >= previous { return current - previous }
        let event = CounterResetEvent(name: name, time: now)
        store.resets.append(event)
        sample.resets.append(event)
        return current
    }

    private func rollDay(_ store: inout SamplerStore, at now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        guard calendar.isDate(store.day, inSameDayAs: today) == false else { return }
        store.day = today
        store.samplesToday = 0
        store.resetsToday = 0
        store.missingToday = 0
        store.longestGapToday = 0
    }

    private func load() -> SamplerStore {
        guard let data = defaults.data(forKey: storageKey),
              let store = try? JSONDecoder().decode(SamplerStore.self, from: data) else {
            return SamplerStore()
        }
        return store
    }

    private func save(_ store: SamplerStore) {
        guard let data = try? JSONEncoder().encode(store) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func readInterfaces(at now: Date) -> [SamplerInterface] {
        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let first = addressList else { return [] }
        defer { freeifaddrs(first) }

        var byName: [String: SamplerInterface] = [:]
        var node: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = node {
            let pointer = entry.pointee
            node = pointer.ifa_next

            guard let address = pointer.ifa_addr,
                  Int32(address.pointee.sa_family) == AF_LINK,
                  let data = pointer.ifa_data else { continue }

            let info = data.assumingMemoryBound(to: if_data.self).pointee
            let name = String(cString: pointer.ifa_name)
            let cellular = name.hasPrefix("pdp_ip")
            let wifi = name == "en0" || name == "en1"
            guard cellular || wifi else { continue }

            let reading = SamplerInterface(name: name,
                                           received: UInt64(truncatingIfNeeded: info.ifi_ibytes),
                                           sent: UInt64(truncatingIfNeeded: info.ifi_obytes),
                                           isCellular: cellular,
                                           isWifi: wifi,
                                           lastSeen: now)
            if let existing = byName[name], (existing.received &+ existing.sent) > (reading.received &+ reading.sent) {
                continue
            }
            byName[name] = reading
        }
        return byName.values.sorted { $0.name < $1.name }
    }
}
