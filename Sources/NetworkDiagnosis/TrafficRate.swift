public enum TrafficRate {
    /// Above this combined rate the Mac's own traffic can distort latency and loss readings.
    public static let busyThresholdMbps = 5.0

    public static func isBusy(downMbps: Double, upMbps: Double) -> Bool {
        downMbps + upMbps > busyThresholdMbps
    }

    /// Mbps between two readings of a 32-bit interface byte counter.
    /// Wrapping subtraction absorbs one counter wrap, enough for intervals of a few seconds.
    public static func mbps(fromBytes: UInt32, toBytes: UInt32, seconds: Double) -> Double? {
        guard seconds > 0 else { return nil }
        return Double(toBytes &- fromBytes) * 8 / seconds / 1_000_000
    }
}
