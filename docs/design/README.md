# Design

How Wychhollow's parts work, one file per subject.
The [decision records](../decisions/README.md) say why, and the [specs](../specs/README.md) say what must hold; design restates neither.
[docs/overview.md](../overview.md) tells the story at a higher level.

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
