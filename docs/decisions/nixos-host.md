---
status: accepted
date: 2026-12-11
area: host
scope: repo
---

# The NixOS host

The host runs NixOS from this repository's flake, CDK owns every AWS resource, and CI builds each closure into a signed binary cache that the host pulls, over a mutable distribution configured by scripts.
The host is reproducible, and never builds its own configuration.
The cost is a custom AMI and a CI pipeline to keep.

## Decision

- CDK (TypeScript) owns every AWS resource; the flake, pinned to `nixos-26.11`, owns everything inside the instance.
- The instance boots a flake-built AMI. CI builds and signs each closure, pushes it to `<prefix>-nix-cache`, and activates it through the SSM document `Selfhost-Switch`.
- Secrets reach `/run/secrets` on tmpfs at boot, never `/nix/store`.
- `system.autoUpgrade` stays off.
- [design.md §3](../design.md#3-nixos-flake-host-pull-deploys-secrets-and-firewall-flakenix-nix) holds the pipeline.

## Options considered

- **NixOS from a flake, pull-based deploys (chosen):** one pinned definition, and rollback by generation.
- **A mutable distribution with a bootstrap script and a host agent:** drift between hosts and runs.

## Consequences

- Every change to the host goes through CI and `Selfhost-Switch`.

## History

- 2026-12-11: decided as ADR-0020, amended by ADR-0021; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0020-nixos-host.md).
- 2026-12-19: moved from ADR-0020 to this topic file (#149).
