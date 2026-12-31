## 1. The document

- [x] 1.1 "The output of check is one JSON document": `CheckReport`, tests first, tagged `spectra-scenario: check-json / The output of check is one JSON document / field names` and `spectra-scenario: check-json / The output of check is one JSON document / values that were not measured`. Verified by `swift test`.
- [x] 1.2 [after: 1.1] `check --json`. Verified by a real run, and by comparing the text output with the one before.

## 2. The tunnel

- [x] 2.1 [after: 1.1] "No place is named over a tunnel": tests first, tagged `spectra-scenario: network-in-use / No place is named over a tunnel / loss on both pings`. Verified by `swift test`.

## 3. The skill and the documentation

- [x] 3.1 [after: 1.2, 2.1] SKILL.md, README in both languages, changelog, version 0.3.0. Verified by `claude plugin validate plugin` and by reading.
