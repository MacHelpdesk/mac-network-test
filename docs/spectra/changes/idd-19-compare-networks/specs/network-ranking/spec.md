## Purpose

`NetworkRanking` orders measurements of several networks into a "smoothest" list and a "fastest" list, kept separate because the user chose two rankings over one combined score (issue #19). `NetworkCodes` replaces network names with codes for anything written to a file.

## ADDED Requirements

### Requirement: Smoothest ranking puts lossy networks last

`NetworkRanking.smoothest` SHALL place every measurement whose ping loss exceeds 2.0 percent after every measurement at or under 2.0 percent. Within each group it SHALL order by responsiveness, highest first; equal responsiveness SHALL be ordered by lower idle latency; measurements without responsiveness SHALL follow those with it, ordered by lower ping loss; a measurement without ping loss SHALL count as lossy. Remaining ties SHALL keep input order.

#### Scenario: mixed networks

- **WHEN** measurements differ in loss and responsiveness
- **THEN** low-loss networks come first, each group sorted by responsiveness

##### Example: four networks ranked by smoothness

| Label | Loss % | Responsiveness RPM | Idle latency ms |
| ----- | ------ | ------------------ | --------------- |
| A | 0 | 600 | 30 |
| B | 5 | 2000 | 10 |
| C | 1 | 900 | 25 |
| D | 0 | 600 | 20 |

- **WHEN** smoothest runs over A, B, C, D in that order
- **THEN** the result is C, D, A, B

##### Example: metered network without responsiveness

- **GIVEN** A with loss 0 and responsiveness 500, and H with loss 0 and no responsiveness
- **WHEN** smoothest runs over H, A
- **THEN** the result is A, H

### Requirement: Fastest ranking sorts by download and lists unmeasured networks apart

`NetworkRanking.fastest` SHALL order measurements that have a download rate by download, highest first, breaking equal downloads by higher upload, and SHALL return measurements without a download rate separately as not measured, in input order.

#### Scenario: one network not measured

- **WHEN** one measurement has no throughput
- **THEN** it appears only in the not-measured list

##### Example: three networks ranked by speed

- **GIVEN** A down 50 up 10, B down 150 up 5, H with no throughput, C down 50 up 20
- **WHEN** fastest runs over A, B, H, C
- **THEN** ranked is B, C, A and notMeasured is H

### Requirement: Codes replace names in first-appearance order

`NetworkCodes.code(for:)` SHALL return `Network A` for the first distinct name it sees, `Network B` for the second, and so on through `Network Z`, then `Network AA`, `Network AB`; the same name SHALL always return the same code within one `NetworkCodes` value.

#### Scenario: repeated and many names

- **WHEN** names are coded in order, some repeated
- **THEN** repeats get their earlier code and the 27th distinct name gets `Network AA`

##### Example: codes for repeated names

- **GIVEN** a new NetworkCodes
- **WHEN** coding "Cafe", "Lobby", "Cafe"
- **THEN** the codes are `Network A`, `Network B`, `Network A`

##### Example: code after Z

- **GIVEN** a new NetworkCodes that has already coded 26 distinct names
- **WHEN** coding a 27th and a 28th distinct name
- **THEN** the codes are `Network AA` and `Network AB`
