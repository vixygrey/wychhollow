# ADR-0025: Dependabot replaces Renovate for Cargo, npm, the Rust toolchain, and GitHub Actions

**Status:** Accepted
**Date:** 2026-12-14, in UTC
**Refs:** [#128](https://github.com/vixygrey/wychhollow/issues/128), supersedes the Renovate part of [ADR-0017](0017-pinned-image-digests-via-renovate.md), Quickening ADR-0006, ADR-0010, and ADR-0012

## Context

[ADR-0017](0017-pinned-image-digests-via-renovate.md) chose Renovate to open update pull requests for container image digests, `cdk/package.json`, and GitHub Actions; [ADR-0020](0020-nixos-host.md) and [ADR-0021](0021-services-vpn-only-and-theme.md) later moved the host to native NixOS modules with zero OCI containers, updated through weekly `flake.lock` pull requests.
That left Renovate watching the CDK app's npm packages, the `agent/` crates, and the workflows' actions.

Every other room in the estate uses Dependabot, in one format: weekly, a 7-day cooldown, and `build(deps)` or `ci(deps)` commit prefixes (Quickening ADR-0006, ADR-0010, ADR-0012).
Dependabot also has a `rust-toolchain` updater, which keeps `agent/rust-toolchain.toml` on the newest stable release; nothing else in this repository updates that pin.
Dependabot is built into GitHub and needs no app installed; its npm updater reads `pnpm-lock.yaml`.

## Decision

- Dependabot replaces Renovate, and `renovate.json` is removed.
- `.github/dependabot.yml` updates `cargo` and `rust-toolchain` in `/agent`, `npm` in `/cdk`, and `github-actions` at `/`.
- Every updater runs weekly with a 7-day cooldown. Commits are prefixed `build(deps)`, or `ci(deps)` for actions. Security updates ignore the cooldown.
- `flake-update.yml` keeps the Nix flake inputs current, as ADR-0020 set.
- Dependabot's update pull requests pass the same CI and review as any other change, and are the one exception to "Issue before code" in `AGENTS.md`.
- ADR-0017's other decisions stand: an OCI container, if one is ever added, pins an exact version and SHA256 digest, and the host never pulls images on its own. How that digest is updated is decided when such a container is added.

## Consequences

Wychhollow's update pull requests look and behave like every other room's, and the Rust toolchain pin no longer goes stale.
Renovate's grouping of CDK and Cargo minor and patch updates is lost: each dependency gets its own pull request, which means more pull requests to review on a busy week.
Dependabot cannot read `mise.toml`, so the Node and pnpm major versions there move by hand.
Nothing updates a container digest today, because there are no containers.

## Alternatives considered

- **Keep Renovate:** groups updates and can track digests in arbitrary files, but differs from every other room and does not update `rust-toolchain.toml` in the estate's format.
- **Run both:** Renovate for groups, Dependabot for the toolchain, but two bots would open competing pull requests for the same packages.
