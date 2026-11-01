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

    func run() throws {
        print("mac-network-test \(Version.current) — quick check, about a minute")
        guard let route = RouteParser.parseDefault(try runCommand("/sbin/route", ["-n", "get", "default"])) else {
            throw CheckError(description: "no default route: this Mac is not connected to a network")
        }
        let wifi = readWiFiLink()
        let onWiFi = wifi?.interfaceName == route.interface

        print("\nTraffic goes through \(route.interface) (\(onWiFi ? "Wi-Fi" : "wired or other")).")
        if let wifi { reportWiFi(wifi, inUse: onWiFi) }
        let busyBefore = reportOwnTraffic(interface: route.interface)
        try reportHops(gateway: route.gateway, interface: route.interface, onWiFi: onWiFi, busyBefore: busyBefore)
        try reportMTU()
        try reportIPv6()

        print("\nNot in this version yet: throughput (steps 3–4).")
        if onWiFi { print("If there is an Ethernet port, plug in and rerun to compare (step 7).") }
    }

    private func reportWiFi(_ wifi: WiFiLink, inUse: Bool) {
        print("\n[1] Wi-Fi link\(inUse ? "" : " (connected, not carrying traffic)")")
        print("    \(wifi.rssiDBm) dBm, noise \(wifi.noiseDBm) dBm (SNR \(wifi.rssiDBm - wifi.noiseDBm) dB), "
            + "link rate \(Int(wifi.transmitRateMbps)) Mbps")
        print("    \(wifi.phyMode), channel \(wifi.channel) (\(wifi.band), \(wifi.width))")
        print("    → " + WiFiAssessment.advice(rssiDBm: wifi.rssiDBm, noiseDBm: wifi.noiseDBm, inUse: inUse))
    }

    /// Returns whether this Mac was busy; unreadable counters count as not busy (nothing to flag).
    private func reportOwnTraffic(interface: String) -> Bool {
        print("\n[6] This Mac's own traffic on \(interface) (5 s)")
        guard let rates = measuringOwnTraffic(on: interface, { Thread.sleep(forTimeInterval: 5) }).rates else {
            print("    → could not read interface counters")
            return false
        }
        let busy = TrafficRate.isBusy(downMbps: rates.down, upMbps: rates.up)
        print("    \(format(rates.down)) Mbps down / \(format(rates.up)) Mbps up")
        print(busy
            ? "    → busy: something on this Mac is syncing or downloading; pause it and rerun"
            : "    → quiet: this Mac is not loading the network")
        return busy
    }

    /// Runs `work` while sampling this Mac's own traffic on `interface`; rates are nil if counters are unreadable.
    private func measuringOwnTraffic<T>(
        on interface: String, _ work: () throws -> T
    ) rethrows -> (result: T, rates: (down: Double, up: Double)?) {
        let clock = ContinuousClock()
        let before = readByteCounters(interface: interface)
        let start = clock.now
        let result = try work()
        let elapsed = clock.now - start
        guard let before, let after = readByteCounters(interface: interface) else { return (result, nil) }
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        let down = TrafficRate.mbps(fromBytes: before.received, toBytes: after.received, seconds: seconds) ?? 0
        let up = TrafficRate.mbps(fromBytes: before.sent, toBytes: after.sent, seconds: seconds) ?? 0
        return (result, (down, up))
    }

    private func reportHops(gateway: String, interface: String, onWiFi: Bool, busyBefore: Bool) throws {
        print("\n[2] Hop-by-hop ping (\(Self.pingCount) each, one after the other)")
        // Sample own traffic across the ping window too: syncing that starts mid-ping distorts it as much.
        let measured = try measuringOwnTraffic(on: interface) { (try ping(gateway), try ping(Self.internetHost)) }
        let (gatewayStats, internetStats) = measured.result
        let busyDuring = measured.rates.map { TrafficRate.isBusy(downMbps: $0.down, upMbps: $0.up) } ?? false
        print(pingLine("gateway ", gatewayStats))
        print(pingLine("internet", internetStats) + "  (\(Self.internetHost))")
        guard let gatewayStats, let internetStats else {
            print("    → ping output not recognised")
            return
        }
        if let caveat = TrafficRate.busyCaveat(beforePings: busyBefore, duringPings: busyDuring) {
            print("    ⚠ " + caveat)
        }
        let verdict = HopDiagnosis.locate(gateway: gatewayStats, internet: internetStats)
        print("    → " + HopDiagnosis.explanation(for: verdict, onWiFi: onWiFi))
    }

    private func reportMTU() throws {
        print("\n[5] Path MTU (don't-fragment pings to \(Self.internetHost))")
        switch MTUAnalysis.verdict(try MTUAnalysis.search(probe: probe)) {
        case .noBlackHole:
            print("    → 1500-byte packets pass: no MTU black hole")
        case .blackHole(let mtu):
            print("    → black hole: packets larger than \(mtu) bytes vanish silently. "
                + "TCP usually copes; VPN and video (UDP) may stall")
        case .undetermined:
            print("    → no don't-fragment ping got through (ICMP probably blocked): MTU unknown")
        }
    }

    private func reportIPv6() throws {
        print("\n[8] IPv6 (connection to [\(ipv6Target)])")
        let reading = try probeIPv6()
        let status = IPv6Assessment.status(hasGlobalAddress: reading.hasGlobalAddress, connected: reading.connected)
        print("    global address: \(reading.hasGlobalAddress ? "yes" : "no"), "
            + "connection: \(reading.connected ? "yes" : "no")")
        print("    → " + IPv6Assessment.explanation(for: status, resolver: reading.resolver))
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

private func pingLine(_ label: String, _ stats: PingStats?) -> String {
    guard let stats else { return "    \(label)  no result" }
    let latency = stats.roundTrip.map { "avg \(format($0.avgMs)) ms, max \(format($0.maxMs)) ms" } ?? "no replies"
    return "    \(label)  loss \(format(stats.lossPercent))%, \(latency)"
}

private func format(_ value: Double) -> String {
    String(format: "%.1f", value)
}
