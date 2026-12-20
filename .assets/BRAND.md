# Wychhollow brand guide

Wychhollow is a room in **the estate**, the shared visual theme across [vixygrey](https://github.com/vixygrey)'s repositories.
Each project has its own glyph, room, and motif.
All of them share one palette, one type system, and one voice, set in the estate's [master guide](https://github.com/vixygrey/muniment/blob/main/.assets/BRAND.md).

## Identity

| | |
| --- | --- |
| **Name** | Wychhollow |
| **Room** | *the manor* |
| **Glyph** | 🍄 |
| **Hook** | A hidden hollow for mail, photos, git, and DNS. |

**Motif.** A gabled manor with two spired towers under a full moon, with crimson lit windows.

**Why.** The manor is the house the rest of the estate lives in.
Wychhollow hosts the other projects' services, so it gets the biggest building.

## Assets

The artwork lives in `.assets/`.

| File | Size | Use |
| --- | --- | --- |
| `wychhollow-masthead.png` | 2400×600 (4:1, 2× density) | Top of the README |
| `wychhollow-social-preview.png` | 1280×640 (2:1) | Repository settings, social preview |
| `wychhollow-masthead.svg`, `wychhollow-social-preview.svg` | Sources | Editable artwork |

Render the sources with `rsvg-convert -w 2400 -h 600 .assets/wychhollow-masthead.svg -o .assets/wychhollow-masthead.png` and `rsvg-convert -w 1280 -h 640 .assets/wychhollow-social-preview.svg -o .assets/wychhollow-social-preview.png`, with Liberation Serif and Liberation Sans installed.
Use the PNGs, not the SVGs, in READMEs: SVG text depends on the viewer's installed fonts.

## Voice

- The GitHub description starts with the glyph, then the hook, then a plain sentence saying what the project is.
- Keep it dry and witty rather than edgy: "unholy by night," not horror.
- The theme never hides technical facts. Commands, APIs, errors, and machine-readable output stay plain.
- Wychhollow speaks like a field guide to a haunted wood: calm, precise, a little dry, never campy.
  Folklore belongs in artwork, headings, and introductions only ([theme](../docs/decisions/theme.md)).
  It does not belong in instructions or closing lines.
- Use the hollow, wards, thresholds, lanterns, roots, and the things that move after dark sparingly. One image per paragraph is plenty.
- Name every technical thing literally: **WireGuard**, **security group**, **SSM parameter**, **backup**, **restore**, **rollback**, **deploy**. A closed port is a closed port, not a sealed door.
- Failures, alerts, runbooks, error pages, logs, and machine-readable output stay plain. State what happened and what is safe to do next. Nobody restores a backup at 3 a.m. through a metaphor.
- Never use the theme to soften a limit or a risk. Say plainly what the hollow cannot protect.
- Do not imply that a planned feature is already running.
- Every host surface leads with 🍄. Notification tags stay 🍄 `mushroom` (done), ❓ (needs input), and 🦇 `bat` (failed).

| Instead of | Write |
| --- | --- |
| The wards have fallen! 🦇 | `wych: nightly backup failed (exit 1)` |
| Summon a restore spell | Restore from the latest `rustic` snapshot |
| A self-hosted cloud solution | A hidden hollow for mail, photos, git, and DNS |

## Names

| Thing | Name |
| --- | --- |
| Project, repository, stacks, SSM prefix | `wychhollow`, `WychHollow*`, `/wychhollow/*` |
| NixOS host and Rust binary | `wych` (`wych secrets`, `wych digest`, `wych motd`) |
| Display name in prose | Wychhollow, or "the hollow" once the name is established |

## Host surfaces

Everything the host renders (MOTD, error pages, Miniflux, the git welcome page) takes its colors from `theme/palette.json` in Hallow, pinned as the flake's `linux-setup` input, and `nix/` never hard-codes hex values.
Hallow generates that file from the estate's palette, Gildframe's [`palettes/estate.kdl`](https://github.com/vixygrey/gildframe/blob/main/palettes/estate.kdl), so a color changes there first.
Never use color as the only indicator of a state or severity.

## Palette, typography, and layout

The palette, typography, layout, and the list of things not to do live only in the estate's [master guide](https://github.com/vixygrey/muniment/blob/main/.assets/BRAND.md).
Don't copy them here, so they can't drift.
