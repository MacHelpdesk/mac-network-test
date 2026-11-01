public enum StreamVerdict: Equatable, Sendable {
    /// More connections add nothing and the curve is flat: the whole device or line is capped.
    case fixedCeiling
    /// Each connection is held at the same rate; the total grows with the number of connections.
    case perConnectionCap
    /// One connection ramps up and collapses; more connections together get further.
    case lossLimited
    case undetermined
}

/// Step 4: per-second download rates over 1 and 8 connections. Thresholds are calibrated on two measured
/// networks: a wired fixed ceiling (8 vs 1: ×1.02, cv 0.02–0.05) and loss-limited Wi-Fi (×3.6, cv 0.47).
public enum StreamScaling {
    /// 8 connections at most this many times 1 connection, with a flat curve, is a fixed ceiling.
    public static let ceilingScaling = 1.3
    /// Below this, 8 connections do clearly worse than 1: something breaks down, which is not a ceiling.
    public static let ceilingFloor = 0.8
    /// 8 connections at least this many times 1 flat connection is a per-connection cap.
    public static let perConnectionScaling = 3.0
    /// 8 connections at least this many times 1 unsteady connection is loss-limited.
    public static let lossScaling = 1.5
    /// A coefficient of variation at or below this is a flat curve.
    public static let flatCV = 0.15
    /// A coefficient of variation above this is an unsteady curve.
    public static let unsteadyCV = 0.3

    /// Drops the first second, when TCP is still ramping up.
    public static func steady(_ samples: [Double]) -> [Double] {
        Array(samples.dropFirst())
    }

    public static func mean(_ samples: [Double]) -> Double? {
        samples.isEmpty ? nil : samples.reduce(0, +) / Double(samples.count)
    }

    /// Sample standard deviation over the mean; nil with fewer than two samples or a zero mean.
    public static func coefficientOfVariation(_ samples: [Double]) -> Double? {
        guard samples.count >= 2, let mean = mean(samples), mean > 0 else { return nil }
        let variance = samples.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(samples.count - 1)
        return variance.squareRoot() / mean
    }

    public static func verdict(oneStream: [Double], eightStreams: [Double]) -> StreamVerdict {
        let one = steady(oneStream)
        let eight = steady(eightStreams)
        guard let meanOne = mean(one), meanOne > 0, let meanEight = mean(eight),
              let cvOne = coefficientOfVariation(one), let cvEight = coefficientOfVariation(eight)
        else { return .undetermined }
        return verdict(scaling: meanEight / meanOne, cvOne: cvOne, cvEight: cvEight)
    }

    public static func verdict(scaling: Double, cvOne: Double, cvEight: Double) -> StreamVerdict {
        if scaling >= ceilingFloor && scaling <= ceilingScaling && cvEight <= flatCV { return .fixedCeiling }
        if scaling >= perConnectionScaling && cvOne <= flatCV { return .perConnectionCap }
        if scaling >= lossScaling && cvOne > unsteadyCV { return .lossLimited }
        return .undetermined
    }

    public static func explanation(for verdict: StreamVerdict) -> String {
        switch verdict {
        case .fixedCeiling:
            "fixed ceiling: more connections add no speed and the curve is flat, so the whole device or line "
                + "is capped (a configured limit, or the line's capacity)"
        case .perConnectionCap:
            "per-connection limit: each connection is held at the same rate and the total grows with more "
                + "connections, so downloads that open several connections get more"
        case .lossLimited:
            "loss-limited shape: one connection climbs and falls back while more connections get further; "
                + "typical of packet loss, though one connection still ramping up on a long path looks the same"
        case .undetermined:
            "no clear shape: the rates fit none of the patterns above; measure again, at another hour "
                + "if they were unsteady"
        }
    }
}
