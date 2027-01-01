# network-plugin Specification

## Purpose

The plugin lets Claude measure the network with this program, without a Swift toolchain and without running anything that the publisher did not sign.

## Requirements

### Requirement: The released program is installed once and then used

The launcher SHALL run the program of the plugin's own version with the arguments it was given, and pass on its output and exit code. When that version is not installed, it SHALL download it from the GitHub release of that version into `~/.local/libexec/mac-network-test/<version>/`. Its own messages SHALL go to standard error. The plugin and the program SHALL have the same version number. On a macOS older than the program needs, the launcher SHALL stop before the download.

#### Scenario: The released program is installed once and then used

- **WHEN** the launcher runs twice
- **THEN** the program is downloaded the first time only

##### Example: first use

- **GIVEN** a home directory without the program
- **WHEN** the launcher runs with `quick --json`
- **THEN** it downloads once, checks the signature and the notarization, keeps the program, leaves no temporary directory, and the program gets `quick --json`

##### Example: later use

- **GIVEN** the program is installed
- **WHEN** the launcher runs and the program exits with 7
- **THEN** only the signature is checked, nothing is downloaded, and the launcher exits with 7

---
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

---
### Requirement: The skill measures and changes nothing

The skill SHALL list, as closed lists, what it runs directly, what it asks about first and what it does not do. It SHALL ask before anything that uses hundreds of megabytes or goes around a VPN, unless the person asked for exactly that. It SHALL measure a second time before it says that a link has a problem.

No executable check: this is text that Claude follows; it is tried by running the skill.

#### Scenario: The person says the network is slow

- **WHEN** a person says that the network is slow, without asking for a speed test
- **THEN** the skill runs the quick measurement, says which part is slow or that nothing was found, and runs no speed test without asking

No executable check: this is text that Claude follows; it is tried by giving the skill to a fresh Claude.

---
### Requirement: Distinguish negotiated rates from throughput

The skill SHALL explain a known lower USB rate independently of ping and TCP trouble. It SHALL suggest checking the USB cable, port or hub and SHALL NOT infer a failed component, a past link rate or the cause of a throughput difference. Checking the negotiation SHALL NOT trigger a load test or bypass a VPN.

#### Scenario: A lower USB rate with clean pings

- **WHEN** `trouble` is `none` and `usb.slowerThanEthernet` is true
- **THEN** the skill reports both negotiated rates and the USB ceiling, and only gives internet rates if `speed.status` is `measured`

No executable check for the wording. Review with the examples in `docs/usb-link-acceptance.md`.
