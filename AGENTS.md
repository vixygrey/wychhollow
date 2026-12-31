# AGENTS.md

Guidance for AI coding agents working in this repository.
People should start with the [README](README.md), [CONTRIBUTING.md](CONTRIBUTING.md), and the decision records in [docs/decisions/](docs/decisions/); this file is the short version for agents.

## What this project is

Wychhollow is a personal cloud: one AWS Graviton host named `wych` that keeps mail, photos, git, DNS, and a few smaller services, most of them reachable only over WireGuard.
An AWS CDK app (`cdk/`) defines the AWS resources, a NixOS flake (`flake.nix`, `nix/`) defines the host, and a Rust binary (`agent/`, also named `wych`) runs on the host for secrets, the weekly digest, and the login banner.

**Current status: early development.**
The [README](README.md) says what is built and what remains before the first deploy.

## Read before you change anything

| If you are changing... | Read first |
| :--- | :--- |
| Anything | The index in [docs/decisions/](docs/decisions/README.md) |
| A design choice | The relevant record in [docs/decisions/](docs/decisions/README.md) |
| CDK constructs, IAM policies, NixOS modules, the `nftables` ruleset, the deploy pipeline, or the scripts | [docs/design/](docs/design/README.md) |
| Behavior a requirement covers | Its spec in [docs/specs/](docs/specs/README.md) |
| Which work comes next | The [milestones](https://github.com/vixygrey/wychhollow/milestones) and their issues |
| How the host is operated or recovered | [docs/runbooks/](docs/runbooks/) |
| Any user-facing text, host surface, command output, or wording a model reads | The [Theme rules](#theme-rules) below and [.assets/BRAND.md](.assets/BRAND.md) |

Add a row whenever a decision record governs a specific area of the code.

## Document hierarchy

Documents are layered; derived documents must never contradict their sources (Muniment's [decision-records](https://github.com/vixygrey/muniment/blob/main/docs/decisions/decision-records.md)).

1. `docs/decisions/<topic>.md`, and the estate-wide records in Muniment: design decisions, recorded only above the threshold in Muniment's [decision-records](https://github.com/vixygrey/muniment/blob/main/docs/decisions/decision-records.md).
   **A changed decision is rewritten in place**, after the maintainer approves its decision paragraph in the issue, with a dated History line that links the last commit holding the old text.
   A measurement a decision waited on goes in `docs/design/`, with a History line when it changes the decision.
2. `docs/specs/<spec>.md`: normative for what the system must do, one file per spec in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets, each requirement with the `Check:` that shows it.
   A changed requirement keeps its ID; a removed one's ID is never reused.
3. `docs/design/`: how each decision works (CDK constructs, IAM policies, NixOS modules, the `nftables` ruleset, the deploy pipeline, and the operational scripts), as Muniment's [design-documents](https://github.com/vixygrey/muniment/blob/main/docs/decisions/design-documents.md) sets out.
   It never restates or overrides a record or a requirement: it describes them and cites their IDs.
4. `docs/overview.md`: high-level narrative. Don't copy low-level paths, config keys, or package versions into it.
5. Everything else: the other documents and the code.

Work lives in issues and [milestones](https://github.com/vixygrey/wychhollow/milestones), not in a document.

Behavior changes start in the documents. Code follows.
When you change a source document, update every derived document **in the same change**.

## Writing style

- **One sentence per line** in prose, so diffs stay readable.
- State targets as targets and measurements as measurements. Never present an unmeasured figure as a result.
- Put costs and limitations next to the feature they belong to. Be candid about weak spots.
- Plain, direct language. Avoid "magic", "seamless", "simply", "just", and "AI-powered".
- Every themed word has a plain meaning nearby, and the [Theme rules](#theme-rules) below decide where the theme may appear.

## Theme rules

Wychhollow is a room in the estate, the shared theme across [vixygrey](https://github.com/vixygrey)'s repositories; each repository is a room in it.
Where the theme may and may not appear is set once for every room, in the [Theme rules](https://github.com/vixygrey/muniment/blob/main/.assets/BRAND.md#theme-rules) of the estate's master guide.
Follow them, and change them in the master guide, never with a copy here.

Wychhollow adopts one stricter rule of its own, set in [theme](docs/decisions/theme.md):

- Folklore appears only in artwork, headings, and introductions. Instructions, runbooks, alerts, notifications, error pages, logs, command output, machine-readable output, and closing lines stay literal.

Redraw the masthead and social preview with the commands in [.assets/BRAND.md](.assets/BRAND.md) whenever the artwork changes.

## Do it right the first time

Quality is not traded for speed or effort in this repository.
The correct solution is the only acceptable solution, however much work it takes.

- **No hacks, workarounds, or shortcuts.** Fix the root cause, not the symptom.
- **No deferred correctness.** Do not leave `TODO`, `FIXME`, or "temporary" code that papers over a known problem. If something is out of scope, it gets its own issue, and the current change stays correct without it.
- **Never silence a signal.** Do not disable, skip, or weaken tests, lints, CI checks, or compiler warnings to get a change through. A suppressed lint needs a comment explaining why the lint is wrong in that exact place.
- **Never swallow errors.** No ignored results, empty catch-alls, or fallbacks that hide a failure.
- **No special cases to pass a test.** Tests verify behavior; code never detects or bends around them.
- **Fix the design when the design is wrong.** If the right solution conflicts with a decision record, stop, change the record first, then implement.
- **If the right fix is bigger than the task, say so.** Stop, explain what the correct solution requires, and get agreement to widen the scope. Do not ship a smaller workaround in its place.
- Effort, time, and the size of a diff are never reasons to choose a lesser solution. When in doubt, ask rather than compromise.

## Security and privacy

Privacy and security come first, in every change.

- Every architectural decision, IAM policy, firewall rule, service configuration, and script defaults to least privilege, defense in depth, and strict isolation.
- Never add a permissive firewall or IAM fallback, disable a security check, or hardcode an override to make something work.
- When a component needs extra engineering to work under strict security constraints, such as IMDSv2 hop limits, systemd sandboxing, or split-horizon DNS, build that engineering in the same change.

## Public repository privacy

This repository is **public**.
Nothing committed to Git, written in a commit message, or written in a pull request may compromise the safety, security, or privacy of the live host.

- **No secrets or keys, and no secrets in `/nix/store`.** Never commit private keys, WireGuard keys, restic passwords, tokens, SMTP credentials, or SSM parameter values. Never commit encrypted secret blobs (`sops-nix` or `agenix`) either. Server secrets live in AWS SSM Parameter Store (`/wychhollow/secrets/*` `SecureString`, isolated from the CI-writable `/wychhollow/deploy/*`) and are written at runtime to tmpfs `/run/secrets` (`0400`) by `selfhost-secrets.service` (`SECRETS-3`). Never pass a secret value into a Nix module option that is written to the world-readable `/nix/store`.
- **No environment-identifying data.** Never commit real domain names, AWS account IDs, Elastic IP addresses, Route 53 hosted zone IDs, private AMI IDs, personal email addresses, or client device identifiers.
- **Placeholder values only.** Tracked templates and examples (`cdk/config.example.json`, `nix/**`, `clients/**/*.example`, docs, and tests) use placeholders such as `example.com`, `123456789012`, `Z00000000000000000000`, `ami-0123456789abcdef0`, `vc-000000`, and `admin@example.com`.
- **Real configuration stays ignored.** `cdk/config.json`, `cdk/config.staging.json`, `cdk.context.json`, the local `.secrets/` directories (including `.secrets/clients/`), and `cdk.out/` stay in `.gitignore`; check that before staging or committing.
- **Install the hooks once.** Run `pre-commit install --hook-type pre-commit --hook-type pre-push` (in a clone that used the old `.githooks/`, run `git config --unset core.hooksPath` first). The hooks run the privacy check and gitleaks on the staged files before each git commit, and on every commit being pushed before each push. CI runs gitleaks, the privacy check, and the other checks below on every pull request.

## Naming

- **Project:** `wychhollow`: stacks `WychHollowStack`, `WychHollowReplicaStack`, and `WychHollowHealthStack`; IAM role `EC2-WychHollow-Role`; SSM prefixes `/wychhollow/secrets/*` and `/wychhollow/deploy/*`; CloudWatch namespace `WychHollow`.
- **Host:** `wych`: `networking.hostName = "wych"`, `nftables` table `inet wych`, CloudWatch alarms `wych-*`, ntfy titles, WireGuard peer comments, and the Rust host binary `wych`.
- **S3 buckets:** named from the non-identifying `bucketPrefix` in `cdk/config.json` (`vc-000000` in examples), never from the domain name, which would expose it and break TLS for dotted bucket names.

## Runtime conventions

- **Host OS ([nixos-host](docs/decisions/nixos-host.md), [services](docs/decisions/services.md)):** the host runs NixOS, defined by `flake.nix` and `flake.lock` and pinned to the stable `nixos-26.11` branch. CI builds and signs each closure, pushes it to `${bucketPrefix}-nix-cache`, and activates it through the SSM document `Selfhost-Switch`; the host never builds its own configuration.
- **Services:** all 9 host services run as native NixOS modules under systemd sandboxing, each scoring at most 4.0 in `systemd-analyze security` unless `HARDEN-6` allows more (`HARDEN-3`), with no OCI containers.
- **Theme on the host:** every themed surface takes its colors from `theme/palette.json` in the pinned `github:vixygrey/hallow` flake input; `nix/` contains no hard-coded hex colors.
- **Updates:** `system.autoUpgrade` stays disabled. `nixpkgs` follows the current stable branch through `flake.lock`, and a single package moves ahead only through a documented overlay in `nix/pkgs/`. Nix inputs update through the weekly `flake.lock` pull request from `flake-update.yml` (or an immediate one for an advisory). Dependabot opens pull requests for the CDK packages, the `agent/` crates, the Rust toolchain, and the workflows' actions ([pinned-dependencies](docs/decisions/pinned-dependencies.md)).

## Version control

Use `git`, and no other version control tool.

### Commands

| Step | Command |
| :--- | :--- |
| Start work from the latest `main` | `git fetch`, then `git switch -c <branch> --no-track origin/main` |
| Commit | Stage the change, then `git commit` |
| Stay current with `main` | `git fetch`, then `git rebase origin/main` |
| Fold a fix into an earlier commit | `git commit --fixup <commit>`, then `git rebase --autosquash origin/main` |
| Push the branch | `git push -u origin <branch>` |
| Push it again after a rebase | `git push --force-with-lease` |
| Find the commit that broke something | `git bisect start <bad> <good>`, then `git bisect run <test command>` |

Every commit must be signed, so set up signing once on each machine (`git config --global --edit`):

```gitconfig
[user]
    name = Your Name
    email = you@example.com  # the email GitHub verifies your signatures against
    signingkey = /path/to/your-signing-key.pub

[gpg]
    format = ssh  # or "openpgp"

[commit]
    gpgsign = true

[tag]
    gpgsign = true
```

Install the hooks once in each clone, before the first commit, as "Public repository privacy" above says.
They run the privacy check and gitleaks on staged changes before each commit, and on every commit being pushed before each push.
Cloning doesn't install them, and without them nothing checks your commits before they leave your machine.
Never skip them with `--no-verify`.

### Trunk-based development

- `main` is the trunk. It is always releasable and deployable: it builds, every check passes, and the docs are consistent.
- All work happens on short-lived branches cut from the latest `main`, merged back within a day or two.
- Name branches `<type>/<issue-number>-<short-slug>`, for example `feat/12-config-loader` or `docs/15-install-guide`.
- Rebase on `main` to stay current; never merge `main` into a branch.
- Every change lands through a pull request, without squashing, so each atomic commit reaches `main` intact.
  It lands as a merge commit of a branch that is up to date with `main`, as [Pull requests](#pull-requests) describes.
- Every commit is signed with a key on its author's GitHub account.
- Unfinished capabilities stay unwired from user-facing surfaces (not registered as commands, services, or config keys) until they are done.

### Issue before code

Every change, including documentation, starts with a GitHub issue.

1. **Open or find the issue first.** File it with the form that fits: Grievance (bug report), Petition (feature request), or Writ (planned work). It states the problem, why it matters, the acceptance criteria, and the decision records it touches.
2. **Agree on the approach** in the issue when the change involves a design choice, before writing code.
3. **Branch from `main`** using the issue number in the branch name.
4. **Link everything back:** commits reference the issue in a `Refs: #N` footer, and the pull request closes it with `Closes #N`.

If you cannot create or find an issue, stop and ask a human to create one. Do not start the work without it.
The one exception is Dependabot's update pull requests, which describe themselves.

### Atomic commits

- One logical change per commit. Every commit builds, passes lint, and passes all tests on its own, so bisecting always works.
- Documents and the code that implements them go in the same commit when they change together.
- Separate refactors from behavior changes: the refactor commit first, then the change.
- Fold fixes into the commit they belong to before opening a pull request, so no `wip` or `address review` commits reach `main`.
- Never commit secrets, credentials, or generated build output.

### Conventional Commits

Follow [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>(<optional scope>): <imperative summary, lowercase, no period>

<body: what changed and why, wrapped at 72 columns>

Refs: #<issue>
```

- **Types:** `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`, `revert`, and `sec` for a change made for security, such as a fix for a vulnerability or a hardening.
- **Scopes:** a package or component, such as `cdk`, `agent`, `nix`, or `deps`, or a document area such as `decisions` or `docs`.
- **Breaking changes:** add `!` after the type or scope, and a `BREAKING CHANGE:` footer describing the migration.
- **Merge commits** keep GitHub's default message, "Merge pull request #N from <branch>", and are the one exception: changelog tools skip them, so each change is counted once, from its own commits.

CI checks every commit subject and the pull request title against these types.

### Pull requests

- **Title:** a Conventional Commit summary.
- **Body:** follows the template: `Closes #N`; what changed and why; the decision records affected and the requirements affected, under `## Decision records affected` and `## Requirements affected`; how it was verified (tests, lint, manual checks); a statement that no secrets or environment-identifying values are included; and any follow-up issues opened.
  A heading that doesn't apply gets "None." under it rather than being deleted.
- **Size:** small enough to review in one sitting.
- **Land** with GitHub's **Create a merge commit** button, the only merge method the repository allows:
  1. Rebase the branch on the current `main`, so the merge commit holds the same files CI tested.
     Never use the **Update branch** button to merge `main` into the branch.
  2. Wait for every required check to pass on the head commit.
  3. The maintainer merges it, with GitHub's default message.
     The branch's commits land unchanged, with their hashes and their authors' signatures, and GitHub signs the merge commit.
- **Why merge commits.** GitHub's "Rebase and merge" rewrites each commit and can't sign the result, and "Squash and merge" signs with GitHub's key and lands one commit in place of the atomic ones.
  A merge commit keeps both, with no bypass of the rules on `main`, so GitHub enforces every one of them.
- **The cost.** History on `main` isn't linear.
  Use `git log --first-parent` to see one line for each pull request, and `git bisect --first-parent` to find the pull request that broke something before the commit.
  The rules on `main` can't refuse merge commits, so CI's commit lint job, which `Checks` needs, refuses a pull request that contains one.

### GitHub CLI

These `gh` commands run without asking first:

- every `gh issue` command except `gh issue delete` and `gh issue transfer`;
- `gh pr create`, `gh pr checkout`, `gh pr status`, `gh pr checks`, `gh pr view`, and `gh pr list`;
- `gh run list`, `gh run watch`, and `gh run view`.

Every other `gh` command needs the user's approval, each time, before it runs: for example `gh pr merge`, `gh pr edit`, `gh pr comment`, `gh issue delete`, `gh repo`, `gh release`, and `gh api`.
Say what the command will do and wait for a yes; approval for one command never covers the next.


## Repository checks

```sh
bash scripts/check-privacy.sh
bash scripts/check-req-ids.sh
git ls-files -z '*.sh' | xargs -0 shellcheck -x
git ls-files -z '*.sh' | xargs -0 shfmt -d -i 2 -ci
hedgewitch tend
```

Run these before every pull request.
`hedgewitch tend` checks the decision records and specs against Muniment's formats, with the Hedgewitch release the `tend` job pins (Muniment's [ci](https://github.com/vixygrey/muniment/blob/main/docs/decisions/ci.md)).
CI also runs gitleaks over the full history, checks that every pinned action's SHA is its tag's commit (`scripts/check-action-pins.sh`), and checks the Markdown links with lychee.
The `Checks` job in `.github/workflows/ci.yml` passes only when every CI job passed, and is the check `main` requires.

## Rust checks (`agent/`)

```sh
cd agent
cargo fmt --all --check
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked
cargo deny check
cargo audit
```

Run all five before every pull request that touches `agent/`; the `rust-agent` job in `.github/workflows/ci.yml` runs the same commands on every pull request and every push to `main`.

- Rust 2024 edition. `agent/rust-toolchain.toml` pins the Rust release `wych` builds with in development and CI, and Dependabot moves it to each new stable release. `agent/Cargo.toml`'s `rust-version` is the oldest Rust it supports, and must stay at or below the `rustc` in the pinned `nixpkgs`, which builds the host's `wych`; raise it only when the code needs a newer release.
- TLS goes through rustls only: CI fails if OpenSSL or native-tls enters the dependency tree, and `agent/deny.toml` sets the allowed licenses and sources.
- Every error is typed and carries what happened, why, and what to do next.
- No `unwrap()` or `expect()` outside tests, except for invariants documented in a comment.
- An `#[allow(...)]` needs a comment explaining why the lint is wrong in that exact place.
- Where the code works with git, shell out to `git` for anything git decides, so it agrees with the user's git.

## Nix checks

```sh
nix fmt -- --check
nix run nixpkgs#statix -- check .
nix run nixpkgs#deadnix -- --fail .
nix flake check --show-trace
nix build .#wych --no-link
nix build .#nixosConfigurations.server.config.system.build.toplevel --no-link
```

Run these before every pull request that touches `flake.nix`, `flake.lock`, or `nix/`; `.github/workflows/nix.yml` runs them, the hex-color check, and the private site input check on every such pull request.
`nix flake check` includes the `soft-serve` `pre-receive` hook test.

- No hard-coded hex colors under `nix/`; take every color from the palette input.
- A version bump for a single package goes in a documented overlay in `nix/pkgs/`, never a second `nixpkgs` input.
- Never pass a secret value into a module option; secrets reach services only through `/run/secrets`.

## CDK checks (`cdk/`)

```sh
mise trust && mise install
cd cdk
pnpm install --frozen-lockfile
pnpm typecheck
pnpm test
pnpm cdk synth -c configFile=config.example.json
```

Run these before every pull request that touches `cdk/`; the `cdk-validate` job in `.github/workflows/ci.yml` runs the same commands on every pull request and every push to `main`.

- mise installs Node and pnpm at the major versions in the root `mise.toml`: run `mise trust && mise install` once after cloning.
- `strict` stays on in `cdk/tsconfig.json`. Never loosen a compiler option to get a change through. [cdk-typescript](docs/decisions/cdk-typescript.md) records the two shared options the app cannot take yet and why.
- `typescript` and `@types/node` are pinned to exact versions, and Dependabot keeps them current. TypeScript stays on 6.x until `ts-jest` accepts TypeScript 7: today it accepts `>=4.3 <7`, so a Dependabot update to 7 fails `pnpm test` and should be closed.
- No `any`. Use `unknown` and narrow it.
- Every error carries what happened, why, and what to do next. Never leave a promise rejection unhandled.
- Commit `cdk/pnpm-lock.yaml`, and install with `pnpm install --frozen-lockfile` in automation. Dependency overrides and build-script approvals live in `cdk/pnpm-workspace.yaml`, each with a comment saying why.

## When you're unsure

- If a request conflicts with an accepted decision, stop and say so instead of quietly diverging.
- If a feature might fall outside the project's scope, ask before building it.
- Prefer a smaller, complete change over a larger, partial one, but never a smaller incorrect one.
