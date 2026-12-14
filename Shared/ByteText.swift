import Foundation

/// Byte formatting shared by the app and the widget so both show the same text.
enum ByteText {
    private static let gigabyte = 1_000_000_000.0
    private static let megabyte = 1_000_000.0

    /// Splits a byte count into a short value and its unit, e.g. `("12.4", "GB")`.
    static func split(_ bytes: UInt64) -> (value: String, unit: String) {
        let gigabytes = Double(bytes) / gigabyte
        if gigabytes >= 1 {
            return (decimal(gigabytes, places: 1), "GB")
        }
        let megabytes = Double(bytes) / megabyte
        if megabytes >= 0.05 {
            return (decimal(megabytes, places: 0), "MB")
        }
        return ("0", "MB")
    }

    static func full(_ bytes: UInt64) -> String {
        let parts = split(bytes)
        return "\(parts.value) \(parts.unit)"
    }

    static func decimal(_ value: Double, places: Int) -> String {
        value.formatted(.number.precision(.fractionLength(places)))
    }

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}
