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
- **NET-4:** `nftables` MUST own the whole ruleset, dropping by default, and accept only the six public ports, rate-limited ICMP, and VPN services from `10.8.0.0/24` on `wg0`; forwarding MUST allow only VPN egress to the uplink.
  Check: an external `nmap` finds only the six ports.
- **NET-5:** The host `sshd` MUST bind `10.8.0.1:2222`, `soft-serve` SSH `10.8.0.1:22`, and Blocky `10.8.0.1:53`, each requiring `wg0`, and every HTTP backend MUST bind `127.0.0.1`.
  Check: `ss -tulnp`.
- **NET-6:** The single hostname list MUST tag each name `public` or `vpn`, and MUST generate both the Route 53 records and Blocky's answers; only `mail` and `ntfy` are public.
  Check: `dig @1.1.1.1` resolves `mail` and `ntfy` to the Elastic IP and returns `NXDOMAIN` for `autoconfig`, `git`, `rss`, `photos-api`, `atuin`, `files`, `photos`, `albums`, and `links`.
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
