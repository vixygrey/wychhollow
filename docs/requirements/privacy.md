---
area: privacy
paths: [nix/hosts/server/]
anchored: false
---

# Privacy

Requirements for logs, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Logs are where a gateway keeps the most personal metadata, so the host keeps little of it, briefly.

## Requirements

- **PRIV-1:** The journal MUST keep at most 256 MB and 14 days.
  Check: `/etc/systemd/journald.conf.d/10-wychhollow.conf` sets `SystemMaxUse=256M` and `MaxRetentionSec=14d`.
- **PRIV-2:** The proxy MUST NOT keep access logs for public routes; if enabled to debug, they MUST truncate client addresses.
  Check: the active proxy configuration.
- **PRIV-3:** The Stalwart mail server MUST log at `info` or `warn` to the journal, without message bodies or personal payloads.
  Check: review of Stalwart's logging configuration.

## Non-goals

- Analytics of any kind.

## Related decisions

- [Rust components](../decisions/rust-components.md)
- [NixOS host](../decisions/nixos-host.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: PRIV-3 opens in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/privacy.md).
