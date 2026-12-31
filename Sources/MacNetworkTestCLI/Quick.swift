import ArgumentParser
import Foundation
import Network
import NetworkDiagnosis

/// Says which network is measured first, then measures everything that can run side by side.
/// Wi-Fi names are printed to the terminal only; no gateway IP, BSSID or address of this Mac is printed.
struct Quick: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Say which link is in use, wired or Wi-Fi, then ping, TCP connections and traffic side by side "
            + "(about half a minute)."
    )

    @Flag(help: "Also run networkQuality, alone, after the rest. Uses hundreds of MB; skipped on metered links.")
    var speed = false

    @Option(help: "Measure this interface, such as en0, instead of the one macOS uses.")
    var interface: String?

    @Flag(help: "Measure every connected wired and Wi-Fi link, one after the other, and show them side by side.")
    var compare = false

    static let window = 10
    static let attempts = 20

    func validate() throws {
        if compare && interface != nil {
            throw ValidationError("--compare measures every connected link; leave out --interface.")
        }
    }

    func run() async throws {
        print("mac-network-test \(Version.current) — quick")
        let hardware = readLinkHardware()
        guard compare else {
            _ = try await measure(try readLink(interface, hardware: hardware), hardware: hardware)
            return
        }
        let connected = try connectedLinks(hardware).map(\.interface)
        guard connected.count > 1 else {
            throw CheckError(description: "nothing to compare: "
                + (connected.first.map { "only \($0) is connected" } ?? "no wired or Wi-Fi link is connected"))
        }
        print("Comparing \(connected.joined(separator: ", ")), one after the other.")
        var links: [LinkComparison.Link] = []
        for name in connected {
            print("\n──────── \(name)")
            links.append(try await measure(try readLink(name, hardware: hardware), hardware: hardware))
        }
        print("\n──────── side by side")
        let rows = speed ? Self.rows : Array(Self.rows.prefix(3))
        for line in LinkComparison.table(rows: rows, links: links) { print("    " + line) }
        if let conclusion = LinkComparison.conclusion(links) { print("    → " + conclusion) }
    }

    /// Wired and Wi-Fi interfaces that have a default route of their own.
    private func connectedLinks(_ hardware: [LinkHardware]) throws -> [LinkRoute] {
        try hardware.filter { $0.kind == .wired || $0.kind == .wiFi }.compactMap { link in
            try readRoute(link.interface).flatMap { $0.gateway == nil ? nil : $0 }
        }
    }

    private func readRoute(_ interface: String?) throws -> LinkRoute? {
        guard let route = LinkRoute.parse(
            try runCommand("/sbin/route", ProbeArguments.route(interface: interface))) else { return nil }
        return interface == nil || route.interface == interface ? route : nil
    }

    private struct Link {
        let identity: NetworkIdentity
        /// The interface every command is bound to; nil when macOS picks the way.
        let bound: NWInterface?
        let hardware: LinkHardware?
        /// nil when macOS did not say.
        let metered: Bool?
        var route: LinkRoute { identity.route }
        var onWiFi: Bool { identity.kind == .wiFi }
    }

    private func readLink(_ interface: String?, hardware: [LinkHardware]) throws -> Link {
        guard let identity = try readIdentity(interface, hardware: hardware) else {
            guard let interface else {
                throw CheckError(description: "no route to the internet: this Mac is not connected to a network")
            }
            let connected = try connectedLinks(hardware).map(\.interface)
            throw CheckError(description: "\(TerminalText.visible(interface)) has no way to the internet. Connected: "
                + (connected.isEmpty ? "none" : connected.joined(separator: ", ")))
        }
        let bound = try interface.map { name in
            guard let found = InterfacePath.find(name) else {
                throw CheckError(description: "could not bind to \(TerminalText.visible(name))")
            }
            return found
        }
        return Link(
            identity: identity, bound: bound,
            hardware: hardware.first { $0.interface == identity.route.interface },
            metered: isMetered(identity))
    }

    /// Reading the Wi-Fi name takes seconds, so `withName` is off where it would not be used.
    private func readIdentity(
        _ interface: String?, hardware: [LinkHardware], withName: Bool = true
    ) throws -> NetworkIdentity? {
        guard let route = try readRoute(interface) else { return nil }
        let kind = hardware.first { $0.interface == route.interface }?.kind
            ?? LinkKind(interface: route.interface, isWiFi: false, isEthernet: false)
        return NetworkIdentity(
            route: route, kind: kind, wiFiName: withName ? try readName(readWiFiLink()) : nil,
            underlying: kind == .tunnel ? try connectedLinks(hardware) : [])
    }

    /// nil when macOS did not say. A tunnel does not show what it runs over, so every link it may run over
    /// has to be unmetered.
    private func isMetered(_ identity: NetworkIdentity) -> Bool? {
        switch identity.kind {
        case .wiFi: return MeteredWiFi.current()
        case .wired, .other: return isMetered(identity.route.interface)
        case .tunnel:
            let answers = identity.underlying.map { isMetered($0.interface) }
            if answers.contains(true) { return true }
            return answers.isEmpty || answers.contains(nil) ? nil : false
        }
    }

    private func isMetered(_ interface: String) -> Bool? {
        InterfacePath.find(interface).flatMap { InterfacePath.isMetered($0) }
    }

    private func announce(_ link: Link) {
        let interface = link.route.interface
        let metered = link.metered.map { $0 ? "metered" : "not metered" } ?? "metered or not is unknown"
        let name = link.identity.wiFiName.map(describe) ?? "no Wi-Fi"
        switch link.identity.kind {
        case .wiFi:
            print("\nNetwork: \(name) — Wi-Fi (\(interface)), \(metered)")
            if let wifi = readWiFiLink() {
                print("Signal \(wifi.rssiDBm) dBm, noise \(wifi.noiseDBm) dBm, link rate \(Int(wifi.transmitRateMbps)) Mbps, "
                    + "\(wifi.phyMode), \(wifi.band)")
            }
        case .wired:
            let speed = link.hardware?.wiredSpeed ?? "link speed not read"
            print("\nNetwork: wired (\(interface)), \(speed), \(metered)")
            if let adapter = link.hardware?.displayName { print("Adapter: \(TerminalText.visible(adapter))") }
        case .tunnel:
            print("\nNetwork: a tunnel, usually a VPN (\(interface)), \(metered)")
            print("These figures describe the way through the tunnel, not the link under it.")
        case .other:
            print("\nNetwork: \(interface), neither Wi-Fi nor wired, \(metered)")
        }
        if !link.onWiFi, let wifi = readWiFiLink() {
            print("Also connected, not what is measured here: Wi-Fi \(name) (\(wifi.interfaceName))")
        }
    }

    private static let rows = [
        "ping gateway", "ping internet", "TCP internet", "download", "upload", "responsiveness", "idle latency",
    ]

    private func measure(_ link: Link, hardware: [LinkHardware]) async throws -> LinkComparison.Link {
        announce(link)
        let path = try await measurePath(link)
        let quality = speed ? try measureSpeed(link, hardware: hardware) : nil
        try confirmSameNetwork(
            before: link.identity,
            after: try readIdentity(
                link.bound?.name, hardware: hardware, withName: NetworkIdentity.dependsOnWiFi(link.identity.kind)))
        let rpm = { (value: Double?) in value.map { String(Int($0)) } ?? "n/a" }
        return LinkComparison.Link(
            title: "\(link.onWiFi ? "Wi-Fi" : "wired") \(link.route.interface)",
            kind: link.identity.kind, gateway: link.route.gateway, trouble: path.trouble,
            cells: path.cells + [
                quality.map { format($0.downMbps) + " Mbps" },
                quality.map { format($0.upMbps) + " Mbps" },
                quality.map { "\(rpm($0.downResponsivenessRPM)) / \(rpm($0.upResponsivenessRPM)) RPM" },
                quality?.idleLatencyMs.map { format($0) + " ms" },
            ])
    }

    private func measurePath(_ link: Link) async throws -> (trouble: LinkComparison.Trouble?, cells: [String?]) {
        let route = link.route
        let listener = try await LoopbackListener.start()
        defer { listener.stop() }
        let clock = ContinuousClock()
        let countersBefore = readByteCounters(interface: route.interface)
        let start = clock.now

        async let gatewayPing = pingGateway(route.gateway, link.bound)
        async let internetPing = ping(Check.internetHost, link.bound)
        async let programs = topPrograms()
        async let loopback = tcp("127.0.0.1", listener.port, nil)
        async let gateway53 = tcpGateway(route.gateway, 53, link.bound)
        async let gateway80 = tcpGateway(route.gateway, 80, link.bound)
        async let cloudflare = tcp(Check.internetHost, 443, link.bound)
        async let google = tcp("8.8.8.8", 443, link.bound)
        async let apple = tcp("www.apple.com", 443, link.bound)

        let pings = (gateway: try await gatewayPing, internet: try await internetPing)
        let gatewayPorts = await [gateway53, gateway80].compactMap { $0 }
        let internet = await [cloudflare, google, apple]
        let local = await loopback
        let top = try await programs
        let elapsed = seconds(clock.now - start)
        let countersAfter = readByteCounters(interface: route.interface)

        print("\nPing (\(Check.pingCount) each)")
        if route.gateway == nil {
            print("    gateway   none: this link has no gateway address")
        } else {
            print(pingLine("gateway ", pings.gateway))
        }
        print(pingLine("internet", pings.internet))
        var hops: HopVerdict?
        if let gateway = pings.gateway, let internet = pings.internet {
            let verdict = HopDiagnosis.locate(gateway: gateway, internet: internet)
            hops = verdict
            print("    → " + HopDiagnosis.explanation(for: verdict, onWiFi: link.onWiFi))
        }

        print("\nNew TCP connections (\(Self.attempts) each)")
        let labels = ["this Mac"] + (gatewayPorts.isEmpty ? [] : ["gateway :53", "gateway :80"])
            + ["1.1.1.1", "8.8.8.8", "www.apple.com"]
        for (label, summary) in zip(labels, [local] + gatewayPorts + internet) { print(tcpLine(label, summary)) }
        let connections = TCPAssessment.verdict(loopback: local, gatewayPorts: gatewayPorts, internet: internet)
        print("    → " + TCPAssessment.explanation(for: connections))

        reportTraffic(on: route.interface, from: countersBefore, to: countersAfter, seconds: elapsed)
        print("    busiest programs, on all links together:")
        for program in top { print("    \(format(Double(program.bytes) / 1e6)) MB  \(TerminalText.visible(program.name))") }

        let answered = internet.reduce(0) { $0 + $1.answered }, attempts = internet.reduce(0) { $0 + $1.attempts }
        return (LinkComparison.trouble(hops: hops, tcp: connections), [cell(pings.gateway), cell(pings.internet), "\(answered)/\(attempts) answered"])
    }

    private func cell(_ ping: PingStats?) -> String? {
        ping.map { ($0.roundTrip.map { format($0.avgMs) + " ms" } ?? "no reply") + ", loss \(format($0.lossPercent))%" }
    }

    private func measureSpeed(_ link: Link, hardware: [LinkHardware]) throws -> NetworkQualityResult? {
        print("\nSpeed (networkQuality, one direction at a time)")
        // Read again: if the cable was pulled meanwhile, traffic may now be on a phone's hotspot.
        let now = try readIdentity(link.bound?.name, hardware: hardware, withName: false)
        guard let now, link.identity.sameRoute(as: now) else {
            print("    → skipped: the network changed")
            return nil
        }
        guard isMetered(now) == false else {
            print("    → skipped: this link is metered, or macOS did not say")
            return nil
        }
        let clock = ContinuousClock()
        let before = readByteCounters(interface: link.route.interface)
        let start = clock.now
        let output = try SpeedTest.run(using: ProcessRunner(), interface: link.bound?.name) { reason in
            print("    \(reason); it stopped at once, trying once more")
        }
        let elapsed = seconds(clock.now - start)
        let after = readByteCounters(interface: link.route.interface)
        let result = NetworkQualityResult.parse(output)
        if let result {
            print("    \(format(result.downMbps)) Mbps down / \(format(result.upMbps)) Mbps up")
            let rpm = { (value: Double?) in value.map { String(Int($0)) } ?? "n/a" }
            print("    responsiveness \(rpm(result.downResponsivenessRPM)) down / \(rpm(result.upResponsivenessRPM)) up RPM, "
                + "idle latency \(result.idleLatencyMs.map(format) ?? "n/a") ms")
        } else {
            print("    → no result: \(NetworkQualityResult.failureReason(output) ?? "unknown reason")")
        }
        reportTraffic(on: link.route.interface, from: before, to: after, seconds: elapsed)
        return result
    }

    private func confirmSameNetwork(before: NetworkIdentity, after: NetworkIdentity?) throws {
        switch before.continuity(to: after) {
        case .same:
            print("\nStill on the same network at the end.")
        case .unknown:
            print("\n⚠ The Wi-Fi name could not be read, so a switch to another Wi-Fi would go unnoticed.")
        case .changed:
            let now = after.map(\.route.interface) ?? (interface == nil && !compare
                ? "not connected" : "\(before.route.interface) is not connected")
            print("\n⚠ The network changed during the test, now: \(now). Do not use these results; run again.")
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
        case .hidden: "name hidden by macOS"
        case .unreadable: "name could not be read"
        }
    }

    private func ping(_ host: String, _ interface: NWInterface?) async throws -> PingStats? {
        let arguments = ProbeArguments.ping(
            host: host, count: Check.pingCount, seconds: Self.window + 3, interface: interface?.name)
        return PingParser.parse(try await inBackground { try runCommand("/sbin/ping", arguments) })
    }

    private func pingGateway(_ gateway: String?, _ interface: NWInterface?) async throws -> PingStats? {
        guard let gateway else { return nil }
        return try await ping(gateway, interface)
    }

    private func tcpGateway(_ gateway: String?, _ port: UInt16, _ interface: NWInterface?) async -> TCPSummary? {
        guard let gateway else { return nil }
        return await tcp(gateway, port, interface)
    }

    private func topPrograms() async throws -> [ProcessTraffic] {
        ProcessTraffic.top(nettopCSV: try await inBackground {
            try runCommand("/usr/bin/nettop", [
                "-P", "-x", "-d", "-s", String(Self.window), "-L", "2", "-t", "external", "-J", "bytes_in,bytes_out",
            ])
        }, limit: 5)
    }

    private func tcp(_ host: String, _ port: UInt16, _ interface: NWInterface?) async -> TCPSummary {
        TCPSummary(await TCPProbe.repeated(
            host: host, port: port, count: Self.attempts,
            interval: Double(Self.window) / Double(Self.attempts), timeout: 4, interface: interface))
    }
}

private func tcpLine(_ label: String, _ summary: TCPSummary) -> String {
    let latency = summary.medianMs.flatMap { median in
        summary.maxMs.map { "median \(format(median)) ms, max \(format($0)) ms" }
    } ?? "no answer"
    return "    \(label.padding(toLength: 13, withPad: " ", startingAt: 0))  "
        + "\(summary.answered)/\(summary.attempts) answered, \(latency)"
}

private func reportTraffic(on interface: String, from before: ByteCounters?, to after: ByteCounters?, seconds: Double) {
    print("\nTraffic of this Mac on \(interface), \(format(seconds)) s")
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
