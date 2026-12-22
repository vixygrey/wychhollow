# Requirements

Wychhollow's requirements, one file per area, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.
Each requirement has an ID such as `NET-3`, says MUST, SHOULD, or MAY, and names the `Check:` that shows it.
Most checks run against a deployed host or account, not as tests the repository lists, so no area is anchored.
How each requirement is met is in [docs/design/](../design/README.md).

## Areas

| Area | Prefix | Requirements | Decisions |
| :--- | :--- | ---: | :--- |
| [Infrastructure](infra.md) | `INFRA` | 10 | [region](../decisions/region.md), [instance](../decisions/instance.md), [nixos-host](../decisions/nixos-host.md), [vpn](../decisions/vpn.md), [cdk-typescript](../decisions/cdk-typescript.md) |
| [Host](host.md) | `HOST` | 10 | [nixos-host](../decisions/nixos-host.md), [pinned-dependencies](../decisions/pinned-dependencies.md) |
| [Storage](storage.md) | `STORAGE` | 8 | [mail-storage](../decisions/mail-storage.md), [file-storage](../decisions/file-storage.md), [region](../decisions/region.md), [services](../decisions/services.md) |
| [Network](network.md) | `NET` | 13 | [vpn](../decisions/vpn.md), [public-surface](../decisions/public-surface.md), [certificates](../decisions/certificates.md), [services](../decisions/services.md) |
| [Services](services.md) | `SVC` | 12 | [services](../decisions/services.md), [mail-storage](../decisions/mail-storage.md), [certificates](../decisions/certificates.md), [secrets](../decisions/secrets.md) |
| [Operations](operations.md) | `OPS` | 12 | [rust-components](../decisions/rust-components.md), [services](../decisions/services.md), [instance](../decisions/instance.md), [bedrock](../decisions/bedrock.md) |
| [Clients](clients.md) | `CLIENT` | 7 | [file-storage](../decisions/file-storage.md), [secrets](../decisions/secrets.md), [bedrock](../decisions/bedrock.md), [client-docs](../decisions/client-docs.md) |
| [Theme](theme.md) | `THEME` | 5 | [theme](../decisions/theme.md), [services](../decisions/services.md) |
| [Secrets](secrets.md) | `SECRETS` | 6 | [secrets](../decisions/secrets.md), [nixos-host](../decisions/nixos-host.md), [services](../decisions/services.md) |
| [IAM](iam.md) | `IAM` | 9 | [file-storage](../decisions/file-storage.md), [bedrock](../decisions/bedrock.md), [nixos-host](../decisions/nixos-host.md) |
| [Hardening](hardening.md) | `HARDEN` | 5 | [nixos-host](../decisions/nixos-host.md), [rust-components](../decisions/rust-components.md), [pinned-dependencies](../decisions/pinned-dependencies.md), [services](../decisions/services.md) |
| [Privacy](privacy.md) | `PRIV` | 3 | [rust-components](../decisions/rust-components.md), [nixos-host](../decisions/nixos-host.md) |
| [Capacity](capacity.md) | `CAP` | 4 | [services](../decisions/services.md), [instance](../decisions/instance.md), [rust-components](../decisions/rust-components.md) |
| [Backup](backup.md) | `BACKUP` | 9 | [rust-components](../decisions/rust-components.md), [nixos-host](../decisions/nixos-host.md), [file-storage](../decisions/file-storage.md), [services](../decisions/services.md) |

Each area's Non-goals say what it rules out.

## Former IDs

`docs/requirements.md` numbered requirements as `FR-*` for functional and `NFR-*` for non-functional ones, each with a priority, Must or Should, that is now MUST or SHOULD.
Its [last text](https://github.com/vixygrey/wychhollow/blob/37bee0762ebb25f134a832f636e15d091d65738e/docs/requirements.md) is kept in the history.
One former requirement usually became several short ones, and its implementation detail moved to `docs/design/`.

| Former ID | Now |
| :--- | :--- |
| FR-INFRA-001 | INFRA-1, INFRA-2 |
| FR-INFRA-002 | INFRA-3 |
| FR-INFRA-003 | INFRA-4, INFRA-5 |
| FR-INFRA-004 | INFRA-6 to INFRA-9 |
| FR-INFRA-005 | The S3 config-bundle asset and Ubuntu UserData bootstrap loader, retired by [nixos-host](../decisions/nixos-host.md); now HOST-1 to HOST-10 |
| FR-INFRA-006 | INFRA-10, IAM-5 to IAM-8 |
| FR-HOST-001 | HOST-1 to HOST-4 |
| FR-HOST-002 | HOST-5 to HOST-7, IAM-4 |
| FR-HOST-003 | HOST-8 to HOST-10 |
| FR-STORAGE-001 | STORAGE-1 to STORAGE-4 |
| FR-STORAGE-002 | STORAGE-5 |
| FR-STORAGE-003 | STORAGE-6, IAM-2 |
| FR-STORAGE-004 | STORAGE-2, STORAGE-3, STORAGE-6, STORAGE-7, IAM-2 |
| FR-STORAGE-005 | STORAGE-2, STORAGE-8, IAM-6 |
| FR-NET-001 | NET-1 to NET-3 |
| FR-NET-002 | NET-4, NET-5 |
| FR-NET-003 | NET-6, NET-7 |
| FR-NET-004 | NET-8 to NET-13, THEME-3 |
| FR-SVC-001 | SVC-1 to SVC-3 |
| FR-SVC-002 | SVC-4 to SVC-6 |
| FR-SVC-003 | The SFTPGo file server at `files.`, retired by [file-storage](../decisions/file-storage.md); now STORAGE-7, CLIENT-1 to CLIENT-6 |
| FR-SVC-004 | SVC-7, SVC-8 |
| FR-SVC-005 | SVC-9, SVC-10, THEME-5 |
| FR-SVC-006 | SVC-11, THEME-4 |
| FR-SVC-007 | The Syncthing sync daemon, retired by [file-storage](../decisions/file-storage.md); now CLIENT-2 |
| FR-SVC-008 | CLIENT-7, IAM-2, IAM-7 |
| FR-SVC-009 | SVC-12, SECRETS-6 |
| FR-OPS-001 | OPS-1 to OPS-3, SECRETS-3 |
| FR-OPS-002 | OPS-4 |
| FR-THEME-001 | THEME-1 to THEME-3 |
| FR-CLIENT-001 | CLIENT-1 to CLIENT-6 |
| NFR-SEC-001 | SECRETS-1 to SECRETS-3, SECRETS-5 |
| NFR-SEC-002 | IAM-1 to IAM-3 |
| NFR-SEC-003 | HARDEN-1, HARDEN-2 |
| NFR-SEC-004 | HARDEN-4 |
| NFR-SEC-005 | HARDEN-5 |
| NFR-SEC-006 | SECRETS-6, IAM-5, IAM-6, IAM-9 |
| NFR-SEC-007 | HARDEN-3 |
| NFR-SEC-008 | SECRETS-3, SECRETS-4 |
| NFR-PRIV-001 | PRIV-1 to PRIV-3 |
| NFR-RES-001 | CAP-1 to CAP-4 |
| NFR-BKP-001 | BACKUP-1 to BACKUP-6 |
| NFR-BKP-002 | BACKUP-7 to BACKUP-9 |
| NFR-OPS-001 | HOST-9, HOST-10, OPS-9, HARDEN-2 |
| NFR-OPS-002 | OPS-5 to OPS-8 |
| NFR-OPS-003 | OPS-10, OPS-11 |
| NFR-OPS-004 | OPS-12 |
