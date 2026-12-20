# Contributing to Wychhollow

Thank you for helping.
This page is the short version for people; [AGENTS.md](AGENTS.md) has the full rules, which apply to people and agents alike.

## This repository is public

Nothing committed, written in a commit message, or written in a pull request may identify or weaken the live host: no secrets, keys, real domains, account or zone IDs, addresses, or email addresses.
Use the placeholders AGENTS.md lists, and install the hooks before your first commit: `pre-commit install --hook-type pre-commit --hook-type pre-push`.
They run the privacy check and gitleaks before each commit and on every commit you push.

## Before you start

- Read the [README](README.md), then the decision records in [docs/decisions/](docs/decisions/): they say why Wychhollow works the way it does.
- Every change starts with an issue. Use the form that fits: **Grievance** (bug report), **Petition** (feature request), or **Writ** (planned work).
- Report security problems privately, through [private vulnerability reporting](https://github.com/vixygrey/wychhollow/security/advisories/new), never in a public issue.

## Making a change

1. Agree on the approach in the issue when the change involves a design choice.
2. Branch from the latest `main` as `<type>/<issue-number>-<short-slug>`, for example `docs/15-install-guide`.
3. Make atomic [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), each signed and with a `Refs: #N` footer. AGENTS.md gives the command for each step, and the hooks to install first.
4. Run the checks AGENTS.md lists for the parts you changed, and open a pull request that closes the issue. Its description states that it includes no secrets or environment-identifying values.
5. Once every required check passes on a branch that is up to date with `main`, the maintainer lands it with a merge commit.
   Your commits land unchanged, with your signatures, and GitHub signs the merge commit.
   Keep the branch current by rebasing it, never by merging `main` into it.

A change to a design decision rewrites its record in place, once the maintainer approves the new decision paragraph in the issue.
The record gains a dated History line that links the last commit holding the old text, as AGENTS.md's [document hierarchy](AGENTS.md#document-hierarchy) describes.
