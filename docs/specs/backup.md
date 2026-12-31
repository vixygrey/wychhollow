---
spec: backup
paths: [nix/hosts/server/backup.nix, docs/runbooks/]
anchored: false
---

# Backup

Requirements for backup and restore, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

Losing the instance costs at most a day of host data and two hours, and two independent tools can read every backup.

## Requirements

- **BACKUP-1:** The backup timer MUST start the backup at 03:15 UTC every night, and start one run at the next boot if any scheduled run was missed.
  Check: review of `nix/hosts/server/backup.nix`.
- **BACKUP-2:** The backup MUST first dump each database consistently while it runs: SQLite for `soft-serve` and ntfy, `pg_dumpall` for PostgreSQL, and a RocksDB checkpoint for Stalwart.
  Check: from a backup taken while the services run, each restored dump loads: `PRAGMA integrity_check` returns `ok` for both SQLite dumps, `psql` loads the `pg_dumpall` output without errors, and Stalwart opens the restored checkpoint.
- **BACKUP-3:** `rustic` MUST back up `/srv`, without live database files, to the backup bucket with the instance profile's credentials.
  Check: `restic snapshots` lists the snapshot `rustic` wrote.
- **BACKUP-4:** The backup retention MUST keep 7 daily, 4 weekly, and 6 monthly snapshots.
  Check: review of the `rustic forget --prune` call.
- **BACKUP-5:** `restic` MUST check a 5% sample of the repository's data every Sunday at 04:00 UTC, and a failure in either tool MUST raise a high-priority alert.
  Check: `restic check --read-data-subset=5%` passes, and a simulated failure partway through a backup leaves Stalwart running and sends a high-priority alert.
- **BACKUP-6:** When a backup run ends, in success or failure, the backup MUST publish `WychHollow/BackupSuccess` and post its result to ntfy `alerts`, at low priority on success and high on failure.
  Check: a manual run exits 0, publishes the metric, and posts the alert.
- **BACKUP-7:** The restore process MUST recover `/srv` as it stood no more than 24 hours before the failure.
  Check: a drill's restored snapshot is at most 24 hours older than the simulated failure.
- **BACKUP-8:** When the host is restored onto a new instance, the devices MUST reconnect with no change to their configuration.
  Check: after a drill, the devices' WireGuard peers, Git remotes, mail clients, and Ente apps reconnect unchanged.
- **BACKUP-9:** The restore drill MUST pass before go-live.
  The restore drill runs `docs/runbooks/restore.md` end to end onto a new instance.
  Check: the drill record, following `docs/runbooks/restore.md`.
- **BACKUP-10:** While the backup runs, the backup MUST hold a `shutdown` inhibitor lock in block mode.
  Check: review of `nix/hosts/server/backup.nix`.
- **BACKUP-11:** The backup MUST NOT initialize the repository.
  Check: review of `nix/hosts/server/backup.nix`.
- **BACKUP-12:** The restore process MUST recover an object in the server-accessed or drive buckets to any version from the last 30 days, from its noncurrent versions (STORAGE-3).
  Check: a drill restores an object's version from 29 days before.
- **BACKUP-13:** The restore process MUST rebuild the whole host on a new instance within 2 hours, from the start of `docs/runbooks/restore.md` to `scripts/verify.sh` passing.
  Check: restore drills with `rustic` and with `restic` each finish within 2 hours.
- **BACKUP-14:** The restore drill MUST repeat in each calendar quarter after the one holding go-live, each time with the tool the previous drill didn't use, `rustic` or `restic`.
  Check: the drill record, following `docs/runbooks/restore.md`.
- **BACKUP-15:** If the snapshot a backup run writes lacks a file that run wrote to `/srv/_dumps`, the backup run MUST fail.
  Why: [rust-components](../decisions/rust-components.md).
  Check: demonstration: on staging, a run in which a dump file is deleted after the dump step and before `rustic backup` fails, and BACKUP-6 posts its failure.

## Non-goals

- Backing up what the flake rebuilds, such as the OS and service configuration.

## Related decisions

- [Rust components](../decisions/rust-components.md)
- [NixOS host](../decisions/nixos-host.md)
- [File storage](../decisions/file-storage.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: BACKUP-1, BACKUP-4, BACKUP-6, BACKUP-7, BACKUP-8, and BACKUP-9 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/backup.md).
- 2026-12-24: BACKUP-1 splits off BACKUP-10 and BACKUP-11, BACKUP-7 splits off BACKUP-12 and BACKUP-13, and BACKUP-9 splits off BACKUP-14; BACKUP-1, BACKUP-5, BACKUP-7 to BACKUP-9, and the new requirements name their schedules, scope, and timing, and BACKUP-8 names the devices, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/backup.md).
- 2026-12-31: BACKUP-15 added, because the design required the snapshot check and no requirement did (#170); [the old text](https://github.com/vixygrey/wychhollow/blob/3150478b7e5dc6465bbd0c444209a206e114cfac/docs/specs/backup.md).
