import Testing
@testable import NetworkDiagnosis

struct DownloadRunTests {
    @Test func `Connections still downloading at the end make a valid run`() {
        #expect(DownloadRun.failure(exitStatuses: [nil, nil], meanMbps: 18) == nil)
    }

    @Test(arguments: [
        ([Int32(22)], "HTTP"),       // e.g. 403 from the test server, with curl --fail
        ([nil, Int32(6)], "resolve"),
        ([Int32(7)], "connect"),
        ([Int32(0)], "ran out"),    // finished every chunk before the run ended
        ([Int32(35)], "curl exit 35"),
    ] as [([Int32?], String)])
    func `A connection that stopped early invalidates the run`(statuses: [Int32?], reason: String) throws {
        let text = try #require(DownloadRun.failure(exitStatuses: statuses, meanMbps: 18))
        #expect(text.contains(reason))
    }

    @Test func `Almost no data invalidates the run even while curl is still running`() throws {
        let text = try #require(DownloadRun.failure(exitStatuses: [nil], meanMbps: 0.05))
        #expect(text.contains("no data"))
    }
}
