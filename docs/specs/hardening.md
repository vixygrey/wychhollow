---
spec: hardening
paths: [nix/, flake.lock]
anchored: false
---

# Hardening

Requirements for how the host limits damage, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

A flaw in one service, or a tampered download, shouldn't reach the rest of the host.

## Requirements

- **HARDEN-1:** The services MUST each run as a native NixOS module, with no OCI container, except as HARDEN-2 allows.
  Check: `ss -tulnp` shows no container port forwarding.
- **HARDEN-2:** If a service can't run natively, the service MUST run under Podman, never Docker, pinned to a version and digest, bound to `127.0.0.1`, with a memory limit, `no-new-privileges`, and every capability dropped.
  Check: `podman inspect` on such a container.
- **HARDEN-3:** The units of the nine services CAP-1 counts MUST each score 4.0 or less in `systemd-analyze security`, except those HARDEN-6 allows.
  Check: `systemd-analyze security <unit>` for each unit.
- **HARDEN-4:** The Stalwart Auto-ban MUST block addresses after repeated failed sign-ins, with the proxy passing it the verified TCP peer address.
  Check: Stalwart's active configuration.
- **HARDEN-5:** The packages and overlays on the host MUST each be pinned by `flake.lock` or a fixed-output hash.
  Check: `nix flake check --pure-eval` passes.
- **HARDEN-6:** If a unit's module carries a comment beginning `HARDEN-6:` that says why the unit can't score 4.0 or less, and names the pull request where the owner approved it in a comment, the unit MAY score higher.
  Check: the named pull request holds the owner's approving comment.
- **HARDEN-7:** The CI workflow MUST build each store path the host installs, and sign it with the binary cache's key.
  Check: `nix path-info --sigs` on the host shows the cache's signature on each path that isn't fixed-output.
- **HARDEN-8:** The host MUST NOT run a store path that is neither signed by the binary cache's key, its only trusted key, nor fixed by a hash it has checked.
  Check: Nix refuses a path whose signature doesn't match the cache's key, and a fixed-output path with a wrong hash.
- **HARDEN-9:** The web admin's sign-in MUST require the current TOTP code with the owner's Stalwart account password.
  Why: [services](../decisions/services.md) and [public-surface](../decisions/public-surface.md).
  Check: demonstration: on production, the password signs in to the web admin with the current code, and fails without it.
- **HARDEN-10:** If a client signs in with the owner's Stalwart account password over any protocol but the web admin's sign-in, the Stalwart mail server MUST fail the sign-in, with or without a TOTP code.
  Why: [services](../decisions/services.md) and [public-surface](../decisions/public-surface.md).
  Check: demonstration: from outside the VPN, after go-live and after each restore of Stalwart's data, the password, alone and followed by the current code, fails over IMAP, SMTP submission, JMAP, CalDAV, and CardDAV at the public mail hostname.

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
- 2026-12-24: HARDEN-3's exception becomes HARDEN-6, which says how the owner approves it, and HARDEN-5 splits off HARDEN-7 and HARDEN-8; HARDEN-3 names its units, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/hardening.md).
- 2026-12-31: HARDEN-9 and HARDEN-10 added, because mail sign-in had only Auto-ban against guessing (#214); [the old text](https://github.com/vixygrey/wychhollow/blob/e4e7bb4b82da80301420347713616a971bac7bf5/docs/specs/hardening.md).
