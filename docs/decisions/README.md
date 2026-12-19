# Decision records

Each file records Wychhollow's current decision on one topic, in the format Muniment's [decision-records](https://github.com/vixygrey/muniment/blob/main/docs/decisions/decision-records.md) sets out.
The rules every repository on the estate follows are estate-wide and live in [Muniment's decision records](https://github.com/vixygrey/muniment/tree/main/docs/decisions); Wychhollow keeps no copy.
Write a record only for a decision above the threshold that record sets: copy [_template.md](_template.md) to `<topic>.md`, then run `hedgewitch tend --index` to write its row in the table below, which Hedgewitch generates.

<!-- tend:topics -->

| Topic | Area | Scope | Status |
| :--- | :--- | :--- | :--- |
| [Bedrock](bedrock.md) | aws | repo | Accepted |
| [CDK TypeScript strictness](cdk-typescript.md) | cdk | repo | Accepted |
| [Certificates](certificates.md) | network | repo | Accepted |
| [Client documentation](client-docs.md) | clients | repo | Accepted |
| [Ente's access to S3](ente-s3-auth.md) | services | repo | Accepted |
| [File storage](file-storage.md) | storage | repo | Accepted |
| [The instance](instance.md) | aws | repo | Accepted |
| [Mail storage](mail-storage.md) | services | repo | Accepted |
| [The NixOS host](nixos-host.md) | host | repo | Accepted |
| [Pinned dependencies](pinned-dependencies.md) | dependencies | repo | Accepted |
| [The public surface](public-surface.md) | network | repo | Accepted |
| [Region and replicas](region.md) | aws | repo | Accepted |
| [Rust components](rust-components.md) | host | repo | Accepted |
| [Secrets](secrets.md) | secrets | repo | Accepted |
| [Services](services.md) | services | repo | Accepted |
| [The theme](theme.md) | voice | repo | Accepted |
| [The VPN](vpn.md) | network | repo | Accepted |

<!-- /tend:topics -->

## Former numbers

Wychhollow's numbered records, and the topic each now lives in.
Each link in the first column is the record's last text.

| Former record | Decision ID | Topic |
| :--- | :--- | :--- |
| [ADR-0001](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0001-split-tunnel-wireguard.md) | D1 | [The VPN](vpn.md) |
| [ADR-0002](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0002-stalwart-acme-dns01-route53.md) | D2 | [Certificates](certificates.md) |
| [ADR-0003](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0003-ente-s3-auth.md) | D3 | [Ente's access to S3](ente-s3-auth.md) |
| [ADR-0004](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0004-bedrock-via-desktop-sso.md) | D4 | [Bedrock](bedrock.md) |
| [ADR-0005](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0005-unlimited-cpu-credits.md) | D5 | [The instance](instance.md) |
| [ADR-0006](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0006-ipv4-only-v1.md) | D6 | [The VPN](vpn.md) |
| [ADR-0007](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0007-forgejo-ssh-port-22.md) | D7 | [The public surface](public-surface.md) |
| [ADR-0008](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0008-separate-data-volume.md) | D8 | [The instance](instance.md) |
| [ADR-0009](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0009-stalwart-s3-blob-store.md) | D9 | [Mail storage](mail-storage.md) |
| [ADR-0010](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0010-region-us-west-2.md) | D10 | [Region and replicas](region.md) |
| [ADR-0011](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0011-protocols-not-client-apps.md) | D11 | [Client documentation](client-docs.md) |
| [ADR-0012](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0012-photo-cross-region-replication.md) | D12 | [Region and replicas](region.md) |
| [ADR-0013](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0013-phone-secrets-via-termux.md) | D13 | [Secrets](secrets.md) |
| [ADR-0014](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0014-public-key-only-secrets-sync.md) | D14 | [The public surface](public-surface.md) |
| [ADR-0015](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0015-git-synced-secret-manager.md) |  | [Secrets](secrets.md) |
| [ADR-0016](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0016-split-horizon-dns-for-admin-access.md) |  | [The public surface](public-surface.md) |
| [ADR-0017](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0017-pinned-image-digests-via-renovate.md) |  | [Pinned dependencies](pinned-dependencies.md) |
| [ADR-0018](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0018-rust-tooling.md) |  | [Rust components](rust-components.md) |
| [ADR-0019](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0019-file-storage-rclone-s3.md) |  | [File storage](file-storage.md) |
| [ADR-0020](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0020-nixos-host.md) |  | [The NixOS host](nixos-host.md) |
| [ADR-0021](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0021-services-vpn-only-and-theme.md) |  | [Services](services.md) |
| [ADR-0022](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0022-record-decisions.md) |  | Muniment's [decision-records](https://github.com/vixygrey/muniment/blob/main/docs/decisions/decision-records.md), estate-wide |
| [ADR-0023](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0023-stricter-theme-rule.md) |  | [The theme](theme.md) |
| [ADR-0024](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0024-cdk-typescript-strictness.md) |  | [CDK TypeScript strictness](cdk-typescript.md) |
| [ADR-0025](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0025-dependabot-replaces-renovate.md) |  | [Pinned dependencies](pinned-dependencies.md) |
