---
status: accepted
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
- [design/infrastructure.md §2.7](../design/infrastructure.md#27-computeconstruct-cdklibconstructscomputets) and [design/services.md §4.1](../design/services.md#41-native-module-matrix-memory-budget-13-gb-and-systemd-hardening-harden-1-harden-3-cap-1) hold the details.

## Options considered

- **`t4g.medium`, unlimited, separate `/srv` (chosen):** predictable performance, and data that survives the instance.
- **Standard credit mode:** no surprise charges, but throttling during backups and updates.
- **Data on the root volume:** one volume fewer, but replacing the instance risks the data.

## Consequences

- Downsizing waits on the 7-day measurement, recorded with its date in [design/services.md §4.12](../design/services.md#412-pending-verifications), and here only if it changes the decision.

## History

- 2026-12-10: first recorded, from [ADR-0005](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0005-unlimited-cpu-credits.md), as D5 (#128).
- 2026-12-10: decided as ADR-0008 (D8); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0008-separate-data-volume.md).
- 2026-12-11: decided as ADR-0021 (its capacity section); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md).
- 2026-12-19: moved from ADR-0005, ADR-0008 and ADR-0021 to this topic file (#149).
- 2026-12-21: the measurement is recorded in design.md, not here (#157); the decision is unchanged; [the last text](https://github.com/vixygrey/wychhollow/blob/7dbff964ac0e423028c17e35a8744f1377ff1307/docs/decisions/instance.md).
