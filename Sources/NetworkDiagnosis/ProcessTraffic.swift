import Foundation

/// Bytes one program moved, received and sent together.
public struct ProcessTraffic: Equatable, Sendable {
    public let name: String
    public let bytes: Int

    public init(name: String, bytes: Int) {
        self.name = name
        self.bytes = bytes
    }

    /// Reads `nettop -P -x -d -L 2 -J bytes_in,bytes_out`. The first sample is each program's running total;
    /// only the second is what moved in between.
    public static func top(nettopCSV: String, limit: Int) -> [ProcessTraffic] {
        let samples = nettopCSV.split(separator: "\n").split(whereSeparator: { $0.contains(",bytes_in,bytes_out") })
        guard nettopCSV.components(separatedBy: ",bytes_in,bytes_out").count > 2, let last = samples.last else { return [] }
        let rows = last.compactMap { line -> (String, Int)? in
            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
            guard fields.count >= 3, let received = Int(fields[1]), let sent = Int(fields[2]) else { return nil }
            return (String(fields[0].replacing(#/\.\d+$/#, with: "")), received + sent)
        }
        return Dictionary(rows, uniquingKeysWith: +)
            .filter { $0.value > 0 }
            .map { ProcessTraffic(name: $0.key, bytes: $0.value) }
            .sorted { ($1.bytes, $0.name) < ($0.bytes, $1.name) }
            .prefix(limit).map { $0 }
    }
}
