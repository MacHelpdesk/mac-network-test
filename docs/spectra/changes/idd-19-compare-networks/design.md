## Context

`mac-network-test` measures only the network in use. Issue #19 asks for a comparison of the reachable networks; the user decided (2026-12-05) that the comparison ranks "smoothest" and "fastest" separately, considers only networks saved on this Mac, returns to the original network afterwards, shows names in the terminal but writes only codes to files, and that switching Wi-Fi lives in the separate tuning repository from #7. The user also limited this change to the library pieces and `scan`; no compare command ships here.

Current state, read from the source:

- `Package.swift` declares only an executable product, so `NetworkDiagnosis` cannot be imported by another package.
- Pinging and command execution are private to the CLI target: `Check` has a private `ping` that runs `/sbin/ping -c <count> -i 0.2 -q <host>`, and `runCommand` lives in `Sources/MacNetworkTestCLI/CommandRunner.swift`.
- `NetworkQualityResult.parse` reads only `dl_throughput` and `ul_throughput`; eight call sites construct it with `downMbps:upMbps:`.
- `HopDiagnosis.lossThresholdPercent` is 2.0 and is already the loss threshold for a degraded hop.
- `WiFiProbe.swift` never reads SSID or BSSID, by design, because they reveal location.

Measured on macOS 27.3 without Location Services authorization: CoreWLAN scan results and saved profiles have nil names, the current network's name is unreadable through CoreWLAN, `ipconfig getsummary` and `networksetup -getairportnetwork`, while `networksetup -listpreferredwirelessnetworks` lists saved network names.

## Goals / Non-Goals

**Goals:**

- Show what is nearby with `scan`, with names in the terminal when the system allows it.
- Give another package one call that measures the network in use and returns everything both rankings need.
- Rank measurements by smoothness and by speed with pure, tested functions.
- Settle, by measurement, how this tool can read network names.

**Non-Goals:**

