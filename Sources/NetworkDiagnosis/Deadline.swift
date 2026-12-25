import Foundation

public enum Deadline {
    /// Runs blocking `work` on a thread of its own and waits at most `seconds` for it; nil when it is too slow.
    /// A blocking C call cannot be cancelled, so a late thread is left running until `work` returns or the
    /// process ends. `work` must therefore free what it allocates itself.
    public static func run<Value: Sendable>(seconds: Double, _ work: @escaping @Sendable () -> Value) -> Value? {
        let handoff = Handoff<Value>()
        let finished = DispatchSemaphore(value: 0)
        Thread.detachNewThread {
            handoff.set(work())
            finished.signal()
        }
        return finished.wait(timeout: .now() + seconds) == .success ? handoff.get() : nil
    }

    /// Hands the value from the worker thread to the caller.
    private final class Handoff<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Value?

        func set(_ newValue: Value) { lock.withLock { value = newValue } }
        func get() -> Value? { lock.withLock { value } }
    }
}
