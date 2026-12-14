# Wychhollow brand guide

Wychhollow is a room in **the estate**, the shared visual theme across [vixygrey](https://github.com/vixygrey)'s repositories.
Each project has its own glyph, room, and motif.
All of them share one palette, one type system, and one voice, set in the estate's [master guide](https://github.com/vixygrey/vixygrey/blob/main/.assets/BRAND.md).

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
  Folklore belongs in artwork, headings, and introductions only ([ADR-0023](../docs/decisions/0023-stricter-theme-rule.md)).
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

The palette below is for artwork.
Everything the host renders (MOTD, error pages, Miniflux, the git welcome page) takes its colors from `theme/palette.json` in the pinned Hallow flake input, and `nix/` never hard-codes hex values.
That file becomes the Estate palette once the pin includes [vixygrey/hallow#189](https://github.com/vixygrey/hallow/pull/189).
Never use color as the only indicator of a state or severity.

## Palette

| Role | Name | Hex |
| --- | --- | --- |
| Sky, top | Nightshade | `#14060B` |
| Sky, bottom | Wine | `#3D0716` |
| Silhouettes and ground | Ink | `#0B0306` |
| Accent: lit windows, rules, glows | Crimson | `#C2185B` |
| Petals and subtitles | Blossom | `#F4B6C2` |
| Titles, moon, candles | Bone | `#F6ECE4` |
| Body and tagline text | Mist | `#D9C3C8` |

The background is always a vertical gradient from Nightshade to Wine.
Crimson is the only saturated color, so keep it to small accents.
Blossom petals drift across every piece in small numbers: five or six, never a flurry.
The full terminal palette, with syntax and status colors, is Estate in [Hallow's `theme/palette.json`](https://github.com/vixygrey/hallow/blob/main/theme/palette.json).

## Typography

| Element | Typeface | Style |
| --- | --- | --- |
| Project name | Liberation Serif (fallback: Georgia, serif) | Regular, slight letter-spacing, Bone |
| Room title | Liberation Serif | Italic, wide letter-spacing, Blossom, lowercase |
| Tagline | Liberation Sans (fallback: sans-serif) | Regular, Mist |

A thin Crimson rule separates the room title from the tagline.

## Layout

- Text block on the left, motif on the right, ground band along the bottom in Ink.
- Keep the name and motif clear of the outer 40 px, because social previews get cropped at the edges in some places.
- One motif per project. Don't borrow another room's motif.

## Don't

- Add new colors, gradients, or drop shadows.
- Use emoji inside SVG text, because it can render as an empty box on GitHub. Draw a petal instead.
- Use real logos, characters, or other people's artwork in estate pieces.
- Stretch the masthead to fit a 2:1 slot. Use the social preview instead.
