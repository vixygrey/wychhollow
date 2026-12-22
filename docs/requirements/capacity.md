---
area: capacity
paths: [nix/hosts/server/]
anchored: false
---

# Capacity

Requirements for memory and disk, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The services fit a 4 GiB instance with room for the system and bursts, the disks don't fill up, and the instance is downsized only on measured evidence.

## Requirements

- **CAP-1:** The nine services MUST fit in 1,296 MB of combined `MemoryMax=`, leaving more than 2.2 GB for the system on the 4 GiB instance.
  Check: `free -m` shows more than 1,500 MB available in steady state.
- **CAP-2:** The host MUST have a 2 GiB swapfile with `vm.swappiness=10`.
  Check: `free -m` shows 2 GiB of swap.
- **CAP-3:** Nix MUST collect garbage older than 30 days weekly and optimise its store, keeping the root volume under 75% full.
  Check: the `nix.gc` timer is enabled, and `df` shows the root volume under 75%.
- **CAP-4:** Before go-live, memory MUST be measured for 7 days; with at least 40% headroom on 2 GB, the option to move to `t4g.small` is recorded.
  Check: the dated measurement in design §4.12, with a History line in instance if it changes the decision.

## Non-goals

- Scaling past one instance.

## Related decisions

- [Services](../decisions/services.md)
- [Instance](../decisions/instance.md)
- [Rust components](../decisions/rust-components.md)

## History

- 2026-12-19: first recorded (#149).
