---
spec: firewall
paths: [nix/hosts/server/firewall.nix, nix/hosts/server/unit-deps.nix]
anchored: false
---

# Firewall and listening

Requirements for the host's firewall and the addresses its services listen on, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

The firewall opens only the ports the public surface needs, and the services that answer only to VPN peers or the proxy listen only on `10.8.0.1` or `127.0.0.1`, so [network](network.md)'s rule that only mail, push notifications, and the VPN face the internet holds both in the packet filter and in the bind addresses.
The uplink is the host's EC2 network interface, `wych.network.uplinkInterface`, `ens5` by default.

## Requirements

- **FIREWALL-1:** The `nftables` input chain of the `inet wych` table MUST drop by default, and accept only established and related traffic, loopback, any traffic from `10.8.0.0/24` on `wg0`, TCP 25, 443, 465, 587, and 993 and UDP 51820 on the uplink, and IPv4 ICMP echo-request, destination-unreachable, and time-exceeded at up to 10 per second in all.
  Check: `nmap -p-` from a host off the VPN finds only TCP 25, 443, 465, 587, and 993 open, a peer completes a handshake on UDP 51820, and `nft list chain inet wych input` shows policy drop, the `wg0` rule, and the ICMP limit.
- **FIREWALL-2:** The `nftables` forward chain of the `inet wych` table MUST allow only VPN egress from `wg0` to the uplink, and its established and related replies.
  Check: `nft list chain inet wych forward` shows policy drop, and accepts only established and related traffic and VPN egress from `wg0` to the uplink.
- **FIREWALL-3:** The host `sshd` MUST bind `10.8.0.1:2222`, `soft-serve` SSH `10.8.0.1:22`, and Blocky `10.8.0.1:53` over UDP and TCP, and none of them any other address.
  Check: `ss -tulnp`.
- **FIREWALL-4:** The backends the rendered reverse proxy configuration forwards to MUST each bind `127.0.0.1`.
  Check: each upstream port in the rendered configuration appears in `ss -tulnp` only on `127.0.0.1`.
- **FIREWALL-5:** The units FIREWALL-3 names MUST each require, and be ordered after, `wireguard-wg0.service`.
  Check: `systemctl show -p Requires,After` on each unit lists `wireguard-wg0.service`.
- **FIREWALL-6:** The `nftables` ruleset of the host's initial network namespace MUST hold no table, of any family, but `inet wych` ([services](../decisions/services.md)).
  Check: once `nftables.service` is active, the NixOS VM test in `nix/tests/host.nix` asserts that `nft list tables` prints exactly one line, `table inet wych`, and `scripts/verify.sh` ([#22](https://github.com/vixygrey/wychhollow/issues/22)) asserts the same on the host after each deploy.

## Non-goals

- Filtering traffic by application or content; the reverse proxy decides who may reach each service ([network](network.md)).
- Packet filters outside `nftables`, such as `iptables-legacy` rules or eBPF programs, and the rulesets of network namespaces other than the host's initial one.

## Related decisions

- [VPN](../decisions/vpn.md)
- [Public surface](../decisions/public-surface.md)
- [Services](../decisions/services.md)

## History

- 2026-12-25: first recorded, from NET-4, NET-14, NET-5, and NET-15 in [network](network.md), which it split from; after the cold read, FIREWALL-1 names IPv4 ICMP and its shared limit, FIREWALL-1 and FIREWALL-2 check their chains, FIREWALL-3 names Blocky's protocols and no other address, FIREWALL-4 names the rendered configuration's backends, and FIREWALL-5 splits FIREWALL-3's unit ordering, because each requirement should hold one testable behaviour (#182).
- 2026-12-27: FIREWALL-1 and FIREWALL-2 name the `inet wych` table, and FIREWALL-6 makes it the only one, because "the host's only firewall ruleset" said nothing about tables other units add (#184); [the old text](https://github.com/vixygrey/wychhollow/blob/d6ee31119595ec043674ff36ef0e4396ba204953/docs/requirements/firewall.md).
