## Purpose

The `scan` subcommand shows how many Wi-Fi networks are in reach and how strong each one is, without joining any of them and without names. It is the read-only first step of comparing networks (issue #19); names need an app with Location Services access and are left to the switching tool from #7.

## ADDED Requirements

### Requirement: Scan lists nearby networks strongest first

`mac-network-test scan` SHALL print one line per network found by a Wi-Fi scan, ordered by signal strength from strongest to weakest, each line giving signal in dBm, noise in dBm, channel number and band. A noise reading of 0 SHALL be printed as `n/a`. The lines SHALL be produced by a pure formatting function in `NetworkDiagnosis` so they can be tested without a Wi-Fi interface.

#### Scenario: several networks in reach

- **WHEN** the scan returns networks with different signal strengths
- **THEN** the lines appear from strongest to weakest signal

##### Example: three networks ordered by signal

- **GIVEN** scanned networks with signal -67 dBm (channel 36, 5 GHz, noise -95), -49 dBm (channel 1, 2.4 GHz, noise 0) and -59 dBm (channel 6, 2.4 GHz, noise 0)
- **WHEN** the lines are formatted
- **THEN** the network lines are in the order -49, -59, -67; the -49 and -59 lines show noise `n/a`; the -67 line shows noise `-95 dBm`, channel 36 and `5 GHz`

#### Scenario: nothing in reach

- **WHEN** the scan returns no networks
- **THEN** a single line says no Wi-Fi networks were found and the command exits 0

##### Example: empty scan

- **GIVEN** an empty list of scanned networks
- **WHEN** the lines are formatted
- **THEN** the output is exactly one line stating that no Wi-Fi networks were found

### Requirement: Scan shows no network names

`scan` SHALL NOT print any network name or BSSID, SHALL NOT read them, and SHALL end a non-empty listing with one note saying that names need an app with Location Services access. `scan` SHALL NOT write any file.

#### Scenario: networks listed

- **WHEN** the scan returns at least one network
- **THEN** no line contains a name and the last line is the note about names

##### Example: note after the listing

- **GIVEN** two scanned networks
- **WHEN** the lines are formatted
- **THEN** there are three lines, the first two are network lines, and the third is the note that names need an app with Location Services access

### Requirement: Scan reports a missing Wi-Fi interface

When this Mac has no Wi-Fi interface, or the scan call fails, `scan` SHALL print one line naming the reason and exit with a non-zero status.

#### Scenario: no Wi-Fi interface

- **WHEN** `scan` runs on a Mac whose Wi-Fi interface is absent
- **THEN** it prints a one-line reason and exits non-zero

##### Example: no interface

No executable check: the condition requires a Mac without a Wi-Fi interface, which the test suite cannot simulate through CoreWLAN; it is verified manually and recorded in the README's tested notes.
