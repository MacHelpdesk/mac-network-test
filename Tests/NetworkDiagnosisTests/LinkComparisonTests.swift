import Testing
@testable import NetworkDiagnosis

struct LinkComparisonTests {
    private func column(
        _ kind: LinkKind, _ hops: HopVerdict?, tcp: TCPVerdict = .healthy, gateway: String = "192.0.2.1",
        down: Double? = nil
    ) -> LinkComparison.Link {
        LinkComparison.Link(
            title: "\(kind)", kind: kind, gateway: gateway, trouble: LinkComparison.trouble(hops: hops, tcp: tcp),
            pingsBlocked: hops == .internetUnmeasurable,
            cells: ["1.0 ms, loss 0.0%", down.map { "\($0) Mbps" }])
    }

    @Test func `Trouble is placed by pings and connections together`() {
        #expect(LinkComparison.trouble(hops: .healthy, tcp: .healthy) == LinkComparison.Trouble.none)
        #expect(LinkComparison.trouble(hops: .gatewayDeprioritizesICMP, tcp: .healthy) == LinkComparison.Trouble.none)
        #expect(LinkComparison.trouble(hops: .localCongestion, tcp: .localLink) == .onLink)
        #expect(LinkComparison.trouble(hops: .localCongestion, tcp: .healthy) == .onLink)
        #expect(LinkComparison.trouble(hops: .healthy, tcp: .localLink) == .onLink)
        #expect(LinkComparison.trouble(hops: .healthy, tcp: .pastGateway) == .pastGateway)
        #expect(LinkComparison.trouble(hops: .upstreamProblem, tcp: .healthy) == .pastGateway)
        // One of the two reached the gateway, so it places the trouble.
        #expect(LinkComparison.trouble(hops: .upstreamProblem, tcp: .gatewayUnmeasurable) == .pastGateway)
        #expect(LinkComparison.trouble(hops: .gatewayUnmeasurable, tcp: .pastGateway) == .pastGateway)
    }

    @Test func `Trouble that pings and connections do not place, or place differently, stays unplaced`() {
        #expect(LinkComparison.trouble(hops: .gatewayUnmeasurable, tcp: .healthy) == .unplaced)
        #expect(LinkComparison.trouble(hops: .healthy, tcp: .gatewayUnmeasurable) == .unplaced)
        #expect(LinkComparison.trouble(hops: .upstreamProblem, tcp: .localLink) == .unplaced)
        #expect(LinkComparison.trouble(hops: .localCongestion, tcp: .pastGateway) == .unplaced)
    }

    @Test func `An internet host that answers no pings leaves the judgment to the connections`() {
        #expect(LinkComparison.trouble(hops: .internetUnmeasurable, tcp: .healthy) == LinkComparison.Trouble.none)
        #expect(LinkComparison.trouble(hops: .internetUnmeasurable, tcp: .localLink) == .onLink)
        #expect(LinkComparison.trouble(hops: .internetUnmeasurable, tcp: .pastGateway) == .pastGateway)
        #expect(LinkComparison.trouble(hops: .internetUnmeasurable, tcp: .gatewayUnmeasurable) == .unplaced)
    }

    @Test func `A Mac that fails on its own, or unread pings, place nothing`() {
        #expect(LinkComparison.trouble(hops: .healthy, tcp: .thisMac) == nil)
        #expect(LinkComparison.trouble(hops: nil, tcp: .healthy) == nil)
    }

