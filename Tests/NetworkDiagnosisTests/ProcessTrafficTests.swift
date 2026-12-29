import Testing
@testable import NetworkDiagnosis

struct ProcessTrafficTests {
    private let csv = """
    ,bytes_in,bytes_out,
    old.1,900000000,900000000,
    ,bytes_in,bytes_out,
    app.10,100,50,
    Code Helper.20,1000,0,
    app.11,200,50,
    idle.30,0,0,
    com.example.sync.40,10,5,
    """

    @Test func `Uses the last sample, joins processes of one name and skips idle ones`() {
        #expect(ProcessTraffic.top(nettopCSV: csv, limit: 5) == [
            ProcessTraffic(name: "Code Helper", bytes: 1000),
            ProcessTraffic(name: "app", bytes: 400),
            ProcessTraffic(name: "com.example.sync", bytes: 15),
        ])
    }

    @Test func `Keeps only the largest`() {
        #expect(ProcessTraffic.top(nettopCSV: csv, limit: 1).map(\.name) == ["Code Helper"])
    }

    @Test func `A single sample is a running total, not traffic during the test`() {
        #expect(ProcessTraffic.top(nettopCSV: ",bytes_in,bytes_out,\nold.1,9,9,\n", limit: 5) == [])
    }
}
