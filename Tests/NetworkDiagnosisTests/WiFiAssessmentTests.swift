import Testing
@testable import NetworkDiagnosis

struct WiFiAssessmentTests {
    @Test(arguments: [
        (rssi: -34, noise: -95, strong: true),   // excellent signal, quiet channel
        (rssi: -67, noise: -95, strong: true),   // at the -67 dBm threshold
        (rssi: -72, noise: -95, strong: false),  // signal too weak
        (rssi: -60, noise: -75, strong: false),  // signal fine but SNR only 15 dB
    ])
    func `Classifies link strength by signal and SNR`(rssi: Int, noise: Int, strong: Bool) {
        #expect(WiFiAssessment.isStrong(rssiDBm: rssi, noiseDBm: noise) == strong)
    }

    @Test func `Weak Wi-Fi that carries no traffic is not told to switch to Ethernet`() {
        let text = WiFiAssessment.advice(rssiDBm: -78, noiseDBm: -95, inUse: false)
        #expect(text.contains("weak"))
        #expect(!text.contains("Ethernet"))
        // Off the default route is not proof Wi-Fi is idle: a VPN tunnel may still ride on it.
        #expect(!text.contains("does not affect"))
    }

    @Test func `Weak Wi-Fi that carries the traffic is told to move closer or use Ethernet`() {
        let text = WiFiAssessment.advice(rssiDBm: -78, noiseDBm: -95, inUse: true)
        #expect(text.contains("Ethernet"))
    }

    @Test(arguments: [true, false])
    func `Strong Wi-Fi reads as not the problem either way`(inUse: Bool) {
        #expect(WiFiAssessment.advice(rssiDBm: -40, noiseDBm: -95, inUse: inUse).contains("strong signal"))
    }
}
