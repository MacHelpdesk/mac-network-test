## ADDED Requirements

### Requirement: No place is named over a tunnel

The gateway of a tunnel, usually a VPN, is its far end and not the local router. Over a tunnel `quick` SHALL show the pings and the connections, SHALL say that they cannot tell local trouble from upstream, and SHALL leave `pingVerdict` and `trouble` out of the JSON.

#### Scenario: No place is named over a tunnel

- **WHEN** the traffic goes through a tunnel
- **THEN** no place is named, whatever the pings and connections show

##### Example: loss on both pings

- **GIVEN** 20% loss to the internet and to the gateway, or no gateway at all, and connections to the internet that fail while the gateway answers
- **WHEN** they are judged with and without a tunnel
- **THEN** without a tunnel the pings say `localCongestion` and the connections `pastGateway`; over a tunnel there is no ping verdict and no `trouble`, and the text says that the parts cannot be told apart
