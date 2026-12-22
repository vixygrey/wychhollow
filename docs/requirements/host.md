---
area: host
paths: [flake.nix, nix/, .github/workflows/nix.yml, .github/workflows/ami.yml]
anchored: false
---

# Host

Requirements for the NixOS host and how it is deployed, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The host is built from the flake, never on itself, and every change reaches it as a signed, reviewed closure that can be rolled back.

## Requirements

- **HOST-1:** The host OS and every service MUST be defined by `flake.nix` and `flake.lock` on the current stable NixOS branch, with a single package moved ahead only by an overlay in `nix/pkgs/`.
  Check: `nix flake check` in the Nix workflow.
- **HOST-2:** When a change touches Nix files, the change MUST pass `nix fmt -- --check`, statix, deadnix, and `nix flake check`.
  Check: the Nix workflow runs all four on every pull request.
- **HOST-3:** The service users MUST each have a pinned UID and GID in `nix/hosts/server/users.nix`, so ownership under `/srv` survives a rebuild.
  Check: review of `users.nix` against each `/srv/<service>`.
- **HOST-4:** When dispatched by hand, the AMI workflow (`ami.yml`) MUST build the ARM64 AMI from the flake, import it, and register it as a private AMI.
  Check: an AMI built that way boots on `t4g.medium` with SSM Session Manager online.
- **HOST-5:** The host MUST NOT evaluate or build its own configuration; CI MUST build the system closure on ARM64, sign it, and copy it to the S3 binary cache.
  Check: the host refuses an unsigned or tampered store path.
- **HOST-6:** When a change merges to `main`, the deploy workflow (`nix.yml`) MUST write the built store path to SSM and run `Selfhost-Switch`, and the host MUST then realize the signed closure from the cache and switch to it, so the host pulls the deploy.
  Check: merging a Nix change converges the instance with no CloudFormation change and no replacement.
- **HOST-7:** `Selfhost-Switch` MUST report success or failure to the ntfy `alerts` topic.
  Check: an alert arrives after a deploy.
- **HOST-8:** The host MUST keep its last 10 generations, and a documented SSM command MUST roll it back to the previous one without rebuilding.
  Check: run the rollback command on staging.
- **HOST-9:** `system.autoUpgrade` MUST stay disabled, so every update comes through a reviewed `flake.lock` change.
  Check: `system.autoUpgrade.enable` is false in the evaluated configuration.
- **HOST-10:** If a switch changes the kernel, the switch MUST schedule a reboot for 05:30 UTC, outside the backup and snapshot windows, and MUST wait for backup inhibitor locks; any other switch MUST NOT reboot.
  Check: a kernel-changing switch on staging schedules the reboot, and a non-kernel switch does not.

## Non-goals

- Building on the host.
- Unattended upgrades.

## Related decisions

- [NixOS host](../decisions/nixos-host.md)
- [Pinned dependencies](../decisions/pinned-dependencies.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: HOST-2, HOST-3, HOST-4, HOST-6, and HOST-10 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/host.md).
