## Why

`quick` only prints text for people. A plugin, a shared status server and before/after comparisons (issues #7, #9, #20) would each have to parse that text, and would break when the wording changes.

## What Changes

- `quick --json` prints one JSON document instead of text. It works with `--interface`, `--compare` and `--speed`.
- The document has a schema number, and codes instead of sentences for the judgments.

## Non-Goals

- `check --json` and `throughput --json`: `check` is being changed in another pull request, so issue #9 stays open for them.
- The Wi-Fi name, even as an option: the document is meant to be stored and passed on.
- Writing files.

## Capabilities

### New Capabilities

- `quick-json`: what `quick --json` prints, what it leaves out, and when it says not to use the results.

### Modified Capabilities

(none)

## Impact

- Affected specs: quick-json (new).
- Affected code: new Sources/NetworkDiagnosis/QuickReport.swift; Sources/MacNetworkTestCLI/Quick.swift; new Tests/NetworkDiagnosisTests/QuickReportTests.swift; README.md in both languages.
