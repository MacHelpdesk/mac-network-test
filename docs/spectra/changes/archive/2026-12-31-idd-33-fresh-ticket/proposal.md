## Why

For some minutes after Apple accepts a program, a Mac can still be told that it is not notarized. The launcher then refused a good download without saying what to do, and `make release-notarize` failed (issue #33).

## What Changes

- The launcher tells a missing signature from a notarization that cannot be seen, and says to try again for the second.
- `make release-notarize` waits before it asks, and asks for up to 20 minutes.
- Version 0.2.1.

## Non-Goals

- Running a program whose notarization was not confirmed.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `network-plugin`: what the launcher says when the notarization was not confirmed.

## Impact

- Affected specs: network-plugin (modified).
- Affected code: plugin/scripts/network-test.sh, Tests/test_launcher.sh, Makefile, CHANGELOG.md, plugin/.claude-plugin/plugin.json, Sources/MacNetworkTestCLI/Version.swift.
