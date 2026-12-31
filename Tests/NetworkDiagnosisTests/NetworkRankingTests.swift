import Testing
@testable import NetworkDiagnosis

// spec-example: network-ranking / four networks ranked by smoothness
// spec-example: network-ranking / metered network without responsiveness
// spec-example: network-ranking / three networks ranked by speed

func measured(loss: Double?, rpm: Double? = nil, idle: Double? = nil, down: Double? = nil, up: Double? = nil)
    -> NetworkMeasurement
{
    NetworkMeasurement(pingLossPercent: loss, idleLatencyMs: idle, responsivenessRPM: rpm, downMbps: down, upMbps: up)
}

struct NetworkRankingTests {
    @Test func `Four networks ranked by smoothness`() {
        let items = [
            (label: "A", measurement: measured(loss: 0, rpm: 600, idle: 30)),
            (label: "B", measurement: measured(loss: 5, rpm: 2000, idle: 10)),
            (label: "C", measurement: measured(loss: 1, rpm: 900, idle: 25)),
            (label: "D", measurement: measured(loss: 0, rpm: 600, idle: 20)),
        ]
        #expect(NetworkRanking.smoothest(items) == ["C", "D", "A", "B"])
    }

    @Test func `A metered network without responsiveness follows measured ones`() {
        let items = [
            (label: "H", measurement: measured(loss: 0)),
            (label: "A", measurement: measured(loss: 0, rpm: 500)),
        ]
        #expect(NetworkRanking.smoothest(items) == ["A", "H"])
    }

    @Test func `Missing ping loss counts as lossy`() {
        let items = [
            (label: "X", measurement: measured(loss: nil, rpm: 3000)),
            (label: "A", measurement: measured(loss: 0, rpm: 100)),
        ]
        #expect(NetworkRanking.smoothest(items) == ["A", "X"])
    }

    @Test func `Three networks ranked by speed, the unmeasured one apart`() {
        let items = [
            (label: "A", measurement: measured(loss: 0, down: 50, up: 10)),
            (label: "B", measurement: measured(loss: 0, down: 150, up: 5)),
            (label: "H", measurement: measured(loss: 0)),
            (label: "C", measurement: measured(loss: 0, down: 50, up: 20)),
        ]
        let result = NetworkRanking.fastest(items)
        #expect(result.ranked == ["B", "C", "A"])
        #expect(result.notMeasured == ["H"])
    }
}
