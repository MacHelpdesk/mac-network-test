## Why

With a cable plugged in and Wi-Fi on, traffic uses the cable, but `quick` puts the Wi-Fi's name first, so the result reads as if the Wi-Fi had been measured (issue #27). The tool can measure a wired link; its report, its check for a changed network and its choice of interface are built around Wi-Fi only.

## What Changes

- `quick` first says which interface is measured and what kind it is: wired, Wi-Fi, a tunnel or something else. A wired link shows its speed and duplex. A Wi-Fi that is connected but not measured gets a line of its own.
- `quick --interface <name>` measures a chosen interface: route, pings, TCP connections and speed test are bound to it.
- `quick --compare` measures every connected wired and Wi-Fi link in turn and prints them side by side with a conclusion (step 7 of the README).
- The check at the end compares the interface and the gateway as well as the Wi-Fi name.
- Whether a link is metered is read for the link that is measured, not always for the Wi-Fi.
- `quick --speed` runs `networkQuality` once more when it stops within five seconds without a result.

## Non-Goals

- Comparing several Wi-Fi networks or switching between them (#7, #19). `--compare` only uses links that are already connected, and changes no setting.
- `check`, `throughput` and `scan` keep their output. Their choice between Wi-Fi and "wired or other" is #13.
- Finding which link a VPN tunnel runs over (#15). `quick` notices when the connected links change under it, and says that the figures describe the way through the tunnel.
- Binding when no interface was named: it would send the test past a VPN that other programs use.

## Capabilities

### New Capabilities

- `network-in-use`: which link `quick` measures, how it says so, how it notices a change, and how a wired link and Wi-Fi are compared.

### Modified Capabilities

(none)

## Impact

- Affected specs: network-in-use (new).
- Affected code: Sources/MacNetworkTestCLI/Quick.swift; new Sources/MacNetworkTestCLI/LinkHardware.swift; new Sources/NetworkDiagnosis/LinkKind.swift, NetworkIdentity.swift, ProbeArguments.swift, InterfacePath.swift and LinkComparison.swift; Sources/NetworkDiagnosis/TCPProbe.swift (optional interface) and TCPAssessment.swift (wording); tests under Tests/NetworkDiagnosisTests/.
- README.md, both languages.
