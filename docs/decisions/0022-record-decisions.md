# ADR-0022: Wychhollow records its design decisions as numbered ADRs, and they outrank every other document

**Status:** Accepted
**Date:** 2026-12-14, in UTC
**Refs:** [#128](https://github.com/vixygrey/wychhollow/issues/128), Quickening ADR-0001

## Context

Wychhollow has recorded decisions as ADRs since ADR-0001, but nothing records that practice as a decision, the records have no template file to copy, and the index carries its own inline template.
Every other room in the estate has a `0000-template.md`, an index that says to copy it, and a record saying that design decisions are written down as ADRs (Quickening ADR-0001).

Until now `AGENTS.md` ranked `docs/design.md` and `docs/requirements.md` above the decision records.
That order let a design document overrule the decision it implements, the opposite of the estate's document hierarchy, where decisions come first and every other document derives from them.

Three accepted records (ADR-0012, ADR-0018, ADR-0021) carry a dated `## Outcome` section that records a measurement the decision anticipated.

## Decision

- Every design decision is written down as a numbered record in `docs/decisions/`, copied from [0000-template.md](0000-template.md).
- An accepted record's substance never changes; a new record supersedes it, and the old one is marked `Superseded by ADR-NNNN`.
- A dated `## Outcome` section may still be appended to an accepted record to record a measurement the decision anticipated, because it records what happened without changing what was decided.
- The [index](README.md) lists every record with its current status.
- Decision records outrank every other document. The order is: decision records, then `docs/design.md` (implementation), then `docs/requirements.md` (acceptance criteria), then `docs/tasks.md`, then `OVERVIEW.md`. A lower document that contradicts a higher one is wrong, and is fixed in the same change that finds it.
- Records from ADR-0022 on use the template's fields (Status, Date, Refs). ADR-0001 through ADR-0021 keep their original fields, including the Decision ID that maps them to the D-list in `OVERVIEW.md`.

## Consequences

Agents and people can find why the host works the way it does before changing it, and a design change that conflicts with a record starts with a new record instead of an edit to `docs/design.md`.
Writing a record takes time, and a decision that skips one is invisible to the next contributor.
The older records and the newer ones have different header fields; converting the older ones would rewrite accepted records for no change in substance.

## Alternatives considered

- **Keep `docs/design.md` at the top:** keeps the order Wychhollow started with, but lets an implementation document overrule a decision, and differs from every other room.
- **Forbid `## Outcome` sections:** matches the shared rule exactly, but would move measurements the records themselves anticipated into a separate document, away from the decision they test.
