# ADR-0023: Folklore appears only in Wychhollow's artwork, headings, and introductions

**Status:** Accepted
**Date:** 2026-12-14, in UTC
**Refs:** [#128](https://github.com/vixygrey/wychhollow/issues/128), [ADR-0022](0022-record-decisions.md), the estate master guide's [Theme rules](https://github.com/vixygrey/vixygrey/blob/main/.assets/BRAND.md#theme-rules)

## Context

The estate's Theme rules keep anything a person or program must act on plain, and let a room adopt stricter rules of its own (rule 7), recorded in a decision record.
Wychhollow already followed a stricter rule, stated in `AGENTS.md` and `.assets/BRAND.md`, but no record set it, and the two disagreed: `AGENTS.md` allowed folklore in artwork, headings, and introductions only, while `.assets/BRAND.md` also allowed "the occasional closing line".

Wychhollow runs a host that holds mail, photos, git, and backups.
Its runbooks, alerts, and error pages are read during an outage or a restore, when a metaphor costs time.

## Decision

- Folklore (the hollow, wards, thresholds, lanterns, roots, and the things that move after dark) appears only in artwork, headings, and introductions.
- Everything else stays literal: instructions, runbooks, alerts, notifications, error pages, logs, command output, machine-readable output, and closing lines.
- This rule is added to the estate's Theme rules, which still apply in full; where the two differ, this one wins inside Wychhollow.
- `AGENTS.md` lists this rule under its Theme rules section, and `.assets/BRAND.md` states it without the closing-line exception.

## Consequences

A reader in the middle of a restore or an alert never has to translate a metaphor, and reviewers have one written rule to check text against.
Wychhollow's prose has less room for its voice than other rooms', which is the intended cost.
The host's notification glyphs (🍄, ❓, 🦇) are labels, which the estate's rule 3 already allows, so they stay.

## Alternatives considered

- **Follow the estate's rules alone:** would allow themed wording in places such as closing lines and documentation prose, which Wychhollow's readers reach during incidents.
- **Keep the closing-line exception from `.assets/BRAND.md`:** a closing line often sits right after the instruction a reader needs, and the exception was never applied anywhere in the repository.
