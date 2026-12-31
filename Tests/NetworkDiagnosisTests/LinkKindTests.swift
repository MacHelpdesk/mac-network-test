import Testing
@testable import NetworkDiagnosis

struct LinkKindTests {
    // spectra-scenario: network-in-use / The report says which link was measured / each kind of link is told apart
    @Test func `Tells Wi-Fi, wired links and tunnels apart`() {
        #expect(LinkKind(interface: "en0", isWiFi: true, isEthernet: false) == .wiFi)
        #expect(LinkKind(interface: "en15", isWiFi: false, isEthernet: true) == .wired)
        #expect(LinkKind(interface: "utun4", isWiFi: false, isEthernet: false) == .tunnel)
        #expect(LinkKind(interface: "ipsec0", isWiFi: false, isEthernet: false) == .tunnel)
        #expect(LinkKind(interface: "bridge0", isWiFi: false, isEthernet: false) == .other)
    }
}

struct WiredLinkTests {
    // spectra-scenario: network-in-use / The report says which link was measured / the speed of a wired link
    @Test(arguments: [
        ("1000baseT", ["full-duplex"], "1000 Mbps full duplex"),
        ("100baseTX", ["half-duplex"], "100 Mbps half duplex"),
        ("2500Base-T", ["full-duplex", "flow-control"], "2500 Mbps full duplex"),
        ("10GbaseT", ["full-duplex"], "10000 Mbps full duplex"),
        ("2.5GBase-T", [], "2500 Mbps"),
    ])
    func `Reads speed and duplex from the media type`(subtype: String, options: [String], expected: String) {
        #expect(WiredLink.describe(mediaSubtype: subtype, options: options) == expected)
    }

    @Test func `A media type without a speed gives nothing to print`() {
        #expect(WiredLink.describe(mediaSubtype: "autoselect", options: ["full-duplex"]) == nil)
        #expect(WiredLink.describe(mediaSubtype: "none", options: []) == nil)
        #expect(WiredLink.describe(mediaSubtype: "", options: []) == nil)
    }
}
