/// Step 4 run validity. Every curl connection should still be downloading when a run ends: one that
/// stopped early means the measurement failed, and its seconds of near-zero rate would otherwise read
/// as a shape (an HTTP 403 looks like a flat "fixed ceiling").
public enum DownloadRun {
    /// Below this mean the run received almost nothing, whatever curl reports.
    public static let minimumMbps = 0.1

    /// nil when the run is valid, otherwise why it is not. `exitStatuses` holds nil for a connection
    /// still running when the run ended, else that connection's curl exit status.
    public static func failure(exitStatuses: [Int32?], meanMbps: Double) -> String? {
        if let status = exitStatuses.compactMap({ $0 }).first {
            return "a connection stopped early: " + reason(curlExit: status)
        }
        return meanMbps < minimumMbps ? "almost no data arrived" : nil
    }

    private static func reason(curlExit status: Int32) -> String {
        switch status {
        case 0: "it ran out of data to download"
        case 6: "could not resolve the test server"
        case 7: "could not connect to the test server"
        case 22: "the test server returned an HTTP error (for example 403)"
        case 28: "it timed out"
        default: "curl exit \(status)"
        }
    }
}
