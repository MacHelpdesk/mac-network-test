## Why

At a venue with several networks in reach (venue Wi-Fi, hotel Wi-Fi, a phone hotspot), `mac-network-test` can only measure the network it is connected to now. Issue #19 asks which of the reachable networks is the smoothest and the fastest. Comparing them needs three pieces: knowing what is nearby, measuring one network the same way each time, and ordering the results. Switching between networks changes settings, so it belongs to the separate tuning tool decided in #7; this change builds the read-only pieces that tool will call.

The spike in this change (2026-12-06, macOS 27.3, tasks 1.1 and 1.2) settled two facts. Network names are readable only by a signed `.app` that carries the Location Services entitlement and runs as its own process; a command-line tool cannot obtain the authorization, directly or as a child of an authorized app. And a phone hotspot is reported as expensive only on the Wi-Fi path: with a VPN on, the default path hides it.

## What Changes

- The spike (done): Location Services authorization routes and metered-network detection, recorded in tasks 1.1 and 1.2.
- A new `scan` subcommand: lists nearby networks with signal, noise, channel and band, strongest first, without names; it writes no file.
- A library product `NetworkDiagnosis` in `Package.swift`, so another package can import it.
- A library API that measures the network currently in use: one `networkQuality -c` run plus 20 pings to the internet host, returning idle latency, responsiveness, download and upload rates, ping loss, and the interface the measurement went through, flagged when it is a VPN tunnel. On a metered network it runs only the pings.
- A library function that reports whether the Wi-Fi path is metered.
- Two pure ranking functions over a set of measurements: "smoothest" and "fastest", kept separate.

## Non-Goals

- Network names anywhere in `mac-network-test`: the user decided on 2026-12-06 that names belong to #7's tool, which has to be an authorized app anyway to read the current network and return to it. The name-to-code mapping moves there too.
- No command that compares several networks, switches Wi-Fi, or returns to the original network (#7). A manual compare mode was declined on 2026-12-05.
- No combined score merging smoothness and speed.
- No change to `check` or `throughput` output.

## Capabilities

### New Capabilities

- `network-scan`: the `scan` subcommand, its fields and ordering, and that it shows no names.
- `network-probe`: measuring the network in use once, the metered-network rule, and the tunnel flag.
- `network-ranking`: the smoothest and fastest orderings.

### Modified Capabilities

(none)

## Impact

- Affected specs: network-scan, network-probe, network-ranking (new).
- Affected code: Package.swift (new library product); Sources/MacNetworkTestCLI/MacNetworkTest.swift (register `scan`); new files under Sources/MacNetworkTestCLI/ for the scan and under Sources/NetworkDiagnosis/ for the probe, metered check, ranking and scan formatting; Sources/NetworkDiagnosis/NetworkQualityResult.swift (read `base_rtt`, `responsiveness` and `interface_name` as well); tests under Tests/NetworkDiagnosisTests/. Sources/MacNetworkTestCLI/WiFiProbe.swift is unchanged: it still reads no SSID or BSSID.
- README.md: describes `scan`, why it shows no names, and the spike results marked tested or untested.
- No app bundle, entitlement or new signing step in this repository.
