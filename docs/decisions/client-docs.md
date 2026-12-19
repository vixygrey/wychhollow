---
status: accepted
date: 2026-12-10
area: clients
scope: repo
---

# Client documentation

Client documentation names each function's protocol and endpoint, and names an app only where the server depends on it, over recommending client apps.
The documentation stays true whichever app someone uses.
The cost is that readers choose their own apps.

## Decision

- Desktop documentation lists each function with its protocol and endpoint (JMAP, CalDAV and CardDAV, Git over SSH, the Miniflux and Google Reader APIs, ntfy, Atuin, S3, Bedrock), and names no apps.
- Mobile documentation names an app only where the server depends on it: WireGuard, ntfy as the UnifiedPush distributor, Ente Photos, and Termux for the secret manager and `rclone`.

## Options considered

- **Protocols and endpoints (chosen):** stays accurate as apps change.
- **Recommended apps with setup steps:** easier to follow, but out of date at each app release.

## Consequences

- Setting up a new client means mapping its settings to the documented endpoints.

## History

- 2026-12-10: decided as ADR-0011 (D11); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0011-protocols-not-client-apps.md).
- 2026-12-19: moved from ADR-0011 to this topic file (#149).
