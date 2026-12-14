import Foundation

/// Byte formatting shared by the app and the widget so both show the same text.
/// A value never rounds down to `0 MB`: below one megabyte it is shown in KB.
enum ByteText {
    static let kilobyte = 1_000.0
    static let megabyte = 1_000_000.0
    static let gigabyte = 1_000_000_000.0

    /// Narrow no-break space, so the number and the unit never split across lines.
    static let gap = "\u{202F}"

    /// Splits a byte count into a value and its unit: `"742"`, `"KB"` / `"184.3"`, `"MB"` / `"2.41"`, `"GB"`.
    static func split(_ bytes: UInt64) -> (value: String, unit: String) {
        let value = Double(bytes)
        if value < megabyte {
            // Nearest KB, and never zero for a real value.
            let kb = max(bytes == 0 ? 0 : 1, UInt64((value / kilobyte).rounded()))
            return (plainNumber(Double(kb), places: 0), "KB")
        }
        if value < gigabyte {
            return (plainNumber(value / megabyte, places: 1), "MB")
        }
        return (plainNumber(value / gigabyte, places: 2), "GB")
    }

    static func full(_ bytes: UInt64) -> String {
        let parts = split(bytes)
        return parts.value + gap + parts.unit
    }

    /// A transfer rate: `"36 KB/s"` when small, `"4.2 MB/s"` when large.
    static func speed(_ bytesPerSecond: Double) -> String {
        let value = max(0, bytesPerSecond)
        if value < megabyte {
            return plainNumber(value / kilobyte, places: 0) + gap + "KB/s"
        }
        return plainNumber(value / megabyte, places: 1) + gap + "MB/s"
    }

    /// The exact count with thousands separators, for the raw diagnostics rows.
    static func raw(_ bytes: UInt64) -> String {
        bytes.formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US_POSIX")))
    }

    static func decimal(_ value: Double, places: Int) -> String {
        plainNumber(value, places: places)
    }

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }

    /// A duration such as `"2 h 14 min"`.
    static func duration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours) h \(minutes) min"
        }
        if minutes > 0 {
            return "\(minutes) min"
        }
        return "\(total) s"
    }

    /// Always a plain decimal point, so every screen reads the same.
    private static func plainNumber(_ value: Double, places: Int) -> String {
        value.formatted(.number
            .precision(.fractionLength(places))
            .grouping(.never)
            .locale(Locale(identifier: "en_US_POSIX")))
    }
}
