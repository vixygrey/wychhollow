---
status: accepted
date: 2026-12-10
area: network
scope: repo
---

# The VPN

Every device joins one IPv4 WireGuard network on the host, the desktop on a split tunnel and the phone on a full tunnel, over a full tunnel everywhere or dual-stack.
Only Wychhollow's own traffic crosses the VPN unless a device needs a trusted exit.
The cost is a second desktop profile to switch by hand, and no IPv6.

## Decision

- The desktop's default profile routes only `10.8.0.0/24`, with DNS `10.8.0.1`; a full-tunnel profile is kept for untrusted networks.
- The phone uses a full tunnel, with per-app exclusions for video streaming and apps that block AWS addresses.
- IPv4 only: no IPv6 CIDR on the VPC, no AAAA records, no IPv6 rules. Dual-stack and a home exit node are future add-ons.
- [design.md §3.5](../design.md#35-wireguard-configuration-nixhostsserverwireguardnix) holds the configuration.

## Options considered

- **Split tunnel on the desktop (chosen):** streaming and local traffic stay off the VPN.
- **Full tunnel everywhere:** every byte pays egress and the instance's bandwidth.
- **Dual-stack from day one:** twice the firewall, DNS and WireGuard rules to keep correct.

## Consequences

- Switching to the full-tunnel profile on an untrusted network is a manual step.

## History

- 2026-12-10: decided as ADR-0001 (D1); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0001-split-tunnel-wireguard.md).
- 2026-12-10: decided as ADR-0006 (D6); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0006-ipv4-only-v1.md).
- 2026-12-19: moved from ADR-0001 and ADR-0006 to this topic file (#149).
