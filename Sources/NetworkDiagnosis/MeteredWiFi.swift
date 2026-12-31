import Foundation
import Network

/// Whether the Wi-Fi network is metered (a phone hotspot, or Low Data Mode).
public enum MeteredWiFi {
    /// Reads `isExpensive || isConstrained` from the path restricted to Wi-Fi. The default path is not
    /// used: with a VPN on, it runs through the tunnel and reports a hotspot as not expensive (measured
    /// on macOS 27.3). Returns true — the side that skips a speed test — when there is no Wi-Fi path or
    /// it cannot be read within `timeout` seconds.
    public static func current(timeout: TimeInterval = 2) -> Bool {
        let monitor = NWPathMonitor(requiredInterfaceType: .wifi)
        let done = DispatchSemaphore(value: 0)
        let result = Box()
        monitor.pathUpdateHandler = { path in
            result.set(path.status == .satisfied ? (path.isExpensive || path.isConstrained) : true)
            done.signal()
        }
        monitor.start(queue: DispatchQueue(label: "MeteredWiFi"))
        defer { monitor.cancel() }
        guard done.wait(timeout: .now() + timeout) == .success else { return true }
        return result.get() ?? true
    }

    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Bool?
        func set(_ v: Bool) { lock.withLock { if value == nil { value = v } } }
        func get() -> Bool? { lock.withLock { value } }
    }
}
