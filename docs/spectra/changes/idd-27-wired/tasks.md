## 1. Which link is measured

- [ ] 1.1 "quick says which link it measures": tests first, tagged `spectra-scenario: network-in-use / The report says which link was measured / each kind of link is told apart` and `… / the speed of a wired link`, then `LinkKind` and `WiredLink`. Verified by `swift test`.
- [ ] 1.2 [after: 1.1] `quick` prints the link before measuring and lists an unused Wi-Fi separately, reading kinds and media from SystemConfiguration. Verified by running it with a cable and Wi-Fi connected.

## 2. A chosen interface

- [ ] 2.1 [after: 1.2] "Every measurement uses the chosen interface": tests first, tagged `spectra-scenario: network-in-use / Every measurement uses the chosen interface / a chosen interface reaches each command`, `… / nothing chosen` and `… / the interface is found`, then `ProbeArguments`, `InterfacePath`, an optional interface in `TCPProbe`, and `--interface`. Verified by `swift test` and by running `quick --interface` on both links.

## 3. Noticing a change

- [ ] 3.1 [after: 1.1] "A switch during the test is noticed": tests first, tagged `spectra-scenario: network-in-use / A switch during the test is noticed / unplugging the cable`, `… / Wi-Fi changes while the cable is measured` and `… / another Wi-Fi with the same gateway address`, then `NetworkIdentity`. Verified by `swift test`.

## 4. Side by side

- [ ] 4.1 [after: 2.1, 3.1] "Wired and Wi-Fi are compared side by side": tests first, tagged `spectra-scenario: network-in-use / Wired and Wi-Fi side by side / only one link is in trouble`, `… / both links or neither` and `… / different gateways`, then `LinkComparison` and `--compare`. Verified by `swift test` and by running `quick --compare --speed` with both links connected.
- [ ] 4.2 [after: 2.1] "A speed test that stops at once is run again": test first, tagged `spectra-scenario: network-in-use / networkQuality gives up / it gives up twice` and `… / it works the second time`, then `SpeedTest`. Verified by `swift test`.

## 5. Documentation and final checks

- [ ] 5.1 [after: 4.1, 4.2] README in both languages: wired and Wi-Fi can both be measured, the new options, step 7, and what was tested on which macOS version. Verified by reading it against the output.
- [ ] 5.2 [after: 5.1] Full check: `swift build` without warnings, `swift test`, and `check` still prints steps 1, 6, 2, 5 and 8.
