---
status: accepted
area: services
scope: repo
---

# Services

Every service runs on a native `nixos-26.11` module, with no OCI containers, over containerised services.
Each service is pinned, sandboxed by systemd, and updated with the flake.
The cost is giving up services that have no native module, such as a web photo gallery.

## Decision

- `soft-serve` replaces Forgejo for Git, VPN-only.
- Ente runs API-only, without web apps.
- Miniflux replaces FreshRSS; bookmarks live in the Obsidian vault, so no bookmark server.
- Stalwart serves mail, calendars, contacts and CalDAV tasks.
- ntfy carries UnifiedPush, agent notifications and the weekly digest.
- Atuin syncs shell history, end-to-end encrypted.
- Ente, Miniflux and Atuin share one PostgreSQL 19 cluster.
- The `wych` binary fetches secrets, sends the weekly digest, and prints the login status.
- [design/services.md §4](../design/services.md#4-native-nixos-services-systemd-sandboxing-and-estate-theme) holds each service.

## Options considered

- **Native modules only (chosen):** one pinned definition, no image registry.
- **Podman containers pinned by digest:** more choice of software, but a second update path and runtime.

## Consequences

- A service without a native module needs its own decision before it's added.

## History

- 2026-12-11: first recorded, from [ADR-0021](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md), its services section, with its 2026-12-11 and 2026-12-12 outcomes (#128).
- 2026-12-19: moved from ADR-0021 to this topic file (#149).
