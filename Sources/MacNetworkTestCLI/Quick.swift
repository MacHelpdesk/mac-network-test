import ArgumentParser
import Foundation
import NetworkDiagnosis

/// Names the network first, then measures everything that can run side by side.
/// The name is printed to the terminal only; no gateway IP, BSSID or address of this Mac is printed.
struct Quick: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Name the current Wi-Fi, then ping, TCP connections and traffic side by side (about half a minute)."
    )

    @Flag(help: "Also run networkQuality, alone, after the rest. Uses hundreds of MB; skipped on metered Wi-Fi.")
    var speed = false

    static let window = 10
    static let attempts = 20

    func run() async throws {
        print("mac-network-test \(Version.current) — quick")
        let wifi = readWiFiLink()
        let before = try readName(wifi)
        print("\nNetwork: \(describe(before))")
        guard let route = RouteParser.parseDefault(try runCommand("/sbin/route", ["-n", "get", "default"])) else {
            throw CheckError(description: "no default route: this Mac is not connected to a network")
        }
        let onWiFi = wifi?.interfaceName == route.interface
        let metered = MeteredWiFi.current()
        print("Traffic goes through \(route.interface) (\(onWiFi ? "this Wi-Fi" : "not this Wi-Fi: wired, VPN or other"))"
            + (wifi == nil ? "" : metered ? ", metered" : ", not metered"))
        if let wifi {
            print("Signal \(wifi.rssiDBm) dBm, noise \(wifi.noiseDBm) dBm, link rate \(Int(wifi.transmitRateMbps)) Mbps, "
                + "\(wifi.phyMode), \(wifi.band)")
        }

        try await measure(route: route, onWiFi: onWiFi)
        if speed { try measureSpeed(route: route, metered: wifi != nil && metered) }
        try confirmSameNetwork(before: before, after: try readName(readWiFiLink()))
    }

    private func measure(route: DefaultRoute, onWiFi: Bool) async throws {
        let listener = try await LoopbackListener.start()
        defer { listener.stop() }
        let clock = ContinuousClock()
        let countersBefore = readByteCounters(interface: route.interface)
        let start = clock.now

        async let gatewayPing = ping(route.gateway)
        async let internetPing = ping(Check.internetHost)
        async let programs = topPrograms()
        async let loopback = tcp("127.0.0.1", listener.port)
        async let gateway53 = tcp(route.gateway, 53)
        async let gateway80 = tcp(route.gateway, 80)
        async let cloudflare = tcp(Check.internetHost, 443)
        async let google = tcp("8.8.8.8", 443)
        async let apple = tcp("www.apple.com", 443)

        let pings = (gateway: try await gatewayPing, internet: try await internetPing)
        let gatewayPorts = await [gateway53, gateway80]
        let internet = await [cloudflare, google, apple]
        let local = await loopback
        let top = try await programs
        let elapsed = seconds(clock.now - start)
        let countersAfter = readByteCounters(interface: route.interface)

        print("\nPing (\(Check.pingCount) each)")
        print(pingLine("gateway ", pings.gateway))
        print(pingLine("internet", pings.internet))
        if let gateway = pings.gateway, let internet = pings.internet {
            print("    → " + HopDiagnosis.explanation(
                for: HopDiagnosis.locate(gateway: gateway, internet: internet), onWiFi: onWiFi))
        }

        print("\nNew TCP connections (\(Self.attempts) each)")
        let labels = ["this Mac", "gateway :53", "gateway :80", "1.1.1.1", "8.8.8.8", "www.apple.com"]
        for (label, summary) in zip(labels, [local] + gatewayPorts + internet) { print(tcpLine(label, summary)) }
        print("    → " + TCPAssessment.explanation(
            for: TCPAssessment.verdict(loopback: local, gatewayPorts: gatewayPorts, internet: internet)))

        reportTraffic(from: countersBefore, to: countersAfter, seconds: elapsed)
        for program in top { print("    \(format(Double(program.bytes) / 1e6)) MB  \(TerminalText.visible(program.name))") }
    }

    private func measureSpeed(route: DefaultRoute, metered: Bool) throws {
        print("\nSpeed (networkQuality, one direction at a time)")
        guard !metered else {
            print("    → skipped: this Wi-Fi is metered")
            return
        }
        let clock = ContinuousClock()
        let before = readByteCounters(interface: route.interface)
        let start = clock.now
        let output = try runCommand("/usr/bin/networkQuality", ["-c", "-s"])
        let elapsed = seconds(clock.now - start)
        let after = readByteCounters(interface: route.interface)
        if let result = NetworkQualityResult.parse(output) {
            print("    \(format(result.downMbps)) Mbps down / \(format(result.upMbps)) Mbps up")
            let rpm = { (value: Double?) in value.map { String(Int($0)) } ?? "n/a" }
            print("    responsiveness \(rpm(result.downResponsivenessRPM)) down / \(rpm(result.upResponsivenessRPM)) up RPM, "
                + "idle latency \(result.idleLatencyMs.map(format) ?? "n/a") ms")
        } else {
            print("    → no result: \(NetworkQualityResult.failureReason(output) ?? "unknown reason")")
        }
        reportTraffic(from: before, to: after, seconds: elapsed)
    }

    private func confirmSameNetwork(before: CurrentWiFiName.Reading, after: CurrentWiFiName.Reading) throws {
        switch CurrentWiFiName.continuity(before: before, after: after) {
        case .same:
            print("\nStill on the same network at the end: \(describe(after))")
        case .unknown:
            print("\n⚠ The network name could not be read, so a switch during the test would go unnoticed.")
        case .changed:
            print("\n⚠ The network changed during the test, now: \(describe(after)). Do not use these results; run again.")
            throw ExitCode.failure
        }
    }

    private func readName(_ wifi: WiFiLink?) throws -> CurrentWiFiName.Reading {
        guard let wifi else { return .notConnected }
        let output = try runCommand("/usr/sbin/system_profiler", ["SPAirPortDataType", "-json", "-detailLevel", "basic"])
        return CurrentWiFiName.parse(output, interface: wifi.interfaceName)
    }

    private func describe(_ reading: CurrentWiFiName.Reading) -> String {
        switch reading {
        case .name(let name): TerminalText.visible(name)
        case .notConnected: "no Wi-Fi"
        case .hidden: "Wi-Fi, name hidden by macOS"
        case .unreadable: "Wi-Fi, name could not be read"
        }
    }

    private func ping(_ host: String) async throws -> PingStats? {
        // -t ends the run when replies stop coming, so a dead host cannot stretch the test.
        PingParser.parse(try await inBackground {
            try runCommand("/sbin/ping", [
                "-c", String(Check.pingCount), "-i", "0.2", "-t", String(Self.window + 3), "-q", host,
            ])
        })
    }

    private func topPrograms() async throws -> [ProcessTraffic] {
        ProcessTraffic.top(nettopCSV: try await inBackground {
            try runCommand("/usr/bin/nettop", [
                "-P", "-x", "-d", "-s", String(Self.window), "-L", "2", "-t", "external", "-J", "bytes_in,bytes_out",
            ])
        }, limit: 5)
    }

    private func tcp(_ host: String, _ port: UInt16) async -> TCPSummary {
        TCPSummary(await TCPProbe.repeated(
            host: host, port: port, count: Self.attempts,
            interval: Double(Self.window) / Double(Self.attempts), timeout: 4))
    }
}

private func tcpLine(_ label: String, _ summary: TCPSummary) -> String {
    let latency = summary.medianMs.flatMap { median in
        summary.maxMs.map { "median \(format(median)) ms, max \(format($0)) ms" }
    } ?? "no answer"
    return "    \(label.padding(toLength: 13, withPad: " ", startingAt: 0))  "
        + "\(summary.answered)/\(summary.attempts) answered, \(latency)"
}

private func reportTraffic(from before: ByteCounters?, to after: ByteCounters?, seconds: Double) {
    print("\nTraffic of this Mac, \(format(seconds)) s")
    guard let before, let after else {
        print("    → could not read interface counters")
        return
    }
    let received = after.received &- before.received
    let sent = after.sent &- before.sent
    print("    received \(format(Double(received) / 1e6)) MB (\(after.receivedPackets &- before.receivedPackets) packets), "
        + "sent \(format(Double(sent) / 1e6)) MB (\(after.sentPackets &- before.sentPackets) packets)")
}

/// Runs blocking work off the cooperative thread pool.
private func inBackground<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
    try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global().async { continuation.resume(with: Result { try work() }) }
    }
}
