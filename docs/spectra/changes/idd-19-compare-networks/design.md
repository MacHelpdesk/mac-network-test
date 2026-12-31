## Context

`mac-network-test` measures only the network in use. Issue #19 asks for a comparison of the reachable networks; the user decided (2026-12-05) that the comparison ranks "smoothest" and "fastest" separately, considers only networks saved on this Mac, returns to the original network afterwards, and that switching Wi-Fi lives in the separate tuning repository from #7. The user limited this change to the library pieces and `scan`; no compare command ships here. After the spike, the user decided (2026-12-06) that network names are handled entirely by #7's tool.

Current state, read from the source:

- `Package.swift` declares only an executable product, so `NetworkDiagnosis` cannot be imported by another package.
- Pinging and command execution are private to the CLI target: `Check` has a private `ping` that runs `/sbin/ping -c <count> -i 0.2 -q <host>`, and `runCommand` lives in `Sources/MacNetworkTestCLI/CommandRunner.swift`.
- `NetworkQualityResult.parse` reads only `dl_throughput` and `ul_throughput`; eight call sites construct it with `downMbps:upMbps:`.
- `HopDiagnosis.lossThresholdPercent` is 2.0 and is already the loss threshold for a degraded hop.
- `WiFiProbe.swift` never reads SSID or BSSID, by design, because they reveal location.

Spike results (2026-12-06, macOS 27.3, Developer ID signed with Hardened Runtime; the user watched for prompts):

- Names became readable only in route b3: a `.app` bundle, launched with `open`, signed with the entitlement `com.apple.security.personal-information.location`. It then read names for every scanned network, every saved profile, and the current network. A background (`LSUIElement`) app with the entitlement also obtained it.
- No prompt and no entry under Location Services for: the executable run directly, with or without the entitlement; an app without the entitlement, foreground or background; the executable launched as a child of the already-authorized app, with or without the entitlement.
- A rebuilt copy of the authorized app, at a different path with the same bundle identifier, prompted again; whether the new code hash or the new path caused it was not separated.
- On a phone hotspot with a VPN on (default route through `utun11`): the default path reported `isExpensive=false`; the path monitor restricted to Wi-Fi reported `isExpensive=true`. An ordinary Wi-Fi network was not available for the contrast reading.
- One probe took 50 s measured (ping 4 s, `networkQuality -c` 46 s); `networkQuality` reported `interface_name` `utun11`, so it measured the VPN path.

## Goals / Non-Goals

**Goals:**

- Show what is nearby with `scan`, without names.
- Give another package one call that measures the network in use and returns everything both rankings need, including which interface it went through.
- Tell another package whether the Wi-Fi path is metered, in a way a VPN does not hide.
- Rank measurements by smoothness and by speed with pure, tested functions.

**Non-Goals:**

