---
area: operations
paths: [agent/, cdk/lib/, nix/hosts/server/, .github/workflows/flake-update.yml]
anchored: false
---

# Operations

Requirements for monitoring, alerts, updates, and cost, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The owner hears about a failure within minutes, sees the host's health and cost each week, and can't be surprised by a bill.

## Requirements

- **OPS-1:** The host tools MUST be one Rust binary, `wych`, built and packaged by Nix for `aarch64-linux`, with rustls and no OpenSSL.
  Check: `cargo test`, `cargo clippy -- -D warnings`, `cargo deny check` (which refuses `openssl`, `openssl-sys`, and `native-tls`), and `cargo audit` pass in CI, and `nix build .#wych` builds it.
- **OPS-2:** The digest timer MUST run `wych digest` every Sunday at 23:00 UTC.
  Check: `systemctl list-timers` shows the next run.
- **OPS-3:** `wych motd` MUST show, at each SSH login, each service's state, the last backup's age, disk use, and the running generation.
  Check: log in over `10.8.0.1:2222`.
- **OPS-4:** `WychHollowHealthStack` MUST check `mail.` over HTTPS at `/healthz/live`, `mail.` on TCP 25, and `ntfy.` at `/v1/health`, each with an alarm that emails the owner.
  Check: a CDK assertion test, and all three report healthy on staging.
- **OPS-5:** The CloudWatch alarms named `wych-*` MUST watch the system status check with EC2 recovery, the instance status check, surplus CPU credits charged, and a backup heartbeat missing for 26 hours.
  Check: all alarms are OK after the first deploy and backup.
- **OPS-6:** The Data Lifecycle Manager policy MUST snapshot the `/srv` volume daily at 04:00 UTC and keep 7 snapshots.
  Check: a CDK assertion test.
- **OPS-7:** When a host unit fails, the unit MUST post to ntfy `alerts`.
  Check: failing a monitored unit sends an alert.
- **OPS-8:** The host timers MUST alert when `/` or `/srv` is over 75% full or a certificate expires within 14 days.
  Check: review of the timers in `nix/hosts/server/`.
- **OPS-9:** The flake update workflow (`flake-update.yml`) MUST run weekly and open a pull request that updates `flake.lock`.
  Check: the scheduled workflow in `.github/workflows/`.
- **OPS-10:** The AWS Budgets MUST alert the owner on monthly cost at 80% actual and 100% forecast, on internet egress at 70 and 90 GB, and on Marketplace and Bedrock cost at 50%, 80%, and 100%.
  Check: a CDK assertion test on the synthesized budgets.
- **OPS-11:** The AWS AI cost budget across all Bedrock models MUST be active before desktop Bedrock use begins.
  Check: the deploy runbook's check.
- **OPS-12:** The host MUST sync its clock with chrony to the Amazon Time Sync Service at `169.254.169.123`.
  Check: `chronyc tracking` reports it synchronized there, with an offset under 5 ms.
- **OPS-13:** When `wych digest` runs, the command MUST post to ntfy `digest` the last backup result and the last BACKUP-5 check result, disk use, certificate expiry, alarm states, month-to-date cost and forecast, bucket sizes, the running generation, and whether a lock update is open.
  Check: a manual run delivers a complete report.

## Non-goals

- Job runners on the host.
- Public monitoring of VPN-only services; they alert through ntfy.

## Related decisions

- [Rust components](../decisions/rust-components.md)
- [Services](../decisions/services.md)
- [Instance](../decisions/instance.md)
- [NixOS host](../decisions/nixos-host.md)
- [Bedrock](../decisions/bedrock.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: OPS-2, OPS-5, OPS-6, OPS-7, OPS-8, OPS-9, OPS-10, and OPS-11 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/operations.md).
- 2026-12-24: OPS-2 splits off OPS-13, and names the timer's schedule, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/operations.md).
