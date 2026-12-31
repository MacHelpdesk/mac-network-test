public struct TCPSummary: Equatable, Sendable {
    public let attempts: Int
    /// Connected or refused: either way the host answered.
    public let answered: Int
    public let medianMs: Double?
    public let maxMs: Double?

    public init(_ outcomes: [TCPOutcome]) {
        let times = outcomes.compactMap { outcome -> Double? in
            switch outcome {
            case .connected(let ms), .refused(let ms): ms
            case .timedOut, .failed: nil
            }
        }.sorted()
        attempts = outcomes.count
        answered = times.count
        medianMs = times.isEmpty ? nil : times[times.count / 2]
        maxMs = times.last
    }
}

public enum TCPVerdict: Equatable, Sendable, CaseIterable {
    case healthy
    case thisMac
    case localLink
    case pastGateway
    case gatewayUnmeasurable
}

public enum TCPAssessment {
    /// The same threshold as ping loss: with 60 internet attempts, one failure is noise.
    public static let failureThresholdPercent = HopDiagnosis.lossThresholdPercent

    /// Locates where new connections start to fail. Routers often leave ports silent, so the gateway is
    /// judged by its best port; one that answers on no port gives no evidence about the first hop. The gateway
    /// of a tunnel is its far end, so it gives none either.
    public static func verdict(
        loopback: TCPSummary, gatewayPorts: [TCPSummary], internet: [TCPSummary], isTunnel: Bool = false
    ) -> TCPVerdict {
        guard fails(internet) else { return .healthy }
        if fails([loopback]) { return .thisMac }
        guard !isTunnel, let gateway = gatewayPorts.max(by: { $0.answered < $1.answered }), gateway.answered > 0 else {
            return .gatewayUnmeasurable
        }
        return fails([gateway]) ? .localLink : .pastGateway
    }

    public static func explanation(for verdict: TCPVerdict, isTunnel: Bool = false) -> String {
        switch verdict {
        case .healthy:
            "new connections get through"
        case .thisMac:
            "even connections inside this Mac fail: the Mac itself is overloaded or filtering, not the network"
        case .localLink:
            "connections already fail at the gateway: the trouble is on the local link or network"
        case .pastGateway:
            "the gateway answers but internet connections fail: the trouble is in the gateway's forwarding or past it"
        case .gatewayUnmeasurable where isTunnel:
            "internet connections fail; through a tunnel (usually a VPN) the local link, the tunnel and "
                + "what is past it cannot be told apart"
        case .gatewayUnmeasurable:
            "internet connections fail and the gateway answers on no tested port: "
                + "the local link, the gateway and the upstream line cannot be told apart"
        }
    }

    private static func fails(_ summaries: [TCPSummary]) -> Bool {
        let attempts = summaries.reduce(0) { $0 + $1.attempts }
        let answered = summaries.reduce(0) { $0 + $1.answered }
        guard attempts > 0 else { return false }
        return Double(attempts - answered) / Double(attempts) * 100 > failureThresholdPercent
    }
}
