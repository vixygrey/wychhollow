---
area: backup
paths: [nix/hosts/server/backup.nix, docs/runbooks/]
anchored: false
---

# Backup

Requirements for backup and restore, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Losing the instance costs at most a day of host data and two hours, and two independent tools can read every backup.

## Requirements

- **BACKUP-1:** The backup timer MUST start the backup at 03:15 UTC every night, catching up a missed run, and the backup MUST hold a shutdown inhibitor lock and never initialize the repository itself.
  Check: review of `nix/hosts/server/backup.nix`.
- **BACKUP-2:** The backup MUST first dump each database consistently while it runs: SQLite for `soft-serve` and ntfy, `pg_dumpall` for PostgreSQL, and a RocksDB checkpoint for Stalwart.
  Check: from a backup taken while the services run, each restored dump loads: `PRAGMA integrity_check` returns `ok` for both SQLite dumps, `psql` loads the `pg_dumpall` output without errors, and Stalwart opens the restored checkpoint.
- **BACKUP-3:** `rustic` MUST back up `/srv`, without live database files, to the backup bucket with the instance profile's credentials.
  Check: `restic snapshots` lists the snapshot `rustic` wrote.
- **BACKUP-4:** The backup retention MUST keep 7 daily, 4 weekly, and 6 monthly snapshots.
  Check: review of the `rustic forget --prune` call.
- **BACKUP-5:** `restic` MUST check a 5% sample of the repository's data weekly, and a failure in either tool MUST raise a high-priority alert.
  Check: `restic check --read-data-subset=5%` passes, and a simulated failure partway through a backup leaves Stalwart running and sends a high-priority alert.
- **BACKUP-6:** When a backup run ends, in success or failure, the backup MUST publish `WychHollow/BackupSuccess` and post its result to ntfy `alerts`, at low priority on success and high on failure.
  Check: a manual run exits 0, publishes the metric, and posts the alert.
- **BACKUP-7:** The restore process MUST recover data on the instance to within 24 hours, data in S3 to any version from the last 30 days, and the whole host within 2 hours.
  Check: restore drills with `rustic` and with `restic` each finish within 2 hours.
- **BACKUP-8:** When the host is restored onto a new instance, the clients MUST need no change.
  Check: after a drill, WireGuard peers, Git remotes, mail clients, and Ente apps reconnect unchanged.
- **BACKUP-9:** The full restore drill MUST pass before go-live, and MUST repeat each quarter, alternating `rustic` and `restic`.
  Check: the drill record, following `docs/runbooks/restore.md`.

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
