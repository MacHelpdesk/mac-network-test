## Purpose

The `scan` subcommand shows which Wi-Fi networks are in reach and how strong each one is, without joining any of them. It is the read-only first step of comparing networks (issue #19).

## ADDED Requirements

### Requirement: Scan lists nearby networks strongest first

`mac-network-test scan` SHALL print one line per network found by a Wi-Fi scan, ordered by signal strength from strongest to weakest, each line giving signal in dBm, noise in dBm, channel number and band. A noise reading of 0 SHALL be printed as `n/a`. The lines SHALL be produced by a pure formatting function in `NetworkDiagnosis` so they can be tested without a Wi-Fi interface.

#### Scenario: several networks in reach

- **WHEN** the scan returns networks with different signal strengths
- **THEN** the lines appear from strongest to weakest signal

##### Example: three networks ordered by signal

- **GIVEN** scanned networks with signal -67 dBm (channel 36, 5 GHz, noise -95), -49 dBm (channel 1, 2.4 GHz, noise 0) and -59 dBm (channel 6, 2.4 GHz, noise 0), all without names
- **WHEN** the lines are formatted
- **THEN** the order is -49, -59, -67; the -49 and -59 lines show noise `n/a`; the -67 line shows noise `-95 dBm`, channel 36 and `5 GHz`

#### Scenario: nothing in reach

- **WHEN** the scan returns no networks
- **THEN** a single line says no Wi-Fi networks were found and the command exits 0

##### Example: empty scan

- **GIVEN** an empty list of scanned networks
- **WHEN** the lines are formatted
- **THEN** the output is exactly one line stating that no Wi-Fi networks were found

### Requirement: Names appear only when the system returns them

When the system returns a network's name, the scan line SHALL show it and SHALL mark the network `saved` if the name is among the networks saved on this Mac. When the system returns no name, the line SHALL show `(name hidden)`, and the output SHALL end with one note saying that macOS shows network names only after Location Services authorization. `scan` SHALL NOT write any file.

#### Scenario: names hidden

- **WHEN** every scanned network has no name
- **THEN** every line shows `(name hidden)` and the Location Services note appears once

##### Example: hidden names and the authorization note

- **GIVEN** two scanned networks without names
- **WHEN** the lines are formatted
- **THEN** both lines contain `(name hidden)` and the last line is the Location Services note

#### Scenario: names readable

- **WHEN** scanned networks have names and some match saved networks
- **THEN** the matching lines carry `saved` and no Location Services note appears

##### Example: one saved network among two

- **GIVEN** scanned networks named "Cafe" and "Lobby", and saved networks "Lobby" and "Home"
- **WHEN** the lines are formatted
- **THEN** the "Lobby" line contains `saved`, the "Cafe" line does not, and no Location Services note is printed

### Requirement: Scan reports a missing Wi-Fi interface

When this Mac has no Wi-Fi interface, or the scan call fails, `scan` SHALL print one line naming the reason and exit with a non-zero status.

#### Scenario: no Wi-Fi interface

- **WHEN** `scan` runs on a Mac whose Wi-Fi interface is absent
- **THEN** it prints a one-line reason and exits non-zero

##### Example: no interface

No executable check: the condition requires a Mac without a Wi-Fi interface (or with it removed), which the test suite cannot simulate through CoreWLAN; it is verified manually and recorded in the README's tested notes.
