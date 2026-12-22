---
area: storage
paths: [cdk/lib/]
anchored: false
---

# Storage

Requirements for the S3 buckets, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Each bucket holds one kind of data, can't be made public or read in plain HTTP, keeps old versions for a bounded time, and the photos and drive survive the loss of a region.

## Requirements

- **STORAGE-1:** The server-accessed buckets in `us-west-2` MUST be named from a `bucketPrefix` that has no dot and doesn't contain the domain; the server-accessed buckets are exactly `-ente-photos`, `-mail-blobs`, and `-ec2-backups`.
  Check: a CDK assertion test.
- **STORAGE-2:** The buckets MUST each block public access, use S3-managed encryption, refuse requests without TLS, keep versions, and be retained when its stack is deleted.
  Check: CDK assertion tests.
- **STORAGE-3:** The server-accessed buckets and the drive bucket MUST expire noncurrent versions after 30 days and abort incomplete multipart uploads after 7.
  Check: CDK assertion tests.
- **STORAGE-4:** The backup bucket MUST stay in S3 Standard, with no Glacier transition.
  Check: a CDK assertion test.
- **STORAGE-5:** The photo bucket MUST have no CORS origin for a web app; a single narrow rule MAY stay if the Ente desktop app's direct uploads need it.
  Check: a CDK assertion test, and the dated desktop upload result in design §4.12.
- **STORAGE-6:** The photo and drive buckets MUST replicate to retained replica buckets in `us-east-2`, which expire noncurrent versions after 90 days; delete markers MUST NOT replicate.
  Check: an uploaded object reaches its replica, and deleting it there leaves the replica's copy.
- **STORAGE-7:** The drive bucket MUST move current objects to Intelligent-Tiering on day 0 and have no CORS rule.
  Check: a CDK assertion test.
- **STORAGE-8:** The archive bucket MUST enable Object Lock at creation with a 365-day governance default retention, take uploads in Deep Archive, and expire noncurrent versions after 366 days.
  Check: a CDK assertion test.

## Non-goals

- Replicating the archive bucket; Deep Archive already spans zones.
- Browser access to any bucket.

## Related decisions

- [Mail storage](../decisions/mail-storage.md)
- [File storage](../decisions/file-storage.md)
- [Region](../decisions/region.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: STORAGE-1 and STORAGE-2 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/storage.md).
