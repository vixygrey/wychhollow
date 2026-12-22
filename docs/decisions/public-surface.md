---
status: accepted
area: network
scope: repo
---

# The public surface

Only mail and ntfy face the internet, on six ports, and every other service answers only over the VPN through split-horizon DNS, over public SSH or per-service exposure.
The host's nftables policy, not the security group, is the perimeter.
The cost is that a device must be on the VPN to reach Git, RSS, photos or shell history.

## Decision

- Public ports, in the security group and nftables: TCP 25, 443 (`mail.` public paths and `ntfy.` only), 465, 587, 993, and UDP 51820. TCP 22 and 80 are closed.
- Blocky on `10.8.0.1:53` answers every service hostname with `10.8.0.1` for VPN clients; public DNS has only `mail` and `ntfy`. One tagged hostname list generates both.
- The proxy allowlists public paths per host and answers everything else `404` off the VPN.
- Host `sshd` listens only on `10.8.0.1:2222`.
- [design/topology.md §1.1](../design/topology.md#11-network-and-trust-zones), [design/host.md §3.2](../design/host.md#32-declarative-host-firewall-nixhostsserverfirewallnix), and [design/services.md §4.2](../design/services.md#42-blocky-split-horizon-dns-nixhostsserverservicesblockynix) hold the rules.

## Options considered

- **VPN-only except mail and ntfy (chosen):** the smallest surface that still receives mail and pushes.
- **Public Git SSH on port 22:** reachable without the VPN, but an open port for every scanner.
- **Each service public behind its own login:** more to harden, and every hostname in public DNS.

## Consequences

- If a mail client needs plain HTTP autoconfig, TCP 80 reopens for a `301` redirect only, recorded here.

## History

- 2026-12-10: first recorded, from [ADR-0007](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0007-forgejo-ssh-port-22.md), as D7, Forgejo SSH on public port 22, superseded by ADR-0021 (#128).
- 2026-12-10: decided as ADR-0014 (D14) (secrets sync over public SSH, superseded by ADR-0021); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0014-public-key-only-secrets-sync.md).
- 2026-12-10: decided as ADR-0016; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0016-split-horizon-dns-for-admin-access.md).
- 2026-12-11: decided as ADR-0021 (its network section); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md).
- 2026-12-19: moved from ADR-0007, ADR-0014, ADR-0016 and ADR-0021 to this topic file (#149).
