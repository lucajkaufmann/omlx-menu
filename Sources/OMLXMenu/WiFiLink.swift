import CoreWLAN

/// Link quality of the Wi-Fi interface. SSID is deliberately not read, it would require the location permission.
struct WiFiLink: Sendable {
    let transmitRateMbps: Int
    let signalDBm: Int
    let standard: String

    var quality: String {
        if signalDBm >= -55 { return "Excellent" }
        if signalDBm >= -67 { return "Good" }
        return signalDBm >= -75 ? "Fair" : "Weak"
    }

    static func current() -> WiFiLink? {
        guard let interface = CWWiFiClient.shared().interface(), interface.powerOn(), interface.transmitRate() > 0 else { return nil }
        return WiFiLink(
            transmitRateMbps: Int(interface.transmitRate().rounded()),
            signalDBm: interface.rssiValue(),
            standard: standardName(interface.activePHYMode())
        )
    }

    private static func standardName(_ mode: CWPHYMode) -> String {
        switch mode {
        case .mode11a: return "Wi-Fi 2 (802.11a)"
        case .mode11b: return "Wi-Fi 1 (802.11b)"
        case .mode11g: return "Wi-Fi 3 (802.11g)"
        case .mode11n: return "Wi-Fi 4 (802.11n)"
        case .mode11ac: return "Wi-Fi 5 (802.11ac)"
        case .mode11ax: return "Wi-Fi 6 (802.11ax)"
        case .mode11be: return "Wi-Fi 7 (802.11be)"
        default: return "Unknown"
        }
    }
}
