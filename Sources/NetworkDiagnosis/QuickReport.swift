import Foundation

/// What `quick --json` prints. Other programs read the field names and codes, so a change that removes or
/// renames one needs a new `schemaVersion`; a new field does not. A field that was not measured is left out.
/// It holds no Wi-Fi name, no gateway address and no address of this Mac.
public struct QuickReport: Encodable, Sendable {
    public static let schemaVersion = 1

    public let schema = QuickReport.schemaVersion
    public let command = "quick"
    public let version: String
    public let startedAt: Date
    /// The interface that other programs' internet traffic takes now, whichever links were measured.
    public let interfaceInUse: String?
    /// False when nothing was measured, the network changed or a link disappeared: draw no conclusions from it.
    public let usable: Bool
    public let links: [Link]
    /// Only when a wired link and Wi-Fi were compared.
    public let conclusion: String?

    public init(
        version: String, startedAt: Date, interfaceInUse: String?, links: [Link], conclusion: String?,
        complete: Bool = true
    ) {
        self.version = version
        self.startedAt = startedAt
        self.interfaceInUse = interfaceInUse
        self.links = links
        self.conclusion = conclusion
        usable = complete && !links.isEmpty && !links.contains { $0.sameNetworkAtEnd?.value == .changed }
    }

    public func json() throws -> String { try reportJSON(self) }

    public struct Link: Encodable, Sendable {
        public let interface: String
        public let kind: Code<LinkKind>
        /// Left out when macOS did not say.
        public let metered: Bool?
        public var wiredSpeed: String?
        public private(set) var ethernetMbps: Int?
        public private(set) var usb: USB?
        public var wiFiSignal: WiFiSignal?
        public var gatewayPing: Ping?
        public var internetPing: Ping?
        public var connections: [Connections] = []
        public var traffic: Traffic?
        /// The programs that moved most data meanwhile, on all links together.
        public var programs: [Program] = []
        public var speed = Speed(.notAsked)
        /// Left out over a tunnel, where the gateway is not the local router.
        public var pingVerdict: Code<HopVerdict>?
        public var connectionVerdict: Code<TCPVerdict>?
        /// Where trouble starts, from pings and connections together. Left out when it could not be judged.
        public var trouble: Code<LinkComparison.Trouble>?
        public var sameNetworkAtEnd: Code<CurrentWiFiName.Continuity>?

        public init(interface: String, kind: LinkKind, metered: Bool?) {
            self.interface = interface
            self.kind = Code(kind)
            self.metered = metered
        }

        package mutating func recordWiredLink(media: WiredLink.Media?, transport: USBLink?) {
            guard kind.value == .wired else { return }
            wiredSpeed = media?.description
            ethernetMbps = media?.mbps
            usb = transport.flatMap { USB($0, ethernetMbps: ethernetMbps) }
        }

        package var wiredDescription: String {
            let ethernet = "Ethernet " + (wiredSpeed ?? "speed unknown")
            return usb.map { ethernet + ", USB " + $0.description } ?? ethernet
        }

        /// A split VPN can route networkQuality differently from the ping target.
        /// Never attach a result known to belong to another interface to this link.
        package mutating func recordThroughput(_ result: NetworkQualityResult) {
            if let measured = result.interfaceName, measured != interface {
                speed = Speed(.failed, reason: "networkQuality used a different interface")
            } else {
                speed = Speed(result)
            }
        }
    }

    public struct USB: Encodable, Sendable {
        public enum Status: String, Encodable, Sendable {
            case negotiated, unknownSpeed, unresolved
        }

        public let status: Status
        public let negotiatedMbps: Double?
        /// A comparison of nominal link rates only. Omitted if either rate is unknown.
        public let slowerThanEthernet: Bool?

        fileprivate init?(_ transport: USBLink, ethernetMbps: Int?) {
            switch transport {
            case .notUSB:
                return nil
            case .unresolved:
                status = .unresolved
                negotiatedMbps = nil
            case .device(_, let mbps):
                status = mbps == nil ? .unknownSpeed : .negotiated
                negotiatedMbps = mbps
            }
            if let negotiatedMbps, let ethernetMbps {
                slowerThanEthernet = negotiatedMbps < Double(ethernetMbps)
            } else {
                slowerThanEthernet = nil
            }
        }

        package var description: String {
            guard let negotiatedMbps else {
                return status == .unresolved ? "mapping unknown" : "negotiated speed unknown"
            }
            let rate = Int(exactly: negotiatedMbps).map { String($0) } ?? String(negotiatedMbps)
            return "\(rate) Mbps negotiated"
        }

