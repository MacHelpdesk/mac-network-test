import Foundation

/// The way traffic takes, from `route -n get`.
public struct LinkRoute: Equatable, Sendable {
    public let interface: String
    /// nil when the route has none, as many VPN routes do.
    public let gateway: String?

    public init(interface: String, gateway: String?) {
        self.interface = interface
        self.gateway = gateway
    }

    /// nil when there is no route.
    public static func parse(_ output: String) -> LinkRoute? {
        func value(_ field: String) -> String? {
            output.split(separator: "\n").lazy
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { $0.hasPrefix(field + ": ") }
                .map { String($0.dropFirst(field.count + 2)).trimmingCharacters(in: .whitespaces) }
        }
        return value("interface").map { LinkRoute(interface: $0, gateway: value("gateway")) }
    }
}

/// What makes two readings the same network: the interface, its gateway and, where the traffic may be on
/// Wi-Fi, the name. Gateway addresses are only compared, never printed.
public struct NetworkIdentity: Equatable, Sendable {
    public let route: LinkRoute
    public let kind: LinkKind
    /// nil when it was not read.
    public let wiFiName: CurrentWiFiName.Reading?
    /// For a tunnel, the wired and Wi-Fi links it may run over: a VPN can move to another one and keep its
    /// own interface.
    public let underlying: [LinkRoute]
    /// A new adapter can reuse the same BSD name and gateway. Kept in memory only.
    package var usbLink: USBLink?
    package var ethernetMbps: Int?

    public init(route: LinkRoute, kind: LinkKind, wiFiName: CurrentWiFiName.Reading?, underlying: [LinkRoute] = []) {
        self.route = route
        self.kind = kind
        self.wiFiName = wiFiName
        self.underlying = underlying
    }

    /// Whether the Wi-Fi name says anything about this link. A tunnel may run over the Wi-Fi.
    public static func dependsOnWiFi(_ kind: LinkKind) -> Bool { kind == .wiFi || kind == .tunnel }

    /// Whether `later` takes the same way, leaving the Wi-Fi name aside.
    public func sameRoute(as later: NetworkIdentity?) -> Bool {
        guard let later, later.route == route, later.kind == kind, later.underlying == underlying else {
            return false
        }
        guard kind == .wired else { return true }
        if let ethernetMbps, let end = later.ethernetMbps, ethernetMbps != end { return false }
        switch (usbLink, later.usbLink) {
        case let (.device(first, before), .device(last, after)):
            return first == last && (before == nil || after == nil || before == after)
        case (.device, .notUSB), (.notUSB, .device):
            return false
        default:
            // A missing reading alone does not establish that the network changed.
            return true
        }
    }

    /// Whether measurements taken between this reading and `later` belong to one network.
    /// `later` is nil when the link was gone.
    public func continuity(to later: NetworkIdentity?) -> CurrentWiFiName.Continuity {
        guard let later, sameRoute(as: later) else { return .changed }
        guard Self.dependsOnWiFi(kind) else { return .same }
        return CurrentWiFiName.continuity(before: wiFiName ?? .unreadable, after: later.wiFiName ?? .unreadable)
    }
}
