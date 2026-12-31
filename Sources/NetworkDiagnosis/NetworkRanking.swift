/// Orders measurements of several networks. "Smoothest" and "fastest" are separate rankings: the user
/// chose two lists over one combined score (issue #19).
public enum NetworkRanking {
    public typealias Item = (label: String, measurement: NetworkMeasurement)

    /// Networks losing more than `HopDiagnosis.lossThresholdPercent` of pings (or with no ping result)
    /// come after the rest. Within each group: higher responsiveness first, then lower idle latency;
    /// networks without responsiveness follow, by lower loss. Remaining ties keep input order.
    public static func smoothest(_ items: [Item]) -> [String] {
        items.enumerated().sorted { a, b in
            smoothKey(a.element.measurement, a.offset).lexicographicallyPrecedes(smoothKey(b.element.measurement, b.offset))
        }.map(\.element.label)
    }

    /// Networks with a download rate, highest first (equal downloads: higher upload first), and
    /// separately, in input order, the networks with no speed result.
    public static func fastest(_ items: [Item]) -> (ranked: [String], notMeasured: [String]) {
        let measured = items.enumerated().filter { $0.element.measurement.downMbps != nil }
        let ranked = measured.sorted { a, b in
            let (ma, mb) = (a.element.measurement, b.element.measurement)
            if ma.downMbps! != mb.downMbps! { return ma.downMbps! > mb.downMbps! }
            let (ua, ub) = (ma.upMbps ?? -1, mb.upMbps ?? -1)
            if ua != ub { return ua > ub }
            return a.offset < b.offset
        }.map(\.element.label)
        let notMeasured = items.filter { $0.measurement.downMbps == nil }.map(\.label)
        return (ranked, notMeasured)
    }

    /// Ascending sort key; every component is "smaller is better".
    private static func smoothKey(_ m: NetworkMeasurement, _ index: Int) -> [Double] {
        let lossy = m.pingLossPercent.map { $0 > HopDiagnosis.lossThresholdPercent } ?? true
        let hasRPM = m.responsivenessRPM != nil
        return [
            lossy ? 1 : 0,
            hasRPM ? 0 : 1,
            hasRPM ? -m.responsivenessRPM! : 0,
            hasRPM ? (m.idleLatencyMs ?? .infinity) : (m.pingLossPercent ?? .infinity),
            Double(index),
        ]
    }
}
