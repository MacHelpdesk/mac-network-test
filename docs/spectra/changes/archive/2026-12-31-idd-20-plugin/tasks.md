## 1. The launcher

- [x] 1.1 "The released program is installed once and then used" and "Nothing unchecked is run": tests first, tagged `spectra-scenario: network-plugin / The released program is installed once and then used / first use`, `… / later use`, `spectra-scenario: network-plugin / Nothing unchecked is run / a file that fails a check` and `… / another version`, then `plugin/scripts/network-test.sh`. Verified by `/bin/bash Tests/test_launcher.sh`.
- [x] 1.2 [after: 1.1] `make release-sign` and `make release-notarize`. Verified by signing a build and running it through the launcher.

## 2. The skill

- [x] 2.1 [after: 1.1] "The skill measures and changes nothing": `plugin/skills/network-diagnose/SKILL.md` and the manifest. Verified by `claude plugin validate plugin` and by a fresh Claude following the skill.

- [x] 2.2 [after: 2.1] "The output is one JSON document" and "Results that are not to be used are marked": `interfaceInUse`, `strong`, `busy` and a link that disappears. Tests tagged `spectra-scenario: quick-json / The output is one JSON document / thresholds are applied` and `spectra-scenario: quick-json / Results that are not to be used are marked / a link that disappeared`. Verified by `swift test`.

## 3. Checks and documentation

- [x] 3.1 [after: 1.1] CI for the plugin, the privacy check of the series, the version check, and the changelog. Verified by running each check.
- [x] 3.2 [after: 2.1] README in both languages: installing the plugin. Verified by reading.
