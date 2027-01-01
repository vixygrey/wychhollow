---
spec: host
paths: [flake.nix, nix/, .github/workflows/nix.yml, .github/workflows/ami.yml]
anchored: false
---

# Host

Requirements for the NixOS host and how it is deployed, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

The host is built from the flake, never on itself, and every change reaches it as a signed, reviewed closure that can be rolled back.

## Requirements

- **HOST-1:** The host OS and every service MUST be defined by `flake.nix` and `flake.lock` on the current stable NixOS branch, with a single package moved ahead only by an overlay in `nix/pkgs/`.
  Check: `nix flake check` in the Nix workflow.
- **HOST-2:** When a pull request adds, changes, deletes, or renames a `*.nix` file anywhere in the repository, or `flake.lock`, the pull request MUST pass `nix fmt -- --check`, statix, deadnix, and `nix flake check`.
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
- **HOST-10:** If a switch changes the kernel, so that `/run/current-system/kernel` differs from `/run/booted-system/kernel`, the switch MUST schedule a reboot for the next 05:30 UTC, after the 03:15 UTC backup (BACKUP-1) and the 04:00 UTC snapshot (OPS-6) start.
  Check: a kernel-changing switch on staging schedules the reboot.
- **HOST-11:** When a scheduled reboot comes due while the backup holds its shutdown inhibitor lock, the host MUST wait for the lock's release before rebooting, however long the backup runs.
  Check: a reboot scheduled during a backup on staging waits for the backup to finish.
- **HOST-12:** If a switch leaves the kernel unchanged, the switch MUST NOT reboot the host or schedule a reboot; a reboot an earlier switch scheduled stays.
  Check: a non-kernel switch on staging schedules no reboot.
- **HOST-13:** While the host's `wg0` interface is down or absent, the SSM agent MUST let the owner, signed in to IAM Identity Center with administrator access to the host's account, open a Session Manager shell on the host.
  Why: [nixos-host](../decisions/nixos-host.md) and [vpn](../decisions/vpn.md).
  Check: demonstration: on staging, with `wg0` stopped, `aws ssm start-session` signed in that way opens a shell as `ssm-user`.
- **HOST-14:** If two services in the same group of `nix/lib/ports.nix`, loopback, VPN, or public, have the same port number, the flake's evaluation MUST fail with an error naming that group.
  Why: [services](../decisions/services.md).
  Check: demonstration: for each group, an uncommitted edit to `nix/lib/ports.nix` giving two of its services one port makes `nix flake check` fail at evaluation with that group's message.
- **HOST-15:** If `wych.site.isPlaceholder`, the option `nix/hosts/server/site.nix` defines, evaluates to anything but `false` for the site input, the build steps of `.github/workflows/nix.yml` and `.github/workflows/ami.yml` MUST exit non-zero before `nix build` runs.
  Why: [nixos-host](../decisions/nixos-host.md).
  Check: inspection: each workflow's build step evaluates `.#nixosConfigurations.server.config.wych.site.isPlaceholder` and exits 1 before `nix build` unless it prints `false`.

## Non-goals

- Building on the host.
- Unattended upgrades.

## Related decisions

- [NixOS host](../decisions/nixos-host.md)
- [Pinned dependencies](../decisions/pinned-dependencies.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: HOST-2, HOST-3, HOST-4, HOST-6, and HOST-10 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/host.md).
- 2026-12-24: HOST-10 splits off HOST-11 and HOST-12, and names what a kernel change is and the times its reboot follows; HOST-2 names the files it covers, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/host.md).
- 2026-12-31: HOST-13 added, because the break-glass path had no requirement (#214); [the old text](https://github.com/vixygrey/wychhollow/blob/e4e7bb4b82da80301420347713616a971bac7bf5/docs/specs/host.md).
- 2026-12-31: HOST-14 and HOST-15 added, because the design required the port check and the placeholder refusal and no requirement did (#170); [the old text](https://github.com/vixygrey/wychhollow/blob/3150478b7e5dc6465bbd0c444209a206e114cfac/docs/specs/host.md).
