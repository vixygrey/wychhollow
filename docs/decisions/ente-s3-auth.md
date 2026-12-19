---
status: accepted
date: 2026-12-10
area: services
scope: repo
---

# Ente's access to S3

Ente's `museum` reaches its photo bucket with the instance role's credentials, and falls back to a scoped IAM user only if it refuses them, over a static key from the start.
No long-lived key exists unless one is needed.
The cost is a test before go-live, and a yearly rotation if the fallback is used.

## Decision

- `museum` runs with empty S3 credentials, using the AWS SDK's default chain and the instance profile through IMDSv2.
- If it refuses or misbehaves, IAM user `ente-s3` gets read and write on the `ente-photos` bucket only; its key lives in SSM and rotates yearly.
- The finding is recorded here when tested.

## Options considered

- **Instance role, scoped user as fallback (chosen):** no static key unless one is needed.
- **A scoped IAM user from the start:** known to work, but a long-lived key to keep and rotate.

## Consequences

- Until tested, the fallback may still be needed.

## History

- 2026-12-10: decided as ADR-0003 (D3); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0003-ente-s3-auth.md).
- 2026-12-19: moved from ADR-0003 to this topic file (#149).
