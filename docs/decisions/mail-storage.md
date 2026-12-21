---
status: accepted
date: 2026-12-10
area: services
scope: repo
---

# Mail storage

Stalwart keeps message bodies in an S3 bucket from day one, and only its index in RocksDB on `/srv`, over keeping everything on the volume.
Mail grows without resizing the volume, and bodies get S3's durability and versioning.
The cost is a bucket and an S3 permission on the instance role.

## Decision

- `<bucket-prefix>-mail-blobs` is private, SSE-S3 and versioned; noncurrent versions expire after 30 days, and incomplete uploads are aborted after 7.
- The instance role reads and writes it, under the same explicit deny on version purge as every bucket. If Stalwart can't use the instance profile, a scoped IAM user `stalwart-s3` takes its place, with its key in SSM.
- The RocksDB index is backed up nightly through Stalwart's export.

## Options considered

- **S3 blob store from day one (chosen):** no migration later, and the volume stays small.
- **Everything in RocksDB on `/srv`:** simpler, but the volume fills and needs resizing.

## Consequences

- Restoring mail needs both the bucket and the index backup.

## History

- 2026-12-10: decided as ADR-0009 (D9); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0009-stalwart-s3-blob-store.md).
- 2026-12-19: moved from ADR-0009 to this topic file (#149).
- 2026-12-21: the bucket is named from the bucket prefix, not the domain, as every bucket is (#157); the decision is unchanged; [the last text](https://github.com/vixygrey/wychhollow/blob/7dbff964ac0e423028c17e35a8744f1377ff1307/docs/decisions/mail-storage.md).
