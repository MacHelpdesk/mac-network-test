import Testing
@testable import NetworkDiagnosis

// spec-example: network-probe / all fields present
// spec-example: network-probe / responsiveness absent
struct NetworkQualityFieldsTests {
    @Test func `All fields present are read`() throws {
        let json = #"{"base_rtt": 23.5, "responsiveness": 812, "interface_name": "en0", "dl_throughput": 150000000, "ul_throughput": 20000000}"#
        let result = try #require(NetworkQualityResult.parse(json))
        #expect(result.idleLatencyMs == 23.5)
        #expect(result.responsivenessRPM == 812)
        #expect(result.interfaceName == "en0")
        #expect(result.downMbps == 150)
        #expect(result.upMbps == 20)
    }

    @Test func `Absent responsiveness leaves the new fields nil`() throws {
        let json = #"{"dl_throughput": 50000000, "ul_throughput": 10000000}"#
        let result = try #require(NetworkQualityResult.parse(json))
        #expect(result.downMbps == 50)
        #expect(result.upMbps == 10)
        #expect(result.idleLatencyMs == nil)
        #expect(result.responsivenessRPM == nil)
        #expect(result.interfaceName == nil)
    }
}
