import Testing
@testable import NetworkDiagnosis

struct ProbeArgumentsTests {
    // spectra-scenario: network-in-use / Every measurement uses the chosen interface / a chosen interface reaches each command
    @Test func `A chosen interface is passed to every command`() {
        #expect(ProbeArguments.route(interface: "en0") == ["-n", "get", "-ifscope", "en0", "default"])
        #expect(ProbeArguments.ping(host: "192.0.2.1", count: 50, seconds: 13, interface: "en0")
            == ["-c", "50", "-i", "0.2", "-t", "13", "-q", "-b", "en0", "192.0.2.1"])
        #expect(ProbeArguments.speed(interface: "en0") == ["-c", "-s", "-I", "en0"])
    }

    // spectra-scenario: network-in-use / Every measurement uses the chosen interface / nothing chosen
    @Test func `Without a choice macOS picks the way, so a VPN is not bypassed`() {
        // The route of the host that is measured: some VPNs leave the default route on the physical link.
        #expect(ProbeArguments.route(interface: nil) == ["-n", "get", "1.1.1.1"])
        #expect(ProbeArguments.ping(host: "192.0.2.1", count: 50, seconds: 13, interface: nil)
            == ["-c", "50", "-i", "0.2", "-t", "13", "-q", "192.0.2.1"])
        #expect(ProbeArguments.speed(interface: nil) == ["-c", "-s"])
    }
}
