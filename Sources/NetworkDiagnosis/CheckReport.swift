import Foundation

/// What `check --json` prints. The rules of `QuickReport` hold here too: a change that removes or renames a field
/// needs a new `schemaVersion`, and a field that was not measured is left out.
/// It holds no Wi-Fi name, no gateway address and no address of this Mac.
public struct CheckReport: Encodable, Sendable {
    public static let schemaVersion = 1

    public let schema = CheckReport.schemaVersion
    public let command = "check"
    public let version: String
    public let startedAt: Date
    /// The interface that carries the traffic, and so the one that was measured.
    public let interface: String
    public let kind: QuickReport.Code<LinkKind>
    /// Also there when Wi-Fi is connected and does not carry the traffic; `kind` says which.
    public var wiFiSignal: QuickReport.WiFiSignal?
    /// This Mac's own traffic in the seconds before the pings, and while they ran.
    public var trafficBeforePings: Rates?
    public var trafficDuringPings: Rates?
    public var gatewayPing: QuickReport.Ping?
    public var internetPing: QuickReport.Ping?
    /// Left out over a tunnel, where the gateway is not the local router.
    public var pingVerdict: QuickReport.Code<HopVerdict>?
    /// Left out over a tunnel, which takes smaller packets by design.
    public var mtu: MTU?
    public var ipv6: IPv6?

    public init(version: String, startedAt: Date, interface: String, kind: LinkKind) {
        self.version = version
        self.startedAt = startedAt
        self.interface = interface
        self.kind = .init(kind)
    }

    public func json() throws -> String { try reportJSON(self) }

    public struct Rates: Encodable, Sendable {
        public let downMbps: Double
        public let upMbps: Double
        /// Enough to disturb the measurement, by `TrafficRate`.
        public let busy: Bool

        public init(downMbps: Double, upMbps: Double) {
            self.downMbps = rounded(downMbps)
            self.upMbps = rounded(upMbps)
            busy = TrafficRate.isBusy(downMbps: downMbps, upMbps: upMbps)
        }
    }

    public struct MTU: Encodable, Sendable {
        public enum Verdict: String, Encodable, Sendable {
            case noBlackHole, blackHole, undetermined
        }

        public let verdict: Verdict
        /// Only with a black hole: the largest packet that got through.
        public let largestPassingBytes: Int?

        public init(_ verdict: MTUVerdict) {
            switch verdict {
            case .noBlackHole: (self.verdict, largestPassingBytes) = (.noBlackHole, nil)
            case .blackHole(let bytes): (self.verdict, largestPassingBytes) = (.blackHole, bytes)
            case .undetermined: (self.verdict, largestPassingBytes) = (.undetermined, nil)
            }
        }
    }

    public struct IPv6: Encodable, Sendable {
        public let status: QuickReport.Code<IPv6Status>
        public let hasGlobalAddress: Bool
        public let connected: Bool
        /// Which protocol apps try first.
        public let resolver: QuickReport.Code<ResolverOrder>

        public init(hasGlobalAddress: Bool, connected: Bool, resolver: ResolverOrder) {
            status = .init(IPv6Assessment.status(hasGlobalAddress: hasGlobalAddress, connected: connected))
            self.hasGlobalAddress = hasGlobalAddress
            self.connected = connected
            self.resolver = .init(resolver)
        }
    }
}
