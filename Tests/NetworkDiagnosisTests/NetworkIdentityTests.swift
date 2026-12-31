import Testing
@testable import NetworkDiagnosis

struct LinkRouteTests {
    @Test func `Reads a route with and without a gateway`() {
        let via = "   route to: 1.1.1.1\n    gateway: 192.0.2.1\n  interface: en15\n      flags: <UP,GATEWAY>\n"
        #expect(LinkRoute.parse(via) == LinkRoute(interface: "en15", gateway: "192.0.2.1"))
        // A VPN often installs its routes without a gateway.
        #expect(LinkRoute.parse("   route to: 1.1.1.1\n  interface: utun4\n") == LinkRoute(interface: "utun4", gateway: nil))
        #expect(LinkRoute.parse("route: writing to routing socket: not in table") == nil)
    }
}

struct NetworkIdentityTests {
    private let cable = LinkRoute(interface: "en15", gateway: "192.0.2.1")
    private let overWiFi = LinkRoute(interface: "en0", gateway: "192.0.2.1")

    private func identity(
        _ route: LinkRoute, _ kind: LinkKind = .wired, wiFi: CurrentWiFiName.Reading? = nil, under: [LinkRoute] = []
    ) -> NetworkIdentity {
        NetworkIdentity(route: route, kind: kind, wiFiName: wiFi, underlying: under)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / unplugging the cable
    @Test func `Another interface, gateway or kind is another network`() {
        let start = identity(cable)
        #expect(start.continuity(to: identity(overWiFi, .wiFi, wiFi: .name("A"))) == .changed)
        #expect(start.continuity(to: identity(LinkRoute(interface: "en15", gateway: "198.51.100.1"))) == .changed)
        #expect(start.continuity(to: identity(cable, .other)) == .changed)
        #expect(start.continuity(to: nil) == .changed)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / Wi-Fi changes while the cable is measured
    @Test func `On a cable the Wi-Fi name does not matter`() {
        #expect(identity(cable, wiFi: .name("A")).continuity(to: identity(cable, wiFi: .name("B"))) == .same)
        #expect(identity(cable, wiFi: .hidden).continuity(to: identity(cable)) == .same)
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / another Wi-Fi with the same gateway address
    @Test func `On Wi-Fi and through a tunnel the name counts too`() {
        for kind in [LinkKind.wiFi, .tunnel] {
            let a = identity(overWiFi, kind, wiFi: .name("A"))
            #expect(a.continuity(to: a) == .same)
            #expect(a.continuity(to: identity(overWiFi, kind, wiFi: .name("B"))) == .changed)
            #expect(a.continuity(to: identity(overWiFi, kind, wiFi: .hidden)) == .unknown)
        }
    }

    // spectra-scenario: network-in-use / A switch during the test is noticed / the cable is pulled under a VPN
    @Test func `A tunnel whose links underneath changed is another network`() {
        let vpn = LinkRoute(interface: "utun4", gateway: nil)
        let start = identity(vpn, .tunnel, wiFi: .name("A"), under: [cable, overWiFi])
        #expect(start.continuity(to: identity(vpn, .tunnel, wiFi: .name("A"), under: [overWiFi])) == .changed)
        #expect(start.continuity(to: identity(vpn, .tunnel, wiFi: .name("A"), under: [cable, overWiFi])) == .same)
    }

    @Test func `A tunnel on a Mac without Wi-Fi is judged by its route`() {
        let tunnel = identity(LinkRoute(interface: "utun4", gateway: "192.0.2.1"), .tunnel, wiFi: .notConnected, under: [cable])
        #expect(tunnel.continuity(to: tunnel) == .same)
    }
}
