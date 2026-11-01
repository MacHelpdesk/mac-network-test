public enum DuplexVerdict: Equatable, Sendable {
    /// Running both directions together splits the capacity: the link carries one direction at a time.
    case oneDirectionAtATime
    case independent
    case undetermined
}

/// Step 3: each direction's together/apart speed ratio, summed. About 2 when the directions do not
/// interfere, about 1 when they share one medium (Wi-Fi air time).
public enum DuplexAssessment {
    /// At or below: together, both directions get about one direction's worth of capacity.
    public static let sharedRatioSum = 1.3
    /// At or above: each direction keeps most of its speed when both run together.
    public static let independentRatioSum = 1.7

    /// Undetermined when any direction measured 0 in either run: a failed measurement is not evidence.
    public static func verdict(concurrent: NetworkQualityResult, sequential: NetworkQualityResult) -> DuplexVerdict {
        guard sequential.downMbps > 0, sequential.upMbps > 0, concurrent.downMbps > 0, concurrent.upMbps > 0
        else { return .undetermined }
        return verdict(ratioSum: concurrent.downMbps / sequential.downMbps + concurrent.upMbps / sequential.upMbps)
    }

    public static func verdict(ratioSum: Double) -> DuplexVerdict {
        if ratioSum <= sharedRatioSum { return .oneDirectionAtATime }
        if ratioSum >= independentRatioSum { return .independent }
        return .undetermined
    }

    public static func explanation(for verdict: DuplexVerdict, onWiFi: Bool) -> String {
        switch (verdict, onWiFi) {
        case (.oneDirectionAtATime, true):
            "the two directions split the capacity when run together: something carries one direction at a time, "
                + "most often Wi-Fi air time, though a full upload on an asymmetric line looks the same"
        case (.oneDirectionAtATime, false):
            "the two directions split the capacity when run together: something on the path carries "
                + "one direction at a time"
        case (.independent, true):
            "each direction keeps its speed when both run together: the bottleneck is past the Wi-Fi, "
                + "on the wired side or upstream"
        case (.independent, false):
            "each direction keeps its speed when both run together: the path carries both directions at once"
        case (.undetermined, _):
            "the two directions partly share the capacity: one run cannot tell, so measure again"
        }
    }
}
