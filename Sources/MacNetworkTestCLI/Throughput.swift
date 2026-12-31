import ArgumentParser
import Foundation
import NetworkDiagnosis

/// Steps 3 and 4 of the README. Fills the link for two to three minutes, so no pings run meanwhile.
/// Prints no identifiers: no gateway IP, test server name or address of this Mac.
struct Throughput: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Throughput: upload and download together vs apart, then 1, 4 and 8 connections (2–3 minutes)."
    )

    static let streamCounts = [1, 4, 8]
    /// The first second is TCP warm-up and is dropped, leaving 8 steady samples per run.
    static let secondsPerRun = 9

    func run() throws {
        print("mac-network-test \(Version.current) — throughput, 2–3 minutes")
        print("This fills the connection and can use several hundred MB; avoid metered links such as a phone hotspot.")
        guard let route = RouteParser.parseDefault(try runCommand("/sbin/route", ["-n", "get", "default"])) else {
            throw CheckError(description: "no default route: this Mac is not connected to a network")
        }
        let onWiFi = readWiFiLink()?.interfaceName == route.interface

        print("\nTraffic goes through \(route.interface) (\(onWiFi ? "Wi-Fi" : "wired or other")).")
        let busy = reportOwnTraffic(interface: route.interface)?.busy ?? false
        try reportDuplex(onWiFi: onWiFi)
        try reportStreams(interface: route.interface, busy: busy)
    }

    private func reportDuplex(onWiFi: Bool) throws {
        print("\n[3] Upload and download together, then apart (networkQuality, about a minute and a half)")
        let together = NetworkQualityResult.parse(try runCommand("/usr/bin/networkQuality", ["-c"]))
        let apart = NetworkQualityResult.parse(try runCommand("/usr/bin/networkQuality", ["-c", "-s"]))
        guard let together, let apart else {
            print("    → networkQuality output not recognised")
            return
        }
        print("    together  \(format(together.downMbps)) Mbps down / \(format(together.upMbps)) Mbps up")
        print("    apart     \(format(apart.downMbps)) Mbps down / \(format(apart.upMbps)) Mbps up")
        let verdict = DuplexAssessment.verdict(concurrent: together, sequential: apart)
        print("    → " + DuplexAssessment.explanation(for: verdict, onWiFi: onWiFi))
    }

    private func reportStreams(interface: String, busy: Bool) throws {
        print("\n[4] Download over 1, 4 and 8 connections (\(Self.secondsPerRun) s each)")
        var runs: [Int: [Double]] = [:]
        for streams in Self.streamCounts {
            guard let samples = try measureDownload(streams: streams, seconds: Self.secondsPerRun, interface: interface)
            else {
                print("    → could not read interface counters")
                return
            }
            runs[streams] = samples
            let steady = StreamScaling.steady(samples)
            let cv = StreamScaling.coefficientOfVariation(steady).map { String(format: "%.2f", $0) } ?? "n/a"
            print("    \(streams) connection\(streams == 1 ? " " : "s")  \(format(StreamScaling.mean(steady) ?? 0)) Mbps, cv \(cv)")
        }
        if busy {
            print("    ⚠ this Mac was busy before the test (step 6), so these rates include its own traffic; "
                + "pause syncing and rerun")
        }
        let verdict = StreamScaling.verdict(oneStream: runs[1] ?? [], eightStreams: runs[8] ?? [])
        print("    → " + StreamScaling.explanation(for: verdict))
    }
}
