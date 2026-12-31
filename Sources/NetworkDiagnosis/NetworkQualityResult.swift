import Foundation

public struct NetworkQualityResult: Equatable, Sendable {
    public let downMbps: Double
    public let upMbps: Double
    /// `base_rtt`: idle latency of the run, in milliseconds.
    public let idleLatencyMs: Double?
    /// `responsiveness`: round trips completed per minute under load (RPM).
    public let responsivenessRPM: Double?
    /// `dl_responsiveness` and `ul_responsiveness`: what `networkQuality -s` reports instead, per direction.
    public let downResponsivenessRPM: Double?
    public let upResponsivenessRPM: Double?
    /// `interface_name`: the interface the test ran over; `utun…` means a VPN tunnel.
    public let interfaceName: String?

    public init(
        downMbps: Double,
        upMbps: Double,
        idleLatencyMs: Double? = nil,
        responsivenessRPM: Double? = nil,
        downResponsivenessRPM: Double? = nil,
        upResponsivenessRPM: Double? = nil,
        interfaceName: String? = nil
    ) {
        self.downMbps = downMbps
        self.upMbps = upMbps
        self.idleLatencyMs = idleLatencyMs
        self.responsivenessRPM = responsivenessRPM
        self.downResponsivenessRPM = downResponsivenessRPM
        self.upResponsivenessRPM = upResponsivenessRPM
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
            downResponsivenessRPM: raw.downResponsiveness,
            upResponsivenessRPM: raw.upResponsiveness,
            interfaceName: raw.interfaceName
        )
    }

    /// Why `parse` found no result; nil when it did. Names only the missing field and the error code:
    /// the rest of the output can contain the test server's region.
    public static func failureReason(_ output: String) -> String? {
        guard parse(output) == nil else { return nil }
        guard output.contains(where: { !$0.isWhitespace }) else { return "networkQuality printed nothing" }
        guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}"), start < end,
              let fields = try? JSONSerialization.jsonObject(with: Data(output[start...end].utf8)) as? [String: Any]
        else { return "networkQuality printed no JSON" }
        let missing = ["dl_throughput", "ul_throughput"].filter { !(fields[$0] is NSNumber) }
        let code = (fields["error_code"] as? NSNumber).map { " (error_code \($0))" } ?? ""
        return missing.isEmpty
            ? "networkQuality used an unexpected value type" + code
            : "networkQuality gave no " + missing.joined(separator: " or ") + code
    }

    private struct Raw: Decodable {
        let downBitsPerSecond: Double
        let upBitsPerSecond: Double
        let baseRTT: Double?
        let responsiveness: Double?
        let downResponsiveness: Double?
        let upResponsiveness: Double?
        let interfaceName: String?

        enum CodingKeys: String, CodingKey {
            case downBitsPerSecond = "dl_throughput"
            case upBitsPerSecond = "ul_throughput"
            case baseRTT = "base_rtt"
            case responsiveness
            case downResponsiveness = "dl_responsiveness"
            case upResponsiveness = "ul_responsiveness"
            case interfaceName = "interface_name"
        }
    }
}
