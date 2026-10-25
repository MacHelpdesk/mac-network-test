import Testing
@testable import NetworkDiagnosis

struct HopExplanationTests {
    @Test func `Local congestion on a wired link does not blame Wi-Fi`() {
        let text = HopDiagnosis.explanation(for: .localCongestion, onWiFi: false)
        #expect(text.contains("wired"))
        #expect(!text.contains("Wi-Fi"))
        #expect(!text.contains("Ethernet"))
    }

    @Test func `Local congestion on Wi-Fi points at Wi-Fi and suggests Ethernet`() {
        let text = HopDiagnosis.explanation(for: .localCongestion, onWiFi: true)
        #expect(text.contains("Wi-Fi"))
        #expect(text.contains("Ethernet"))
    }

    @Test(arguments: HopVerdict.allCases, [true, false])
    func `Every verdict has an explanation on either link`(verdict: HopVerdict, onWiFi: Bool) {
        #expect(!HopDiagnosis.explanation(for: verdict, onWiFi: onWiFi).isEmpty)
    }
}
