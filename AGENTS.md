# AGENTS.md

Guidance for AI coding agents working in this repository.
People should start with the [README](README.md), [CONTRIBUTING.md](CONTRIBUTING.md), and the decision records in [docs/decisions/](docs/decisions/); this file is the short version for agents.

## What this project is

Wychhollow is a personal cloud: one AWS Graviton host named `wych` that keeps mail, photos, git, DNS, and a few smaller services, most of them reachable only over WireGuard.
An AWS CDK app (`cdk/`) defines the AWS resources, a NixOS flake (`flake.nix`, `nix/`) defines the host, and a Rust binary (`agent/`, also named `wych`) runs on the host for secrets, the weekly digest, and the login banner.

**Current status: partly built, not yet deployed.**
The CDK app, the `wych` binary, and the NixOS flake are in this repository; [docs/tasks.md](docs/tasks.md) tracks what remains before the first deploy.
Update this section as soon as that stops being true.

## Read before you change anything

| If you are changing... | Read first |
| :--- | :--- |
| Anything | The index in [docs/decisions/](docs/decisions/README.md) |
| A design choice | The relevant record in [docs/decisions/](docs/decisions/README.md) |
| CDK constructs, IAM policies, NixOS modules, the `nftables` ruleset, the deploy pipeline, or the scripts | [docs/design.md](docs/design.md) |
| Behavior covered by an `FR-*` or `NFR-*` requirement | [docs/requirements.md](docs/requirements.md) |
| Which work comes next | [docs/tasks.md](docs/tasks.md) |
| How the host is operated or recovered | [docs/runbooks/](docs/runbooks/) |
| Any user-facing text, host surface, command output, or wording a model reads | The [Theme rules](#theme-rules) below and [.assets/BRAND.md](.assets/BRAND.md) |

Add a row whenever a decision record governs a specific area of the code.

## Document hierarchy

Documents are layered; derived documents must never contradict their sources ([ADR-0022](docs/decisions/0022-record-decisions.md)).

1. `docs/decisions/NNNN-*.md`: design decisions. **Never edit an accepted decision's substance.** Write a new record that supersedes it, and mark the old one `Superseded by ADR-NNNN`. A dated `## Outcome` section may record a measurement the decision anticipated.
2. `docs/design.md`: normative for implementation (exact CDK constructs, IAM policies, NixOS modules, the `nftables` ruleset, the deploy pipeline, and the operational scripts).
3. `docs/requirements.md`: normative for acceptance criteria (functional `FR-*` and non-functional, security, and privacy `NFR-*` requirements, and their traceability).
4. `docs/tasks.md`: the phased execution order.
5. `OVERVIEW.md`: high-level narrative. Don't copy low-level paths, config keys, or package versions into it.
6. Everything else: the other documents and the code.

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
Where the theme may and may not appear is set once for every room, in the [Theme rules](https://github.com/vixygrey/vixygrey/blob/main/.assets/BRAND.md#theme-rules) of the estate's master guide.
Follow them, and change them in the master guide, never with a copy here.

Wychhollow adopts one stricter rule of its own, set in [ADR-0023](docs/decisions/0023-stricter-theme-rule.md):

- Folklore appears only in artwork, headings, and introductions. Instructions, runbooks, alerts, notifications, error pages, logs, command output, machine-readable output, and closing lines stay literal.

Regenerate `.assets/wychhollow-masthead.png` and `.assets/wychhollow-social-preview.png` from their SVG sources whenever the artwork changes, as [.assets/BRAND.md](.assets/BRAND.md) describes.

## Do it right the first time

Quality is not traded for speed or effort in this repository.
The correct solution is the only acceptable solution, however much work it takes.

- **No hacks, workarounds, or shortcuts.** Fix the root cause, not the symptom.
- **No deferred correctness.** Do not leave `TODO`, `FIXME`, or "temporary" code that papers over a known problem. If something is out of scope, it gets its own issue, and the current change stays correct without it.
- **Never silence a signal.** Do not disable, skip, or weaken tests, lints, CI checks, or compiler warnings to get a change through. A suppressed lint needs a comment explaining why the lint is wrong in that exact place.
- **Never swallow errors.** No ignored results, empty catch-alls, or fallbacks that hide a failure.
- **No special cases to pass a test.** Tests verify behavior; code never detects or bends around them.
- **Fix the design when the design is wrong.** If the right solution conflicts with a decision record, stop, write a new record first, then implement.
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

- **No secrets or keys, and no secrets in `/nix/store`.** Never commit private keys, WireGuard keys, restic passwords, tokens, SMTP credentials, or SSM parameter values. Never commit encrypted secret blobs (`sops-nix` or `agenix`) either. Server secrets live in AWS SSM Parameter Store (`/wychhollow/secrets/*` `SecureString`, isolated from the CI-writable `/wychhollow/deploy/*`) and are written at runtime to tmpfs `/run/secrets` (`0400`) by `selfhost-secrets.service` (`NFR-SEC-008`). Never pass a secret value into a Nix module option that is written to the world-readable `/nix/store`.
- **No environment-identifying data.** Never commit real domain names, AWS account IDs, Elastic IP addresses, Route 53 hosted zone IDs, private AMI IDs, personal email addresses, or client device identifiers.
- **Placeholder values only.** Tracked templates and examples (`cdk/config.example.json`, `nix/**`, `clients/**/*.example`, docs, and tests) use placeholders such as `example.com`, `123456789012`, `Z00000000000000000000`, `ami-0123456789abcdef0`, `vc-000000`, and `admin@example.com`.
- **Real configuration stays ignored.** `cdk/config.json`, `cdk/config.staging.json`, `cdk.context.json`, the local `.secrets/` directories (including `.secrets/clients/`), and `cdk.out/` stay in `.gitignore`; check that before staging or committing.
- **Install the hooks once.** Run `pre-commit install --hook-type pre-commit --hook-type pre-push` (in a clone that used the old `.githooks/`, run `git config --unset core.hooksPath` first). The hooks run the privacy check and gitleaks on the staged files before each git commit, and on every commit being pushed before each push; jj never runs git hooks, so push with `jj push`, never plain `jj git push`: it runs the same push-time checks. CI runs gitleaks, the privacy check, and the other checks below on every pull request.

## Naming

- **Project:** `wychhollow`: stacks `WychHollowStack`, `WychHollowReplicaStack`, and `WychHollowHealthStack`; IAM role `EC2-WychHollow-Role`; SSM prefixes `/wychhollow/secrets/*` and `/wychhollow/deploy/*`; CloudWatch namespace `WychHollow`.
- **Host:** `wych`: `networking.hostName = "wych"`, `nftables` table `inet wych`, CloudWatch alarms `wych-*`, ntfy titles, WireGuard peer comments, and the Rust host binary `wych`.
- **S3 buckets:** named from the non-identifying `bucketPrefix` in `cdk/config.json` (`vc-000000` in examples), never from the domain name, which would expose it and break TLS for dotted bucket names.

## Runtime conventions

- **Host OS ([ADR-0020](docs/decisions/0020-nixos-host.md), [ADR-0021](docs/decisions/0021-services-vpn-only-and-theme.md)):** the host runs NixOS, defined by `flake.nix` and `flake.lock` and pinned to the stable `nixos-26.11` branch. CI builds and signs each closure, pushes it to `${bucketPrefix}-nix-cache`, and activates it through the SSM document `Selfhost-Switch`; the host never builds its own configuration.
- **Services:** all 9 host services run as native NixOS modules under systemd sandboxing, each scoring at most 4.0 in `systemd-analyze security` (`NFR-SEC-007`), with no OCI containers.
- **Theme on the host:** every themed surface takes its colors from `theme/palette.json` in the pinned `github:vixygrey/vixygrey-linux-setup` flake input; `nix/` contains no hard-coded hex colors.
- **Updates:** `system.autoUpgrade` stays disabled. `nixpkgs` follows the current stable branch through `flake.lock`, and a single package moves ahead only through a documented overlay in `nix/pkgs/`. Nix inputs update through the weekly `flake.lock` pull request from `flake-update.yml` (or an immediate one for an advisory). Dependabot opens pull requests for the CDK packages, the `agent/` crates, the Rust toolchain, and the workflows' actions ([ADR-0025](docs/decisions/0025-dependabot-replaces-renovate.md)).

## Version control

Use [Jujutsu](https://jj-vcs.github.io/jj/) (`jj`) by default, and fall back to `git` only for what jj can't do.
The repository is colocated: `.jj/` and `.git/` sit side by side, so GitHub and every git tool see an ordinary git repository, and jj picks up anything done with `git` on its next command.
To colocate an existing clone, run `jj git init --colocate` in it once; it changes nothing on GitHub.
The rules below hold whichever tool makes the commit.

### Commands

| Step | jj (default) | git (fallback) |
| :--- | :--- | :--- |
| Start work from the latest `main` | `jj git fetch`, then `jj new main@origin` | `git fetch`, then `git switch -c <branch> origin/main` |
| Write the commit message | `jj describe -m "<message>"` | `git commit -m "<message>"` |
| Start the next commit | `jj new` | Stage and commit again |
| Name the branch | `jj bookmark create <branch> -r <commit>` | Named when created, above |
| Stay current with `main` | `jj git fetch`, then `jj rebase -o main@origin` | `git fetch`, then `git rebase origin/main` |
| Fold a fix into an earlier commit | `jj absorb`, or `jj squash --into <commit>` | `git commit --fixup <commit>`, then `git rebase --autosquash origin/main` |
| Push the branch | `jj push --bookmark <branch>` | `git push -u origin <branch>` |
| Find the commit that broke something | `jj bisect run --range <good>..<bad> -- <test command>` | `git bisect run <test command>` |

jj doesn't read git's configuration, so it needs your identity and signing key in its own (`jj config edit --user`):

```toml
[user]
name = "Your Name"
email = "you@example.com"  # the email GitHub verifies your signatures against

[signing]
behavior = "drop"  # don't sign while working: jj rewrites commits on almost every command
backend = "ssh"    # or "gpg"
key = "/path/to/your-signing-key.pub"

[revsets]
git-sign-on-push = "~signed() & mine()"

[working-copy]
eol-conversion = "input"  # store text with LF line endings, as .gitattributes asks git to
```

With this, `jj git push` signs every unsigned commit of yours before it leaves the machine, so every commit that reaches GitHub is signed.
Commits made with git are signed by git's own settings, as before.
To check signatures locally, set `signing.backends.ssh.allowed-signers` to the same allowed-signers file as git's `gpg.ssh.allowedSignersFile`.
Push with `jj push`, never plain `jj git push`.
`jj push` is the estate's alias: it runs this repository's pre-push hooks from `.pre-commit-config.yaml`, which run the privacy check and gitleaks on every commit being pushed, and then runs `jj git push` with the same arguments.
Hallow's jj configuration provides it; on a machine Hallow doesn't manage, copy it from Hallow's `dotfiles/.config/jj/conf.d/estate.toml`.
With git, install the hooks once, as "Public repository privacy" above says.
`eol-conversion` applies only to files jj reads after it is set, so set it before creating or cloning a repository.

### Trunk-based development

- `main` is the trunk. It is always releasable and deployable: it builds, every check passes, and the docs are consistent.
- All work happens on short-lived branches (bookmarks, in jj) cut from the latest `main`, merged back within a day or two.
- Name branches `<type>/<issue-number>-<short-slug>`, for example `feat/12-config-loader` or `docs/15-install-guide`.
- Rebase on `main` to stay current; never merge `main` into a branch.
- Every change lands through a pull request, without squashing, so each atomic commit reaches `main` intact.
  The `Land` workflow lands it, never GitHub's merge button, as [Pull requests](#pull-requests) describes.
- Every commit is signed with a key on its author's GitHub account, whichever tool makes it.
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

CI checks every commit subject and the pull request title against these types.

### Pull requests

- **Title:** a Conventional Commit summary.
- **Body:** `Closes #N`; what changed and why; the decision records affected; how it was verified (tests, lint, manual checks); any follow-up issues opened; and a statement that no secrets or environment-identifying values are included. The pull request template has a heading for each.
- **Size:** small enough to review in one sitting.
- **Land** with the `Land` workflow, which pushes the pull request's head commit to `main` as a fast-forward, so the commits keep their hashes and their authors' signatures:
  1. Rebase the branch on the current `main`, and wait for every required check to pass on its head commit.
  2. Start `Land` from `main`, in the Actions tab or with `gh workflow run land.yml --ref main -f pull-request=<number>`.
  3. Its `check` job runs `quickening land-check <number>`, which refuses the pull request, saying what to do next, unless every rule on `main` holds for it.
  4. The maintainer approves the `push` job, which pushes the checked commit with the `land` environment's deploy key.
     GitHub marks the pull request merged and closes its issue.
- **Why a workflow.** GitHub's "Rebase and merge" rewrites each commit and can't sign the result, and "Squash and merge" signs with GitHub's key and lands one commit in place of the atomic ones.
  A fast-forward push needs a bypass, and only the deploy key holds one, because a bypass held by an account goes with every credential that acts as it.
- **The cost.** `land-check` stands in for every rule the deploy key bypasses, so it refuses any rule or setting it can't verify, and a new rule on `main` blocks landing until `land-check` verifies it.
  Anyone who can approve the `push` job, or add a deploy key, can still put a commit on `main`; both stay with the maintainer.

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
```

Run these before every pull request.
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
- `strict` stays on in `cdk/tsconfig.json`. Never loosen a compiler option to get a change through. [ADR-0024](docs/decisions/0024-cdk-typescript-strictness.md) records the two shared options the app cannot take yet and why.
- `typescript` and `@types/node` are pinned to exact versions, and Dependabot keeps them current. TypeScript stays on 6.x until `ts-jest` accepts TypeScript 7: today it accepts `>=4.3 <7`, so a Dependabot update to 7 fails `pnpm test` and should be closed.
- No `any`. Use `unknown` and narrow it.
- Every error carries what happened, why, and what to do next. Never leave a promise rejection unhandled.
- Commit `cdk/pnpm-lock.yaml`, and install with `pnpm install --frozen-lockfile` in automation. Dependency overrides and build-script approvals live in `cdk/pnpm-workspace.yaml`, each with a comment saying why.

## When you're unsure

- If a request conflicts with an accepted decision, stop and say so instead of quietly diverging.
- If a feature might fall outside the project's scope, ask before building it.
- Prefer a smaller, complete change over a larger, partial one, but never a smaller incorrect one.
