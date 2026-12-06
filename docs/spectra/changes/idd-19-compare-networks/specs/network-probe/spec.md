## Purpose

`NetworkProbe` measures the network currently in use once, the same way every time, so that measurements taken on different networks can be ranked; `MeteredWiFi` reports whether the Wi-Fi network is metered, which decides whether the measurement runs the speed test. Both are library APIs in `NetworkDiagnosis` for the tool that switches networks (issue #7).

## ADDED Requirements

### Requirement: networkQuality output yields idle latency, responsiveness and interface

`NetworkQualityResult.parse` SHALL read `base_rtt` into `idleLatencyMs`, `responsiveness` into `responsivenessRPM` and `interface_name` into `interfaceName` when those fields are present, and SHALL leave each nil when its field is absent. Existing callers that construct `NetworkQualityResult` with only download and upload rates SHALL compile unchanged.

#### Scenario: full networkQuality output

- **WHEN** the JSON contains `base_rtt`, `responsiveness`, `interface_name`, `dl_throughput` and `ul_throughput`
- **THEN** all five values are read

##### Example: all fields present

- **GIVEN** `{"base_rtt": 23.5, "responsiveness": 812, "interface_name": "en0", "dl_throughput": 150000000, "ul_throughput": 20000000}`
- **WHEN** it is parsed
- **THEN** idleLatencyMs is 23.5, responsivenessRPM is 812, interfaceName is `en0`, downMbps is 150 and upMbps is 20

##### Example: responsiveness absent

- **GIVEN** `{"dl_throughput": 50000000, "ul_throughput": 10000000}`
- **WHEN** it is parsed
- **THEN** downMbps is 50, upMbps is 10, and idleLatencyMs, responsivenessRPM and interfaceName are nil

### Requirement: Probe pings before the load test and skips it on metered networks

`NetworkProbe.measure(using:metered:)` SHALL run 20 pings to `1.1.1.1` at 0.2-second intervals first, and then, only when `metered` is false, one `networkQuality -c` run. When `metered` is true it SHALL NOT run `networkQuality`, and the latency, responsiveness, interface and throughput fields SHALL be nil. The result SHALL record the `metered` value it was given.

#### Scenario: ordinary network

- **WHEN** measure runs with metered false
- **THEN** the runner receives the ping command and then the networkQuality command, and the result holds ping loss and all networkQuality fields

##### Example: call order on an ordinary network

- **GIVEN** a recording runner returning a ping summary with 0.0% loss and a networkQuality JSON with responsiveness 812 and interface_name `en0`
- **WHEN** measure runs with metered false
- **THEN** the recorded calls are `/sbin/ping -c 20 -i 0.2 -q 1.1.1.1` followed by `/usr/bin/networkQuality -c`, pingLossPercent is 0, responsivenessRPM is 812, interfaceName is `en0`, throughTunnel is false, and metered is false

#### Scenario: metered network

- **WHEN** measure runs with metered true
- **THEN** only the ping command runs

##### Example: hotspot gets pings only

- **GIVEN** a recording runner returning a ping summary with 5.0% loss
- **WHEN** measure runs with metered true
- **THEN** the only recorded call is the ping command, pingLossPercent is 5, downMbps, upMbps, idleLatencyMs, responsivenessRPM and interfaceName are nil, throughTunnel is false, and metered is true

### Requirement: Measurements through a VPN tunnel are flagged

`NetworkMeasurement.throughTunnel` SHALL be true when the interface reported by `networkQuality` starts with `utun`, and false otherwise, including when no interface was reported.

#### Scenario: VPN on

- **WHEN** networkQuality reports a `utun` interface
- **THEN** the measurement is flagged as taken through a tunnel

##### Example: tunnel interface

| interface_name | throughTunnel |
| -------------- | ------------- |
| `utun11` | true |
| `en0` | false |
| (absent) | false |

### Requirement: Unreadable output leaves fields empty instead of failing

When ping or networkQuality output cannot be parsed, the corresponding fields SHALL be nil and `measure` SHALL return normally. When a command cannot be launched, `measure` SHALL throw.

#### Scenario: garbage output

- **WHEN** both commands return text that is not their expected format
- **THEN** measure returns a measurement with every measured field nil

##### Example: unparseable outputs

- **GIVEN** a runner that returns `garbage` for every command
- **WHEN** measure runs with metered false
- **THEN** it returns without throwing and pingLossPercent, idleLatencyMs, responsivenessRPM, interfaceName, downMbps and upMbps are all nil

### Requirement: Metered status is read from the Wi-Fi path

`MeteredWiFi.current(timeout:)` SHALL return true when the path restricted to the Wi-Fi interface type reports `isExpensive` or `isConstrained`, and SHALL return true when that path cannot be read within the timeout. It SHALL NOT use the default path, because a VPN on the default path hides an expensive Wi-Fi network.

#### Scenario: phone hotspot behind a VPN

- **WHEN** this Mac is on a phone hotspot and a VPN carries the default route
- **THEN** `MeteredWiFi.current()` returns true

##### Example: hotspot behind a VPN

No executable check: the result depends on the system's path monitor and a real hotspot; it is verified manually on a phone hotspot with a VPN on, and on an ordinary Wi-Fi network when one is available, and recorded in the README's tested notes.

### Requirement: Library product is importable by another package

`Package.swift` SHALL declare a library product named `NetworkDiagnosis` exposing the `NetworkDiagnosis` target.

#### Scenario: another package depends on it

- **WHEN** a separate Swift package depends on this package's `NetworkDiagnosis` product
- **THEN** it can `import NetworkDiagnosis` and call `NetworkProbe.measure`

##### Example: product declared

No executable check: the unit-test target already links the target directly, so the product declaration is verified by building a throwaway consumer package once and recording the result in the change's tasks.
