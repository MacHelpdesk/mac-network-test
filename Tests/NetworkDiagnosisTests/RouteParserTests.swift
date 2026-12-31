import Testing
@testable import NetworkDiagnosis

struct RouteParserTests {
    @Test func `Reads gateway and interface of the default route`() throws {
        let output = """
               route to: default
            destination: default
                   mask: default
                gateway: 192.0.2.254
              interface: en14
                  flags: <UP,GATEWAY,DONE,STATIC,PRCLONING,GLOBAL>
            """
        let route = try #require(RouteParser.parseDefault(output))
        #expect(route == DefaultRoute(gateway: "192.0.2.254", interface: "en14"))
    }

    @Test func `No default route returns nil`() {
        #expect(RouteParser.parseDefault("route: writing to routing socket: not in table") == nil)
    }

    @Test(arguments: [
        ("utun4", true),
        ("ipsec0", true),
        ("ppp0", true),
        ("en0", false),
        ("en14", false),
        ("bridge100", false),
    ])
    func `Recognizes tunnel interfaces by name`(interface: String, tunnel: Bool) {
        #expect(DefaultRoute(gateway: "192.0.2.254", interface: interface).isTunnel == tunnel)
    }
}
