---
status: partly-built
decisions: [bedrock, file-storage, nixos-host, rust-components]
specs: []
---

# 5. Backup, Recovery, Scripts, and Governance Operations

## 5.1 Nightly Backup Pipeline (`nix/hosts/server/backup.nix`, `rustic` + `restic`, [rust-components](../decisions/rust-components.md) C1, [nixos-host](../decisions/nixos-host.md))

Declared directly as NixOS `systemd.services.backup` and `systemd.timers.backup` (`OnCalendar = "*-*-* 03:15:00 UTC"`, `Persistent = true`). Invoked inside `systemd-inhibit --what=shutdown --who=wychhollow-backup --why="Nightly S3 backup in progress"`, so a scheduled `05:30 UTC` kernel-diff reboot waits for pruning to finish (BACKUP-10, HOST-11).

How the job runs:

- Each dump is flushed to disk (`sync`) before `rustic` reads it.
- Uses `set -Eeuo pipefail` with an `EXIT` trap that delivers failure alerts to loopback ntfy (`http://127.0.0.1:2586/alerts`, BACKUP-6) and cleans up.
- Leaves repository `init` to a one-time runbook step (BACKUP-11).
- Dumps live SQLite databases (`sqlite3 .backup` for `soft-serve` and `ntfy`, written atomically as `/srv/_dumps/{soft-serve,ntfy-user}.sqlite` so the live-database `!**/*.db` exclusion globs don't match them; after `rustic backup` the job runs `rustic ls latest` and fails unless every dump it produced is in the new snapshot, BACKUP-15) and shared PostgreSQL (`pg_dumpall | zstd` covering Ente, Miniflux, and Atuin), as BACKUP-2 lists.
- Runs Nix-packaged **`rustic`** with `/etc/rustic/wychhollow.toml` (referencing tmpfs `/run/secrets/restic-password`, mode `0400`) backing up `/srv` (including `/srv/soft-serve` bare repos and `/srv/_dumps`, excluding live DB files) to `${bucketPrefix}-ec2-backups` via OpenDAL S3 IMDSv2 (verified on 2026-12-11 against `rustic` 0.12.0; the evidence is in [ADR-0018's last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0018-rust-tooling.md#outcome)). Host OS/service configs come from the Git flake and do not need backing up.
- Retains Nix-packaged **`restic`** as an independent second implementation running weekly `restic check --read-data-subset=5%` (Sundays).
- Publishes `WychHollow/BackupSuccess = 1` to CloudWatch and delivers low-priority success (🍄 `mushroom`) / high-priority failure (🦇 `bat`) alerts to loopback ntfy.

### Stalwart checkpoint

> **Target design, not built:** #86.

Before `rustic` runs, the job writes Stalwart 1.x's online RocksDB checkpoint into `/srv/_dumps/stalwart`, with no mail downtime (BACKUP-2).

## 5.2 Health and Maintenance Systemd Units (`nix/hosts/server/`)

- **`backup.{service,timer}`:** Nightly `rustic` backup + weekly `restic check` (`03:15 UTC`, `Persistent=true`, `systemd-inhibit`, `OnFailure=notify-ntfy@%n.service`).
- **`wych-digest.{service,timer}`:** Weekly (Sunday evening owner time in UTC); runs `wych digest` posting Markdown health/cost/cert/backup/flake summary to loopback ntfy topic `digest` (🍄 `mushroom`).
- **`notify-ntfy@.service`:** Triggered by `OnFailure=notify-ntfy@%n.service`; posts high-priority alert (🦇 `bat`) to `http://127.0.0.1:2586/alerts` using `/run/secrets/ntfy-server-token`.
- **`nix-gc.timer`:** Weekly (`nix.gc`, `--delete-older-than 30d`) + store optimisation to keep the 30 GB root volume clean.
- **Kernel-diff reboot:** Triggered by `Selfhost-Switch` only when `/run/booted-system/kernel` != `/run/current-system/kernel`, scheduled for `05:30 UTC` post-backup window.

### Disk and certificate checks

> **Target design, not built:** #19.

- **`disk-check.{service,timer}`:** Every 6 hours; alerts ntfy and publishes `WychHollow/DiskUsagePercent` if `/` or `/srv` exceeds `75%` (OPS-8).
- **`cert-check.{service,timer}`:** Daily; checks wildcard `*.<domain>` and Stalwart `mail.<domain>` (`127.0.0.1:993`) certificate expiry (`< 14 days` alerts ntfy, OPS-8; exact days-to-expiry feed `wych digest`).

## 5.3 Operator Scripts (`scripts/`)

1. **`scripts/gen-wireguard.sh`:** Generates server + peer WireGuard keypairs once into `.secrets/wireguard/` and writes all rendered private-key-bearing client profiles strictly into `.secrets/clients/` with `wych` peer comments.
2. **`scripts/seed-secrets.sh`:**
   - Seeds `/wychhollow/*` `SecureString` parameters (`--no-overwrite` default; `--force` to rotate), including `soft-serve` admin key, `ntfy` hashes/tokens, Miniflux admin credentials, and Ente/Stalwart secrets.
   - Automates AWS SES SigV4 SMTP password derivation for `ses-smtp-relay` and uploads `ses_smtp_user` + `ses_smtp_password` directly to SSM.
   - Keeps the `rustic`/`restic` repository password off stdout and scrollback (SECRETS-2), piping it to the secret manager CLI or `0600 .secrets/escrow-once.txt`.
3. **`scripts/check-privacy.sh`, run by `.pre-commit-config.yaml` on staged files before a commit and on every commit being pushed:** Blocks commits containing non-placeholder AWS account IDs (anything other than `123456789012`), non-placeholder hosted zone IDs, real AMI IDs, private key blocks, or unapproved real domains.

### `scripts/verify.sh`

> **Target design, not built:** #22.

`scripts/verify.sh` automates public DNS (`1.1.1.1`: `mail.`/`ntfy.` -> EIP, `NXDOMAIN` for `git.`/`rss.`/`photos-api.`/`atuin.`) & split-horizon DNS (`10.8.0.1`: all hostnames -> `10.8.0.1`), external `nmap` 6-port verification (confirming TCP `22` and `80` are filtered), off-VPN (`404`, incl. spoofed `X-Forwarded-For`) vs on-VPN (`200`) checks, `systemd-analyze security` (`<= 4.0`), wildcard & Stalwart TLS validity, Chrony sync, `rustic`/`restic` cross-check, Route 53 health check status, and CloudWatch `wych-*` alarms.

## 5.4 Staging Environment and IAM Identity Center Governance

- **Pre-Production Testing:** `cdk/config.staging.json` (gitignored) allows deploying `WychHollowStack` and `WychHollowReplicaStack` to a separate staging account or subdomain to test CDK changes, custom AMIs, and `Selfhost-Switch` before production rollout, then tearing down staging.
- **IAM Identity Center (`BedrockInvoke`, `DriveSync`, `ArchiveWrite`):** When `ssoInstanceArn` is provided in config, `SsoDeviceAccessConstruct` synthesizes `sso.CfnPermissionSet` resources for `BedrockInvoke` ([bedrock](../decisions/bedrock.md)), `DriveSync`, and `ArchiveWrite` ([file-storage](../decisions/file-storage.md)). When Identity Center lives in a separate management account, `clients/desktop/{bedrock,drive-sync,archive-write}-permission-set.json` provide the exact auditable inline policies for deployment there.
