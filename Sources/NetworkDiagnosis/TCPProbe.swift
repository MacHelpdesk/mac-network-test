import Foundation
import Network

public enum TCPOutcome: Equatable, Sendable {
    case connected(ms: Double)
    /// The host answered with a reset: reachable, but nothing listens on that port.
    case refused(ms: Double)
    case timedOut
    case failed
}

public enum TCPProbe {
    static func parameters(interface: NWInterface?) -> NWParameters {
        let parameters = NWParameters.tcp
        parameters.requiredInterface = interface
        return parameters
    }

    /// Opens one TCP connection and closes it. The timeout covers name resolution too.
    /// With `interface` the connection uses that interface only.
    public static func connect(
        host: String, port: UInt16, timeout: Double, interface: NWInterface? = nil
    ) async -> TCPOutcome {
        guard let port = NWEndpoint.Port(rawValue: port) else { return .failed }
        let connection = NWConnection(
            host: NWEndpoint.Host(host), port: port, using: parameters(interface: interface))
        let queue = DispatchQueue(label: "TCPProbe")
        let clock = ContinuousClock()
        let start = clock.now
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<TCPOutcome, Never>) in
            let once = Once(continuation)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    once.resume(.connected(ms: milliseconds(clock.now - start)))
                case .waiting(.posix(.ECONNREFUSED)), .failed(.posix(.ECONNREFUSED)):
                    once.resume(.refused(ms: milliseconds(clock.now - start)))
                case .failed:
                    once.resume(.failed)
                default:
                    break // .waiting may still recover; the timeout ends it
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) { once.resume(.timedOut) }
        }
        connection.cancel()
        return outcome
    }

    /// Starts one attempt every `interval` seconds without waiting for earlier ones, so attempts that
    /// get no answer cost one timeout in total, not one each.
    public static func repeated(
        host: String, port: UInt16, count: Int, interval: Double, timeout: Double, interface: NWInterface? = nil
    ) async -> [TCPOutcome] {
        await withTaskGroup(of: TCPOutcome.self) { group in
            for attempt in 0..<count {
                group.addTask {
                    try? await Task.sleep(for: .seconds(Double(attempt) * interval))
                    return await connect(host: host, port: port, timeout: timeout, interface: interface)
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        duration / .milliseconds(1)
    }

    /// Several events can end an attempt; only the first resumes the caller.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<TCPOutcome, Never>?
        init(_ continuation: CheckedContinuation<TCPOutcome, Never>) { self.continuation = continuation }
        func resume(_ outcome: TCPOutcome) {
            let pending = lock.withLock { () -> CheckedContinuation<TCPOutcome, Never>? in
                defer { continuation = nil }
                return continuation
            }
            pending?.resume(returning: outcome)
        }
    }
}

/// A listener on 127.0.0.1: connections to it never leave this Mac, so they are the control group.
public final class LoopbackListener: Sendable {
    public let port: UInt16
    private let listener: NWListener

    private init(listener: NWListener, port: UInt16) {
        self.listener = listener
        self.port = port
    }

    public static func start() async throws -> LoopbackListener {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        let queue = DispatchQueue(label: "LoopbackListener")
        listener.newConnectionHandler = { connection in
            connection.stateUpdateHandler = { if case .ready = $0 { connection.cancel() } }
            connection.start(queue: queue)
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume()
                case .failed(let error), .waiting(let error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
        return LoopbackListener(listener: listener, port: listener.port?.rawValue ?? 0)
    }

    public func stop() { listener.cancel() }
}
