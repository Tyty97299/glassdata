import Darwin

/// Byte totals read from the kernel's per-interface counters.
struct InterfaceCounters: Equatable, Sendable {
    var wifiBytes: UInt64 = 0
    var cellularBytes: UInt64 = 0

    var isEmpty: Bool { wifiBytes == 0 && cellularBytes == 0 }
}

enum NetworkCounters {
    /// `RTM_IFINFO2` is a C macro, so Swift does not import it. Its value is 0x12.
    private static let routeMessageInterfaceInfo2: Int32 = 0x12

    /// Reads the AF_LINK interface records (NET_RT_IFLIST2) and sums bytes in and out.
    /// `en0` is Wi-Fi; `pdp_ip*` are the cellular bearers (a phone can have more than one).
    static func read() -> InterfaceCounters {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else {
            return InterfaceCounters()
        }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, u_int(mib.count), &buffer, &length, nil, 0) == 0 else {
            return InterfaceCounters()
        }
        return parse(buffer, length: length)
    }

    static func parse(_ buffer: [UInt8], length: Int) -> InterfaceCounters {
        var counters = InterfaceCounters()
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
                    // Swift exposes the if_data64 block as ifm_data, not the flat ifm_ibytes fields.
                    let bytes = record.ifm_data.ifi_ibytes &+ record.ifm_data.ifi_obytes
                    if name == "en0" {
                        counters.wifiBytes = bytes
                    } else if name.hasPrefix("pdp_ip") {
                        counters.cellularBytes &+= bytes
                    }
                }
                offset += recordLength
            }
        }
        return counters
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
