import Darwin
import NetworkDiagnosis

/// 1.1.1.1's IPv6 address, as a literal so the connection cannot be mapped onto IPv4.
let ipv6Target = "2606:4700:4700::1111"

struct IPv6Reading {
    let hasGlobalAddress: Bool
    let connected: Bool
    let resolver: ResolverOrder
}

func probeIPv6() throws -> IPv6Reading {
    let output = try runCommand(
        "/usr/bin/curl",
        ["-s", "-o", "/dev/null", "-m", "5", "-w", "%{time_connect} %{remote_ip}", "https://[\(ipv6Target)]/"]
    )
    // getaddrinfo has no time limit of its own: with DNS down it can block for tens of seconds.
    let families = Deadline.run(seconds: 3) { resolvedFamilies(host: "one.one.one.one") }
    return IPv6Reading(
        hasGlobalAddress: hasGlobalIPv6Address(),
        connected: IPv6Assessment.connected(curlOutput: output),
        resolver: IPv6Assessment.resolverOrder(families ?? [])
    )
}

/// Whether any up interface holds a global IPv6 address. All interfaces, not only the IPv4 route's:
/// behind a VPN, IPv4 and IPv6 can leave through different interfaces.
private func hasGlobalIPv6Address() -> Bool {
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0, let first = head else { return false }
    defer { freeifaddrs(head) }

    return sequence(first: first, next: { $0.pointee.ifa_next }).contains { entry in
        guard entry.pointee.ifa_flags & UInt32(IFF_UP) != 0,
              let address = entry.pointee.ifa_addr,
              address.pointee.sa_family == UInt8(AF_INET6)
        else { return false }
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count),
                          nil, 0, NI_NUMERICHOST) == 0
        else { return false }
        return IPv6Assessment.isGlobalUnicast(host.withUnsafeBufferPointer { String(cString: $0.baseAddress!) })
    }
}

/// Address families in the order the system resolver returns them; empty if resolution fails.
private func resolvedFamilies(host: String) -> [IPFamily] {
    var hints = addrinfo()
    hints.ai_family = AF_UNSPEC
    hints.ai_socktype = SOCK_STREAM
    var result: UnsafeMutablePointer<addrinfo>?
    guard getaddrinfo(host, "443", &hints, &result) == 0, let first = result else { return [] }
    defer { freeaddrinfo(result) }

    return sequence(first: first, next: { $0.pointee.ai_next }).compactMap { entry in
        switch entry.pointee.ai_family {
        case AF_INET: .v4
        case AF_INET6: .v6
        default: nil
        }
    }
}
