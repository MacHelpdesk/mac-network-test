## MODIFIED Requirements

### Requirement: Nothing unchecked is run

The launcher SHALL run the program only when it carries the publisher's Developer ID signature under this program's identifier; it SHALL check this at every start. A download SHALL also be notarized, hold nothing but the program, and report the version that was asked for; otherwise the launcher SHALL delete it, say why, and exit 1. When only the notarization was not confirmed, the message SHALL say that a new release can take some minutes and to try again; a wrong signature SHALL NOT be answered with that advice. There SHALL be no option that skips a check.

#### Scenario: Nothing unchecked is run

- **WHEN** a check fails
- **THEN** the program does not run and the launcher exits 1

##### Example: a file that fails a check

- **GIVEN** a download whose signature, or whose notarization, is not accepted
- **WHEN** the launcher runs
- **THEN** nothing ran and nothing was kept

##### Example: another version

- **GIVEN** a release that reports version 9.9.9
- **WHEN** the launcher of another version runs
- **THEN** it is refused and not kept

##### Example: a program notarized minutes ago

- **GIVEN** a download with the right signature whose notarization cannot be seen yet
- **WHEN** the launcher runs
- **THEN** nothing ran, and the message says to try again in some minutes
