## Why

At a venue with several networks in reach (venue Wi-Fi, hotel Wi-Fi, a phone hotspot), `mac-network-test` can only measure the network it is connected to now. Issue #19 asks which of the reachable networks is the smoothest and the fastest. Comparing them needs three pieces: knowing what is nearby, measuring one network the same way each time, and ordering the results. Switching between networks changes settings, so it belongs to the separate tuning tool decided in #7; this change builds the read-only pieces that tool will call.

Measured on macOS 27.3 (2026-12-05, see the #19 diagnosis): without Location Services authorization, a CoreWLAN scan returns signal, channel and band but no network names, the names of saved networks are nil through CoreWLAN (but readable through `networksetup -listpreferredwirelessnetworks`), and the name of the current network is unreadable. Whether a command-line tool can obtain that authorization is unknown, so it is the first task.

## What Changes

- A spike, done first, that tries three ways to obtain Location Services authorization for this tool and records which network names each makes readable, and whether `NWPath.isExpensive` / `isConstrained` identifies a metered network such as a phone hotspot.
- A new `scan` subcommand: lists nearby networks with signal, noise, channel and band, strongest first. When network names are readable it shows them in the terminal and marks networks saved on this Mac; it writes no file.
- A library product `NetworkDiagnosis` in `Package.swift`, so another package can import it.
- A library API that measures the network currently in use: one `networkQuality -c` run plus 20 pings to the internet host, returning idle latency, responsiveness, download and upload rates, and ping loss. On a metered network it runs only the pings.
- Two pure ranking functions over a set of such measurements: "smoothest" and "fastest", kept separate.
- A function that replaces network names with stable codes (Network A, B, C) for any output written to a file.

## Non-Goals

- No command that compares several networks, switches Wi-Fi, or returns to the original network: that is #7's separate repository, which does not exist yet. A manual compare mode was considered and declined by the user on 2026-12-05.
- No combined score merging smoothness and speed: the user chose two separate rankings.
- No change to `check` or `throughput` output.

## Capabilities

### New Capabilities

- `network-scan`: the `scan` subcommand, its fields, ordering, and when network names appear.
- `network-probe`: measuring the network in use once, including the metered-network rule.
- `network-ranking`: the smoothest and fastest orderings and the name-to-code mapping.

### Modified Capabilities

(none)

## Impact

- Affected specs: network-scan, network-probe, network-ranking (new).
- Affected code: Package.swift (new library product); Sources/MacNetworkTestCLI/MacNetworkTest.swift (register `scan`); Sources/MacNetworkTestCLI/WiFiProbe.swift (its comment states SSIDs are never read; the scan reads names only for the terminal); new files under Sources/MacNetworkTestCLI/ for the scan and under Sources/NetworkDiagnosis/ for the probe, ranking and code mapping; Sources/NetworkDiagnosis/NetworkQualityResult.swift (read `base_rtt` and `responsiveness` as well); tests under Tests/NetworkDiagnosisTests/.
- README.md: the privacy section gains the exception that names may appear in the terminal but never in files; the Location Services result goes into the tested / untested notes.
- If authorization requires an app bundle, distribution changes from a bare executable; the spike decides this.
