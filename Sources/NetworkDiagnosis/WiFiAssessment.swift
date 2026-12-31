public enum WiFiAssessment {
    /// -67 dBm is the usual design floor for voice and video over Wi-Fi.
    public static let minimumRSSI = -67
    public static let minimumSNR = 25

    public static func isStrong(rssiDBm: Int, noiseDBm: Int) -> Bool {
        rssiDBm >= minimumRSSI && rssiDBm - noiseDBm >= minimumSNR
    }

    /// One-line reading of the Wi-Fi link. Ethernet is only suggested when Wi-Fi carries the traffic.
    public static func advice(rssiDBm: Int, noiseDBm: Int, inUse: Bool) -> String {
        if isStrong(rssiDBm: rssiDBm, noiseDBm: noiseDBm) {
            return "strong signal: signal strength is not the problem"
        }
        return inUse
            ? "weak or noisy signal: move closer to the access point, or use Ethernet"
            : "weak or noisy signal; Wi-Fi is not the way measured here, so this check may not be using it "
                + "(a VPN can still run over it)"
    }
}
