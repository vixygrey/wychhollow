---
area: network
paths: [nix/hosts/server/, cdk/lib/]
anchored: false
---

# Network

Requirements for the network, DNS, and reverse proxy, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Only mail, push notifications, and the VPN face the internet; every other service answers only to VPN peers, and nothing off the VPN can pass for one.

## Requirements

- **NET-1:** The WireGuard interface MUST serve `10.8.0.1/24` on UDP 51820, with keys generated once, kept out of the repository, and never regenerated on reboot or restore.
  Check: the desktop and phone peers complete handshakes and reach `10.8.0.1`.
- **NET-2:** The peers MUST be the phone at `10.8.0.2` with a full tunnel, the desktop at `10.8.0.3` with a split tunnel and a full-tunnel profile, and a spare at `10.8.0.4` kept offline.
  Check: `wg show` lists the three peers.
- **NET-3:** The host MUST masquerade full-tunnel traffic on the uplink interface only, so traffic to `10.8.0.1` keeps the peer's `10.8.0.x` source address.
  Check: a full-tunnel peer reaches the internet with source/destination checking on, and the proxy sees the peer's own address.
- **NET-4:** The `nftables` input chain of the host's only firewall ruleset MUST drop by default, and accept only established and related traffic, loopback, any traffic from `10.8.0.0/24` on `wg0`, TCP 25, 443, 465, 587, and 993 and UDP 51820 on the uplink, and ICMP echo-request, destination-unreachable, and time-exceeded at up to 10 per second.
  Check: an external `nmap` finds only TCP 25, 443, 465, 587, and 993 open, and a peer completes a handshake on UDP 51820.
- **NET-5:** The host `sshd` MUST bind `10.8.0.1:2222`, `soft-serve` SSH `10.8.0.1:22`, and Blocky `10.8.0.1:53`, each unit requiring and ordered after `wireguard-wg0.service`.
  Check: `ss -tulnp`.
- **NET-6:** The Route 53 records and Blocky's answers MUST both be generated from the single hostname list.
  Check: the evaluated Route 53 records name exactly the list's `public` hostnames, and Blocky's configuration every hostname.
- **NET-7:** The Blocky resolver MUST answer every hostname in the list with `10.8.0.1`, resolve the rest over DNS-over-HTTPS, and block ad and tracker domains.
  Check: `dig @10.8.0.1` for each hostname and for a known tracker.
- **NET-8:** The reverse proxy MUST serve HTTPS only on TCP 443, with a wildcard certificate from ACME DNS-01 whose IAM scope is the `_acme-challenge` TXT records.
  Check: Certificate Transparency logs show only the wildcard and `mail.`, and port 80 is closed.
- **NET-9:** The reverse proxy MUST decide whether a client is on the VPN from its TCP peer address, never a forwarded header.
  Check: an off-VPN request sending `X-Forwarded-For: 10.8.0.3` and an explicit `Host:` header gets 404.
- **NET-10:** While a client is off the VPN, `mail.` MUST serve only `/.well-known/*`, `/jmap*`, `/dav/*`, `/auth/*`, and `/healthz/live`, and return 404 for its admin pages.
  Check: an off-VPN request for `mail.<domain>/admin` gets 404.
- **NET-11:** `ntfy.` MUST be public, and hold WebSocket and server-sent event streams open for at least an hour.
  Check: a subscription stays open for an hour.
- **NET-12:** When a client outside `10.8.0.0/24` requests `git.`, `rss.`, `photos-api.`, or `atuin.`, the proxy MUST return 404.
  Check: off-VPN requests get 404, and on-VPN requests succeed.
- **NET-13:** The CI checks MUST validate the rendered proxy configuration with a command that fails on any error.
  Check: the CI step fails on a broken configuration.
- **NET-14:** The `nftables` forward chain MUST allow only VPN egress from `wg0` to the uplink, and its established and related replies.
  Check: `nft list ruleset` shows only the forward rule for VPN egress.
- **NET-15:** The HTTP backends the reverse proxy forwards to MUST each bind `127.0.0.1`.
  Check: `ss -tulnp`.
- **NET-16:** The hostname list MUST tag `mail` and `ntfy` `public`, and every other name `vpn`.
  Check: `dig @1.1.1.1` resolves `mail` and `ntfy` to the Elastic IP, and returns `NXDOMAIN` for each `vpn` name and for the retired `files`, `photos`, `albums`, and `links`.

## Non-goals

- Anonymity: the VPN gives trusted egress and DNS filtering, not anonymity.
- Public web apps beyond mail and push notifications.

## Related decisions

- [VPN](../decisions/vpn.md)
- [Public surface](../decisions/public-surface.md)
- [Certificates](../decisions/certificates.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: NET-1, NET-3, NET-4, NET-5, NET-6, NET-7, NET-9, NET-10, NET-12, and NET-13 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/network.md).
- 2026-12-24: NET-4 splits off NET-14, NET-5 splits off NET-15, and NET-6 splits off NET-16; NET-4 names what its input chain accepts, and NET-5 how its units require `wg0`, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/network.md).
