---
status: partly-built
decisions: [nixos-host, services]
specs: [hardening, operations, secrets]
---

# 3. NixOS Flake Host, Pull Deploys, Secrets, and Firewall (`flake.nix`, `nix/`)

## 3.1 Flake Layout, Custom AMI, and Pull-Based Deploy Pipeline ([nixos-host](../decisions/nixos-host.md))

```text
flake.nix / flake.lock          # pinned to nixos-26.11 + github:vixygrey/hallow (theme/palette.json)
nix/
  hosts/server/
    default.nix                 # networking.hostName = "wych", nix.gc, auto-optimise-store, boot limit=10
    hardware-ec2.nix            # amazon-image module, virtualisation.amazon-init.enable = false, 2 GiB /swapfile (swappiness 10)
    users.nix                   # pinned static UIDs/GIDs for every service user + Home Manager admin shell
    firewall.nix                # declarative networking.nftables (6 public ports only) (§3.2)
    wireguard.nix               # networking.wireguard wg0 (10.8.0.1/24, keys from /run/secrets)
    secrets.nix                 # selfhost-secrets.service calling wych secrets -> tmpfs /run/secrets (§3.3)
    unit-deps.nix               # hard Requires=/After= on selfhost-secrets and wg0 for consumer lists
    theme.nix                   # Estate palette generator from Hallow's theme/palette.json (§4.10)
    backup.nix                  # rustic nightly backup + weekly restic verifier (§5.1)
    digest.nix                  # weekly wych digest systemd timer + wych motd login hook (§3.4)
    services/                   # blocky, caddy, soft-serve, stalwart, ntfy, postgresql, ente, miniflux, atuin
  pkgs/                         # explicit documented overrides (Stalwart 1.x, wych Rust crate)
  lib/                          # shared tagged hostnames, unique loopback port registry (ports.nix), hardening preset, palette helpers
agent/                          # wych Rust crate (secrets, digest, motd; built by Nix for aarch64-linux, rustls-only)
.github/workflows/nix.yml       # PR check (fmt/statix/deadnix/flake check + soft-serve hook test) + main deploy
.github/workflows/ami.yml       # manual-dispatch ARM64 amazon-image build + VM Import + RegisterImage
.github/workflows/flake-update.yml # weekly scheduled flake.lock update PR; run by hand at once for a security advisory
```

- **Private Site Input (non-secret, environment-identifying values):** `flake.nix` declares a non-flake `site` input (`path:./nix/site`) whose `site.json` holds only RFC 2606 placeholders (`example.com`, `vc-000000`); `nix/hosts/server/site.nix` reads `wych.site.{domain,bucketPrefix,awsRegion,sesRegion,alertEmail,nixCachePublicKey}` from it with strict type validation. The `nix.yml` deploy job and `ami.yml` run `scripts/write-site-input.sh`, which validates the `WYCH_SITE_JSON` GitHub Actions **secret** (masked in public logs; exact key set; it prints no value, SECRETS-9) into `$RUNNER_TEMP/site/site.json`, then build with `--override-input site path:$RUNNER_TEMP/site`. Both workflows refuse to build when `wych.site.isPlaceholder` is `true` (HOST-15). The PR `nix-check` job proves the override wiring against `nix/tests/site-fixture/`. Local builds use the same override with a gitignored `.secrets/site/`.
- **Core NixOS Host Settings (`wych`):**
  - `virtualisation.amazon-init.enable = false` (verified exact option name in `nixos-26.11`).
  - `services.amazon-ssm-agent.enable = true` (explicitly enabled rather than left to an `amazon-image` default, because `Selfhost-Switch` (HOST-6) and the break-glass shell (HOST-13) depend on it).
  - `system.autoUpgrade.enable = false` (all changes flow through reviewed PRs and CI).
  - `boot.loader.grub.configurationLimit = 10` (or active bootloader equivalent) for instant rollback.
  - `nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };` and `nix.settings.auto-optimise-store = true;`.
  - `nix.settings.substituters` is exactly `[ "s3://${bucketPrefix}-nix-cache?region=${awsRegion}" ]` and `nix.settings.trusted-public-keys` is exactly `[ wych.site.nixCachePublicKey ]` (the public half of the `NIX_CACHE_SIGNING_KEY` CI secret, supplied through the private site input), with `require-sigs = true`. Both replace the `cache.nixos.org` defaults: CI pushes complete signed closures, so the host trusts no other cache or key.
  - `services.chrony` configured with `169.254.169.123 prefer iburst minpoll 4 maxpoll 4`, since TLS validation, ACME, DKIM and DMARC, WireGuard handshakes, and backup timestamps all depend on the clock.
  - `services.journald.extraConfig` enforces `SystemMaxUse=256M` and `MaxRetentionSec=14day`.
