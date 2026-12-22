---
area: theme
paths: [nix/, agent/src/]
anchored: false
---

# Theme

Requirements for the host's look, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Every surface the owner sees on the host shares one palette and one host name, without loading anything from outside.

## Requirements

- **THEME-1:** Every color on the host MUST come from `theme/palette.json` in the pinned Hallow flake input; no Nix module MAY hard-code one.
  Check: a search of `nix/` finds color hex codes only in what `builtins.fromJSON` reads from the palette.
- **THEME-2:** The host MUST be named `wych`, and its CloudWatch alarms, ntfy titles, and WireGuard peer comments MUST use the name.
  Check: the evaluated configuration.
- **THEME-3:** The admin shell, `wych motd`, the proxy's 403, 404, 502, and maintenance pages, Miniflux's stylesheet, and `soft-serve`'s welcome README MUST render in the palette with no external assets.
  Check: each surface, rendered.
- **THEME-4:** The Miniflux stylesheet MUST be applied after every switch, idempotently.
  Check: running `Selfhost-Switch` again leaves the stylesheet applied once.
- **THEME-5:** ntfy messages MUST tag a finished task or digest with a mushroom, a question with a question mark, and a failure with a bat.
  Check: the notifications the host and desktop send.

## Non-goals

- Images in the login screen.

## Related decisions

- [Theme](../decisions/theme.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
