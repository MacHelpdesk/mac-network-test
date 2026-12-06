/// One network found by a Wi-Fi scan. There is deliberately no name or BSSID: they reveal location,
/// and macOS returns them only to an app with Location Services access (issue #19 spike).
public struct ScannedNetwork: Equatable, Sendable {
    public let rssiDBm: Int
    /// 0 when the system did not report noise for this network.
    public let noiseDBm: Int
    public let channel: Int
    public let band: String

    public init(rssiDBm: Int, noiseDBm: Int, channel: Int, band: String) {
        self.rssiDBm = rssiDBm
        self.noiseDBm = noiseDBm
        self.channel = channel
        self.band = band
    }
}

/// The lines `mac-network-test scan` prints.
public enum ScanReport {
    public static let noNetworksLine = "No Wi-Fi networks were found."
    public static let namesNote =
        "Names are not shown: macOS gives network names only to an app with Location Services access."

    /// Strongest signal first, then the note about names; one line when nothing was found.
    public static func lines(_ networks: [ScannedNetwork]) -> [String] {
        guard !networks.isEmpty else { return [noNetworksLine] }
        let sorted = networks.enumerated()
            .sorted { $0.element.rssiDBm != $1.element.rssiDBm ? $0.element.rssiDBm > $1.element.rssiDBm : $0.offset < $1.offset }
            .map(\.element)
        return sorted.map(line) + [namesNote]
    }

    private static func line(_ n: ScannedNetwork) -> String {
        let noise = n.noiseDBm == 0 ? "n/a" : "\(n.noiseDBm) dBm"
        return "    \(n.rssiDBm) dBm, noise \(noise), channel \(n.channel) (\(n.band))"
    }
}
