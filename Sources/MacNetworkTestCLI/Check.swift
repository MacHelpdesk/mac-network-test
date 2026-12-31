import ArgumentParser
import Foundation
import NetworkDiagnosis

struct CheckError: Error, CustomStringConvertible {
    let description: String
}

/// Steps 1, 2, 5, 6 and 8 of the README. Prints no identifiers: no gateway IP, SSID, BSSID or own address.
struct Check: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Quick check: Wi-Fi link, hop-by-hop ping, MTU, IPv6, this Mac's own traffic (about a minute)."
    )

    static let internetHost = "1.1.1.1"
    static let pingCount = 50

    @Flag(help: "Print one JSON document instead of text. It holds no Wi-Fi name and no address.")
    var json = false

    func run() throws {
        let startedAt = Date()
        say("mac-network-test \(Version.current) — quick check, about a minute")
        guard let route = RouteParser.parseDefault(try runCommand("/sbin/route", ["-n", "get", "default"])) else {
            throw CheckError(description: "no default route: this Mac is not connected to a network")
        }
        let wifi = readWiFiLink()
        let onWiFi = wifi?.interfaceName == route.interface

        let kind: LinkKind = onWiFi ? .wiFi : readLinkHardware().first { $0.interface == route.interface }?.kind
            ?? LinkKind(interface: route.interface, isWiFi: false, isEthernet: false)
        var report = CheckReport(
            version: Version.current, startedAt: startedAt, interface: route.interface, kind: kind)

        say("\nTraffic goes through \(route.interface) (\(onWiFi ? "Wi-Fi" : "wired or other")).")
        if let wifi {
            reportWiFi(wifi, inUse: onWiFi)
            report.wiFiSignal = .init(
                rssiDBm: wifi.rssiDBm, noiseDBm: wifi.noiseDBm, linkRateMbps: Int(wifi.transmitRateMbps),
                phyMode: wifi.phyMode, band: wifi.band)
        }
        report.trafficBeforePings = reportOwnTraffic(interface: route.interface, say: say)
        try reportHops(route: route, onWiFi: onWiFi, into: &report)
        report.mtu = .init(try reportMTU())
        report.ipv6 = try reportIPv6()
        if json {
            print(try report.json())
            return
        }

        print("\nFor throughput (steps 3–4), run: mac-network-test throughput")
        if onWiFi { print("If there is an Ethernet port, plug in and rerun to compare (step 7).") }
    }

    /// Prints for a person. With --json the document is all that goes to standard output.
    private func say(_ line: String) {
        if !json { print(line) }
    }

    private func reportWiFi(_ wifi: WiFiLink, inUse: Bool) {
        say("\n[1] Wi-Fi link\(inUse ? "" : " (connected, not carrying traffic)")")
        say("    \(wifi.rssiDBm) dBm, noise \(wifi.noiseDBm) dBm (SNR \(wifi.rssiDBm - wifi.noiseDBm) dB), "
            + "link rate \(Int(wifi.transmitRateMbps)) Mbps")
        say("    \(wifi.phyMode), channel \(wifi.channel) (\(wifi.band), \(wifi.width))")
        say("    → " + WiFiAssessment.advice(rssiDBm: wifi.rssiDBm, noiseDBm: wifi.noiseDBm, inUse: inUse))
    }

    private func reportHops(route: DefaultRoute, onWiFi: Bool, into report: inout CheckReport) throws {
        say("\n[2] Hop-by-hop ping (\(Self.pingCount) each, one after the other)")
        // Sample own traffic across the ping window too: syncing that starts mid-ping distorts it as much.
        let measured = try measuringOwnTraffic(on: route.interface) {
            (try ping(route.gateway), try ping(Self.internetHost))
        }
        let (gatewayStats, internetStats) = measured.result
        report.trafficDuringPings = measured.rates.map { .init(downMbps: $0.down, upMbps: $0.up) }
        report.gatewayPing = gatewayStats.map(QuickReport.Ping.init)
        report.internetPing = internetStats.map(QuickReport.Ping.init)
        report.pingVerdict = HopDiagnosis.verdict(
            gateway: gatewayStats, internet: internetStats, isTunnel: route.isTunnel).map { .init($0) }
        say(pingLine("gateway ", gatewayStats))
        say(pingLine("internet", internetStats) + "  (\(Self.internetHost))")
        guard let gatewayStats, let internetStats else {
            say("    → ping output not recognised")
            return
        }
        if let caveat = TrafficRate.busyCaveat(
            beforePings: report.trafficBeforePings?.busy ?? false, duringPings: report.trafficDuringPings?.busy ?? false
        ) {
            say("    ⚠ " + caveat)
        }
        say("    → " + HopDiagnosis.reading(
            gateway: gatewayStats, internet: internetStats, route: route, onWiFi: onWiFi))
    }

    private func reportMTU() throws -> MTUVerdict {
        say("\n[5] Path MTU (don't-fragment pings to \(Self.internetHost))")
        let verdict = MTUAnalysis.verdict(try MTUAnalysis.search(probe: probe))
        switch verdict {
        case .noBlackHole:
            say("    → 1500-byte packets pass: no MTU black hole")
        case .blackHole(let mtu):
            say("    → black hole: packets larger than \(mtu) bytes vanish silently. "
                + "TCP usually copes; VPN and video (UDP) may stall")
        case .undetermined:
            say("    → no don't-fragment ping got through (ICMP probably blocked): MTU unknown")
        }
        return verdict
    }

    private func reportIPv6() throws -> CheckReport.IPv6 {
        say("\n[8] IPv6 (connection to [\(ipv6Target)])")
        let reading = try probeIPv6()
        let status = IPv6Assessment.status(hasGlobalAddress: reading.hasGlobalAddress, connected: reading.connected)
        say("    global address: \(reading.hasGlobalAddress ? "yes" : "no"), "
            + "connection: \(reading.connected ? "yes" : "no")")
        say("    → " + IPv6Assessment.explanation(for: status, resolver: reading.resolver))
        return .init(
            hasGlobalAddress: reading.hasGlobalAddress, connected: reading.connected, resolver: reading.resolver)
    }

    private func ping(_ host: String) throws -> PingStats? {
        PingParser.parse(try runCommand("/sbin/ping", ["-c", String(Self.pingCount), "-i", "0.2", "-q", host]))
    }

    /// One don't-fragment probe; passes if any of two pings comes back.
    private func probe(_ payload: Int) throws -> Bool {
        let output = try runCommand(
            "/sbin/ping", ["-D", "-c", "2", "-t", "2", "-s", String(payload), Self.internetHost]
        )
        return (PingParser.parse(output)?.received ?? 0) > 0
    }
}

func pingLine(_ label: String, _ stats: PingStats?) -> String {
    guard let stats else { return "    \(label)  no result" }
    let latency = stats.roundTrip.map { "avg \(format($0.avgMs)) ms, max \(format($0.maxMs)) ms" } ?? "no replies"
    return "    \(label)  loss \(format(stats.lossPercent))%, \(latency)"
}
