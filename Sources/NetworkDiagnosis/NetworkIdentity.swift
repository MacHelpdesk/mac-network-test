/// What makes two readings the same network: the interface, its gateway and, where the traffic is on
/// Wi-Fi, the name. The gateway address is only compared, never printed.
public struct NetworkIdentity: Equatable, Sendable {
    public let route: DefaultRoute
    public let kind: LinkKind
    /// nil when it was not read.
    public let wiFiName: CurrentWiFiName.Reading?

    public init(route: DefaultRoute, kind: LinkKind, wiFiName: CurrentWiFiName.Reading?) {
        self.route = route
        self.kind = kind
        self.wiFiName = wiFiName
    }

    /// Whether the Wi-Fi name says anything about this link. A tunnel may run over the Wi-Fi.
    public static func dependsOnWiFi(_ kind: LinkKind) -> Bool { kind == .wiFi || kind == .tunnel }

    /// Whether measurements taken between this reading and `later` belong to one network.
    /// `later` is nil when the link was gone.
    public func continuity(to later: NetworkIdentity?) -> CurrentWiFiName.Continuity {
        guard let later, later.route == route, later.kind == kind else { return .changed }
        guard Self.dependsOnWiFi(kind) else { return .same }
        return CurrentWiFiName.continuity(before: wiFiName ?? .unreadable, after: later.wiFiName ?? .unreadable)
    }
}
