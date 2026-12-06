import Foundation
import Testing
@testable import NetworkDiagnosis

// spec-example: network-probe / call order on an ordinary network
// spec-example: network-probe / hotspot gets pings only
// spec-example: network-probe / tunnel interface
// spec-example: network-probe / unparseable outputs

/// Returns canned output per executable and records every call in order.
final class RecordingRunner: CommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [String] = []
    let outputs: [String: String]

    init(_ outputs: [String: String]) { self.outputs = outputs }

    var calls: [String] { lock.withLock { recorded } }

    func run(_ executable: String, _ arguments: [String]) throws -> String {
        lock.withLock { recorded.append(([executable] + arguments).joined(separator: " ")) }
        return outputs[executable] ?? ""
    }
}

func pingSummary(loss: String) -> String {
    """
    --- 1.1.1.1 ping statistics ---
    20 packets transmitted, 20 packets received, \(loss)% packet loss
    round-trip min/avg/max/stddev = 10.0/12.0/15.0/1.5 ms
    """
}

struct NetworkProbeTests {
    static let pingCall = "/sbin/ping -c 20 -i 0.2 -q 1.1.1.1"
    static let qualityCall = "/usr/bin/networkQuality -c"

    func quality(interface: String?) -> String {
        let name = interface.map { #", "interface_name": "\#($0)""# } ?? ""
        return #"{"base_rtt": 20, "responsiveness": 812, "dl_throughput": 100000000, "ul_throughput": 10000000\#(name)}"#
    }

    @Test func `An ordinary network is pinged first, then load-tested`() throws {
        let runner = RecordingRunner(["/sbin/ping": pingSummary(loss: "0.0"), "/usr/bin/networkQuality": quality(interface: "en0")])
        let m = try NetworkProbe.measure(using: runner, metered: false)
        #expect(runner.calls == [Self.pingCall, Self.qualityCall])
        #expect(m.pingLossPercent == 0)
        #expect(m.responsivenessRPM == 812)
        #expect(m.interfaceName == "en0")
        #expect(m.throughTunnel == false)
        #expect(m.metered == false)
    }

    @Test func `A metered network gets pings only`() throws {
        let runner = RecordingRunner(["/sbin/ping": pingSummary(loss: "5.0"), "/usr/bin/networkQuality": quality(interface: "en0")])
        let m = try NetworkProbe.measure(using: runner, metered: true)
        #expect(runner.calls == [Self.pingCall])
        #expect(m.pingLossPercent == 5)
        #expect(m.downMbps == nil && m.upMbps == nil)
        #expect(m.idleLatencyMs == nil && m.responsivenessRPM == nil && m.interfaceName == nil)
        #expect(m.throughTunnel == false)
        #expect(m.metered == true)
    }

    @Test(arguments: [("utun11", true), ("en0", false)])
    func `A utun interface is flagged as a tunnel`(interface: String, tunnel: Bool) throws {
        let runner = RecordingRunner(["/sbin/ping": pingSummary(loss: "0.0"), "/usr/bin/networkQuality": quality(interface: interface)])
        #expect(try NetworkProbe.measure(using: runner, metered: false).throughTunnel == tunnel)
    }

    @Test func `No reported interface is not a tunnel`() throws {
        let runner = RecordingRunner(["/sbin/ping": pingSummary(loss: "0.0"), "/usr/bin/networkQuality": quality(interface: nil)])
        #expect(try NetworkProbe.measure(using: runner, metered: false).throughTunnel == false)
    }

    @Test func `Unparseable output leaves every measured field nil`() throws {
        let runner = RecordingRunner(["/sbin/ping": "garbage", "/usr/bin/networkQuality": "garbage"])
        let m = try NetworkProbe.measure(using: runner, metered: false)
        #expect(m.pingLossPercent == nil && m.idleLatencyMs == nil && m.responsivenessRPM == nil)
        #expect(m.interfaceName == nil && m.downMbps == nil && m.upMbps == nil)
    }
}
