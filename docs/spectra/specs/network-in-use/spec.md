# network-in-use Specification

## Purpose

`quick` measures one link at a time and says which one, so that a result is never read as belonging to another network. It can measure a chosen interface, and compare a wired link with Wi-Fi when both are connected.

## Requirements

### Requirement: quick says which link it measures

`quick` SHALL print, before any measurement, the interface it measures and its kind: wired, Wi-Fi, a tunnel, or something else. For a wired link it SHALL print the link speed and duplex that macOS reports, and say so when they cannot be read. For Wi-Fi it SHALL print the network's name and signal. When a Wi-Fi network is connected but is not what is measured, `quick` SHALL list it on a line of its own that says so. It SHALL NOT print a gateway address, a BSSID or an address of this Mac.

#### Scenario: The report says which link was measured

- **WHEN** traffic uses a wired link while Wi-Fi is connected
- **THEN** the first line about the network names the wired interface with its speed and duplex, and the Wi-Fi is listed separately as not measured

##### Example: each kind of link is told apart

- **GIVEN** `en0` listed by macOS as Wi-Fi, `en15` listed as Ethernet, and `utun4`, `ipsec0` and `bridge0` listed as neither
- **WHEN** their kinds are decided
- **THEN** `en0` is Wi-Fi, `en15` is wired, `utun4` and `ipsec0` are tunnels, and `bridge0` is other

##### Example: the speed of a wired link

- **GIVEN** the active media `1000baseT` with `full-duplex`, `100baseTX` with `half-duplex`, `10GbaseT` with `full-duplex`, and `autoselect`
- **WHEN** they are described
- **THEN** the results are "1000 Mbps full duplex", "100 Mbps half duplex", "10000 Mbps full duplex", and nothing for `autoselect`

---
### Requirement: Every measurement uses the chosen interface

With `--interface <name>`, `quick` SHALL take the gateway from that interface's own default route and SHALL bind pings, TCP connections and the speed test to that interface. Connections to this Mac itself SHALL NOT be bound. Without `--interface` nothing SHALL be bound, so that macOS picks the way as it does for other programs, and the measured link SHALL be the one macOS uses to reach the internet host that is pinged, which differs from the default route under some VPNs. When the named interface has no default route, `quick` SHALL stop with a non-zero exit and list the wired and Wi-Fi interfaces that are connected. Whether a speed test is skipped because the link is metered SHALL be decided for the link that is measured, just before the speed test. The speed test SHALL also be skipped when macOS does not say whether the link is metered, and when the link is no longer the one measured before. For a tunnel, the speed test SHALL run only when every connected wired and Wi-Fi link is unmetered.

#### Scenario: Every measurement uses the chosen interface

- **WHEN** `quick --interface en0` runs while other traffic uses another interface
- **THEN** the route lookup, both pings, the connections to the gateway and the internet, and the speed test all use `en0`

##### Example: a chosen interface reaches each command

- **GIVEN** the interface `en0`
- **WHEN** the arguments of `route`, `ping` and `networkQuality` are built
- **THEN** they contain `-ifscope en0`, `-b en0` and `-I en0`

##### Example: nothing chosen

- **GIVEN** no interface
- **WHEN** the same arguments are built
- **THEN** none of them names an interface, and the route is that of the internet host

##### Example: TCP connections are bound

- **GIVEN** the interface the Mac uses now
- **WHEN** the parameters of a TCP connection are built for it
- **THEN** they require that interface, and without an interface they require none

##### Example: the interface is found

- **GIVEN** the interface the Mac uses now
- **WHEN** it is looked up by name to bind TCP connections to it
- **THEN** it is found, and a name that does not exist is not

---
### Requirement: A switch during the test is noticed

At the end `quick` SHALL read the link again and compare it with the start. A different interface, a different gateway, a different kind or no route SHALL count as a changed network. For Wi-Fi and for a tunnel, a different Wi-Fi name SHALL also count as changed, and a name that could not be read SHALL be reported as a switch that would go unnoticed. For a tunnel, a change among the connected wired and Wi-Fi links SHALL count as changed, because a VPN can move to another link and keep its own interface. For a wired link the Wi-Fi name SHALL NOT matter. On a changed network `quick` SHALL say that the results are not to be used and exit non-zero.

#### Scenario: A switch during the test is noticed

- **WHEN** the link at the end differs from the link at the start
- **THEN** `quick` says not to use the results and exits 1

##### Example: unplugging the cable

- **GIVEN** a start on `en15` with gateway 192.0.2.1
- **WHEN** the end is on `en0`, or on `en15` with gateway 198.51.100.1, or has no route
- **THEN** the network has changed

##### Example: the cable is pulled under a VPN

- **GIVEN** a start on `utun4` while `en15` and `en0` are connected
- **WHEN** the end is on `utun4` while only `en0` is connected
- **THEN** the network has changed

##### Example: Wi-Fi changes while the cable is measured

- **GIVEN** a start on a wired link while connected to Wi-Fi "A"
- **WHEN** the end is on the same wired link and gateway while connected to Wi-Fi "B"
- **THEN** it is the same network

##### Example: another Wi-Fi with the same gateway address

- **GIVEN** a start on Wi-Fi "A" with gateway 192.0.2.1
- **WHEN** the end is on Wi-Fi "B" with gateway 192.0.2.1, or on a Wi-Fi whose name is withheld
- **THEN** the network has changed, or it is unknown whether it has

