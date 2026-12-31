/// Runs `networkQuality` for one interface.
public enum SpeedTest {
    /// Returns what it printed. It sometimes ends in under a second with error 1003 and works when run again
    /// (seen on macOS 27.4), so a run that fails within `gaveUpWithin` seconds is repeated once. A real run
    /// takes about half a minute. `onRetry` gets the reason of the first failure.
    public static func run(
        using runner: CommandRunning, interface: String?, gaveUpWithin: Double = 5, onRetry: (String) -> Void
    ) throws -> String {
        let arguments = ProbeArguments.speed(interface: interface)
        let start = ContinuousClock.now
        let output = try runner.run("/usr/bin/networkQuality", arguments)
        guard ContinuousClock.now - start < .seconds(gaveUpWithin),
              let reason = NetworkQualityResult.failureReason(output) else { return output }
        onRetry(reason)
        return try runner.run("/usr/bin/networkQuality", arguments)
    }
}
