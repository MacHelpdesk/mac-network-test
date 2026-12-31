## Purpose

`NetworkRanking` orders measurements of several networks into a "smoothest" list and a "fastest" list, kept separate because the user chose two rankings over one combined score (issue #19).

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