        package var advice: String? {
            guard slowerThanEthernet == true else { return nil }
            return "The USB link caps the adapter below the Ethernet rate. Check the USB cable, port or hub. "
                + "These rates alone cannot explain a particular throughput result."
        }
    }

    /// Writes the name of an enum case, such as "pastGateway".
    public struct Code<Value: Equatable & Sendable>: Encodable, Equatable, Sendable {
        public let value: Value
        public init(_ value: Value) { self.value = value }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(String(describing: value))
        }
    }

    public struct WiFiSignal: Encodable, Sendable {
        public let rssiDBm: Int
        public let noiseDBm: Int
        public let linkRateMbps: Int
        public let phyMode: String
        public let band: String
        /// Strong enough for voice and video, by `WiFiAssessment`.
        public let strong: Bool

        public init(rssiDBm: Int, noiseDBm: Int, linkRateMbps: Int, phyMode: String, band: String) {
            self.rssiDBm = rssiDBm
            self.noiseDBm = noiseDBm
            self.linkRateMbps = linkRateMbps
            self.phyMode = phyMode
            self.band = band
            strong = WiFiAssessment.isStrong(rssiDBm: rssiDBm, noiseDBm: noiseDBm)
        }
    }

    public struct Ping: Encodable, Sendable {
        public let sent: Int
        public let received: Int
        public let lossPercent: Double
        public let minMs: Double?
        public let averageMs: Double?
        public let maxMs: Double?

        public init(_ stats: PingStats) {
            sent = stats.transmitted
            received = stats.received
            lossPercent = rounded(stats.lossPercent)
            minMs = stats.roundTrip.map { rounded($0.minMs) }
            averageMs = stats.roundTrip.map { rounded($0.avgMs) }
            maxMs = stats.roundTrip.map { rounded($0.maxMs) }
        }
    }

    public struct Connections: Encodable, Sendable {
        public let target: String
        public let attempts: Int
        public let answered: Int
        public let medianMs: Double?
        public let maxMs: Double?

        public init(target: String, _ summary: TCPSummary) {
            self.target = target
            attempts = summary.attempts
            answered = summary.answered
            medianMs = summary.medianMs.map(rounded)
            maxMs = summary.maxMs.map(rounded)
        }
    }

    /// What the measured interface moved while pings and connections ran.
    public struct Traffic: Encodable, Sendable {
        public let seconds: Double
        public let receivedMB: Double
        public let sentMB: Double
        /// This Mac moved enough itself to disturb the measurement, by `TrafficRate`.
        public let busy: Bool

        public init(seconds: Double, receivedMB: Double, sentMB: Double) {
            self.seconds = rounded(seconds)
            self.receivedMB = rounded(receivedMB)
            self.sentMB = rounded(sentMB)
            busy = seconds > 0
                && TrafficRate.isBusy(downMbps: receivedMB * 8 / seconds, upMbps: sentMB * 8 / seconds)
        }
    }

    public struct Program: Encodable, Sendable {
        public let name: String
        public let megabytes: Double

        public init(name: String, megabytes: Double) {
            self.name = name
            self.megabytes = rounded(megabytes)
        }
    }

    public struct Speed: Encodable, Sendable {
        public enum Status: String, Encodable, Sendable {
            case notAsked, measured, skipped, failed
        }

        public let status: Status
        /// Why there is no result.
        public let reason: String?
        public let downMbps: Double?
        public let upMbps: Double?
        public let downResponsivenessRPM: Double?
        public let upResponsivenessRPM: Double?
        public let idleLatencyMs: Double?

        public init(_ status: Status, reason: String? = nil) {
            self.init(status, reason: reason, result: nil)
        }

        public init(_ result: NetworkQualityResult) {
            self.init(.measured, reason: nil, result: result)
        }

        private init(_ status: Status, reason: String?, result: NetworkQualityResult?) {
            self.status = status
            self.reason = reason
            downMbps = result.map { rounded($0.downMbps) }
            upMbps = result.map { rounded($0.upMbps) }
            downResponsivenessRPM = result?.downResponsivenessRPM.map(rounded)
            upResponsivenessRPM = result?.upResponsivenessRPM.map(rounded)
            idleLatencyMs = result?.idleLatencyMs.map(rounded)
        }
    }
}

/// The form of every report this tool prints for other programs.
func reportJSON(_ report: some Encodable) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    encoder.dateEncodingStrategy = .iso8601
    return String(decoding: try encoder.encode(report), as: UTF8.self)
}

func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
