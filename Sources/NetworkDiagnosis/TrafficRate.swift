public enum TrafficRate {
    /// Above this combined rate the Mac's own traffic can distort latency and loss readings.
    public static let busyThresholdMbps = 5.0

    public static func isBusy(downMbps: Double, upMbps: Double) -> Bool {
        downMbps + upMbps > busyThresholdMbps
    }

    /// Caveat for the hop reading when this Mac's own traffic may have distorted it; nil when it was quiet.
    public static func busyCaveat(beforePings: Bool, duringPings: Bool) -> String? {
        switch (beforePings, duringPings) {
        case (false, false):
            nil
        case (true, false):
            "this Mac was busy just before the pings (step 6), so the reading below may reflect its own traffic; "
                + "pause syncing and rerun"
        case (false, true):
            "this Mac's own traffic rose during the pings, so the reading below may reflect it; pause syncing and rerun"
        case (true, true):
            "this Mac was busy before and during the pings, so the reading below may reflect its own traffic; "
                + "pause syncing and rerun"
        }
    }

    /// Mbps between two readings of a 32-bit interface byte counter.
    /// Wrapping subtraction absorbs one counter wrap, enough for intervals of a few seconds.
    public static func mbps(fromBytes: UInt32, toBytes: UInt32, seconds: Double) -> Double? {
        guard seconds > 0 else { return nil }
        return Double(toBytes &- fromBytes) * 8 / seconds / 1_000_000
    }
}