- Comparing several networks, switching Wi-Fi, restoring the original network (the #7 repository).
- A combined score.
- Any change to the output of `check` or `throughput`.

## Decisions

### Location authorization spike runs before any name-dependent code

Three ways are tried on a real Mac, in order: (a) the executable with an embedded Info.plist carrying `NSLocationUsageDescription`, signed; (b) a minimal `.app` bundle wrapping the same code; (c) the executable launched by an app that already holds the authorization. For each, record whether scan results, saved profiles and the current network show names. The result is written to the README's tested / untested notes before `scan` gains name display. If none works, `scan` ships without names and the fallback recorded for #7 is that the user picks networks from `networksetup -listpreferredwirelessnetworks`.

Alternative considered: build `scan` first and add names later. Rejected because the spike may force an app bundle, which changes how `scan` is built and distributed.

### Probe runs networkQuality once plus 20 internet pings

One `networkQuality -c` run yields `base_rtt`, `responsiveness`, `dl_throughput` and `ul_throughput`; 20 pings to the internet host (`1.1.1.1`, the host `check` uses) at 0.2 s give loss, which `networkQuality` does not report. Steps 3, 4, 5 and 8 are not run. Estimated about 40 seconds per network; the estimate is confirmed by timing one probe during the spike.

Alternative considered: run `check` and `throughput` per network. Rejected: 3 to 4 minutes per network and hundreds of MB.

### Metered networks get pings only

The probe takes a `metered` flag. When it is true, `networkQuality` is not run and the throughput fields stay empty. The flag comes from `NWPath.isExpensive || NWPath.isConstrained`; if the path cannot be read within 2 seconds, the network is treated as metered (the conservative side: a missing speed result is cheaper than an unexpected few hundred MB). Whether a phone hotspot actually reports `isExpensive` is untested and is part of the spike.

### Command execution is injected into the library

The library defines a `CommandRunning` protocol with one method that runs an executable with arguments and returns its standard output. The CLI's existing `runCommand` becomes the production conformance; tests supply canned `networkQuality` and `ping` output. This keeps the library free of process handling decided in the CLI (including the Ctrl-C handling being finished in #5).

### Smoothest ordering puts lossy networks last, then sorts by responsiveness

A measurement whose ping loss exceeds `HopDiagnosis.lossThresholdPercent` (2.0) goes after every measurement at or under it. Within each group, higher responsiveness comes first; equal responsiveness is broken by lower idle latency; measurements without responsiveness (metered, or `networkQuality` failed) come after those with it, ordered by ping loss. Ties after that keep input order.

### Fastest ordering sorts by download rate

Higher download comes first; equal download is broken by higher upload. Measurements without throughput are not ranked; they are returned separately as "not measured" so a caller cannot mistake them for slow networks.

### Codes follow first appearance

A code mapping assigns "Network A", "Network B", … in the order names are first seen, then "Network AA", "Network AB" after Z. The same name always maps to the same code within one mapping. The mapping itself is never written to a file by this library.

### Scan output names appear only in the terminal

`scan` prints to standard output and writes no file. Names are printed only when the system returns them; otherwise the name column reads `(name hidden)` and a one-line note says Location Services authorization is needed.

## Implementation Contract

Behavior:

- `mac-network-test scan` prints one line per nearby network with signal (dBm), noise (dBm, or `n/a` when the system reports 0), channel and band, strongest signal first, and marks saved networks with `saved` when names are readable. It exits 0 when the scan succeeds, including when it finds nothing, and exits non-zero with a one-line reason when there is no Wi-Fi interface or the scan throws.
- Another package can `import NetworkDiagnosis` after depending on the library product `NetworkDiagnosis`.

Interface (Swift, in `NetworkDiagnosis`):

- `public protocol CommandRunning: Sendable { func run(_ executable: String, _ arguments: [String]) throws -> String }`
- `NetworkQualityResult` gains `idleLatencyMs: Double?` and `responsivenessRPM: Double?`, both defaulting to nil in the initializer so existing call sites compile unchanged; `parse` fills them from `base_rtt` and `responsiveness` when present.
- `public struct NetworkMeasurement: Equatable, Sendable` with `pingLossPercent: Double?`, `idleLatencyMs: Double?`, `responsivenessRPM: Double?`, `downMbps: Double?`, `upMbps: Double?`, `metered: Bool`.
- `public enum NetworkProbe { public static func measure(using: CommandRunning, metered: Bool) throws -> NetworkMeasurement }`; it pings first, then runs `networkQuality -c` unless metered, so pings never overlap the load test.
- `public enum NetworkRanking` with `smoothest(_:)` and `fastest(_:)` taking `[(label: String, measurement: NetworkMeasurement)]`; `smoothest` returns labels in order, `fastest` returns `(ranked: [String], notMeasured: [String])`.
- `public struct NetworkCodes` with `public mutating func code(for name: String) -> String`.

Failure modes:

- Unparseable `networkQuality` output leaves the four `networkQuality` fields nil; unparseable ping output leaves `pingLossPercent` nil. Neither throws; a command that cannot be launched throws.
- Measurements with nil fields are placed by the ordering rules above, never dropped silently from `smoothest`.

Acceptance:

- Unit tests for every spec example, each file carrying `spec-example: <capability> / <Example title>`.
- `swift build` and `swift test` pass.
- `scan` run on a real Mac, with the result and macOS version recorded in the README's tested notes.

Scope:

- In: the spike, `scan`, the library product, `CommandRunning`, `NetworkProbe`, `NetworkRanking`, `NetworkCodes`, the `NetworkQualityResult` fields, README updates.
- Out: any multi-network command, Wi-Fi switching, writing measurements to files, moving `check` or `throughput` onto `NetworkProbe`.

## Risks / Trade-offs

- [Authorization is impossible for a command-line tool] → `scan` ships without names; the fallback is recorded for #7.
- [An authorization prompt confuses users of a network tool] → the usage description states that macOS requires it to show network names and that the names stay on this Mac.
- [`isExpensive` does not flag a hotspot] → the spike tests it; until then the README marks metered detection as untested.
- [One snapshot is not representative] → every measurement is a point in time; callers should show when it was taken. This is recorded in the #19 diagnosis as residue.

## Open Questions

- Which of the three authorization routes works (spike).
- Whether a phone hotspot sets `NWPath.isExpensive` (spike).
