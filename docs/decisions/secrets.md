---
status: accepted
date: 2026-12-10
area: secrets
scope: repo
---

# Secrets

A Git-synced secret manager replaces Vaultwarden, with its encrypted store in a VPN-only `soft-serve` repository that each device reaches with its own key, over a hosted password server.
Every device keeps a full clone, so secrets survive the server.
The cost is a command-line workflow, through Termux on the phone.

## Decision

- Vaultwarden is removed: no service, hostname or admin page.
- The encrypted store lives in a private `soft-serve` repository, reachable only over the VPN.
- Each device has its own `soft-serve` user and SSH key, with write access only to the repositories it needs; the phone gets the secrets repository and the Obsidian vault.
- A server-side `pre-receive` hook refuses force-pushes and deletions on the default branch.
- The phone runs the secret manager's command-line tool in Termux; a native client can replace it without server changes.
- The backup password is kept in the secret manager and in an offline escrow.

## Options considered

- **Git-synced store on `soft-serve` (chosen):** every device holds a full encrypted copy.
- **Vaultwarden:** a web app with an admin page to harden, and one copy on the server.
- **Public SSH for sync:** reachable off the VPN, but an open port.

## Consequences

- Losing the server loses no secrets, but syncing needs the VPN.

## History

- 2026-12-10: decided as ADR-0013 (D13), amended by ADR-0021; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0013-phone-secrets-via-termux.md).
- 2026-12-10: decided as ADR-0015, amended by ADR-0021; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0015-git-synced-secret-manager.md).
- 2026-12-19: moved from ADR-0013 and ADR-0015 to this topic file (#149).
