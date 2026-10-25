import Testing
@testable import NetworkDiagnosis

struct TrafficRateTests {
    @Test func `Converts a byte delta to megabits per second`() throws {
        let mbps = try #require(TrafficRate.mbps(fromBytes: 1_000_000, toBytes: 1_786_000, seconds: 5))
        #expect(abs(mbps - 1.2576) < 1e-9)
    }

    @Test func `Survives a 32-bit counter wrap`() throws {
        // if_data byte counters are UInt32 and wrap at 4 GiB.
        let mbps = try #require(TrafficRate.mbps(fromBytes: UInt32.max - 999, toBytes: 1_000, seconds: 1))
        #expect(abs(mbps - 0.016) < 1e-9)  // 2,000 bytes
    }

    @Test func `Rejects a non-positive interval`() {
        #expect(TrafficRate.mbps(fromBytes: 0, toBytes: 100, seconds: 0) == nil)
    }

    @Test(arguments: [
        (down: 1.3, up: 0.4, busy: false),  // idle Mac
        (down: 9.0, up: 1.1, busy: true),   // mail client syncing during a check
        (down: 4.0, up: 1.0, busy: false),  // exactly at the threshold is not busy
        (down: 4.1, up: 1.0, busy: true),   // just above the threshold is busy
    ])
    func `Classifies this Mac's own traffic as busy above 5 Mbps`(down: Double, up: Double, busy: Bool) {
        #expect(TrafficRate.isBusy(downMbps: down, upMbps: up) == busy)
    }

    @Test func `No caveat when this Mac was quiet before and during the pings`() {
        #expect(TrafficRate.busyCaveat(beforePings: false, duringPings: false) == nil)
    }

    @Test func `Busy only before the pings is reported as before, not during`() throws {
        let text = try #require(TrafficRate.busyCaveat(beforePings: true, duringPings: false))
        #expect(text.contains("before"))
        #expect(!text.contains("during"))
    }

    @Test func `Traffic that starts during the pings is flagged too`() throws {
        let text = try #require(TrafficRate.busyCaveat(beforePings: false, duringPings: true))
        #expect(text.contains("during"))
    }
}