- **Rollback (`docs/runbooks/rollback.md`):**
  - Documented SSM Run Command executes `nix-env -p /nix/var/nix/profiles/system --rollback && /nix/var/nix/profiles/system/bin/switch-to-configuration switch` without rebuilding or touching S3.

## 3.2 Declarative Host Firewall (`nix/hosts/server/firewall.nix`)

NixOS `networking.nftables.enable = true` owns the complete ruleset (zero public container DNAT; public TCP `22` and `80` removed per [services](../decisions/services.md)):

```nft
table inet wych {
    chain input {
        type filter hook input priority 0; policy drop;

        ct state established,related accept
        ct state invalid drop
        iifname "lo" accept

        # WireGuard VPN peers (10.8.0.0/24): sshd (:2222), soft-serve (:22), Blocky (:53), reverse proxy (:443)
        iifname "wg0" ip saddr 10.8.0.0/24 accept

        # Public inbound ports (6 rules total: mail + HTTPS 443 + WireGuard; NO public 22 or 80)
        iifname "${uplinkInterface}" tcp dport { 25, 443, 465, 587, 993 } accept
        iifname "${uplinkInterface}" udp dport 51820 accept

        # Essential ICMP
        ip protocol icmp icmp type { echo-request, destination-unreachable, time-exceeded } limit rate 10/second accept
    }

    chain forward {
        type filter hook forward priority 0; policy drop;

        ct state established,related accept
        ct state invalid drop

        # VPN egress only
        iifname "wg0" oifname "${uplinkInterface}" ip saddr 10.8.0.0/24 accept
    }

    chain postrouting {
        type nat hook postrouting priority srcnat; policy accept;

        # Masquerade VPN client traffic strictly on the uplink interface (e.g. ens5)
        ip saddr 10.8.0.0/24 oifname "${uplinkInterface}" masquerade
    }
}
```

- **VPN Port Separation (`10.8.0.1:22` vs `10.8.0.1:2222`):** `soft-serve` SSH binds `10.8.0.1:22` (so Git remotes remain clean `git.<domain>:<repo>.git` with no custom port), while host `services.openssh` binds strictly to `10.8.0.1:2222` ordered after `wg0` (`PermitRootLogin = "no"`, key-only). Neither port is reachable from the internet.

## 3.3 Runtime Secrets Delivery (`nix/hosts/server/secrets.nix`, SECRETS-3, SECRETS-4, SECRETS-7, SECRETS-8)

- **Zero secrets in Git or `/nix/store`:** No `sops-nix`, no `agenix`, and no secret values passed into Nix module options that serialize to `/nix/store`.
- **`selfhost-secrets.service`** (`Type=oneshot`, `RemainAfterExit=yes`). Every secret-consuming unit listed in `wych.secrets.consumers` (`nix/hosts/server/unit-deps.nix`) carries `Requires=` + `After=` on it, so a failed materialization leaves dependants in `dependency failed` rather than starting without their inputs:
  - Runs `wych secrets` (from `agent/`, packaged in `nix/pkgs/wych.nix`; initial Phase 0.5 bootstrap may use `pkgs.awscli2` until `wych` lands).
  - Executes paginated recursive decrypted `GetParametersByPath /wychhollow/secrets` via the EC2 instance profile (isolated from CI-writable `/wychhollow/deploy/*`) and writes each value atomically into `/run/secrets/<name>` on **tmpfs** (`mode 0400`, owned by the consuming pinned user from `users.nix`). The directory itself is `0711` root-owned: non-root consumers that open their own file directly (`sshd` reading `AuthorizedKeysFile` as `wych`, `soft-serve` reading `soft-serve-admin-pubkey` and exporting it as `SOFT_SERVE_INITIAL_ADMIN_KEYS` at service start) can traverse it but cannot list it.