---
### Requirement: Wired and Wi-Fi are compared side by side

`quick --compare` SHALL measure each connected wired and Wi-Fi link in turn and print the results in one table. With fewer than two such links it SHALL stop with a non-zero exit. For exactly one wired link and one Wi-Fi that could both be judged, it SHALL add a conclusion from the pings and the new TCP connections of both: which link has trouble, and whether it starts before the gateway, past it, or cannot be placed. Trouble SHALL count as not placed when pings and connections place it differently, or when neither reached the gateway. When only one link has trouble the conclusion SHALL say that the links were measured one after the other and suggest running again. When the two gateways differ it SHALL say so without printing them. `--compare` SHALL NOT change any setting, and SHALL be refused together with `--interface`.

#### Scenario: Wired and Wi-Fi side by side

- **WHEN** `quick --compare` runs with a cable and Wi-Fi connected
- **THEN** both are measured in turn and shown in one table, followed by a conclusion

##### Example: only one link is in trouble

- **GIVEN** a clean Wi-Fi and a wired link whose gateway is clean while its internet pings are not
- **WHEN** they are compared
- **THEN** the conclusion says that only the wired link has trouble, that it starts past its gateway, and to run again

##### Example: both links or neither

- **GIVEN** trouble on both links, or on neither
- **WHEN** they are compared
- **THEN** the conclusion says that both have trouble and to look at what they share, or that neither has

##### Example: different gateways

- **GIVEN** a wired link with gateway 192.0.2.1 and a Wi-Fi with gateway 198.51.100.1
- **WHEN** they are compared
- **THEN** the conclusion says that they use different gateways and contains neither address

---
### Requirement: A speed test that stops at once is run again

When `networkQuality` ends within five seconds without a result, `quick --speed` SHALL print the reason and run it once more. It SHALL NOT run it a third time.

#### Scenario: networkQuality gives up

- **WHEN** `networkQuality` ends within five seconds without a result
- **THEN** it is run once more

##### Example: it works the second time

- **GIVEN** a first run that ends at once with `error_code` 1003 and a second run with a result
- **WHEN** the speed test runs
- **THEN** the second result is used and the reason of the first is reported

##### Example: it gives up twice

- **GIVEN** two runs that end at once with `error_code` 1003
- **WHEN** the speed test runs
- **THEN** `networkQuality` was run twice, and there is no result

---
### Requirement: No place is named over a tunnel

The gateway of a tunnel, usually a VPN, is its far end and not the local router. Over a tunnel `quick` SHALL show the pings and the connections, SHALL say that they cannot tell local trouble from upstream, and SHALL leave `pingVerdict` and `trouble` out of the JSON.

#### Scenario: No place is named over a tunnel

- **WHEN** the traffic goes through a tunnel
- **THEN** no place is named, whatever the pings and connections show

##### Example: loss on both pings

- **GIVEN** 20% loss to the internet and to the gateway, and connections to the internet that fail while the gateway answers
- **WHEN** they are judged with and without a tunnel
- **THEN** without a tunnel the pings say `localCongestion` and the connections `pastGateway`; over a tunnel there is no ping verdict and no `trouble`, and the text says that the parts cannot be told apart

##### Example: no gateway

- **GIVEN** a tunnel without a gateway and 20% loss to the internet
- **WHEN** `quick` or `check` reads the pings
- **THEN** the text says that they cannot tell local trouble from upstream, and names no gateway

---
### Requirement: Blocked pings are not called good pings

When the internet host answers no pings, new connections SHALL decide where trouble is, and the conclusion of a comparison SHALL say on which link no internet pings came back, instead of saying that its pings are fine.

#### Scenario: Blocked pings are not called good pings

- **WHEN** a compared link got no internet pings back
- **THEN** the conclusion says so

##### Example: one link blocks pings

- **GIVEN** a wired link without internet pings whose connections get through, and a Wi-Fi that is clean or in trouble
- **WHEN** they are compared
- **THEN** the conclusion says that no internet pings came back on the wired link, and does not say that neither link has trouble

---
### Requirement: USB on the selected wired interface

For a wired link, `quick` SHALL use the exact measured BSD name and a unique IOService provider chain to the nearest USB device. It SHALL NOT borrow an upstream hub's speed or select a device by display name, product ID, advertised capability or throughput. It SHALL skip USB lookup for Wi-Fi, other interfaces and tunnels. A known change of USB device, USB rate or Ethernet rate on the same interface SHALL invalidate a measurement. A missing rate alone SHALL NOT establish a change.

#### Scenario: USB on the selected wired interface

- **WHEN** a USB adapter has a lower negotiated rate than the Ethernet media
- **THEN** the report shows both and suggests checking the USB cable, port or hub without identifying a cause of measured throughput

##### Example: two identical adapters

- **GIVEN** `en15` at USB 480 Mbps and `en150` at USB 10000 Mbps with identical product names
- **WHEN** the interfaces are measured in either order
- **THEN** each gets its own rate regardless of enumeration order

##### Example: missing device speed

- **GIVEN** an adapter without `UsbLinkSpeed` under a hub with a known rate
- **WHEN** the link is measured
- **THEN** USB speed is unknown and no limitation is inferred
