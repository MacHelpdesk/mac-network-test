import Foundation
import Network

/// Finds the `NWInterface` of a name, and says whether the link behind it is metered.
public enum InterfacePath {
    /// nil when no path that is up lists the interface.
    public static func find(_ name: String, timeout: TimeInterval = 2) -> NWInterface? {
        // Not `lazy`: `first` on a lazy sequence may run its closure twice, and a cancelled monitor gives nothing.
        for monitor in [NWPathMonitor(), NWPathMonitor(requiredInterfaceType: .wiredEthernet),
                        NWPathMonitor(requiredInterfaceType: .wifi)] {
            let found: NWInterface?? = firstValue(timeout: timeout) { give in
                monitor.pathUpdateHandler = { path in give(path.availableInterfaces.first { $0.name == name }) }
                monitor.start(queue: DispatchQueue(label: "InterfacePath"))
            } finish: { monitor.cancel() }
            if let interface = found ?? nil { return interface }
        }
        return nil
    }

    /// Whether macOS calls the link expensive or constrained, such as a phone on a USB cable. A UDP
    /// connection bound to the interface shows the path; it sends nothing. True — the side that skips a
    /// speed test — when the path cannot be read within `timeout` seconds.
    public static func isMetered(_ interface: NWInterface, timeout: TimeInterval = 2) -> Bool {
        let parameters = NWParameters.udp
        parameters.requiredInterface = interface
        // A documentation address (RFC 5737): nothing is there, and nothing is sent.
        let connection = NWConnection(host: "192.0.2.1", port: 9, using: parameters)
        return firstValue(timeout: timeout) { give in
            connection.pathUpdateHandler = { path in
                if path.status == .satisfied { give(path.isExpensive || path.isConstrained) }
            }
            connection.start(queue: DispatchQueue(label: "InterfacePath.metered"))
        } finish: { connection.cancel() } ?? true
    }

    /// Waits for the first value a handler gives; nil after `timeout` seconds.
    private static func firstValue<T: Sendable>(
        timeout: TimeInterval, start: (@escaping @Sendable (T) -> Void) -> Void, finish: () -> Void
    ) -> T? {
        let done = DispatchSemaphore(value: 0)
        let box = Box<T>()
        start { value in
            box.set(value)
            done.signal()
        }
        defer { finish() }
        guard done.wait(timeout: .now() + timeout) == .success else { return nil }
        return box.get()
    }

    private final class Box<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var value: T?
        func set(_ new: T) { lock.withLock { if value == nil { value = new } } }
        func get() -> T? { lock.withLock { value } }
    }
}
