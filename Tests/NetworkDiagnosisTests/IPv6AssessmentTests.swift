import Testing
@testable import NetworkDiagnosis

struct IPv6AssessmentTests {
    @Test(arguments: [
        ("2001:db8::1", true),
        ("3fff::1", true),        // RFC 9637 documentation prefix, outside 2001::/16
        ("fe80::1%en0", false),   // link-local, with a scope suffix
        ("fd00::1", false),       // unique local
        ("::1", false),
        ("ff02::1", false),       // multicast
        ("::", false),
        ("::ffff:192.0.2.1", false),
        ("192.0.2.1", false),
        ("not an address", false),
    ])
    func `Only 2000::/3 counts as a global IPv6 address`(address: String, global: Bool) {
        #expect(IPv6Assessment.isGlobalUnicast(address) == global)
    }

    @Test(arguments: [
        ("::ffff:192.0.2.1", true),
        ("2001:db8::1", false),
        ("192.0.2.1", false),
        ("garbage", false),
    ])
    func `Recognizes IPv4-mapped addresses`(address: String, mapped: Bool) {
        #expect(IPv6Assessment.isIPv4Mapped(address) == mapped)
    }

    @Test(arguments: [
        ("0.012345 2001:db8::1", true),
        ("0.012345 ::ffff:192.0.2.1", false),  // the connection really went over IPv4
        ("0.012345 192.0.2.1", false),
        ("0.000000 ", false),                  // no handshake: no route, or timed out
        ("0.000000 2001:db8::1", false),
        ("", false),
        ("garbage", false),
    ])
    func `Counts a connection only when the handshake finished over real IPv6`(curlOutput: String, connected: Bool) {
        #expect(IPv6Assessment.connected(curlOutput: curlOutput) == connected)
    }

    @Test(arguments: [
        (hasGlobalAddress: true, connected: true, status: IPv6Status.working),
        (hasGlobalAddress: false, connected: true, status: .working),  // e.g. a tunnel without a global address here
        (hasGlobalAddress: true, connected: false, status: .broken),
        (hasGlobalAddress: false, connected: false, status: .none),
    ])
    func `Classifies IPv6 from address and connection`(hasGlobalAddress: Bool, connected: Bool, status: IPv6Status) {
        #expect(IPv6Assessment.status(hasGlobalAddress: hasGlobalAddress, connected: connected) == status)
    }

    @Test(arguments: [
        ([IPFamily](), ResolverOrder.unknown),
        ([.v6, .v4], .ipv6First),
        ([.v6], .ipv6First),
        ([.v4, .v4, .v6, .v6], .ipv4First),
        ([.v4, .v4], .ipv4Only),
    ])
    func `Reads which protocol ordinary apps try first`(families: [IPFamily], order: ResolverOrder) {
        #expect(IPv6Assessment.resolverOrder(families) == order)
    }

    @Test func `IPv6 assigned but timing out, IPv4 first, does not affect ordinary apps`() {
        // Measured on a hotel wired network: global address, `curl` to the literal target timed out.
        let status = IPv6Assessment.status(
            hasGlobalAddress: true, connected: IPv6Assessment.connected(curlOutput: "0.000000 "))
        let order = IPv6Assessment.resolverOrder([.v4, .v4, .v6, .v6])
        #expect(status == .broken)
        #expect(IPv6Assessment.explanation(for: status, resolver: order).contains("not affected"))
    }

    @Test func `No global address and only IPv4 answers reads as no IPv6`() {
        // Measured behind a VPN: no global address anywhere, the literal target failed at once,
        // and the resolver returned IPv4 only.
        let status = IPv6Assessment.status(
            hasGlobalAddress: false, connected: IPv6Assessment.connected(curlOutput: "0.000000 "))
        #expect(status == .none)
        #expect(IPv6Assessment.resolverOrder([.v4, .v4]) == .ipv4Only)
    }

    @Test func `Broken IPv6 tried first warns that connections may stall`() {
        #expect(IPv6Assessment.explanation(for: .broken, resolver: .ipv6First).contains("stall"))
    }

    @Test(arguments: [ResolverOrder.ipv4First, .ipv4Only])
    func `Broken IPv6 with IPv4 tried first is harmless for ordinary apps`(order: ResolverOrder) {
        #expect(IPv6Assessment.explanation(for: .broken, resolver: order).contains("not affected"))
    }

    @Test func `No IPv6 says there is no way around evening IPv4 congestion`() {
        #expect(IPv6Assessment.explanation(for: .none, resolver: .ipv4Only).contains("congest"))
    }

    @Test func `Working IPv6 that the resolver never returns is not used by ordinary apps`() {
        let text = IPv6Assessment.explanation(for: .working, resolver: .ipv4Only)
        #expect(text.contains("IPv4"))
        #expect(text.contains("not use"))
    }

    @Test(arguments: [IPv6Status.none, .broken, .working])
    func `Every status has an explanation for every resolver order`(status: IPv6Status) {
        for order in [ResolverOrder.ipv6First, .ipv4First, .ipv4Only, .unknown] {
            #expect(!IPv6Assessment.explanation(for: status, resolver: order).isEmpty)
        }
    }
}
