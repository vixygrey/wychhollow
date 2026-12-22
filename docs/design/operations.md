---
status: partly-built
decisions: [bedrock, file-storage, nixos-host, rust-components]
areas: []
---

# 5. Backup, Recovery, Scripts, and Governance Operations

## 5.1 Nightly Backup Pipeline (`nix/hosts/server/backup.nix`, `rustic` + `restic`, [rust-components](../decisions/rust-components.md) C1, [nixos-host](../decisions/nixos-host.md))

Declared directly as NixOS `systemd.services.backup` and `systemd.timers.backup` (`OnCalendar = "*-*-* 03:15:00 UTC"`, `Persistent = true`). Invoked inside `systemd-inhibit --what=shutdown --who=wychhollow-backup --why="Nightly S3 backup in progress"` so a scheduled `05:30 UTC` kernel-diff reboot can never interrupt pruning.

Key reliability guarantees:

- Each dump is flushed to disk (`sync`) before `rustic` reads it.
- Uses `set -Eeuo pipefail` with an `EXIT` trap that delivers failure alerts to loopback ntfy (`http://127.0.0.1:2586/alerts`) and guarantees cleanup.
- Never auto-runs repository `init` (one-time runbook step).
- Dumps live SQLite databases (`sqlite3 .backup` for `soft-serve` and `ntfy`, written atomically as `/srv/_dumps/{soft-serve,ntfy-user}.sqlite` so the live-database `!**/*.db` exclusion globs never match them; after `rustic backup` the job runs `rustic ls latest` and fails unless every dump it produced is in the new snapshot), shared PostgreSQL (`pg_dumpall | zstd` covering Ente, Miniflux, and Atuin), and Stalwart 1.x online RocksDB checkpoint backup into `/srv/_dumps` with zero mail downtime.
- Runs Nix-packaged **`rustic`** with `/etc/rustic/wychhollow.toml` (referencing tmpfs `/run/secrets/restic-password`, mode `0400`) backing up `/srv` (including `/srv/soft-serve` bare repos and `/srv/_dumps`, excluding live DB files) to `${bucketPrefix}-ec2-backups` via OpenDAL S3 IMDSv2 (verified on 2026-12-11 against `rustic` 0.12.0; the evidence is in [ADR-0018's last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0018-rust-tooling.md#outcome)). Host OS/service configs come from the Git flake and do not need backing up.
- Retains Nix-packaged **`restic`** as an independent second implementation running weekly `restic check --read-data-subset=5%` (Sundays).
- Publishes `WychHollow/BackupSuccess = 1` to CloudWatch and delivers low-priority success (🍄 `mushroom`) / high-priority failure (🦇 `bat`) alerts to loopback ntfy.

## 5.2 Health and Maintenance Systemd Units (`nix/hosts/server/`)

- **`backup.{service,timer}`:** Nightly `rustic` backup + weekly `restic check` (`03:15 UTC`, `Persistent=true`, `systemd-inhibit`, `OnFailure=notify-ntfy@%n.service`).
- **`wych-digest.{service,timer}`:** Weekly (Sunday evening owner time in UTC); runs `wych digest` posting Markdown health/cost/cert/backup/flake summary to loopback ntfy topic `digest` (🍄 `mushroom`).
- **`notify-ntfy@.service`:** Triggered by `OnFailure=notify-ntfy@%n.service`; posts high-priority alert (🦇 `bat`) to `http://127.0.0.1:2586/alerts` using `/run/secrets/ntfy-server-token`.
- **`disk-check.{service,timer}`:** Every 6 hours; alerts ntfy and publishes `WychHollow/DiskUsagePercent` if `/` or `/srv` exceeds `75%`.
- **`cert-check.{service,timer}`:** Daily; checks wildcard `*.<domain>` and Stalwart `mail.<domain>` (`127.0.0.1:993`) certificate expiry (`< 14 days` alerts ntfy; exact days-to-expiry feed `wych digest`).
- **`nix-gc.timer`:** Weekly (`nix.gc`, `--delete-older-than 30d`) + store optimisation to keep the 30 GB root volume clean.
- **Kernel-diff reboot:** Triggered by `Selfhost-Switch` only when `/run/booted-system/kernel` != `/run/current-system/kernel`, scheduled for `05:30 UTC` post-backup window.

## 5.3 Operator Scripts (`scripts/`)

1. **`scripts/gen-wireguard.sh`:** Generates server + peer WireGuard keypairs once into `.secrets/wireguard/` and writes all rendered private-key-bearing client profiles strictly into `.secrets/clients/` with `wych` peer comments.
2. **`scripts/seed-secrets.sh`:**
   - Seeds `/wychhollow/*` `SecureString` parameters (`--no-overwrite` default; `--force` to rotate), including `soft-serve` admin key, `ntfy` hashes/tokens, Miniflux admin credentials, and Ente/Stalwart secrets.
   - Automates AWS SES SigV4 SMTP password derivation for `ses-smtp-relay` and uploads `ses_smtp_user` + `ses_smtp_password` directly to SSM.
   - Never prints the `rustic`/`restic` repository password to stdout/scrollback (pipes to secret manager CLI or `0600 .secrets/escrow-once.txt`).
3. **`scripts/verify.sh`:** Automates public DNS (`1.1.1.1`: `mail.`/`ntfy.` -> EIP, `NXDOMAIN` for `git.`/`rss.`/`photos-api.`/`atuin.`) & split-horizon DNS (`10.8.0.1`: all hostnames -> `10.8.0.1`), external `nmap` 6-port verification (confirming TCP `22` and `80` are filtered), off-VPN (`404`, incl. spoofed `X-Forwarded-For`) vs on-VPN (`200`) checks, `systemd-analyze security` (`<= 4.0`), wildcard & Stalwart TLS validity, Chrony sync, `rustic`/`restic` cross-check, Route 53 health check status, and CloudWatch `wych-*` alarms.
4. **`scripts/check-privacy.sh`, run by `.pre-commit-config.yaml` on staged files before a commit and on every commit being pushed:** Blocks commits containing non-placeholder AWS account IDs (anything other than `123456789012`), non-placeholder hosted zone IDs, real AMI IDs, private key blocks, or unapproved real domains.

## 5.4 Staging Environment and IAM Identity Center Governance

- **Pre-Production Testing:** `cdk/config.staging.json` (gitignored) allows deploying `WychHollowStack` and `WychHollowReplicaStack` to a separate staging account or subdomain to test CDK changes, custom AMIs, and `Selfhost-Switch` before production rollout, then tearing down staging.
- **IAM Identity Center (`BedrockInvoke`, `DriveSync`, `ArchiveWrite`):** When `ssoInstanceArn` is provided in config, `SsoDeviceAccessConstruct` synthesizes `sso.CfnPermissionSet` resources for `BedrockInvoke` ([bedrock](../decisions/bedrock.md)), `DriveSync`, and `ArchiveWrite` ([file-storage](../decisions/file-storage.md)). When Identity Center lives in a separate management account, `clients/desktop/{bedrock,drive-sync,archive-write}-permission-set.json` provide the exact auditable inline policies for deployment there.
