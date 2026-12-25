import Foundation

enum Format {
    static func number(_ value: Double, decimals: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(decimals)))
    }

    static func gigabytes(_ bytes: UInt64, decimals: Int = 1) -> String {
        "\(number(Double(bytes) / 1_073_741_824, decimals: decimals)) GB"
    }

    /// Network sizes use decimal units, as macOS does.
    static func bytes(_ bytes: Double) -> String {
        let kilobytes = bytes / 1_000
        if kilobytes < 1_000 { return "\(number(kilobytes, decimals: kilobytes < 10 ? 1 : 0)) KB" }
        if kilobytes < 1_000_000 { return "\(number(kilobytes / 1_000, decimals: kilobytes < 10_000 ? 1 : 0)) MB" }
        return "\(number(kilobytes / 1_000_000, decimals: 2)) GB"
    }

    static func rate(_ bytesPerSecond: Double) -> String { "\(bytes(bytesPerSecond))/s" }

    /// 6528790 -> "6.5M"
    static func short(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)))
    }
}
