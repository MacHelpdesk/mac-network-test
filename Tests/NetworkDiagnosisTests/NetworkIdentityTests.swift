import Testing
@testable import NetworkDiagnosis

struct NetworkIdentityTests {
    private func identity(
        _ interface: String = "en15", _ gateway: String = "192.0.2.1", _ kind: LinkKind = .wired,
        wiFi: CurrentWiFiName.Reading? = nil
    ) -> NetworkIdentity {
        NetworkIdentity(route: DefaultRoute(gateway: gateway, interface: interface), kind: kind, wiFiName: wiFi)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / unplugging the cable
    @Test func `Another interface or another gateway is another network`() {
        #expect(identity().continuity(to: identity("en0", "192.0.2.1", .wiFi, wiFi: .name("A"))) == .changed)
        #expect(identity().continuity(to: identity("en15", "198.51.100.1")) == .changed)
        #expect(identity().continuity(to: nil) == .changed)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / Wi-Fi changes while the cable is measured
    @Test func `On a cable the Wi-Fi name does not matter`() {
        #expect(identity(wiFi: .name("A")).continuity(to: identity(wiFi: .name("B"))) == .same)
        #expect(identity(wiFi: .hidden).continuity(to: identity()) == .same)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / another Wi-Fi with the same gateway address
    @Test func `On Wi-Fi and through a tunnel the name counts too`() {
        for kind in [LinkKind.wiFi, .tunnel] {
            let a = identity("x0", "192.0.2.1", kind, wiFi: .name("A"))
            #expect(a.continuity(to: a) == .same)
            #expect(a.continuity(to: identity("x0", "192.0.2.1", kind, wiFi: .name("B"))) == .changed)
            #expect(a.continuity(to: identity("x0", "192.0.2.1", kind, wiFi: .hidden)) == .unknown)
        }
    }

    @Test func `A tunnel on a Mac without Wi-Fi is judged by its route`() {
        let tunnel = identity("utun4", "192.0.2.1", .tunnel, wiFi: .notConnected)
        #expect(tunnel.continuity(to: tunnel) == .same)
    }
}
