# Design

- **Project:** `wychhollow`
- **Status:** Baseline (Rev 3 + Design Review Remediation + [rust-components](../decisions/rust-components.md) Rust Tooling + [file-storage](../decisions/file-storage.md) `rclone crypt` + [nixos-host](../decisions/nixos-host.md) NixOS Host + [services](../decisions/services.md) Services, VPN-Only Surface & Estate Theme)
- **Target Region:** `us-west-2` (primary), `us-east-2` (photo and drive replicas)
- **Precedence:** Normative for implementation (see the [document hierarchy](../../AGENTS.md#document-hierarchy))
- **Host Platform:** **NixOS** (`nixos-26.11` flake, hostname **`wych`**) with 100% native systemd-sandboxed services (zero OCI containers required); **AWS CDK (TypeScript)** owns all AWS resources
- **References:** [`docs/requirements/`](../requirements/README.md), [`docs/decisions/README.md`](../decisions/README.md), [`OVERVIEW.md`](../../OVERVIEW.md)

Design that isn't built yet opens with `> **Target design, not built:** #N.`, naming the issue that builds it; the change that builds it removes the marker.

<!-- tend:design -->

| Design | Status |
| :--- | :--- |
| [1. System Topology and Trust Boundaries](topology.md) | partly-built |
| [2. AWS CDK Infrastructure Design (`cdk/`)](infrastructure.md) | partly-built |
| [3. NixOS Flake Host, Pull Deploys, Secrets, and Firewall (`flake.nix`, `nix/`)](host.md) | partly-built |
| [5. Backup, Recovery, Scripts, and Governance Operations](operations.md) | partly-built |
| [Native services, sandboxing, and the theme](services.md) | partly-built |

<!-- /tend:design -->
