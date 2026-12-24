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

- **THEME-1:** The colors on the host MUST each come from `theme/palette.json` in the pinned Hallow flake input.
  Check: review of each themed surface's source.
- **THEME-2:** The host MUST be named `wych`, and its CloudWatch alarms, ntfy titles, and WireGuard peer comments MUST use the name.
  Check: the evaluated configuration.
- **THEME-3:** The host's themed surfaces MUST each render in the palette with no external assets; they are exactly the admin shell (the login shell on the host's `sshd`), `wych motd`, the proxy's 403, 404, 502, and maintenance pages, Miniflux's stylesheet, and `soft-serve`'s welcome README.
  Check: each surface, rendered.
- **THEME-4:** The Miniflux stylesheet MUST be applied after every switch, idempotently.
  Check: running `Selfhost-Switch` again leaves the stylesheet applied once.
- **THEME-5:** The ntfy messages MUST tag a finished task or digest with a mushroom, a question with a question mark, and a failure with a bat.
  Check: the notifications the host and desktop send.
- **THEME-6:** The Nix modules MUST NOT hard-code a color in any notation.
  Check: a search of `nix/` finds no hex, `rgb()`, or `hsl()` color, and no CSS color name.

## Non-goals

- Images in the login screen.

## Related decisions

- [Theme](../decisions/theme.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: THEME-1, THEME-3, and THEME-5 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/theme.md).
- 2026-12-24: THEME-1 splits off THEME-6, and THEME-3 says its list is complete and what the admin shell is, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/theme.md).
