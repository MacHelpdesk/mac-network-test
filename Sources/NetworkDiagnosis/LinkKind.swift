/// What kind of link an interface is. The caller reads the hardware facts; this only decides.
public enum LinkKind: Equatable, Sendable {
    case wiFi, wired
    /// Usually a VPN. It runs over one of the other links.
    case tunnel
    case other

    public init(interface: String, isWiFi: Bool, isEthernet: Bool) {
        if isWiFi {
            self = .wiFi
        } else if ["utun", "ipsec", "ppp"].contains(where: interface.hasPrefix) {
            self = .tunnel
        } else {
            self = isEthernet ? .wired : .other
        }
    }
}

public enum WiredLink {
    /// "1000 Mbps full duplex" from what macOS calls the active media, such as `1000baseT` with
    /// `full-duplex`. nil when the media type names no speed.
    public static func describe(mediaSubtype: String, options: [String]) -> String? {
        guard let match = mediaSubtype.firstMatch(of: #/^(\d+(?:\.\d+)?)(G?)Base/#.ignoresCase()),
              let number = Double(match.1)
        else { return nil }
        let speed = "\(Int((match.2.isEmpty ? number : number * 1000).rounded())) Mbps"
        if options.contains("full-duplex") { return speed + " full duplex" }
        if options.contains("half-duplex") { return speed + " half duplex" }
        return speed
    }
}
