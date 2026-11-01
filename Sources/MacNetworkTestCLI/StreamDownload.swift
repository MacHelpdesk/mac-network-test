import Foundation
import NetworkDiagnosis

/// Cloudflare returns 403 above 25 MB per request, so each connection fetches 25 MB chunks in turn.
/// The `[1-100]` URL glob makes one curl process fetch them over the same connection (up to 2.5 GB).
private let chunkURL = "https://speed.cloudflare.com/__down?bytes=25000000&chunk=[1-100]"

/// Downloads over `streams` separate TCP connections for `seconds`, sampling the interface's received
/// bytes once a second. One `curl --http1.1` process per connection: URLSession would multiplex the
/// requests over one HTTP/2 connection, or move them to HTTP/3, and step 4 compares TCP connections.
/// Returns per-second Mbps, or nil if the interface counters cannot be read.
func measureDownload(streams: Int, seconds count: Int, interface: String) throws -> [Double]? {
    let processes = try (0..<streams).map { _ in try startDownload() }
    defer { processes.forEach(stop) }

    let clock = ContinuousClock()
    guard var previous = readByteCounters(interface: interface) else { return nil }
    var previousTime = clock.now
    var samples: [Double] = []
    for _ in 0..<count {
        Thread.sleep(forTimeInterval: 1)
        guard let current = readByteCounters(interface: interface) else { return nil }
        let now = clock.now
        let elapsed = seconds(now - previousTime)
        samples.append(TrafficRate.mbps(fromBytes: previous.received, toBytes: current.received, seconds: elapsed) ?? 0)
        previous = current
        previousTime = now
    }
    return samples
}

private func startDownload() throws -> Process {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
    process.arguments = ["-s", "--http1.1", "-A", "mac-network-test/\(Version.current)", chunkURL]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do {
        try process.run()
    } catch {
        throw CommandError(executable: "/usr/bin/curl", underlying: error)
    }
    return process
}

private func stop(_ process: Process) {
    if process.isRunning { process.terminate() }
    process.waitUntilExit()
}
