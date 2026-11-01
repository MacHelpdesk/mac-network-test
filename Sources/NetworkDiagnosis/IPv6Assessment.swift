import Darwin

public enum IPv6Status: Equatable, Sendable {
    case none
    case broken
    case working
}

public enum IPFamily: Equatable, Sendable {
    case v4
    case v6
}

/// Which protocol ordinary apps try first, from the order the system resolver returns addresses.
public enum ResolverOrder: Equatable, Sendable {
    case ipv6First
    case ipv4First
    /// The resolver returns no IPv6 addresses at all, so apps never try IPv6.
    case ipv4Only
    case unknown
}

public enum IPv6Assessment {
    public static func isGlobalUnicast(_ address: String) -> Bool {
        guard let bytes = ipv6Bytes(address) else { return false }
        return bytes[0] & 0xE0 == 0x20  // 2000::/3
    }

    /// `::ffff:a.b.c.d` is an IPv4 connection seen through an IPv6 socket, not IPv6 traffic.
    public static func isIPv4Mapped(_ address: String) -> Bool {
        guard let bytes = ipv6Bytes(address) else { return false }
        return bytes[0..<10].allSatisfy { $0 == 0 } && bytes[10] == 0xFF && bytes[11] == 0xFF
    }

    /// Reads `curl -w '%{time_connect} %{remote_ip}'` against a literal IPv6 target. Connected only if
    /// the TCP handshake finished and the peer is real IPv6: `curl -6 <hostname>` can succeed over IPv4
    /// through an IPv4-mapped address when IPv6 is down.
    public static func connected(curlOutput: String) -> Bool {
        let fields = curlOutput.split(whereSeparator: \.isWhitespace)
        guard fields.count == 2, let seconds = Double(fields[0]), seconds > 0 else { return false }
        let remote = String(fields[1])
        return ipv6Bytes(remote) != nil && !isIPv4Mapped(remote)
    }

    public static func status(hasGlobalAddress: Bool, connected: Bool) -> IPv6Status {
        if connected { return .working }
        return hasGlobalAddress ? .broken : .none
    }

    public static func resolverOrder(_ families: [IPFamily]) -> ResolverOrder {
        guard let first = families.first else { return .unknown }
        if first == .v6 { return .ipv6First }
        return families.contains(.v6) ? .ipv4First : .ipv4Only
    }

    public static func explanation(for status: IPv6Status, resolver: ResolverOrder) -> String {
        switch (status, resolver) {
        case (.none, _):
            "no IPv6: when IPv4 is congested in the evening, there is no IPv6 path around it"
        case (.broken, .ipv6First):
            "IPv6 is assigned but does not connect, and this Mac tries IPv6 first: connections may stall "
                + "before falling back to IPv4"
        case (.broken, .ipv4First), (.broken, .ipv4Only):
            "IPv6 is assigned but does not connect; this Mac tries IPv4 first, so ordinary apps are not affected"
        case (.broken, .unknown):
            "IPv6 is assigned but does not connect; apps that try IPv6 first may stall before falling back to IPv4"
        case (.working, .ipv4Only):
            "IPv6 connects, but this Mac currently resolves only IPv4 addresses, so ordinary apps do not use it"
        case (.working, _):
            "IPv6 works: a second path besides IPv4, useful when IPv4 is congested"
        }
    }

    /// The 16 bytes of an IPv6 address (a `%scope` suffix is ignored), or nil if it is not one.
    private static func ipv6Bytes(_ address: String) -> [UInt8]? {
        let bare = String(address.prefix { $0 != "%" })
        var raw = in6_addr()
        guard inet_pton(AF_INET6, bare, &raw) == 1 else { return nil }
        return withUnsafeBytes(of: raw) { Array($0) }
    }
}
