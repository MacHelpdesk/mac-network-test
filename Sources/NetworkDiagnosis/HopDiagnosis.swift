public enum HopVerdict: Equatable, Sendable, CaseIterable {
    case healthy
    /// Loss or latency spikes already at the gateway: crowded Wi-Fi or an overloaded local network.
    case localCongestion
    /// Gateway is clean, the internet hop is not: the problem is past the gateway.
    case upstreamProblem
    /// Gateway is slow to answer or skips pings, but traffic through it is clean.
    case gatewayDeprioritizesICMP
    /// Gateway answers no pings at all, so the first hop cannot be judged; the path through it is degraded.
    case gatewayUnmeasurable
    /// The internet host answers no pings at all, so the path cannot be judged, whatever the gateway did.
    case internetUnmeasurable
}

public enum HopDiagnosis {
    /// One lost ping in 50 is 2%: noise, not a finding.
    public static let lossThresholdPercent = 2.0
    /// Average minus minimum round trip: time spent queueing on top of the hop's best case.
    /// Unlike max or stddev, a single spike barely moves it; sustained contention does.
    public static let queueingThresholdMs = 20.0

    /// Locates where trouble starts from idle pings to the gateway and to an internet host.
    /// Both inputs must be idle measurements: pings taken during a throughput test measure loaded latency.
    ///
    /// Internet pings cross the gateway hop, so a real problem at that hop shows up on them too.
    /// A gateway that looks bad while the path through it is clean is only slow to answer its own pings.
    /// A gateway that answers no pings at all is unmeasured: with a degraded path, the trouble could be
    /// on the local link, at the gateway, or upstream, and ping cannot tell which.
    /// An internet host that answers no pings at all says nothing about the path: many networks block ICMP.
    public static func locate(gateway: PingStats, internet: PingStats) -> HopVerdict {
        if internet.received == 0 { return .internetUnmeasurable }
        let pathDegraded = isDegraded(internet)

        // A gateway that answers nothing gives no evidence about the first hop either way.
        if gateway.received == 0 { return pathDegraded ? .gatewayUnmeasurable : .gatewayDeprioritizesICMP }
        if isDegraded(gateway) { return pathDegraded ? .localCongestion : .gatewayDeprioritizesICMP }
        return pathDegraded ? .upstreamProblem : .healthy
    }

    /// nil when no place can be named: pings that were not read, or a tunnel (see `reading`).
    public static func verdict(gateway: PingStats?, internet: PingStats?, isTunnel: Bool) -> HopVerdict? {
        guard !isTunnel, let gateway, let internet else { return nil }
        return locate(gateway: gateway, internet: internet)
    }

    /// One-line reading of step 2. `locate` takes the gateway for the first hop; behind a tunnel it is the
    /// tunnel's far end, possibly farther away than the internet host, so no hop verdict is drawn there, nor is it needed.
    /// nil when the pings it needs were not read.
    public static func reading(
        gateway: PingStats?, internet: PingStats?, isTunnel: Bool, onWiFi: Bool
    ) -> String? {
        guard let internet else { return nil }
        if isTunnel {
            let finding = internet.received == 0
                ? "the internet host answers no pings, which the VPN or a network on the way may be blocking, "
                    + "so ping cannot judge the path"
                : "these pings measure the path through the tunnel and cannot tell local trouble from upstream"
            let farEnd = gateway == nil
                ? "" : ", so the gateway here is the far end of the tunnel, not the local router"
            return "traffic goes through a tunnel (usually a VPN)" + farEnd + ": " + finding + "; to judge the local network, disconnect the VPN and rerun"
        }
        return gateway.map { explanation(for: locate(gateway: $0, internet: internet), onWiFi: onWiFi) }
    }

    /// One-line reading of a verdict. `onWiFi` keeps Wi-Fi advice off wired links.
    public static func explanation(for verdict: HopVerdict, onWiFi: Bool) -> String {
        switch verdict {
        case .healthy:
            "both hops clean: no meaningful loss, low latency"
        case .localCongestion where onWiFi:
            "trouble starts at the gateway: crowded Wi-Fi or an overloaded local network (compare on Ethernet, step 7)"
        case .localCongestion:
            "trouble starts at the gateway: an overloaded local network or gateway"
        case .upstreamProblem:
            "gateway clean, internet not: the problem is past the gateway, and nothing on this Mac fixes it"
        case .gatewayDeprioritizesICMP:
            "gateway is slow to answer or skips pings, but traffic through it is clean: "
                + "the router deprioritizes pings to itself"
        case .gatewayUnmeasurable:
            "the gateway does not answer pings, so the first hop cannot be judged on its own; "
                + "traffic through it is lossy or slow, and ping alone cannot tell whether the cause is "
                + "the local link, the gateway, or something upstream"
        case .internetUnmeasurable:
            "the internet host answers no pings: this network may be blocking them "
                + "(common on hotel, office and sign-in networks), so ping cannot judge the path"
        }
    }

    private static func isDegraded(_ stats: PingStats) -> Bool {
        let queueing = stats.roundTrip.map { $0.avgMs - $0.minMs > queueingThresholdMs } ?? false
        return queueing || stats.lossPercent > lossThresholdPercent
    }
}
