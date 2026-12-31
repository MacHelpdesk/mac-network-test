import Testing
@testable import NetworkDiagnosis

struct CurrentWiFiNameTests {
    private func json(_ interfaces: String) -> String {
        #"{"SPAirPortDataType":[{"spairport_airport_interfaces":[\#(interfaces)]}]}"#
    }

    @Test func `Reads the name of the network the interface is on`() {
        let output = json(#"""
        {"_name":"en0","spairport_current_network_information":{"_name":"Example Wi-Fi","spairport_network_rate":1200}},
        {"_name":"awdl0","spairport_current_network_information":{"spairport_network_type":"x"}}
        """#)
        #expect(CurrentWiFiName.parse(output, interface: "en0") == .name("Example Wi-Fi"))
    }

    @Test func `Does not take the name of another interface`() {
        let output = json(#"{"_name":"en1","spairport_current_network_information":{"_name":"Other"}}"#)
        #expect(CurrentWiFiName.parse(output, interface: "en0") == .unreadable)
    }

    @Test func `A redacted or missing name is hidden, not absent`() {
        let redacted = json(#"{"_name":"en0","spairport_current_network_information":{"_name":"<redacted>"}}"#)
        let missing = json(#"{"_name":"en0","spairport_current_network_information":{"spairport_network_rate":1}}"#)
        #expect(CurrentWiFiName.parse(redacted, interface: "en0") == .hidden)
        #expect(CurrentWiFiName.parse(missing, interface: "en0") == .hidden)
    }

    @Test func `An interface without a current network is not connected`() {
        #expect(CurrentWiFiName.parse(json(#"{"_name":"en0"}"#), interface: "en0") == .notConnected)
    }

    @Test func `Output that is not the expected JSON is unreadable`() {
        #expect(CurrentWiFiName.parse("", interface: "en0") == .unreadable)
        #expect(CurrentWiFiName.parse("{}", interface: "en0") == .unreadable)
    }

    @Test func `Compares the names read before and after`() {
        #expect(CurrentWiFiName.continuity(before: .name("A"), after: .name("A")) == .same)
        #expect(CurrentWiFiName.continuity(before: .name("A"), after: .name("B")) == .changed)
        #expect(CurrentWiFiName.continuity(before: .name("A"), after: .notConnected) == .changed)
        #expect(CurrentWiFiName.continuity(before: .name("A"), after: .hidden) == .unknown)
        #expect(CurrentWiFiName.continuity(before: .hidden, after: .hidden) == .unknown)
        #expect(CurrentWiFiName.continuity(before: .notConnected, after: .notConnected) == .same)
    }
}
