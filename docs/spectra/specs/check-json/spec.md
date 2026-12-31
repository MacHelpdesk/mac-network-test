# check-json Specification

## Purpose

`check --json` gives other programs the results of `check`: a document with stable field names, without anything that says where the Mac is.

## Requirements

### Requirement: The output of check is one JSON document

With `--json`, `check` SHALL print exactly one JSON document to standard output and nothing else there. The document SHALL carry `schema`, `command`, `version`, `startedAt` (with its time zone), `interface` and `kind`, and what was measured: `wiFiSignal`, `trafficBeforePings`, `trafficDuringPings`, `gatewayPing`, `internetPing`, `pingVerdict`, `mtu` and `ipv6`. Judgments SHALL be codes, not sentences. A value that was not measured SHALL be left out, and `pingVerdict` and `mtu` SHALL be left out over a tunnel. `check` SHALL look at the route that leads to the internet host it measures, not at the default route, and SHALL work without a gateway: some VPNs leave the default route alone, and many have no gateway. Removing or renaming a field SHALL raise the number in `schema`. The document SHALL hold no Wi-Fi name, no gateway address and no address of this Mac. When the check cannot run, `check` SHALL print the reason to standard error, no document, and exit non-zero.

#### Scenario: The output of check is one JSON document

- **WHEN** `check --json` runs
- **THEN** standard output is one JSON document with the fields below

##### Example: field names

- **GIVEN** a report of Wi-Fi with a black hole above 1420 bytes and IPv6 that does not connect
- **WHEN** it is written as JSON
- **THEN** `schema` is 1, `kind` is `wiFi`, `mtu.verdict` is `blackHole`, `mtu.largestPassingBytes` is 1420, `ipv6.status` is `broken`, and the names of all fields are the listed ones

##### Example: values that were not measured

- **GIVEN** a report with nothing measured, and one whose full-size packets pass
- **WHEN** they are written as JSON
- **THEN** the first has only `schema`, `command`, `version`, `startedAt`, `interface` and `kind`, and the second has no `largestPassingBytes`
