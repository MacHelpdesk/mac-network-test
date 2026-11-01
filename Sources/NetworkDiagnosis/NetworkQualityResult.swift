import Foundation

public struct NetworkQualityResult: Equatable, Sendable {
    public let downMbps: Double
    public let upMbps: Double

    public init(downMbps: Double, upMbps: Double) {
        self.downMbps = downMbps
        self.upMbps = upMbps
    }

    /// Reads `networkQuality -c` output. Only the two throughput fields are read: `test_endpoint`
    /// names a server with a region code, so it is never used.
    public static func parse(_ output: String) -> NetworkQualityResult? {
        guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}"), start < end,
              let raw = try? JSONDecoder().decode(Raw.self, from: Data(output[start...end].utf8))
        else { return nil }
        return NetworkQualityResult(downMbps: raw.downBitsPerSecond / 1e6, upMbps: raw.upBitsPerSecond / 1e6)
    }

    private struct Raw: Decodable {
        let downBitsPerSecond: Double
        let upBitsPerSecond: Double

        enum CodingKeys: String, CodingKey {
            case downBitsPerSecond = "dl_throughput"
            case upBitsPerSecond = "ul_throughput"
        }
    }
}
