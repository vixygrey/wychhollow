---
status: accepted
area: aws
scope: repo
---

# Region and replicas

Wychhollow runs in us-west-2, and the photo and drive buckets replicate to us-east-2 from day one, over a single region.
Photos and files, the data that can't be recreated, survive a regional loss.
The cost is a second stack and the replica storage.

## Decision

- The main stack, buckets and SES identity are in us-west-2; Route 53 health checks are in us-east-1, where their metrics publish.
- A replica stack in us-east-2 owns `ente-photos-replica` and `drive-replica`: versioned, SSE-S3, retained, noncurrent versions expiring after 90 days.
- Replication uses an S3 service role, with delete-marker replication off, so a delete on the primary never reaches the replica.
- Neither the instance role nor any device can reach a replica.
- Bedrock is called through cross-region inference profiles from us-west-2.
- [design/infrastructure.md §2.4](../design/infrastructure.md#24-storageconstruct-cdklibconstructsstoragets--wychhollowreplicastack-cdklibreplica-stackts) holds the buckets.

## Options considered

- **us-west-2 with us-east-2 replicas (chosen):** Graviton, Bedrock and SES all available, with a second region for what can't be recreated.
- **One region:** cheaper, but a regional loss takes the photos with it.

## Consequences

- The archive bucket isn't replicated: Deep Archive already spans zones, and its contents are cold copies.

## History

- 2026-12-10: first recorded, from [ADR-0010](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0010-region-us-west-2.md), as D10 (#128).
- 2026-12-10: decided as ADR-0012 (D12), with its 2026-12-11 outcome adding the drive replica; [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0012-photo-cross-region-replication.md).
- 2026-12-19: moved from ADR-0010 and ADR-0012 to this topic file (#149).
