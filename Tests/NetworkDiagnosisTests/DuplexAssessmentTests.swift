import Testing
@testable import NetworkDiagnosis

struct DuplexAssessmentTests {
    @Test func `Directions that keep their speed together are independent`() {
        // Measured on a wired network: together 17.5 / 27.0, apart 15.2 / 23.1 Mbps (ratio sum 2.32).
        let verdict = DuplexAssessment.verdict(
            concurrent: NetworkQualityResult(downMbps: 17.5, upMbps: 27.0),
            sequential: NetworkQualityResult(downMbps: 15.2, upMbps: 23.1))
        #expect(verdict == .independent)
    }

    @Test func `Directions that split the capacity share one medium`() {
        let verdict = DuplexAssessment.verdict(
            concurrent: NetworkQualityResult(downMbps: 10, upMbps: 10),
            sequential: NetworkQualityResult(downMbps: 20, upMbps: 20))
        #expect(verdict == .oneDirectionAtATime)
    }

    @Test(arguments: [
        (1.0, DuplexVerdict.oneDirectionAtATime),
        (1.3, .oneDirectionAtATime),  // the boundary belongs to the shared case
        (1.5, .undetermined),
        (1.7, .independent),          // the boundary belongs to the independent case
        (2.32, .independent),
    ])
    func `Classifies the ratio sum against its thresholds`(ratioSum: Double, verdict: DuplexVerdict) {
        #expect(DuplexAssessment.verdict(ratioSum: ratioSum) == verdict)
    }

    @Test func `A failed sequential run cannot be compared`() {
        let verdict = DuplexAssessment.verdict(
            concurrent: NetworkQualityResult(downMbps: 10, upMbps: 10),
            sequential: NetworkQualityResult(downMbps: 0, upMbps: 20))
        #expect(verdict == .undetermined)
    }

    @Test func `A failed concurrent run cannot be compared either`() {
        // A direction that measured 0 together would otherwise read as a ratio sum near 1: "shared medium".
        let verdict = DuplexAssessment.verdict(
            concurrent: NetworkQualityResult(downMbps: 0, upMbps: 10),
            sequential: NetworkQualityResult(downMbps: 20, upMbps: 20))
        #expect(verdict == .undetermined)
    }

    @Test func `On Wi-Fi a split capacity points at Wi-Fi`() {
        #expect(DuplexAssessment.explanation(for: .oneDirectionAtATime, onWiFi: true).contains("Wi-Fi"))
    }

    @Test func `On Wi-Fi a split capacity also names a saturated upload as a possible cause`() {
        // An asymmetric line whose upload fills up delays the download's ACKs: the same ratio, wired or not.
        let text = DuplexAssessment.explanation(for: .oneDirectionAtATime, onWiFi: true)
        #expect(text.contains("upload"))
        #expect(!text.contains("is the bottleneck"))
    }

    @Test(arguments: [DuplexVerdict.oneDirectionAtATime, .independent, .undetermined])
    func `Off Wi-Fi the reading claims nothing about Wi-Fi`(verdict: DuplexVerdict) {
        let text = DuplexAssessment.explanation(for: verdict, onWiFi: false)
        #expect(!text.isEmpty)
        #expect(!text.contains("Wi-Fi"))
    }
}
