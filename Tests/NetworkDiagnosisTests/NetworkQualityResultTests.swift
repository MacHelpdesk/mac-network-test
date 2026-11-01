import Testing
@testable import NetworkDiagnosis

struct NetworkQualityResultTests {
    @Test func `Reads download and upload throughput in Mbps`() throws {
        let json = #"{"dl_throughput": 15691231, "ul_throughput": 22101288, "test_endpoint": "example.invalid"}"#
        let result = try #require(NetworkQualityResult.parse(json))
        #expect(abs(result.downMbps - 15.691231) < 1e-9)
        #expect(abs(result.upMbps - 22.101288) < 1e-9)
    }

    @Test func `Ignores text printed around the JSON`() throws {
        let output = "warning: something\n{\"dl_throughput\": 1000000, \"ul_throughput\": 2000000}\n"
        let result = try #require(NetworkQualityResult.parse(output))
        #expect(result.downMbps == 1)
        #expect(result.upMbps == 2)
    }

    @Test(arguments: [
        #"{"dl_throughput": 1000000}"#,  // no upload measured
        "not json",
        "",
    ])
    func `Missing throughput is not a result`(output: String) {
        #expect(NetworkQualityResult.parse(output) == nil)
    }
}
