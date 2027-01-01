import Foundation
import NetworkDiagnosis
import SystemConfiguration

/// A network interface as macOS lists it in System Settings.
struct LinkHardware {
    let interface: String
    /// The name of the adapter in the system language. For display only.
    let displayName: String?
    let kind: LinkKind
    /// Speed and duplex of a cable that is plugged in.
    let media: WiredLink.Media?
}

/// Reads every hardware interface. VPN tunnels are not in this list.
func readLinkHardware() -> [LinkHardware] {
    let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
    return interfaces.compactMap { interface in
        guard let name = SCNetworkInterfaceGetBSDName(interface) as String? else { return nil }
        let type = SCNetworkInterfaceGetInterfaceType(interface)
        let kind = LinkKind(
            interface: name, isWiFi: type == kSCNetworkInterfaceTypeIEEE80211, isEthernet: type == kSCNetworkInterfaceTypeEthernet)
        return LinkHardware(
            interface: name,
            displayName: SCNetworkInterfaceGetLocalizedDisplayName(interface) as String?,
            kind: kind,
            media: kind == .wired ? readWiredMedia(interface) : nil
        )
    }
}

private func readWiredMedia(_ interface: SCNetworkInterface) -> WiredLink.Media? {
    var active: Unmanaged<CFDictionary>?
    guard SCNetworkInterfaceCopyMediaOptions(interface, nil, &active, nil, false),
          let media = active?.takeRetainedValue() as? [String: Any],
          let subtype = media[kSCPropNetEthernetMediaSubType as String] as? String
    else { return nil }
    return WiredLink.Media(
        mediaSubtype: subtype, options: media[kSCPropNetEthernetMediaOptions as String] as? [String] ?? [])
}
