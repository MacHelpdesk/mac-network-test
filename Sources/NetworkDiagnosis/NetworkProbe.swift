import Foundation

/// Runs an executable with arguments and returns what it printed. Injected so the probe can be tested
/// with canned output; the command-line tool supplies the real process runner.
public protocol CommandRunning: Sendable {
    func run(_ executable: String, _ arguments: [String]) throws -> String
}

/// One measurement of the network in use. Fields are nil when their command was skipped or its output
/// could not be read.
public struct NetworkMeasurement: Equatable, Sendable {
    public let pingLossPercent: Double?
    public let idleLatencyMs: Double?
    public let responsivenessRPM: Double?
    public let downMbps: Double?
    public let upMbps: Double?
    /// The interface `networkQuality` ran over.
    public let interfaceName: String?
    /// True when that interface is a VPN tunnel: the measurement describes the VPN path, not the Wi-Fi.
    public let throughTunnel: Bool
    /// The value the caller passed: when true, no speed test ran.
    public let metered: Bool

    public init(
        pingLossPercent: Double?,
        idleLatencyMs: Double? = nil,
        responsivenessRPM: Double? = nil,
        downMbps: Double? = nil,
        upMbps: Double? = nil,
        interfaceName: String? = nil,
        metered: Bool = false
    ) {
        self.pingLossPercent = pingLossPercent
        self.idleLatencyMs = idleLatencyMs
        self.responsivenessRPM = responsivenessRPM
        self.downMbps = downMbps
        self.upMbps = upMbps
        self.interfaceName = interfaceName
        self.throughTunnel = interfaceName?.hasPrefix("utun") ?? false
        self.metered = metered
    }
}

/// Measures the network in use the same way every time, so measurements of different networks compare.
public enum NetworkProbe {
    /// The internet host `check` pings.
    public static let internetHost = "1.1.1.1"
    public static let pingCount = 20

    /// Pings first, then — unless `metered` — runs one `networkQuality -c`, so the pings never overlap
    /// the load test. Throws only when a command cannot be launched.
    public static func measure(using runner: CommandRunning, metered: Bool) throws -> NetworkMeasurement {
        let ping = PingParser.parse(
            try runner.run("/sbin/ping", ["-c", String(pingCount), "-i", "0.2", "-q", internetHost])
        )
        guard !metered else { return NetworkMeasurement(pingLossPercent: ping?.lossPercent, metered: true) }
        let quality = NetworkQualityResult.parse(try runner.run("/usr/bin/networkQuality", ["-c"]))
        return NetworkMeasurement(
            pingLossPercent: ping?.lossPercent,
            idleLatencyMs: quality?.idleLatencyMs,
            responsivenessRPM: quality?.responsivenessRPM,
            downMbps: quality?.downMbps,
            upMbps: quality?.upMbps,
            interfaceName: quality?.interfaceName,
            metered: false
        )
    }
}
