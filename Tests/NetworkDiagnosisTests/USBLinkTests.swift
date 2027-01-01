import Foundation
import Testing
@testable import NetworkDiagnosis

/// Synthetic IOService paths. No device, process or network access.
struct USBLinkTests {
    private struct Entry: RegistryEntry {
        let type: String
        var parents: [Entry]?
        var entryID: UInt64?
        let values: [String: Any]

        init(_ type: String, _ values: [String: Any] = [:], id: UInt64? = nil, parents: [Entry]? = []) {
            self.type = type
            self.values = values
            self.entryID = id
            self.parents = parents
        }

        func conforms(to className: String) -> Bool { type == className }
        func property(_ key: String) -> Any? { values[key] }
    }

    private func device(_ bits: Any?, id: UInt64 = 987654321, hub: Bool = false, parents: [Entry] = []) -> Entry {
        var properties: [String: Any] = [
            "bDeviceClass": hub ? 9 : 0, "USB Product Name": "Identical 10G adapter",
            "idVendor": 123, "idProduct": 456, "USB Serial Number": "SECRET",
            "USBSpeed": 4, "Device Speed": 4, "bcdUSB": 800,
        ]
        properties["UsbLinkSpeed"] = bits
        return Entry("IOUSBHostDevice", properties, id: id, parents: parents)
    }

    private func nic(_ name: String, _ provider: Entry) -> Entry {
        let driver = Entry("Driver", ["UsbLinkSpeed": 5_000_000_000], parents: [provider])
        return Entry("IOEthernetInterface", ["BSD Name": name], parents: [driver])
    }

    private func resolve(_ entries: [Entry]?, _ name: String = "en15") -> USBLink? {
        USBLink.resolve(interface: name, kind: .wired, interfaces: entries)
    }

    // spectra-scenario: network-in-use / USB on the selected wired interface / two identical adapters
    @Test func exactNameAndNearestDevice() {
        let hub = device(5_000_000_000, id: 2, hub: true)
        let port = Entry("IOUSBHostPort", parents: [hub])
        let slow = device(480_000_000, id: 3, parents: [port])
        let fast = device(10_000_000_000, id: 4, parents: [port])
        let a = nic("en15", Entry("IOUSBHostInterface", parents: [slow]))
        let b = nic("en150", fast)
        for entries in [[a, b], [b, a]] {
            #expect(resolve(entries) == .device(id: 3, mbps: 480))
            #expect(resolve(entries, "en150") == .device(id: 4, mbps: 10_000))
            #expect(resolve(entries, "en1") == .unresolved)
        }
    }

    // spectra-scenario: network-in-use / USB on the selected wired interface / missing device speed
    @Test func neverUseHubSpeedOrDeviceCapabilities() {
        let hub = device(10_000_000_000, hub: true)
        let unknown: [Any?] = [nil, 0, -1, 3, 480, 123_000_000, "480000000", true, Double.nan, Double.infinity]
        for bits in unknown {
            let adapter = device(bits, parents: [hub])
            #expect(resolve([nic("en15", adapter)]) == .device(id: 987654321, mbps: nil))
        }
        #expect(resolve([nic("en15", hub)]) == .unresolved)
        #expect(resolve([nic("en15", Entry("IOUSBHostPort", parents: [hub]))]) == .unresolved)
    }

    @Test func rawBitsPerSecondOnly() {
        for mbps in [1.5, 12, 480, 5_000, 10_000, 20_000, 40_000, 80_000, 120_000] {
            let adapter = device(NSNumber(value: UInt64(mbps * 1e6)), id: 42)
            #expect(resolve([nic("en15", adapter)]) == .device(id: 42, mbps: mbps))
        }
        let legacy = Entry("IOUSBDevice", ["bDeviceClass": 0, "UsbLinkSpeed": 12_000_000], id: 9)
        #expect(resolve([nic("en15", legacy)]) == .device(id: 9, mbps: 12))
    }

    @Test func refuseAmbiguousOrBrokenPaths() {
        let a = device(480_000_000), b = device(10_000_000_000, id: 456)
        #expect(resolve(nil) == .unresolved)
        #expect(resolve([]) == .unresolved)
        #expect(resolve([nic("en15", a), nic("en15", b)]) == .unresolved)
        #expect(resolve([nic("en15", Entry("Driver", parents: [a, b]))]) == .unresolved)
        #expect(resolve([nic("en15", Entry("Driver", parents: nil))]) == .unresolved)
        #expect(resolve([nic("en15", Entry("IOUSBHostDevice", ["bDeviceClass": 0]))]) == .unresolved)
        #expect(resolve([nic("en15", Entry("IOUSBHostDevice", ["UsbLinkSpeed": 480_000_000], id: 1))]) == .unresolved)
        let deep = (0..<40).reduce(a) { last, _ in Entry("Driver", parents: [last]) }
        #expect(resolve([nic("en15", deep)]) == .unresolved)
    }

    @Test func nativeThunderboltAndUSBInADockAreDifferent() {
        let pci = Entry("IOPCIDevice", parents: [Entry("IOThunderboltController")])
        let usb = device(5_000_000_000, id: 7, parents: [pci])
        let entries = [nic("en15", pci), nic("en16", usb)]
        #expect(resolve(entries) == .notUSB)
        #expect(resolve(entries, "en16") == .device(id: 7, mbps: 5_000))
        #expect(resolve([nic("en15", Entry("IOThunderboltPort"))]) == .notUSB)
        #expect(resolve([nic("en15", Entry("IOThunderboltDevice"))]) == .notUSB)
    }

    @Test func onlyWiredLinksReadTheRegistry() {
        func unexpectedRead() -> [Entry]? {
            Issue.record("registry opened for a non-wired link")
            return nil
        }
        for kind in [LinkKind.tunnel, .wiFi, .other] {
            let reading = USBLink.resolve(interface: "en15", kind: kind, interfaces: unexpectedRead())
            #expect(reading == nil)
        }
    }

    @Test func adapterReplacedOrRenegotiatedOnSameRoute() {
        func identity(_ usb: USBLink, _ ethernet: Int? = 1_000) -> NetworkIdentity {
            var value = NetworkIdentity(
                route: LinkRoute(interface: "en15", gateway: "192.0.2.1"), kind: .wired, wiFiName: nil)
            value.ethernetMbps = ethernet
            value.usbLink = usb
            return value
        }
        let device = USBLink.device(id: 3, mbps: 480)
        let first = identity(device)
        #expect(first.continuity(to: first) == .same)
        #expect(first.continuity(to: identity(.device(id: 4, mbps: 480))) == .changed)
        #expect(first.continuity(to: identity(.device(id: 3, mbps: 5_000))) == .changed)
        #expect(first.continuity(to: identity(device, 100)) == .changed)
        #expect(first.continuity(to: identity(.notUSB)) == .changed)
        #expect(first.continuity(to: identity(.device(id: 3, mbps: nil))) == .same)
    }
}
