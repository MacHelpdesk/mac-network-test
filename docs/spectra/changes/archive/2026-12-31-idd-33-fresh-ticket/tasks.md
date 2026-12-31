## 1. The launcher and the release step

- [x] 1.1 "Nothing unchecked is run": the message for a notarization that was not confirmed, test first, tagged `spectra-scenario: network-plugin / Nothing unchecked is run / a program notarized minutes ago`. Verified by `/bin/bash Tests/test_launcher.sh`.
- [x] 1.2 [after: 1.1] `make release-notarize` waits for the ticket. Verified by `make -n`, and by the next release.
