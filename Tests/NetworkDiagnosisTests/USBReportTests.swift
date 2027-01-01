import Foundation
import Testing
@testable import NetworkDiagnosis

struct USBReportTests {
    private func link(
        _ usb: USBLink, _ subtype: String = "1000baseT", kind: LinkKind = .wired
    ) -> QuickReport.Link {
        var link = QuickReport.Link(interface: kind == .tunnel ? "utun4" : "en15", kind: kind, metered: false)
        link.recordWiredLink(
            media: WiredLink.Media(mediaSubtype: subtype, options: ["full-duplex"]), transport: usb)
        return link
    }

    private func fields(_ link: QuickReport.Link) throws -> [String: Any] {
        let report = QuickReport(
            version: "test", startedAt: Date(timeIntervalSince1970: 0),
            interfaceInUse: link.interface, links: [link], conclusion: nil)
        let json = try report.json()
        #expect(!json.contains("987654321"))
        let result = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        #expect(result["schema"] as? Int == 1)
        return try #require((result["links"] as? [[String: Any]])?.first)
    }

    // spectra-scenario: quick-json / Independent rates / slower USB
    @Test func slowUSBDoesNotInventThroughputOrChangeTrouble() throws {
        var one = link(.device(id: 987654321, mbps: 480))
        one.trouble = .init(.pastGateway)
        #expect(one.wiredDescription == "Ethernet 1000 Mbps full duplex, USB 480 Mbps negotiated")
        #expect(one.usb?.advice?.contains("USB cable, port or hub") == true)
        let json = try fields(one)
        #expect(json["wiredSpeed"] as? String == "1000 Mbps full duplex")
        #expect(json["ethernetMbps"] as? Int == 1_000)
        #expect(json["trouble"] as? String == "pastGateway")
        let usb = try #require(json["usb"] as? [String: Any])
        #expect(Set(usb.keys) == ["status", "negotiatedMbps", "slowerThanEthernet"])
        #expect(usb["status"] as? String == "negotiated")
        #expect(usb["negotiatedMbps"] as? Int == 480)
        #expect(usb["slowerThanEthernet"] as? Bool == true)
        let speed = try #require(json["speed"] as? [String: Any])
        #expect(speed["status"] as? String == "notAsked")
        #expect(speed["downMbps"] == nil && speed["upMbps"] == nil)
    }

    @Test func measuredThroughputRemainsIndependentOfBothLinks() throws {
        var one = link(.device(id: 987654321, mbps: 10_000))
        let sample = #"{"interface_name":"en15","dl_throughput":874000000,"ul_throughput":487000000}"#
        one.recordThroughput(try #require(NetworkQualityResult.parse(sample)))
        let json = try fields(one)
        #expect(json["ethernetMbps"] as? Int == 1_000)
        let usb = try #require(json["usb"] as? [String: Any])
        #expect(usb["negotiatedMbps"] as? Int == 10_000)
        #expect(usb["slowerThanEthernet"] as? Bool == false)
        #expect(one.usb?.advice == nil)
        let speed = try #require(json["speed"] as? [String: Any])
        #expect(speed["status"] as? String == "measured")
        #expect(speed["downMbps"] as? Int == 874 && speed["upMbps"] as? Int == 487)
    }

    @Test func strictComparisonUsesMbps() {
        let usb = USBLink.device(id: 4, mbps: 5_000)
        #expect(link(usb, "10GBase-T").usb?.slowerThanEthernet == true)
        #expect(link(usb, "5GbaseT").usb?.slowerThanEthernet == false)
        #expect(link(usb, "5GbaseT").usb?.advice == nil)
        #expect(link(usb, "2.5GBase-T").ethernetMbps == 2_500)
        #expect(link(usb, "2.5GBase-T").usb?.slowerThanEthernet == false)
        #expect(link(.device(id: 4, mbps: 1.5)).usb?.description == "1.5 Mbps negotiated")
    }

    // spectra-scenario: quick-json / Independent rates / incomplete readings
    @Test func unknownRatesAreAbsentAndNeverTriggerAdvice() throws {
        for (reading, status) in [(USBLink.device(id: 1, mbps: nil), "unknownSpeed"), (.unresolved, "unresolved")] {
            var one = link(reading)
            one.recordThroughput(NetworkQualityResult(downMbps: 320, upMbps: 320))
            let json = try fields(one)
            let usb = try #require(json["usb"] as? [String: Any])
            #expect(usb["status"] as? String == status)
            #expect(usb["negotiatedMbps"] == nil && usb["slowerThanEthernet"] == nil)
            #expect(one.wiredDescription.contains("unknown"))
            #expect(one.usb?.advice == nil)
        }
        for media in ["autoselect", "none", "0baseT", String(repeating: "9", count: 500) + "baseT"] {
            let one = link(.device(id: 1, mbps: 480), media)
            let json = try fields(one)
            #expect(json["ethernetMbps"] == nil && json["wiredSpeed"] == nil)
            #expect(one.usb?.negotiatedMbps == 480 && one.usb?.slowerThanEthernet == nil)
            #expect(one.usb?.advice == nil)
        }
    }

    @Test func noAttributionToATunnelOrOtherTransport() throws {
        for kind in [LinkKind.tunnel, .wiFi, .other] {
            let json = try fields(link(.device(id: 7, mbps: 480), kind: kind))
            #expect(json["usb"] == nil && json["ethernetMbps"] == nil && json["wiredSpeed"] == nil)
        }
        let native = link(.notUSB)
        #expect(try fields(native)["usb"] == nil)
        #expect(native.wiredDescription == "Ethernet 1000 Mbps full duplex")
    }

    @Test func aDifferentSpeedTestInterfaceCannotSupplyThisLinksThroughput() throws {
        var one = link(.device(id: 2, mbps: 480))
        one.recordThroughput(NetworkQualityResult(downMbps: 874, upMbps: 487, interfaceName: "utun4"))
        let json = try fields(one)
        let speed = try #require(json["speed"] as? [String: Any])
        #expect(speed["status"] as? String == "failed")
        #expect(speed["downMbps"] == nil && speed["upMbps"] == nil)
        #expect(one.usb?.negotiatedMbps == 480)
    }
}
