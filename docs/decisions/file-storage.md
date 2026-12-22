---
status: accepted
area: storage
scope: repo
---

# File storage

Devices sync files with `rclone crypt` directly to S3, encrypted on the device, and keep cold archives in an Object Lock bucket, over a file server on the host.
Neither the host nor AWS ever sees file contents.
The cost is `rclone` setup on each device, and a key escrow to keep.

## Decision

- SFTPGo and Syncthing are removed from the host, and the instance role has no access to the drive or archive buckets.
- `<prefix>-drive` holds synced documents and on-demand media; it replicates to us-east-2 ([region](region.md)).
- `<prefix>-archive` uses Object Lock in governance mode for 365 days, with objects stored as Deep Archive.
- Each device signs in through IAM Identity Center to a permission set scoped to those buckets. If that proves unworkable in Termux, a phone IAM user scoped to the drive alone is the fallback, its key rotated every 90 days; the phone never reaches the archive.
- The `rclone crypt` keys, the backup password and the Atuin key are escrowed offline.
- [design/services.md §4.11](../design/services.md#411-client-side-encrypted-file-storage-and-cold-archive-rclone-crypt-file-storage) holds the buckets, permissions and sync.

## Options considered

- **`rclone crypt` direct to S3 (chosen):** end-to-end encrypted, and nothing on the host.
- **SFTPGo and Syncthing on the host:** two services, and plaintext on the server.

## Consequences

- Losing the escrowed keys loses the files; the escrow runbook is the only recovery.

## History

- 2026-12-11: first recorded, from [ADR-0019](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0019-file-storage-rclone-s3.md), amended by ADR-0021 (#128).
- 2026-12-19: moved from ADR-0019 to this topic file (#149).
