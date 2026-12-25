import Testing
@testable import NetworkDiagnosis

struct HopExplanationTests {
    @Test func `Local congestion off Wi-Fi claims no link type and gives no Wi-Fi advice`() {
        // Off Wi-Fi covers Ethernet, VPN tunnels, tethering and an unreadable Wi-Fi probe alike.
        let text = HopDiagnosis.explanation(for: .localCongestion, onWiFi: false)
        #expect(text.contains("local network"))
        #expect(!text.contains("wired"))
        #expect(!text.contains("Wi-Fi"))
        #expect(!text.contains("Ethernet"))
    }

    @Test func `Local congestion on Wi-Fi points at Wi-Fi and suggests Ethernet`() {
        let text = HopDiagnosis.explanation(for: .localCongestion, onWiFi: true)
        #expect(text.contains("Wi-Fi"))
        #expect(text.contains("Ethernet"))
    }

    @Test(arguments: [true, false])
    func `Unmeasurable gateway names the local link among the possible causes`(onWiFi: Bool) {
        // Internet pings cross the local link too, so a silent gateway cannot rule it out.
        let text = HopDiagnosis.explanation(for: .gatewayUnmeasurable, onWiFi: onWiFi)
        #expect(text.contains("local link"))
        #expect(!text.contains("Wi-Fi"))
        #expect(!text.contains("Ethernet"))
    }

    @Test(arguments: [true, false])
    func `Unmeasurable internet names blocked pings and claims no loss, delay or location`(onWiFi: Bool) {
        let text = HopDiagnosis.explanation(for: .internetUnmeasurable, onWiFi: onWiFi)
        #expect(text.contains("blocking"))
        #expect(text.contains("cannot judge the path"))
        #expect(!text.contains("lossy or slow"))
        #expect(!text.contains("past the gateway"))
        #expect(!text.contains("Wi-Fi"))
        #expect(!text.contains("Ethernet"))
    }

    @Test func `Behind a tunnel the far end's delay is not read as local congestion`() {
        // Measured with a VPN on (stddev and minimum constructed): the tunnel's far end is farther than 1.1.1.1.
        let gateway = PingStats(transmitted: 50, received: 50, lossPercent: 0.0,
                                roundTrip: RoundTrip(minMs: 12.0, avgMs: 53.1, maxMs: 155.9, stddevMs: 30.0))
        let internet = PingStats(transmitted: 50, received: 50, lossPercent: 0.0,
                                 roundTrip: RoundTrip(minMs: 12.0, avgMs: 36.7, maxMs: 129.9, stddevMs: 25.0))
        let text = HopDiagnosis.reading(
            gateway: gateway, internet: internet,
            route: DefaultRoute(gateway: "192.0.2.1", interface: "utun4"), onWiFi: false)
        #expect(text.contains("VPN"))
        #expect(text.contains("far end of the tunnel"))
        #expect(!text.contains("overloaded"))
        #expect(!text.contains("trouble starts at"))
        #expect(!text.contains("Wi-Fi"))
    }

    @Test(arguments: [
        // Constructed cases: the tunnel's far end answers, and neither hop answers.
        PingStats(transmitted: 50, received: 50, lossPercent: 0.0,
                  roundTrip: RoundTrip(minMs: 12.0, avgMs: 53.1, maxMs: 155.9, stddevMs: 30.0)),
        PingStats(transmitted: 50, received: 0, lossPercent: 100.0, roundTrip: nil),
    ])
    func `Behind a tunnel a silent internet host is named as such, not as a measured path`(gateway: PingStats) {
        let internet = PingStats(transmitted: 50, received: 0, lossPercent: 100.0, roundTrip: nil)
        let text = HopDiagnosis.reading(
            gateway: gateway, internet: internet,
            route: DefaultRoute(gateway: "192.0.2.1", interface: "utun4"), onWiFi: false)
        #expect(text.contains("far end of the tunnel"))
        #expect(text.contains("disconnect the VPN"))
        #expect(text.contains("blocking"))
        #expect(text.contains("cannot judge the path"))
        #expect(!text.contains("measure the path"))
    }

    @Test(arguments: [true, false])
    func `Off a tunnel the reading is the hop verdict's explanation`(onWiFi: Bool) {
        let gateway = PingStats(transmitted: 50, received: 50, lossPercent: 0.0,
                                roundTrip: RoundTrip(minMs: 4.394, avgMs: 39.383, maxMs: 274.311, stddevMs: 51.486))
        let internet = PingStats(transmitted: 50, received: 50, lossPercent: 0.0,
                                 roundTrip: RoundTrip(minMs: 11.318, avgMs: 47.919, maxMs: 159.470, stddevMs: 35.494))
        let text = HopDiagnosis.reading(
            gateway: gateway, internet: internet,
            route: DefaultRoute(gateway: "192.0.2.254", interface: "en0"), onWiFi: onWiFi)
        #expect(text == HopDiagnosis.explanation(for: .localCongestion, onWiFi: onWiFi))
    }

    @Test(arguments: HopVerdict.allCases, [true, false])
    func `Every verdict has an explanation on either link`(verdict: HopVerdict, onWiFi: Bool) {
        #expect(!HopDiagnosis.explanation(for: verdict, onWiFi: onWiFi).isEmpty)
    }
}