    // spectra-scenario: network-in-use / Wired and Wi-Fi side by side / only one link is in trouble
    @Test func `Trouble on one link says where it is`() throws {
        let onWiFi = try #require(LinkComparison.conclusion([column(.wired, .healthy), column(.wiFi, .localCongestion)]))
        #expect(onWiFi.contains("only the Wi-Fi has trouble, and it starts before its gateway"))
        let pastWired = try #require(LinkComparison.conclusion([column(.wired, .upstreamProblem), column(.wiFi, .healthy)]))
        #expect(pastWired.contains("only the wired link has trouble, and it starts past its gateway"))
        #expect(!pastWired.contains("cable"))
        let unplaced = try #require(LinkComparison.conclusion([column(.wiFi, .gatewayUnmeasurable), column(.wired, .healthy)]))
        #expect(unplaced.contains("only the Wi-Fi has trouble; its pings and connections do not show where it starts"))
        for text in [onWiFi, pastWired, unplaced] { #expect(text.contains("run again")) }
    }

    // spectra-scenario: network-in-use / Wired and Wi-Fi side by side / both links or neither
    @Test func `Trouble on both links, or on neither`() {
        #expect(LinkComparison.conclusion([column(.wired, .upstreamProblem), column(.wiFi, .localCongestion)])?
            .contains("both links have trouble") == true)
        #expect(LinkComparison.conclusion([column(.wired, .healthy), column(.wiFi, .healthy)])?
            .contains("neither link has trouble") == true)
    }

    // spectra-scenario: network-in-use / Blocked pings are not called good pings / one link blocks pings
    @Test func `Blocked pings are not called good pings`() {
        let one = LinkComparison.conclusion([column(.wired, .internetUnmeasurable), column(.wiFi, .healthy)])
        #expect(one?.contains("no internet pings came back on the wired link") == true)
        #expect(one?.contains("neither link has trouble") == false)
        let both = LinkComparison.conclusion([column(.wired, .internetUnmeasurable), column(.wiFi, .internetUnmeasurable)])
        #expect(both?.contains("no internet pings came back on either") == true)
        let other = LinkComparison.conclusion([column(.wired, .upstreamProblem), column(.wiFi, .internetUnmeasurable)])
        #expect(other?.contains("only the wired link has trouble") == true)
        #expect(other?.contains("No internet pings came back on the Wi-Fi") == true)
        let mirrored = LinkComparison.conclusion([column(.wired, .internetUnmeasurable), column(.wiFi, .localCongestion)])
        #expect(mirrored?.contains("No internet pings came back on the wired link") == true)
        #expect(LinkComparison.conclusion([column(.wired, .healthy), column(.wiFi, .localCongestion)])?
            .contains("No internet pings") == false)
    }

    @Test func `No conclusion without one cable and one Wi-Fi that were both read`() {
        #expect(LinkComparison.conclusion([column(.wired, nil), column(.wiFi, .healthy)]) == nil)
        #expect(LinkComparison.conclusion([column(.wired, .healthy), column(.wired, .healthy)]) == nil)
        #expect(LinkComparison.conclusion([column(.wired, .healthy)]) == nil)
        #expect(LinkComparison.conclusion(
            [column(.wired, .healthy), column(.wired, .upstreamProblem), column(.wiFi, .healthy)]) == nil)
    }

    // spectra-scenario: network-in-use / Wired and Wi-Fi side by side / different gateways
    @Test func `Different gateways are said, without their addresses`() {
        let text = LinkComparison.conclusion([column(.wired, .healthy), column(.wiFi, .localCongestion, gateway: "198.51.100.1")])
        #expect(text?.contains("different gateways") == true)
        #expect(text?.contains("198.51") == false)
        let same = LinkComparison.conclusion([column(.wired, .healthy), column(.wiFi, .localCongestion)])
        #expect(same?.contains("different gateways") == false)
        let both = LinkComparison.conclusion(
            [column(.wired, .localCongestion), column(.wiFi, .localCongestion, gateway: "198.51.100.1")])
        #expect(both?.contains("different gateways") == true)
        #expect(both?.contains("such as the router") == false)
    }

    @Test func `The table lines up and shows what was not measured`() {
        let lines = LinkComparison.table(
            rows: ["ping internet", "download"],
            links: [column(.wired, .healthy, down: 337.6), column(.wiFi, .healthy)])
        #expect(lines == [
            "                wired              wiFi",
            "ping internet   1.0 ms, loss 0.0%  1.0 ms, loss 0.0%",
            "download        337.6 Mbps         -",
        ])
    }
}
