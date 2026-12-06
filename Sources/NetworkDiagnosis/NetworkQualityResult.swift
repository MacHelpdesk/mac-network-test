import Foundation

public struct NetworkQualityResult: Equatable, Sendable {
    public let downMbps: Double
    public let upMbps: Double
    /// `base_rtt`: idle latency of the run, in milliseconds.
    public let idleLatencyMs: Double?
    /// `responsiveness`: round trips completed per minute under load (RPM).
    public let responsivenessRPM: Double?
    /// `interface_name`: the interface the test ran over; `utun…` means a VPN tunnel.
    public let interfaceName: String?

    public init(
        downMbps: Double,
        upMbps: Double,
        idleLatencyMs: Double? = nil,
        responsivenessRPM: Double? = nil,
        interfaceName: String? = nil
    ) {
        self.downMbps = downMbps
        self.upMbps = upMbps
        self.idleLatencyMs = idleLatencyMs
        self.responsivenessRPM = responsivenessRPM
        self.interfaceName = interfaceName
    }

    /// Reads `networkQuality -c` output. `test_endpoint` names a server with a region code, so it is
    /// never read; download and upload must both be present for the output to count as a result.
    public static func parse(_ output: String) -> NetworkQualityResult? {
        guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}"), start < end,
              let raw = try? JSONDecoder().decode(Raw.self, from: Data(output[start...end].utf8))
        else { return nil }
        return NetworkQualityResult(
            downMbps: raw.downBitsPerSecond / 1e6,
            upMbps: raw.upBitsPerSecond / 1e6,
            idleLatencyMs: raw.baseRTT,
            responsivenessRPM: raw.responsiveness,
            interfaceName: raw.interfaceName
        )
    }

    private struct Raw: Decodable {
        let downBitsPerSecond: Double
        let upBitsPerSecond: Double
        let baseRTT: Double?
        let responsiveness: Double?
        let interfaceName: String?

        enum CodingKeys: String, CodingKey {
            case downBitsPerSecond = "dl_throughput"
            case upBitsPerSecond = "ul_throughput"
            case baseRTT = "base_rtt"
            case responsiveness
            case interfaceName = "interface_name"
        }
    }
}
