import Foundation
import IOKit
import NetworkDiagnosis

/// A fresh view per measured link. No system_profiler dump, device names, serial
/// numbers or addresses. Other links (including a VPN) never open the registry.
func readUSBLink(interface: String, kind: LinkKind) -> USBLink? {
    USBLink.resolve(interface: interface, kind: kind, interfaces: ServiceEntry.interfaces())
}

private final class ServiceEntry: RegistryEntry {
    private let entry: io_registry_entry_t

    private init(_ entry: io_registry_entry_t) { self.entry = entry }
    deinit { IOObjectRelease(entry) }

    static func interfaces() -> [ServiceEntry]? {
        guard let match = IOServiceMatching("IONetworkInterface") else { return nil }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, match, &iterator) == KERN_SUCCESS else {
            return nil
        }
        return collect(iterator)
    }

    var parents: [ServiceEntry]? {
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetParentIterator(entry, kIOServicePlane, &iterator) == KERN_SUCCESS else {
            return nil
        }
        return Self.collect(iterator)
    }

    private static func collect(_ iterator: io_iterator_t) -> [ServiceEntry]? {
        defer { IOObjectRelease(iterator) }
        var entries: [ServiceEntry] = []
        while true {
            let next = IOIteratorNext(iterator)
            if next == 0 { break }
            entries.append(ServiceEntry(next))
        }
        return IOIteratorIsValid(iterator) != 0 ? entries : nil
    }

    var entryID: UInt64? {
        var id: UInt64 = 0
        guard IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS else { return nil }
        return id
    }

    func conforms(to className: String) -> Bool {
        IOObjectConformsTo(entry, className) != 0
    }

    func property(_ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(entry, key as CFString, nil, 0)?.takeRetainedValue()
    }
}
