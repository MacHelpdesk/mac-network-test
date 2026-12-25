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

    @Test(arguments: HopVerdict.allCases, [true, false])
    func `Every verdict has an explanation on either link`(verdict: HopVerdict, onWiFi: Bool) {
        #expect(!HopDiagnosis.explanation(for: verdict, onWiFi: onWiFi).isEmpty)
    }
}
