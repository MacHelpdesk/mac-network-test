# quick-json Specification

## Purpose

`quick --json` gives other programs the results of `quick`: a document with stable field names, without anything that says where the Mac is.

## Requirements

### Requirement: The output is one JSON document

With `--json`, `quick` SHALL print exactly one JSON document to standard output and nothing else there. The document SHALL carry `schema`, `command`, `version`, `startedAt` (with its time zone), `usable` and `links`, one entry per measured link, and `interfaceInUse`, the interface that internet traffic takes when the report is written, unless there is none. Where a threshold decides, the document SHALL carry the decision: `strong` for the Wi-Fi signal and `busy` for this Mac's own traffic. Judgments SHALL be codes, not sentences, except for `conclusion`, which SHALL be present only when a wired link and Wi-Fi were compared. A value that was not measured SHALL be left out. Removing or renaming a field SHALL raise the number in `schema`. When nothing can be measured, `quick` SHALL print the reason to standard error, no document, and exit non-zero.

#### Scenario: The output is one JSON document

- **WHEN** `quick --json` runs
- **THEN** standard output is one JSON document with the fields below

##### Example: field names

- **GIVEN** a report of a wired link whose internet pings fail
- **WHEN** it is written as JSON
- **THEN** `schema` is 1, `kind` is `wired`, `pingVerdict` is `upstreamProblem`, `trouble` is `pastGateway`, and the names of all fields are the listed ones

##### Example: values that were not measured

- **GIVEN** a host that answered no ping, and no reading of the interface counters
- **WHEN** the report is written as JSON
- **THEN** the ping has `lossPercent` 100 and no `averageMs`, and the link has no `traffic`

##### Example: thresholds are applied

- **GIVEN** Wi-Fi at -67 dBm and at -68 dBm with noise at -95 dBm, and 17 MB of own traffic in 10 seconds
- **WHEN** the report is written as JSON
- **THEN** `strong` is true for the first and false for the second, and `busy` is true

---
### Requirement: Results that are not to be used are marked

When the network changed during the test, or a link to compare is no longer connected when its turn comes, `quick --json` SHALL still print the document, with `usable` false, and exit 1. With `--compare` it SHALL then stop before measuring the next link and give no conclusion. A Wi-Fi name that could not be read SHALL NOT make the document unusable; `sameNetworkAtEnd` says `unknown` then.

#### Scenario: Results that are not to be used are marked

- **WHEN** one of the measured links changed
- **THEN** `usable` is false

##### Example: the network changed

- **GIVEN** two links, one of them `changed` at the end
- **WHEN** the report is written as JSON
- **THEN** `usable` is false; it is true when both are `same`, true when one is `unknown`, and false when no link was measured

##### Example: a link that disappeared

- **GIVEN** the first link measured and the second one gone
- **WHEN** the report is written as JSON
- **THEN** it holds the first link and `usable` is false

---
### Requirement: The output names no network

The document SHALL hold no Wi-Fi name, no BSSID, no gateway address and no address of this Mac. It SHALL hold the names of the programs that moved most data, as JSON strings.

#### Scenario: The output names no network

- **WHEN** a report is written as JSON
- **THEN** it has only the listed fields, none of which holds a network's name or a local address

##### Example: a hostile program name

- **GIVEN** a program name with a quote, a line break and a terminal control sequence
- **WHEN** the report is written as JSON
- **THEN** the document stays valid, the name reads back unchanged, and no control character is in the text

---
### Requirement: Independent rates

Schema 1 SHALL retain `wiredSpeed`, add `ethernetMbps` for known Ethernet media and expose `usb.status` as `negotiated`, `unknownSpeed` or `unresolved` for a USB device or an uncertain wired path. Confirmed non-USB paths and non-wired links SHALL omit `usb`. USB identifiers SHALL NOT be encoded. `speed` SHALL remain the independent, opt-in internet measurement. A result explicitly naming another interface SHALL be marked failed and its rates discarded.

#### Scenario: Independent rates

- **WHEN** both negotiated rates are known
- **THEN** `usb.slowerThanEthernet` is true exactly when `usb.negotiatedMbps < ethernetMbps`

##### Example: slower USB

- **GIVEN** Ethernet 1000 Mbps and USB 480 Mbps
- **WHEN** running without a speed test
- **THEN** the comparison is true, `speed.status` is `notAsked` and the ping/TCP verdicts are independent

##### Example: incomplete readings

- **GIVEN** a missing Ethernet or USB rate
- **WHEN** the link is encoded
- **THEN** the missing value and the comparison are absent, even when internet throughput was measured
