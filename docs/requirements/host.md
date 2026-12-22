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
- **HOST-2:** Every change to Nix files MUST pass `nix fmt -- --check`, statix, deadnix, and `nix flake check`.
  Check: the Nix workflow runs all four on every pull request.
- **HOST-3:** Every service user MUST have a pinned UID and GID in `nix/hosts/server/users.nix`, so ownership under `/srv` survives a rebuild.
  Check: review of `users.nix` against each `/srv/<service>`.
- **HOST-4:** A manually dispatched workflow MUST build the ARM64 AMI from the flake, import it, and register it as a private AMI.
  Check: an AMI built that way boots on `t4g.medium` with SSM Session Manager online.
- **HOST-5:** The host MUST NOT evaluate or build its own configuration; CI MUST build the system closure on ARM64, sign it, and copy it to the S3 binary cache.
  Check: the host refuses an unsigned or tampered store path.
- **HOST-6:** A merge to `main` MUST deploy by pull: CI writes the built store path to SSM and runs `Selfhost-Switch`, which realizes the signed closure from the cache and switches to it.
  Check: merging a Nix change converges the instance with no CloudFormation change and no replacement.
- **HOST-7:** `Selfhost-Switch` MUST report success or failure to the ntfy `alerts` topic.
  Check: an alert arrives after a deploy.
- **HOST-8:** The host MUST keep its last 10 generations, and a documented SSM command MUST roll it back to the previous one without rebuilding.
  Check: run the rollback command on staging.
- **HOST-9:** `system.autoUpgrade` MUST stay disabled, so every update comes through a reviewed `flake.lock` change.
  Check: `system.autoUpgrade.enable` is false in the evaluated configuration.
- **HOST-10:** A switch that changes the kernel MUST schedule a reboot for 05:30 UTC, outside the backup and snapshot windows, and MUST wait for backup inhibitor locks; any other switch MUST NOT reboot.
  Check: a kernel-changing switch on staging schedules the reboot, and a non-kernel switch does not.

## Non-goals

- Building on the host.
- Unattended upgrades.

## Related decisions

- [NixOS host](../decisions/nixos-host.md)
- [Pinned dependencies](../decisions/pinned-dependencies.md)

## History

- 2026-12-19: first recorded (#149).