- Services consume secrets strictly via native `*File` module options (e.g. `adminCredentialsFile`, `privateKeyFile`), systemd `LoadCredential=`, or `EnvironmentFile=/run/secrets/<service>.env`.

## 3.4 Unified Rust Host Binary (`agent/` -> `wych`, OPS-1 to OPS-3, OPS-13, [services](../decisions/services.md))

Replaces the legacy `vixygrey-agent` bundle/template engine with a single focused Rust binary (built and packaged by Nix in `nix/pkgs/wych.nix` for `aarch64-linux`, rustls-only, zero OpenSSL, redacting `Debug` secret types, CI checked with `fmt`, `clippy -D warnings`, `test`, `cargo deny`, `cargo audit`):

| Subcommand | Trigger | Responsibility |
|---|---|---|
| `wych secrets` | `selfhost-secrets.service` (boot & switch) | Paginated SSM `GetParametersByPath /wychhollow/secrets` -> atomic `0400` writes into tmpfs `/run/secrets/<name>` owned by pinned service UIDs (including `/run/secrets/ntfy.env`) |
| `wych digest` | `wych-digest.timer` (weekly, Sunday evening owner time in UTC) | Gathers last backup age/size + weekly `rustic`/`restic` verify result, `/`, `/srv` & `/nix/store` usage, wildcard & Stalwart cert expiry days, CloudWatch alarm states (`DescribeAlarms`), Cost Explorer MTD spend & forecast highlighting AWS Marketplace / Bedrock (`GetCostAndUsage`, `GetCostForecast`), S3 `BucketSizeBytes` (`GetMetricData`), NixOS generation & flake revision, and pending `flake.lock` PR status -> posts Markdown summary to loopback ntfy topic `digest` (🍄 `mushroom`, `default` priority) |
| `wych motd` | Interactive SSH login (`10.8.0.1:2222`) | Prints plain-ANSI Estate status banner: 🍄 header, systemd unit status (rose = up, red = down), last backup age, disk usage, NixOS generation (zero images) |

## 3.5 WireGuard Configuration (`nix/hosts/server/wireguard.nix`)

- Managed declaratively via `networking.wireguard.interfaces.wg0`:
  - `ips = [ "10.8.0.1/24" ]`, `listenPort = 51820`, `privateKeyFile = "/run/secrets/wg-server-private-key"`.
  - Peers `10.8.0.2/32` (`wych-phone`), `10.8.0.3/32` (`wych-desktop`), `10.8.0.4/32` (`wych-spare`) loaded with public keys from SSM without regenerating keys across switches or rebuilds.
- `net.ipv4.ip_forward = 1`, for full-tunnel egress.
- Client profiles (`scripts/gen-wireguard.sh`, rendered under `.secrets/clients/`) all use DNS `10.8.0.1`:
  - Phone: full tunnel (`AllowedIPs = 0.0.0.0/0`), with per-app exclusions for streaming apps.
  - Desktop: split tunnel by default (`AllowedIPs = 10.8.0.0/24`), and a second, full-tunnel profile (`AllowedIPs = 0.0.0.0/0`).

## 3.6 Supply-Chain Integrity (`flake.lock` & `nix/pkgs/`, HARDEN-5, HARDEN-7, HARDEN-8)

- Replaces `host/manifest/binaries.toml`: every host binary (`rustic`, `restic`, `stalwart`, `caddy`, optional `ferron` or `youki`) is pinned cryptographically by `flake.lock` and Nix fixed-output hashes (`nix/pkgs/` overlays for any package newer than `nixos-26.11`).
- CI signs every built closure before uploading to `${bucketPrefix}-nix-cache`; the host rejects unsigned or tampered closures via `trusted-public-keys`.
