---
status: accepted
area: voice
scope: repo
---

# The theme

Folklore appears only in Wychhollow's artwork, headings, and introductions, and every themed surface takes its colours from Hallow's `theme/palette.json`, rather than the estate's wider theme rules alone.
Operational text stays literal where a mistake costs most, and a colour changes in one place.
The cost is a stricter rule than the estate's, and a Hallow flake input to keep current.

## Decision

- Instructions, runbooks, alerts, notifications, error pages, logs, command output and closing lines stay literal.
- This adds to the estate's [Theme rules](https://github.com/vixygrey/muniment/blob/main/.assets/BRAND.md#theme-rules), and wins inside Wychhollow where the two differ.
- Every themed surface on the host is generated in Nix from `theme/palette.json` in the pinned Hallow input (`github:vixygrey/hallow`), which Hallow generates from Gildframe's `estate.kdl`, with no hard-coded colours.
- The host is named `wych`, which prefixes alarms, ntfy titles and peer comments.
- [design/services.md §4.10](../design/services.md#410-estate-theme--wych-identity-nixhostsserverthemenix-services) lists the themed surfaces.

## Options considered

- **Folklore in artwork, headings and introductions only (chosen):** operational text is never ambiguous.
- **The estate's rules alone:** allow themed closing lines and more.

## Consequences

- AGENTS.md and `.assets/BRAND.md` repeat this rule.

## History

- 2026-12-11: first recorded, from [ADR-0021](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md), its theme section, with its 2026-12-11 naming outcome (#128).
- 2026-12-14: decided as ADR-0023; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0023-stricter-theme-rule.md).
- 2026-12-19: moved from ADR-0021 and ADR-0023 to this topic file (#149).
- 2026-12-20: the palette is the estate palette, read from Hallow, which `vixygrey-linux-setup` was renamed to (#162); [the last text](https://github.com/vixygrey/wychhollow/blob/113243437a46ab996a2b1ffd2882dee6f1dfc160/docs/decisions/theme.md).
- 2026-12-21: the decision paragraph is trimmed to Muniment's 60-word limit, with the same decision (#169); [the last text](https://github.com/vixygrey/wychhollow/blob/4ce3dcd6125b9d5a38a457509aab7727dbdd65a4/docs/decisions/theme.md).
