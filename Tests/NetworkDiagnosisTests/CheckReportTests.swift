import Foundation
import Testing
@testable import NetworkDiagnosis

struct CheckReportTests {
    private func full(_ kind: LinkKind = .wiFi) -> CheckReport {
        var report = CheckReport(
            version: "0.1.0", startedAt: Date(timeIntervalSince1970: 0), interface: "en0", kind: kind)
        report.wiFiSignal = .init(rssiDBm: -73, noiseDBm: -94, linkRateMbps: 288, phyMode: "802.11ax", band: "5 GHz")
        report.trafficBeforePings = .init(downMbps: 1, upMbps: 1)
        report.trafficDuringPings = .init(downMbps: 1, upMbps: 16)
        let ping = PingStats(transmitted: 50, received: 50, lossPercent: 0, roundTrip: .init(minMs: 1, avgMs: 2, maxMs: 9, stddevMs: 1))
        report.gatewayPing = .init(ping)
        report.internetPing = .init(ping)
        report.pingVerdict = .init(.healthy)
        report.mtu = .init(.blackHole(largestPassingMTU: 1420))
        report.ipv6 = .init(hasGlobalAddress: true, connected: false, resolver: .ipv6First)
        return report
    }

    private func object(_ report: CheckReport) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(try report.json().utf8)) as? [String: Any])
    }

    // spectra-scenario: check-json / The output of check is one JSON document / field names
    @Test func `Field names and codes stay as other programs know them`() throws {
        let json = try object(full())
        #expect(Set(json.keys) == [
            "schema", "command", "version", "startedAt", "interface", "kind", "wiFiSignal", "trafficBeforePings",
            "trafficDuringPings", "gatewayPing", "internetPing", "pingVerdict", "mtu", "ipv6",
        ])
        #expect(json["schema"] as? Int == 1)
        #expect(json["command"] as? String == "check")
        #expect(json["startedAt"] as? String == "1970-01-01T00:00:00Z")
        #expect(json["kind"] as? String == "wiFi")
        #expect(json["pingVerdict"] as? String == "healthy")
        #expect((json["trafficBeforePings"] as? [String: Any])?["busy"] as? Bool == false)
        #expect((json["trafficDuringPings"] as? [String: Any])?["busy"] as? Bool == true)
        let mtu = try #require(json["mtu"] as? [String: Any])
        #expect(mtu["verdict"] as? String == "blackHole")
        #expect(mtu["largestPassingBytes"] as? Int == 1420)
        let ipv6 = try #require(json["ipv6"] as? [String: Any])
        #expect(ipv6["status"] as? String == "broken")
        #expect(ipv6["resolver"] as? String == "ipv6First")
    }

    // spectra-scenario: check-json / The output of check is one JSON document / values that were not measured
    @Test func `What was not measured is left out, not zero`() throws {
        let json = try object(CheckReport(version: "0.1.0", startedAt: Date(), interface: "en15", kind: .wired))
        #expect(Set(json.keys) == ["schema", "command", "version", "startedAt", "interface", "kind"])
        var passing = full()
        passing.mtu = .init(.noBlackHole)
        #expect((try object(passing)["mtu"] as? [String: Any])?.keys.sorted() == ["verdict"])
    }
}

struct TunnelTests {
    private let lossy = PingStats(transmitted: 50, received: 40, lossPercent: 20, roundTrip: .init(minMs: 1, avgMs: 2, maxMs: 9, stddevMs: 1))

    // spectra-scenario: network-in-use / No place is named over a tunnel / loss on both pings
    @Test func `Over a tunnel the pings and connections name no place`() {
        #expect(HopDiagnosis.verdict(gateway: lossy, internet: lossy, isTunnel: false) == .localCongestion)
        #expect(HopDiagnosis.verdict(gateway: lossy, internet: lossy, isTunnel: true) == nil)
        #expect(HopDiagnosis.verdict(gateway: nil, internet: lossy, isTunnel: false) == nil)

        // spectra-scenario: network-in-use / No place is named over a tunnel / no gateway
        for gateway in [lossy, nil] {
            #expect(HopDiagnosis.reading(gateway: gateway, internet: lossy, isTunnel: true, onWiFi: false)?
                .contains("cannot tell local trouble from upstream") == true)
        }
        #expect(HopDiagnosis.reading(gateway: nil, internet: lossy, isTunnel: true, onWiFi: false)?
            .contains("gateway") == false)
        #expect(HopDiagnosis.reading(gateway: nil, internet: lossy, isTunnel: false, onWiFi: false) == nil)

        let failing = TCPSummary([.timedOut, .timedOut]), fine = TCPSummary([.connected(ms: 1), .connected(ms: 1)])
        func verdict(_ isTunnel: Bool) -> TCPVerdict {
            TCPAssessment.verdict(loopback: fine, gatewayPorts: [fine], internet: [failing], isTunnel: isTunnel)
        }
        #expect(verdict(false) == .pastGateway)
        #expect(verdict(true) == .gatewayUnmeasurable)
        #expect(TCPAssessment.explanation(for: .gatewayUnmeasurable, isTunnel: true).contains("tunnel"))
        #expect(!TCPAssessment.explanation(for: .healthy, isTunnel: true).contains("tunnel"))
        #expect(LinkComparison.trouble(hops: nil, tcp: verdict(true)) == nil)
    }
}
