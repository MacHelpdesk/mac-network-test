import Foundation
import NetworkDiagnosis

/// Step 6. nil when the counters could not be read.
func reportOwnTraffic(interface: String, say: (String) -> Void = { print($0) }) -> CheckReport.Rates? {
    say("\n[6] This Mac's own traffic on \(interface) (5 s)")
    guard let rates = measuringOwnTraffic(on: interface, { Thread.sleep(forTimeInterval: 5) }).rates else {
        say("    → could not read interface counters")
        return nil
    }
    let report = CheckReport.Rates(downMbps: rates.down, upMbps: rates.up)
    say("    \(format(rates.down)) Mbps down / \(format(rates.up)) Mbps up")
    say(report.busy
        ? "    → busy: something on this Mac is syncing or downloading; pause it and rerun"
        : "    → quiet: this Mac is not loading the network")
    return report
}

/// Runs `work` while sampling this Mac's own traffic on `interface`; rates are nil if counters are unreadable.
func measuringOwnTraffic<T>(
    on interface: String, _ work: () throws -> T
) rethrows -> (result: T, rates: (down: Double, up: Double)?) {
    let clock = ContinuousClock()
    let before = readByteCounters(interface: interface)
    let start = clock.now
    let result = try work()
    let elapsed = clock.now - start
    guard let before, let after = readByteCounters(interface: interface) else { return (result, nil) }
    let down = TrafficRate.mbps(fromBytes: before.received, toBytes: after.received, seconds: seconds(elapsed)) ?? 0
    let up = TrafficRate.mbps(fromBytes: before.sent, toBytes: after.sent, seconds: seconds(elapsed)) ?? 0
    return (result, (down, up))
}

func seconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds) + Double(duration.components.attoseconds) * 1e-18
}

func format(_ value: Double) -> String {
    String(format: "%.1f", value)
}
