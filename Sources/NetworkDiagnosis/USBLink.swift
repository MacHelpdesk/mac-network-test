import Foundation

/// A single IOService entry. Properties are local to this entry, never inherited.
package protocol RegistryEntry {
    var parents: [Self]? { get }
    var entryID: UInt64? { get }
    func conforms(to className: String) -> Bool
    func property(_ key: String) -> Any?
}

/// Only the USB endpoint of the measured interface. Never encode the registry ID.
package enum USBLink: Equatable, Sendable {
    case device(id: UInt64, mbps: Double?)
    case notUSB
    case unresolved

    /// Resolve the BSD name before walking providers. Two adapters may have the
    /// same name, vendor and product. A tunnel's possible carriers prove nothing.
    package static func resolve<Entry: RegistryEntry>(
        interface: String, kind: LinkKind, interfaces: @autoclosure () -> [Entry]?
    ) -> USBLink? {
        guard kind == .wired else { return nil }
        guard let matches = interfaces()?.filter({ $0.property("BSD Name") as? String == interface }),
              matches.count == 1, var entry = matches.first else { return .unresolved }

        // Stop on the nearest device, even if its speed is missing. Going on
        // would pick up the upstream hub. Reject a fork or a broken/cyclic path.
        for _ in 0..<32 {
            guard let parents = entry.parents, parents.count == 1, let parent = parents.first else {
                return .unresolved
            }
            if parent.conforms(to: "IOUSBHostDevice") || parent.conforms(to: "IOUSBDevice") {
                guard let id = parent.entryID,
                      let deviceClass = parent.property("bDeviceClass") as? NSNumber,
                      deviceClass.intValue != 9 else { return .unresolved } // USB hub
                return .device(id: id, mbps: negotiatedMbps(parent.property("UsbLinkSpeed")))
            }
            if parent.conforms(to: "IOUSBHostPort") || parent.conforms(to: "IOUSBHostController") {
                return .unresolved
            }
            if parent.conforms(to: "IOPCIDevice") || parent.conforms(to: "IOThunderboltController")
                || parent.conforms(to: "IOThunderboltPort") || parent.conforms(to: "IOThunderboltDevice") {
                return .notUSB
            }
            entry = parent
        }
        return .unresolved
    }

    /// UsbLinkSpeed is in bit/s. Refuse unexpected units, speed enums, versions
    /// and unknown values. Do not infer speed from descriptors or throughput.
    private static func negotiatedMbps(_ value: Any?) -> Double? {
        guard let bits = (value as? NSNumber)?.doubleValue else { return nil }
        switch bits {
        case 1_500_000, 12_000_000, 480_000_000, 5_000_000_000, 10_000_000_000,
             20_000_000_000, 40_000_000_000, 80_000_000_000, 120_000_000_000:
            return bits / 1_000_000
        default:
            return nil
        }
    }
}
