---
status: accepted
date: 2026-12-10
area: network
scope: repo
---

# Certificates

Every certificate comes from ACME DNS-01 on Route 53: a wildcard for the proxy, and Stalwart's own for `mail.`, over HTTP-01.
Port 80 stays closed, and Certificate Transparency logs show only `*.<domain>`, never a service name.
The cost is a Route 53 permission on the instance, scoped to `_acme-challenge` TXT records.

## Decision

- The proxy obtains `*.<domain>` through DNS-01; Stalwart runs its own ACME client for `mail.<domain>`.
- The instance role may change only `_acme-challenge.*` TXT records, plus `route53:GetChange` and `route53:ListResourceRecordSets`. If a client can't use the instance profile, a scoped IAM user with the same policy takes its place, with its key in SSM.
- Stalwart's automatic DNS management stays off: CDK owns every other record.
- The weekly digest reports both certificates' expiry.

## Options considered

- **DNS-01 everywhere (chosen):** no public port 80, and no service names in CT logs.
- **HTTP-01:** needs public port 80 and publishes each hostname.
- **Certificates issued in CDK and copied to the host:** another secret to move and renew.

## Consequences

- A Route 53 outage blocks renewals, so expiry is reported weekly.

## History

- 2026-12-10: decided as ADR-0002 (D2); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0002-stalwart-acme-dns01-route53.md).
- 2026-12-11: decided as ADR-0021 (its wildcard certificate section); [its last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md).
- 2026-12-19: moved from ADR-0002 and ADR-0021 to this topic file (#149).
