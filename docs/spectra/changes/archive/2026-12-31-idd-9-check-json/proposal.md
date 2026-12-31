## Why

Other programs can only parse the text of `check`, which breaks when the wording changes (issue #9). Writing its output as codes also showed that `quick` takes the far end of a VPN tunnel for the local gateway, and so names the wrong place (issue #34).

## What Changes

- `check --json` prints one JSON document with the measured values and the judgments as codes.
- Over a tunnel `quick` names no place, in text and in JSON.
- The skill reads `check --json`, and knows a network that blocks pings.
- Version 0.3.0.

## Non-Goals

- JSON for `throughput` and `scan`.
- Finding out what is wrong inside a tunnel.

## Capabilities

### New Capabilities

- `check-json`: the document that `check --json` prints.

### Modified Capabilities

- `network-in-use`: what `quick` says over a tunnel.

## Impact

- Affected specs: check-json (new), network-in-use (modified).
- Affected code: Sources/NetworkDiagnosis/CheckReport.swift (new), QuickReport.swift, HopDiagnosis.swift and TCPAssessment.swift; Sources/MacNetworkTestCLI/Check.swift, Quick.swift, OwnTraffic.swift, Throughput.swift and Version.swift; Tests/NetworkDiagnosisTests/CheckReportTests.swift (new); plugin/skills/network-diagnose/SKILL.md, plugin/.claude-plugin/plugin.json, README.md, CHANGELOG.md.
