---
status: accepted
date: 2026-12-11
area: dependencies
scope: repo
---

# Pinned dependencies

Every dependency is pinned exactly and moves only through a reviewed pull request: the flake through `flake.lock`, and Cargo, npm, the Rust toolchain and Actions through Dependabot, over automatic updates on the host.
Nothing changes on the host that CI hasn't built and someone hasn't reviewed.
The cost is a steady stream of update pull requests.

## Decision

- `flake-update.yml` opens the weekly `flake.lock` pull request, or one at once for an advisory.
- Dependabot updates `cargo` and `rust-toolchain` in `/agent`, `npm` in `/cdk`, and `github-actions`, weekly, after Muniment's [dependency-cooldown](https://github.com/vixygrey/muniment/blob/main/docs/decisions/dependency-cooldown.md).
- An OCI container, if one is ever added, pins an exact version and SHA256 digest, and the host never pulls images on its own.

## Options considered

- **Pinned, updated by reviewed pull requests (chosen):** every change is built and reviewed.
- **Renovate:** one more app to configure, where Dependabot covers every ecosystem left.
- **Automatic updates on the host:** untested changes in production.

## Consequences

- Dependabot's pull requests are the one exception to "Issue before code".

## History

- 2026-12-11: decided as ADR-0017; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0017-pinned-image-digests-via-renovate.md).
- 2026-12-14: decided as ADR-0025; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0025-dependabot-replaces-renovate.md).
- 2026-12-19: moved from ADR-0017 and ADR-0025 to this topic file (#149).
