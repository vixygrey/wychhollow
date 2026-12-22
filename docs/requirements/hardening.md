---
area: hardening
paths: [nix/, flake.lock]
anchored: false
---

# Hardening

Requirements for how the host limits damage, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

A flaw in one service, or a tampered download, shouldn't reach the rest of the host.

## Requirements

- **HARDEN-1:** The services MUST each run as a native NixOS module, with no OCI container, except as HARDEN-2 allows.
  Check: `ss -tulnp` shows no container port forwarding.
- **HARDEN-2:** If a service can't run natively, the service MUST run under Podman, never Docker, pinned to a version and digest, bound to `127.0.0.1`, with a memory limit, `no-new-privileges`, and every capability dropped.
  Check: `podman inspect` on such a container.
- **HARDEN-3:** The service units MUST each score 4.0 or less in `systemd-analyze security`, unless its module documents why not.
  Check: `systemd-analyze security <unit>` for each unit.
- **HARDEN-4:** The Stalwart Auto-ban MUST block addresses after repeated failed sign-ins, with the proxy passing it the verified TCP peer address.
  Check: Stalwart's active configuration.
- **HARDEN-5:** The packages and overlays on the host MUST each be pinned by `flake.lock` or a fixed-output hash, built in CI, and signed, and the host MUST NOT download and run anything unverified.
  Check: `nix flake check --pure-eval` passes, and Nix refuses a path whose signature doesn't match its trusted keys.

## Non-goals

- Regulated data, such as health or card data.

## Related decisions

- [NixOS host](../decisions/nixos-host.md)
- [Rust components](../decisions/rust-components.md)
- [Pinned dependencies](../decisions/pinned-dependencies.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: HARDEN-1, HARDEN-2, HARDEN-3, HARDEN-4, and HARDEN-5 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/hardening.md).
