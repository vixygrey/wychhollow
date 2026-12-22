---
status: accepted
area: host
scope: repo
---

# Rust components

Wychhollow adopts a Rust component only when it is maintained, pinned, regresses no requirement, and keeps a tested fallback, over replacing tools by language alone.
Mature Rust tools replace older ones where they pass, and nothing immature reaches the host.
The cost is a gate to pass for every candidate.

## Decision

- `rustic` takes nightly backups, and `restic` verifies them weekly as an independent implementation.
- Caddy stays the proxy: Ferron failed the offline config validation criterion, and is re-run when a release adds one.
- The `wych` binary, in `agent/`, is Wychhollow's own Rust host tool.
- `youki` doesn't apply while the host runs no containers.
- [design/operations.md §5.1](../design/operations.md#51-nightly-backup-pipeline-nixhostsserverbackupnix-rustic--restic-rust-components-c1-nixos-host) and [design/services.md Appendix A](../design/services.md#appendix-a-reverse-proxy-fallback-specification-caddy--ferron) hold the gates and their results.

## Options considered

- **Adopt by gate (chosen):** each replacement is earned.
- **Keep every tool as it is:** leaves weaker tools in place.
- **Replace everything with Rust:** immature replacements for Blocky or Git hosting.

## Consequences

- A candidate that fails a gate waits for the upstream fix, never a workaround.

## History

- 2026-12-11: first recorded, from [ADR-0018](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0018-rust-tooling.md), with its 2026-12-11 outcomes, amended by ADR-0020 (#128).
- 2026-12-19: moved from ADR-0018 to this topic file (#149).
