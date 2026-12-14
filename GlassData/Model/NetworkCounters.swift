import Darwin
import Foundation
import os

/// One network interface and the bytes it has carried since the device booted.
struct InterfaceReading: Codable, Identifiable, Equatable, Sendable {
    var id: String { name }
    var name: String
    var received: UInt64
    var sent: UInt64
    var source: CounterSource

    var total: UInt64 { received &+ sent }

    /// iOS can hand the data traffic to another Wi-Fi interface, so both are summed.
    var isWifi: Bool { name == "en0" || name == "en1" }

    /// The data bearer is not always pdp_ip0. Sum the whole family.
    var isCellular: Bool { name.hasPrefix("pdp_ip") }

    var matters: Bool { isWifi || isCellular }
}

enum CounterSource: String, Codable, Sendable {
    case getifaddrs
    case sysctl
}

/// One read of every AF_LINK interface, plus which API produced it.
struct CounterSnapshot: Equatable, Sendable {
    var interfaces: [InterfaceReading] = []
    var source: CounterSource = .getifaddrs
    var readAt: Date = .distantPast

    var relevant: [InterfaceReading] { interfaces.filter(\.matters) }

    var wifiBytes: UInt64 {
        relevant.filter(\.isWifi).reduce(0) { $0 &+ $1.total }
    }

    var cellularBytes: UInt64 {
        relevant.filter(\.isCellular).reduce(0) { $0 &+ $1.total }
    }

    var readingsByName: [String: InterfaceReading] {
        Dictionary(interfaces.map { ($0.name, $0) }, uniquingKeysWith: { first, second in
            first.total >= second.total ? first : second
        })
    }
}

enum NetworkCounters {
    private static let logger = Logger(subsystem: "com.tyty97299.glassdata", category: "counters")

    /// `getifaddrs` is the sandbox-safe source on iOS. `sysctl` stays as a second attempt,
    /// because the routing-table call is refused on some builds.
    static func read(at date: Date = Date()) -> CounterSnapshot {
        let viaGetifaddrs = readWithGetifaddrs(at: date)
        guard viaGetifaddrs.interfaces.isEmpty else {
            logger.debug("getifaddrs found \(viaGetifaddrs.interfaces.count) interfaces")
            return viaGetifaddrs
        }

        let viaSysctl = readWithSysctl(at: date)
        logger.notice("getifaddrs found no interfaces; sysctl found \(viaSysctl.interfaces.count)")
        return viaSysctl
    }

    // MARK: - getifaddrs

    private static func readWithGetifaddrs(at date: Date) -> CounterSnapshot {
        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let first = addressList else {
            return CounterSnapshot(interfaces: [], source: .getifaddrs, readAt: date)
        }
        defer { freeifaddrs(first) }

        var byName: [String: InterfaceReading] = [:]
        var node: UnsafeMutablePointer<ifaddrs>? = first
        while let entry = node {
            let pointer = entry.pointee
            node = pointer.ifa_next

            guard let address = pointer.ifa_addr,
                  Int32(address.pointee.sa_family) == AF_LINK,
                  let data = pointer.ifa_data else { continue }

            let info = data.assumingMemoryBound(to: if_data.self).pointee
            let name = String(cString: pointer.ifa_name)
            let reading = InterfaceReading(name: name,
                                           received: UInt64(truncatingIfNeeded: info.ifi_ibytes),
                                           sent: UInt64(truncatingIfNeeded: info.ifi_obytes),
                                           source: .getifaddrs)

            // One interface can be listed more than once. Keep the highest count.
            if let existing = byName[name], existing.total > reading.total { continue }
            byName[name] = reading
        }

        return CounterSnapshot(interfaces: byName.values.sorted { $0.name < $1.name },
                               source: .getifaddrs,
                               readAt: date)
    }

    // MARK: - sysctl fallback

    /// `RTM_IFINFO2` is a C macro, so Swift does not import it. Its value is 0x12.
    private static let routeMessageInterfaceInfo2: Int32 = 0x12

    private static func readWithSysctl(at date: Date) -> CounterSnapshot {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else {
            return CounterSnapshot(interfaces: [], source: .sysctl, readAt: date)
        }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, u_int(mib.count), &buffer, &length, nil, 0) == 0 else {
            return CounterSnapshot(interfaces: [], source: .sysctl, readAt: date)
        }

        var byName: [String: InterfaceReading] = [:]
        buffer.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = base.advanced(by: offset).assumingMemoryBound(to: if_msghdr.self).pointee
                let recordLength = Int(header.ifm_msglen)
                guard recordLength > 0 else { break }

                if Int32(header.ifm_type) == routeMessageInterfaceInfo2 {
                    let record = base.advanced(by: offset).assumingMemoryBound(to: if_msghdr2.self).pointee
                    let name = interfaceName(base: base, offset: offset)
                    if name.isEmpty == false {
                        let reading = InterfaceReading(name: name,
                                                       received: UInt64(record.ifm_data.ifi_ibytes),
                                                       sent: UInt64(record.ifm_data.ifi_obytes),
                                                       source: .sysctl)
                        if let existing = byName[name] {
                            if reading.total > existing.total { byName[name] = reading }
                        } else {
                            byName[name] = reading
                        }
                    }
                }
                offset += recordLength
            }
        }

        return CounterSnapshot(interfaces: byName.values.sorted { $0.name < $1.name },
                               source: .sysctl,
                               readAt: date)
    }

    /// The interface name lives in the sockaddr_dl that follows the if_msghdr2 record.
    private static func interfaceName(base: UnsafeRawPointer, offset: Int) -> String {
        let socketAddress = base
            .advanced(by: offset + MemoryLayout<if_msghdr2>.stride)
            .assumingMemoryBound(to: sockaddr_dl.self)
            .pointee
        let nameLength = min(Int(socketAddress.sdl_nlen), MemoryLayout.size(ofValue: socketAddress.sdl_data))
        guard nameLength > 0 else { return "" }
        var data = socketAddress.sdl_data
        return withUnsafeBytes(of: &data) { bytes in
            String(decoding: bytes.prefix(nameLength), as: UTF8.self)
        }
    }
}
