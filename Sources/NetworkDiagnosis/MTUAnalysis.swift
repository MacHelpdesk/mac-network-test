public struct MTUProbeResult: Equatable, Sendable {
    /// ICMP payload size passed to `ping -s`.
    public let payloadBytes: Int
    public let passed: Bool

    public init(payloadBytes: Int, passed: Bool) {
        self.payloadBytes = payloadBytes
        self.passed = passed
    }
}

public enum MTUVerdict: Equatable, Sendable {
    case noBlackHole
    case blackHole(largestPassingMTU: Int)
    /// Nothing passed, which usually means ICMP is blocked, not that the MTU is tiny.
    case undetermined
}

public enum MTUAnalysis {
    /// 20-byte IPv4 header + 8-byte ICMP header.
    public static let headerBytes = 28
    /// Largest payload that fits a standard 1500-byte Ethernet MTU.
    public static let fullPayloadBytes = 1500 - headerBytes

    /// Descending payload ladder; 1472 + 28 header bytes = a full 1500-byte packet.
    public static let ladder = [1472, 1444, 1416, 1396, 1372]

    /// Walks the ladder down to the first passing payload, then bisects between it and the failing step
    /// above, so the reported MTU is exact rather than a 28-byte lower bound. A failing probe is retried
    /// once before it counts: one lost pair of pings must not shrink the result.
    public static func search(probe: (Int) throws -> Bool) throws -> [MTUProbeResult] {
        func passes(_ payload: Int) throws -> Bool {
            if try probe(payload) { return true }
            return try probe(payload)
        }
        let walked = try ladder.reduce(into: [MTUProbeResult]()) { results, payload in
            guard results.last?.passed != true else { return }
            results.append(MTUProbeResult(payloadBytes: payload, passed: try passes(payload)))
        }
        guard let passing = walked.last(where: \.passed)?.payloadBytes,
              let failing = walked.filter({ !$0.passed && $0.payloadBytes > passing }).map(\.payloadBytes).min()
        else { return walked }
        return try bisect(passing: passing, failing: failing, results: walked, passes: passes)
    }

    private static func bisect(
        passing: Int, failing: Int, results: [MTUProbeResult], passes: (Int) throws -> Bool
    ) throws -> [MTUProbeResult] {
        guard let mid = nextBisectPayload(largestPassing: passing, smallestFailing: failing) else { return results }
        let passed = try passes(mid)
        let next = results + [MTUProbeResult(payloadBytes: mid, passed: passed)]
        return try passed
            ? bisect(passing: mid, failing: failing, results: next, passes: passes)
            : bisect(passing: passing, failing: mid, results: next, passes: passes)
    }

    /// Next payload to probe between a passing and a failing size; nil once they are adjacent
    /// (the passing size is then exact).
    public static func nextBisectPayload(largestPassing: Int, smallestFailing: Int) -> Int? {
        smallestFailing - largestPassing > 1 ? (largestPassing + smallestFailing) / 2 : nil
    }

    public static func verdict(_ results: [MTUProbeResult]) -> MTUVerdict {
        guard let largest = results.filter(\.passed).map(\.payloadBytes).max() else { return .undetermined }
        return largest >= fullPayloadBytes ? .noBlackHole : .blackHole(largestPassingMTU: largest + headerBytes)
    }
}
