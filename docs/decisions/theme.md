---
status: accepted
date: 2026-12-14
area: voice
scope: repo
---

# The theme

Folklore appears only in Wychhollow's artwork, headings, and introductions, and every themed surface on the host takes its colours from one Dracula-Sakura palette, over the estate's wider theme rules alone.
Operational text stays literal where a mistake costs most.
The cost is a stricter rule than the estate's.

## Decision

- Instructions, runbooks, alerts, notifications, error pages, logs, command output and closing lines stay literal.
- This adds to the estate's [Theme rules](https://github.com/vixygrey/muniment/blob/main/.assets/BRAND.md#theme-rules), and wins inside Wychhollow where the two differ.
- Every themed surface on the host is generated in Nix from `theme/palette.json` in the pinned `vixygrey-linux-setup` input, with no hard-coded colours.
- The host is named `wych`, which prefixes alarms, ntfy titles and peer comments.
- [design.md §4.10](../design.md#410-dracula-sakura-theme--wych-identity-nixhostsserverthemenix-adr-0021) lists the themed surfaces.

## Options considered

- **Folklore in artwork, headings and introductions only (chosen):** operational text is never ambiguous.
- **The estate's rules alone:** allow themed closing lines and more.

## Consequences

- AGENTS.md and `.assets/BRAND.md` repeat this rule.

## History

- 2026-12-11: decided as ADR-0021 (its theme section, with its 2026-12-11 naming outcome); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md).
- 2026-12-14: decided as ADR-0023; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0023-stricter-theme-rule.md).
- 2026-12-19: moved from ADR-0021 and ADR-0023 to this topic file (#149).
