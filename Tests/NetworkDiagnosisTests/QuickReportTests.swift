import Foundation
import Testing
@testable import NetworkDiagnosis

struct QuickReportTests {
    private func link(continuity: CurrentWiFiName.Continuity = .same) -> QuickReport.Link {
        var link = QuickReport.Link(interface: "en15", kind: .wired, metered: false)
        link.wiredSpeed = "1000 Mbps full duplex"
        link.gatewayPing = .init(PingStats(
            transmitted: 50, received: 50, lossPercent: 0,
            roundTrip: RoundTrip(minMs: 0.4, avgMs: 0.6, maxMs: 1.9, stddevMs: 0.2)))
        link.internetPing = .init(PingStats(transmitted: 50, received: 0, lossPercent: 100, roundTrip: nil))
        link.pingVerdict = .init(.upstreamProblem)
        link.connections = [.init(target: "1.1.1.1", TCPSummary([.connected(ms: 5), .timedOut]))]
        link.connectionVerdict = .init(.pastGateway)
        link.trouble = .init(.pastGateway)
        link.sameNetworkAtEnd = .init(continuity)
        return link
    }

    private func object(_ report: QuickReport) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(try report.json().utf8)) as? [String: Any])
    }

    // spectra-scenario: quick-json / The output is one JSON document / field names
    @Test func `Field names and codes do not change by accident`() throws {
        let report = QuickReport(
            version: "0.1.0", startedAt: Date(timeIntervalSince1970: 0), interfaceInUse: "en15",
            links: [link()], conclusion: nil)
        let json = try object(report)
        #expect(Set(json.keys) == ["schema", "command", "version", "startedAt", "interfaceInUse", "usable", "links"])
        #expect(json["schema"] as? Int == 1)
        #expect(json["command"] as? String == "quick")
        #expect(json["startedAt"] as? String == "1970-01-01T00:00:00Z")
        let first = try #require((json["links"] as? [[String: Any]])?.first)
        #expect(Set(first.keys) == [
            "interface", "kind", "metered", "wiredSpeed", "gatewayPing", "internetPing", "pingVerdict",
            "connections", "connectionVerdict", "trouble", "programs", "speed", "sameNetworkAtEnd",
        ])
        #expect(first["kind"] as? String == "wired")
        #expect(first["pingVerdict"] as? String == "upstreamProblem")
        #expect(first["connectionVerdict"] as? String == "pastGateway")
        #expect(first["trouble"] as? String == "pastGateway")
        #expect((first["speed"] as? [String: Any])?["status"] as? String == "notAsked")
        let ping = try #require(first["gatewayPing"] as? [String: Any])
        #expect(Set(ping.keys) == ["sent", "received", "lossPercent", "minMs", "averageMs", "maxMs"])
        let connection = try #require((first["connections"] as? [[String: Any]])?.first)
        #expect(connection["target"] as? String == "1.1.1.1")
        #expect(connection["attempts"] as? Int == 2 && connection["answered"] as? Int == 1)
    }

    // spectra-scenario: quick-json / The output is one JSON document / values that were not measured
    @Test func `What was not measured is left out, not zero`() throws {
        let report = QuickReport(version: "0.1.0", startedAt: Date(), interfaceInUse: nil, links: [link()], conclusion: nil)
        let first = try #require((try object(report)["links"] as? [[String: Any]])?.first)
        let ping = try #require(first["internetPing"] as? [String: Any])
        #expect(ping["averageMs"] == nil && ping["lossPercent"] as? Double == 100)
        #expect(first["traffic"] == nil)
    }

    // spectra-scenario: quick-json / The output is one JSON document / thresholds are applied
    @Test func `Weak signal and heavy traffic are said, so that no reader needs the thresholds`() {
        func strong(_ rssi: Int, _ noise: Int) -> Bool {
            QuickReport.WiFiSignal(
                rssiDBm: rssi, noiseDBm: noise, linkRateMbps: 86, phyMode: "802.11ax", band: "5 GHz").strong
        }
        #expect(strong(-67, -95) && !strong(-68, -95) && !strong(-60, -80))
        #expect(QuickReport.Traffic(seconds: 10, receivedMB: 0.6, sentMB: 0.4).busy == false)
        #expect(QuickReport.Traffic(seconds: 10, receivedMB: 1, sentMB: 16).busy == true)
        #expect(QuickReport.Traffic(seconds: 0, receivedMB: 1, sentMB: 1).busy == false)
    }

    // spectra-scenario: quick-json / Results that are not to be used are marked / a link that disappeared
    @Test func `A report that was cut short is not usable`() throws {
        let report = QuickReport(
            version: "0.1.0", startedAt: Date(), interfaceInUse: nil, links: [link()], conclusion: nil, complete: false)
        #expect(try object(report)["usable"] as? Bool == false)
    }

    // spectra-scenario: quick-json / Results that are not to be used are marked / the network changed
    @Test func `A changed network makes the whole report unusable`() throws {
        func usable(_ links: [QuickReport.Link]) throws -> Bool? {
            try object(QuickReport(version: "0.1.0", startedAt: Date(), interfaceInUse: nil, links: links, conclusion: nil))["usable"] as? Bool
        }
        #expect(try usable([link()]) == true)
        #expect(try usable([link(), link(continuity: .changed)]) == false)
        #expect(try usable([link(continuity: .unknown)]) == true)
        #expect(try usable([]) == false)
    }

    // spectra-scenario: quick-json / The output names no network / a hostile program name
    @Test func `Text from outside stays inside its JSON string`() throws {
        var one = link()
        one.programs = [.init(name: "a\"}\n\u{1B}[31m", megabytes: 1.5)]
        let text = try QuickReport(version: "0.1.0", startedAt: Date(), interfaceInUse: nil, links: [one], conclusion: nil).json()
        #expect(!text.contains("\u{1B}"))
        let programs = try #require(
            ((try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])?["links"] as? [[String: Any]])?
                .first?["programs"] as? [[String: Any]])
        #expect(programs.first?["name"] as? String == "a\"}\n\u{1B}[31m")
    }
}
