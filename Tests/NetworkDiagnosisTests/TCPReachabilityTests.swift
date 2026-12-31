import Foundation
import Testing
@testable import NetworkDiagnosis

struct TCPReachabilityTests {
    private func summary(answered: Int, of total: Int) -> TCPSummary {
        TCPSummary(Array(repeating: .connected(ms: 10), count: answered)
            + Array(repeating: .timedOut, count: total - answered))
    }

    @Test func `Summary counts a refusal as an answer`() {
        let summary = TCPSummary([.connected(ms: 30), .refused(ms: 10), .timedOut, .connected(ms: 20), .failed])
        #expect(summary.attempts == 5)
        #expect(summary.answered == 3)
        #expect(summary.medianMs == 20)
        #expect(summary.maxMs == 30)
    }

    @Test func `Summary without answers has no latency`() {
        let summary = TCPSummary([.timedOut, .timedOut])
        #expect(summary.answered == 0)
        #expect(summary.medianMs == nil && summary.maxMs == nil)
    }

    @Test func `Clean when internet connections answer, even if one gateway port is silent`() {
        let verdict = TCPAssessment.verdict(
            loopback: summary(answered: 20, of: 20),
            gatewayPorts: [summary(answered: 0, of: 20), summary(answered: 20, of: 20)],
            internet: [summary(answered: 20, of: 20), summary(answered: 19, of: 20), summary(answered: 20, of: 20)]
        )
        #expect(verdict == .healthy)
    }

    @Test func `One lost connection in 40 is above the threshold, one in 60 is not`() {
        func verdict(targets: Int) -> TCPVerdict {
            let internet = [summary(answered: 19, of: 20)]
                + Array(repeating: summary(answered: 20, of: 20), count: targets - 1)
            return TCPAssessment.verdict(
                loopback: summary(answered: 20, of: 20), gatewayPorts: [summary(answered: 20, of: 20)],
                internet: internet)
        }
        #expect(verdict(targets: 2) == .pastGateway)
        #expect(verdict(targets: 3) == .healthy)
    }

    @Test func `Places the trouble at the first hop that fails`() {
        let bad = [summary(answered: 13, of: 20)]
        let full = summary(answered: 20, of: 20)
        #expect(TCPAssessment.verdict(loopback: summary(answered: 15, of: 20), gatewayPorts: [full], internet: bad) == .thisMac)
        #expect(TCPAssessment.verdict(loopback: full, gatewayPorts: [full], internet: bad) == .pastGateway)
        #expect(TCPAssessment.verdict(loopback: full, gatewayPorts: [summary(answered: 12, of: 20)], internet: bad) == .localLink)
        #expect(TCPAssessment.verdict(loopback: full, gatewayPorts: [summary(answered: 0, of: 20)], internet: bad) == .gatewayUnmeasurable)
    }

    @Test func `Every verdict has its own explanation`() {
        #expect(Set(TCPVerdict.allCases.map { TCPAssessment.explanation(for: $0) }).count == TCPVerdict.allCases.count)
    }

    @Test func `Connects to a local listener`() async throws {
        let listener = try await LoopbackListener.start()
        defer { listener.stop() }
        let outcome = await TCPProbe.connect(host: "127.0.0.1", port: listener.port, timeout: 2)
        guard case .connected = outcome else { Issue.record("got \(outcome)"); return }
    }

    @Test func `A closed local port is refused, quickly`() async {
        let outcome = await TCPProbe.connect(host: "127.0.0.1", port: 1, timeout: 5)
        guard case .refused(let ms) = outcome else { Issue.record("got \(outcome)"); return }
        #expect(ms < 2000)
    }

    @Test func `Attempts that get no answer do not queue behind each other`() async {
        let clock = ContinuousClock()
        let start = clock.now
        // 192.0.2.1 is documentation space (RFC 5737): nothing answers.
        let outcomes = await TCPProbe.repeated(host: "192.0.2.1", port: 443, count: 10, interval: 0.05, timeout: 1)
        #expect(outcomes.count == 10)
        #expect(TCPSummary(outcomes).answered == 0)
        #expect(clock.now - start < .seconds(4))
    }
}
