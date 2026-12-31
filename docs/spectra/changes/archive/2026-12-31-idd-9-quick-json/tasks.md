## 1. The document

- [x] 1.1 "The output is one JSON document", "Results that are not to be used are marked" and "The output names no network": tests first, tagged `spectra-scenario: quick-json / The output is one JSON document / field names`, `… / values that were not measured`, `spectra-scenario: quick-json / Results that are not to be used are marked / the network changed` and `spectra-scenario: quick-json / The output names no network / a hostile program name`, then `QuickReport`. Verified by `swift test`.
- [x] 1.2 [after: 1.1] `quick --json`, with every line for people kept off standard output. Verified by parsing the output of `quick --compare --json` and by comparing the text output with the version before.

## 2. Documentation and final checks

- [x] 2.1 [after: 1.2] README in both languages: the option, the fields and the codes. Verified by reading it against the output.
- [x] 2.2 [after: 2.1] Full check: `swift build` without warnings and `swift test`.
