import Testing
@testable import NetworkDiagnosis

struct StreamScalingTests {
    // Per-second Mbps; the first sample of each run is the TCP warm-up second and is dropped.
    // Only summary statistics of the two measured networks were kept, so each series is rebuilt to
    // reproduce the measured mean and cv; the calibration test below pins them.

    /// A wired network: 1 connection 19.1 Mbps (cv 0.02), 8 connections 19.4 (cv 0.05).
    static let wiredOne = [4.0, 18.6, 19.6, 19.1, 18.6, 19.6, 19.1, 19.1, 19.1]
    static let wiredEight = [6.0, 18.35, 20.45, 18.35, 20.45, 19.4, 19.4, 18.35, 20.45]

    /// A Wi-Fi network: 1 connection 13 Mbps climbing and collapsing (cv 0.47), 8 connections 47 (cv 0.14).
    static let wifiOne = [1.0, 4.5, 8.8, 13.8, 18.9, 22.3, 12.2, 7.1, 16.4]
    static let wifiEight = [9.0, 38.3, 55.7, 47, 38.3, 55.7, 47, 47, 47]

    @Test(arguments: [
        (wiredOne, 19.1, 0.02),
        (wiredEight, 19.4, 0.05),
        (wifiOne, 13.0, 0.47),
        (wifiEight, 47.0, 0.14),
    ])
    func `Calibration series reproduce the measured mean and cv`(series: [Double], mean: Double, cv: Double) throws {
        let steady = StreamScaling.steady(series)
        #expect(abs(try #require(StreamScaling.mean(steady)) - mean) < 0.01)
        #expect(abs(try #require(StreamScaling.coefficientOfVariation(steady)) - cv) < 0.005)
    }

    @Test func `A flat total that does not grow with connections is a fixed ceiling`() {
        #expect(StreamScaling.verdict(oneStream: Self.wiredOne, eightStreams: Self.wiredEight) == .fixedCeiling)
    }

    @Test func `A single unsteady connection that more connections outrun is loss-limited`() {
        #expect(StreamScaling.verdict(oneStream: Self.wifiOne, eightStreams: Self.wifiEight) == .lossLimited)
    }

    @Test func `Flat connections whose total scales with their number are capped per connection`() {
        let one = [2.0, 10, 10.2, 9.8, 10, 10, 10.2, 9.8, 10]
        let eight = [20.0, 80, 81, 79, 80, 80, 81, 79, 80]
        #expect(StreamScaling.verdict(oneStream: one, eightStreams: eight) == .perConnectionCap)
    }

    @Test func `Unsteady rates that do not scale have no clear shape`() {
        let one = [2.0, 20, 8, 25, 10, 30, 12, 22, 9]
        let eight = [3.0, 22, 9, 28, 11, 33, 13, 24, 10]
        #expect(StreamScaling.verdict(oneStream: one, eightStreams: eight) == .undetermined)
    }

    @Test func `No data on the single connection has no clear shape`() {
        #expect(StreamScaling.verdict(oneStream: [0, 0, 0], eightStreams: Self.wiredEight) == .undetermined)
        #expect(StreamScaling.verdict(oneStream: [], eightStreams: []) == .undetermined)
    }

    @Test(arguments: [
        (scaling: 0.8, cvOne: 0.05, cvEight: 0.05, verdict: StreamVerdict.fixedCeiling),
        (scaling: 0.79, cvOne: 0.05, cvEight: 0.05, verdict: .undetermined),  // 8 far worse than 1: not a ceiling
        (scaling: 0.4, cvOne: 0.05, cvEight: 0.05, verdict: .undetermined),
        (scaling: 1.3, cvOne: 0.5, cvEight: 0.15, verdict: .fixedCeiling),
        (scaling: 1.31, cvOne: 0.05, cvEight: 0.05, verdict: .undetermined),
        (scaling: 1.3, cvOne: 0.05, cvEight: 0.16, verdict: .undetermined),
        (scaling: 3.0, cvOne: 0.15, cvEight: 0.05, verdict: .perConnectionCap),
        (scaling: 2.9, cvOne: 0.05, cvEight: 0.05, verdict: .undetermined),
        (scaling: 1.5, cvOne: 0.31, cvEight: 0.10, verdict: .lossLimited),
        (scaling: 1.5, cvOne: 0.30, cvEight: 0.10, verdict: .undetermined),
        (scaling: 1.49, cvOne: 0.5, cvEight: 0.10, verdict: .undetermined),
    ])
    func `Classifies against each threshold`(scaling: Double, cvOne: Double, cvEight: Double, verdict: StreamVerdict) {
        #expect(StreamScaling.verdict(scaling: scaling, cvOne: cvOne, cvEight: cvEight) == verdict)
    }

    @Test func `The warm-up second does not make a flat run look unsteady`() throws {
        let cv = try #require(StreamScaling.coefficientOfVariation(StreamScaling.steady(Self.wiredOne)))
        #expect(cv < 0.05)
    }

    @Test func `Steady samples drop only the first second`() {
        #expect(StreamScaling.steady([1, 2, 3]) == [2, 3])
        #expect(StreamScaling.steady([]) == [])
    }

    @Test func `No clear shape does not claim congestion`() {
        // Flat curves with a middling ratio (×2.5) land here too, so the text cannot say "unsteady".
        #expect(!StreamScaling.explanation(for: .undetermined).contains("congestion"))
    }

    @Test func `The loss-limited reading names slow ramp-up as another cause`() {
        // Nothing here measures loss; one TCP connection still ramping up on a long path looks the same.
        #expect(StreamScaling.explanation(for: .lossLimited).contains("ramping up"))
    }

    @Test(arguments: [StreamVerdict.fixedCeiling, .perConnectionCap, .lossLimited, .undetermined])
    func `Every verdict has an explanation`(verdict: StreamVerdict) {
        #expect(!StreamScaling.explanation(for: verdict).isEmpty)
    }
}
