## ADDED Requirements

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

### Requirement: Blocked pings are not called good pings

When the internet host answers no pings, new connections SHALL decide where trouble is, and the conclusion of a comparison SHALL say on which link no internet pings came back, instead of saying that its pings are fine.

#### Scenario: Blocked pings are not called good pings

- **WHEN** a compared link got no internet pings back
- **THEN** the conclusion says so

##### Example: one link blocks pings

- **GIVEN** a wired link without internet pings whose connections get through, and a Wi-Fi that is clean or in trouble
- **WHEN** they are compared
- **THEN** the conclusion says that no internet pings came back on the wired link, and does not say that neither link has trouble
