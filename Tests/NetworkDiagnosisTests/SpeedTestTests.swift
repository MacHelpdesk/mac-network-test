import Foundation
import Testing
@testable import NetworkDiagnosis

/// Returns one canned output per call, in order.
private final class ScriptedRunner: CommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var outputs: [String]
    private(set) var calls = 0
    init(_ outputs: [String]) { self.outputs = outputs }
    func run(_ executable: String, _ arguments: [String]) throws -> String {
        lock.withLock {
            calls += 1
            return outputs.removeFirst()
        }
    }
}

struct SpeedTestTests {
    private let gaveUp = #"{"error_code": 1003, "error_domain": "NetworkQualityErrorDomain"}"#
    private let worked = #"{"dl_throughput": 100000000, "ul_throughput": 10000000}"#

    // spectra-scenario: network-in-use / networkQuality gives up / it works the second time
    @Test func `Runs once more when networkQuality stops at once`() throws {
        let runner = ScriptedRunner([gaveUp, worked])
        var reasons: [String] = []
        let output = try SpeedTest.run(using: runner, interface: nil) { reasons.append($0) }
        #expect(NetworkQualityResult.parse(output)?.downMbps == 100)
        #expect(reasons.count == 1)
        #expect(reasons.first?.contains("1003") == true)
    }

    // spectra-scenario: network-in-use / networkQuality gives up / it gives up twice
    @Test func `Does not run a third time`() throws {
        let runner = ScriptedRunner([gaveUp, gaveUp, worked])
        let output = try SpeedTest.run(using: runner, interface: nil) { _ in }
        #expect(runner.calls == 2)
        #expect(NetworkQualityResult.parse(output) == nil)
    }

    @Test func `A result, or a failure that took its time, is not run again`() throws {
        let first = ScriptedRunner([worked, worked])
        _ = try SpeedTest.run(using: first, interface: nil) { _ in }
        #expect(first.calls == 1)
        let slow = ScriptedRunner([gaveUp, worked])
        _ = try SpeedTest.run(using: slow, interface: nil, gaveUpWithin: 0) { _ in }
        #expect(slow.calls == 1)
    }
}
