---
status: accepted
date: 2026-12-10
area: aws
scope: repo
---

# The instance

One `t4g.medium` runs every service, in unlimited CPU credit mode, with app data on its own retained EBS volume at `/srv`, over a burstable instance that throttles or data on the root volume.
Bursts never throttle, and the data outlives any instance replacement.
The cost is possible surplus-credit charges, which an alarm reports.

## Decision

- The launch template sets `creditSpecification: unlimited`, and a CloudWatch alarm on `CPUSurplusCreditsCharged` emails `alertEmail`.
- A 30 GB root volume holds `/nix` and generations; a 40 GB encrypted `gp3` volume at `/srv` is retained on removal and snapshotted daily, keeping 7.
- Services are capped at about 1.3 GB of memory in total. A 7-day measurement decides whether `t4g.small` would do: it needs at least 40% headroom on 2 GB.
- [design.md §2.7 and §4.1](../design.md#27-computeconstruct-cdklibconstructscomputets) hold the details.

## Options considered

- **`t4g.medium`, unlimited, separate `/srv` (chosen):** predictable performance, and data that survives the instance.
- **Standard credit mode:** no surprise charges, but throttling during backups and updates.
- **Data on the root volume:** one volume fewer, but replacing the instance risks the data.

## Consequences

- Downsizing waits on the 7-day measurement, recorded here when taken.

## History

- 2026-12-10: decided as ADR-0005 (D5); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0005-unlimited-cpu-credits.md).
- 2026-12-10: decided as ADR-0008 (D8); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0008-separate-data-volume.md).
- 2026-12-11: decided as ADR-0021 (its capacity section); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md).
- 2026-12-19: moved from ADR-0005, ADR-0008 and ADR-0021 to this topic file (#149).
