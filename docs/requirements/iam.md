---
area: iam
paths: [cdk/lib/, clients/desktop/]
anchored: false
---

# IAM

Requirements for AWS permissions, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

Each identity can do only its own job: a compromised host can't destroy its backups or read the owner's files, and a lost device can be cut off on its own.

## Requirements

- **IAM-1:** The instance role MUST explicitly deny deleting object versions, changing versioning, lifecycle, or bucket policy, and deleting a bucket, on the three server-accessed buckets.
  Check: deleting an object version in the backup bucket from the instance fails with an explicit deny.
- **IAM-2:** The instance role MUST have read-only access to the binary cache bucket and none to the drive, archive, or replica buckets, or to Bedrock.
  Check: a CDK assertion test on the role's policy, and listing a replica from the instance fails with `AccessDenied`.
- **IAM-3:** The instance role MUST read SSM parameters only under `/wychhollow/secrets` and the one parameter `/wychhollow/deploy/system-path`, which CI writes.
  Check: `aws ssm get-parameters-by-path --path /wychhollow/secrets --recursive` succeeds from the instance and leaves out the deploy path.
- **IAM-4:** The deploy role CI assumes through GitHub OIDC MUST trust only the `main` branch of this repository.
  Check: a CDK assertion test on the role's trust policy.
- **IAM-5:** `DriveSync` MUST allow reading, writing, and deleting current objects in the drive bucket only, and explicitly deny deleting versions or changing the bucket.
  Check: a CDK assertion test.
- **IAM-6:** `ArchiveWrite` MUST allow listing, uploading, reading, and restoring in the archive bucket only, and explicitly deny every delete, retention change, and governance bypass.
  Check: a CDK assertion test, and a delete or overwrite of a locked object with these credentials fails.
- **IAM-7:** `BedrockInvoke` MUST allow only invoking and conversing with the configured inference profiles and their foundation models.
  Check: a CDK assertion test.
- **IAM-8:** The permission sets SHOULD be defined in CDK when `ssoInstanceArn` is set, and MUST be mirrored as policy documents under `clients/desktop/`.
  Check: review of `clients/desktop/` against the CDK policies.
- **IAM-9:** The phone SHOULD sign in through IAM Identity Center; if that can't work there, a dedicated IAM user limited to `DriveSync` MAY stand in, rotated every 90 days.
  Check: `docs/runbooks/lost-device.md` covers revoking both.

## Non-goals

- Long-lived access keys on the desktop.

## Related decisions

- [File storage](../decisions/file-storage.md)
- [Bedrock](../decisions/bedrock.md)
- [NixOS host](../decisions/nixos-host.md)

## History

- 2026-12-19: first recorded (#149).
