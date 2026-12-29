import Testing
@testable import NetworkDiagnosis

struct NetworkQualitySequentialTests {
    @Test func `Reads the per-direction responsiveness of a sequential run`() {
        let result = NetworkQualityResult.parse(
            #"{"dl_throughput":2000000,"ul_throughput":1000000,"dl_responsiveness":1500.5,"ul_responsiveness":280}"#)
        #expect(result?.downResponsivenessRPM == 1500.5)
        #expect(result?.upResponsivenessRPM == 280)
        #expect(result?.responsivenessRPM == nil)
    }

    @Test func `Says why output could not be read`() {
        #expect(NetworkQualityResult.failureReason("  \n") == "networkQuality printed nothing")
        #expect(NetworkQualityResult.failureReason("usage: x") == "networkQuality printed no JSON")
        #expect(NetworkQualityResult.failureReason(#"{"ul_throughput":1,"error_code":-1009}"#)
            == "networkQuality gave no dl_throughput (error_code -1009)")
        #expect(NetworkQualityResult.failureReason(#"{"dl_throughput":1,"ul_throughput":1}"#) == nil)
    }
}