- Network names, saved-network matching, and name codes (#7's tool).
- Comparing several networks, switching Wi-Fi, restoring the original network (#7).
- A combined score.
- Any change to the output of `check` or `throughput`.

## Decisions

### Location authorization spike runs before any name-dependent code

Done as task 1.1; results are in Context. Outcome: only an authorized `.app` process reads names, so names cannot be provided by this command-line tool.

### Scan never shows network names

**Supersedes**: idd-19-compare-networks / Scan output names appear only in the terminal

`scan` prints signal, noise, channel and band for each network and no name, and ends with one note that names need an app with Location Services access, which #7's tool provides. `WiFiProbe.swift` keeps reading no SSID or BSSID.

Alternatives considered (user decision, 2026-12-06): a helper `.app` that `scan` launches and reads back, rejected because #7's tool must already be an authorized app to read and restore the current network, so a second authorized app adds signing, notarization and a second prompt for the same capability; turning the whole tool into an app, rejected as the largest change to how `check` and `throughput` are run.

### Probe runs networkQuality once plus 20 internet pings

One `networkQuality -c` run yields `base_rtt`, `responsiveness`, `dl_throughput`, `ul_throughput` and `interface_name`; 20 pings to the internet host (`1.1.1.1`, the host `check` uses) at 0.2 s give loss, which `networkQuality` does not report. Steps 3, 4, 5 and 8 are not run. Measured once at 50 s per network on a hotspot through a VPN; other networks will differ.

### Metered networks get pings only

**Supersedes**: idd-19-compare-networks / Metered networks get pings only (the earlier version read the default path)

The probe takes a `metered` flag. When it is true, `networkQuality` is not run and the throughput fields stay empty. The library's metered check reads `isExpensive || isConstrained` from a path monitor restricted to Wi-Fi, not from the default path, because a VPN on the default path hides the hotspot (measured). If that path cannot be read within 2 seconds, or there is no Wi-Fi path, the check reports metered (the conservative side). Whether an ordinary Wi-Fi network reports `isExpensive=false` on its Wi-Fi path is untested.

### Measurements through a VPN tunnel are flagged

`NetworkMeasurement` records the `interface_name` reported by `networkQuality` and sets `throughTunnel` when that name starts with `utun`. A measurement taken through a tunnel describes the VPN path, not the Wi-Fi network; callers comparing networks need to know. Ranking does not exclude them; the flag is for the caller to show.

### Command execution is injected into the library

The library defines a `CommandRunning` protocol with one method that runs an executable with arguments and returns its standard output. The CLI's existing `runCommand` becomes the production conformance; tests supply canned `networkQuality` and `ping` output. This keeps the library free of process handling decided in the CLI (including the Ctrl-C handling being finished in #5).

### Smoothest ordering puts lossy networks last, then sorts by responsiveness

A measurement whose ping loss exceeds `HopDiagnosis.lossThresholdPercent` (2.0) goes after every measurement at or under it. Within each group, higher responsiveness comes first; equal responsiveness is broken by lower idle latency; measurements without responsiveness (metered, or `networkQuality` failed) come after those with it, ordered by ping loss. Ties after that keep input order.

### Fastest ordering sorts by download rate

Higher download comes first; equal download is broken by higher upload. Measurements without throughput are not ranked; they are returned separately as "not measured" so a caller cannot mistake them for slow networks.

### Name codes move to the switching tool

**Supersedes**: idd-19-compare-networks / Codes follow first appearance

With no names in this repository, the name-to-code mapping has no caller here; it belongs with the names in #7's tool. The rule decided on #19 (names in the terminal, codes in files) carries over to that tool.

## Implementation Contract

Behavior:

- `mac-network-test scan` prints one line per nearby network with signal (dBm), noise (dBm, or `n/a` when the system reports 0), channel and band, strongest signal first, no names, then one note about names. It exits 0 when the scan succeeds, including when it finds nothing, and exits non-zero with a one-line reason when there is no Wi-Fi interface or the scan throws. It writes no file.
- Another package can `import NetworkDiagnosis` after depending on the library product `NetworkDiagnosis`.

Interface (Swift, in `NetworkDiagnosis`):

- `public protocol CommandRunning: Sendable { func run(_ executable: String, _ arguments: [String]) throws -> String }`
- `NetworkQualityResult` gains `idleLatencyMs: Double?`, `responsivenessRPM: Double?` and `interfaceName: String?`, defaulting to nil in the initializer so existing call sites compile unchanged; `parse` fills them from `base_rtt`, `responsiveness` and `interface_name` when present.
- `public struct NetworkMeasurement: Equatable, Sendable` with `pingLossPercent: Double?`, `idleLatencyMs: Double?`, `responsivenessRPM: Double?`, `downMbps: Double?`, `upMbps: Double?`, `interfaceName: String?`, `throughTunnel: Bool`, `metered: Bool`.
- `public enum NetworkProbe { public static func measure(using: CommandRunning, metered: Bool) throws -> NetworkMeasurement }`; it pings first, then runs `networkQuality -c` unless metered, so pings never overlap the load test.
- `public enum MeteredWiFi { public static func current(timeout: TimeInterval = 2) -> Bool }`, reading the Wi-Fi-restricted path.
- `public enum NetworkRanking` with `smoothest(_:)` and `fastest(_:)` taking `[(label: String, measurement: NetworkMeasurement)]`; `smoothest` returns labels in order, `fastest` returns `(ranked: [String], notMeasured: [String])`.
- A pure scan formatter in `NetworkDiagnosis` taking scanned networks (signal, noise, channel, band) and returning lines.

Failure modes:

- Unparseable `networkQuality` output leaves its fields nil; unparseable ping output leaves `pingLossPercent` nil. Neither throws; a command that cannot be launched throws.
- Measurements with nil fields are placed by the ordering rules above, never dropped silently from `smoothest`.

Acceptance:

- Unit tests for every spec example, each file carrying `spec-example: <capability> / <Example title>`.
- `swift build` and `swift test` pass.
- `scan` and `MeteredWiFi.current()` run on a real Mac, with results and macOS version recorded in the README's tested notes.

Scope:

- In: `scan`, the library product, `CommandRunning`, `NetworkProbe`, `MeteredWiFi`, `NetworkRanking`, the scan formatter, the `NetworkQualityResult` fields, README updates.
- Out: names, saved-network matching, name codes, any multi-network command, Wi-Fi switching, writing measurements to files, moving `check` or `throughput` onto `NetworkProbe`, any app bundle or entitlement.

## Risks / Trade-offs

- [An ordinary Wi-Fi also reports expensive on its Wi-Fi path] → the conservative result is skipping speed tests on it; task 1.3 measures this when an ordinary Wi-Fi is available, and the README keeps it untested until then.
- [The Wi-Fi path is metered but traffic goes through wired Ethernet] → the probe skips the speed test although it would be free; accepted, since the probe exists to compare Wi-Fi networks.
- [One snapshot is not representative] → every measurement is a point in time; callers should show when it was taken. Recorded in the #19 diagnosis as residue.

## Open Questions

- Whether an ordinary Wi-Fi network reports `isExpensive=false` on its Wi-Fi path (task 1.3).
- For #7: whether re-authorization after an update is caused by the code hash or the app's path.
