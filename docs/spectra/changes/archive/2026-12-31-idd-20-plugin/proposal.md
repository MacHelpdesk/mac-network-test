## Why

Someone who tells Claude that the network is slow gets no help from this tool: it is a command-line program that has to be cloned and built, and nothing tells Claude that it exists (issue #20).

## What Changes

- A Claude Code plugin in `plugin/` with one skill, `network-diagnose`: which measurement to run, how to read it, what to say, and which measurements need the person's agreement first.
- A launcher that installs the signed and notarized release belonging to the plugin's version on first use.
- `make release-sign` and `make release-notarize`, a changelog, and checks in CI for the plugin.
- Version 0.2.0 for the plugin and the program.
- `quick --json` says which interface is in use and applies the thresholds itself, so the skill does not have to; a comparison whose second link disappears still prints what it measured.

## Non-Goals

- An MCP server: one for the whole series is planned instead (MacHelpdesk/mac-helpdesk#45).
- Changing any setting, or switching networks (#7).
- Building from source on the person's Mac: it would need a Swift toolchain.

## Capabilities

### New Capabilities

- `network-plugin`: how the plugin gets the program, and what the skill may run.

### Modified Capabilities

- `quick-json`: `interfaceInUse`, `strong`, `busy`, and a link that disappears.

## Impact

- Affected specs: network-plugin (new), quick-json (modified).
- Affected code: new plugin/, Tests/test_launcher.sh, Tests/test_privacy.sh, scripts/, Makefile, CHANGELOG.md, .github/workflows/plugin.yml; Sources/MacNetworkTestCLI/Version.swift and Quick.swift, Sources/NetworkDiagnosis/QuickReport.swift; README.md in both languages.
- The marketplace entry is in MacHelpdesk/mac-helpdesk.
