{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.wych.site) bucketPrefix awsRegion nixCachePublicKey;
in
{
  imports = [
    ./site.nix
    ./hardware-ec2.nix
    ./srv.nix
    ./users.nix
    ./firewall.nix
    ./wireguard.nix
    ./secrets.nix
    ./unit-deps.nix
    ./theme.nix
    ./digest.nix
    ./backup.nix
    ./services/blocky.nix
    ./services/caddy.nix
    ./services/soft-serve.nix
    ./services/ntfy.nix
    ./services/stalwart.nix
    ./services/postgresql.nix
    ./services/miniflux.nix
    ./services/atuin.nix
  ];
  networking.hostName = lib.mkForce "wych";
  time.timeZone = "UTC";

  # All updates arrive through reviewed flake.lock PRs + CI binary cache + Selfhost-Switch.
  system.autoUpgrade.enable = false;

  # Retain the last 10 bootable generations for instant rollback (FR-HOST-003).
  boot.loader.grub.configurationLimit = 10;

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;

      # Realise closures only from the private CI cache, and only when signed by the CI
      # key (the nixos-host decision). Replaces the cache.nixos.org defaults: CI pushes complete
      # closures, so the host needs no other trust root. require-sigs stays on.
      substituters = lib.mkForce [ "s3://${bucketPrefix}-nix-cache?region=${awsRegion}" ];
      trusted-public-keys = lib.mkForce [ nixCachePublicKey ];
      require-sigs = true;
      trusted-users = [
        "root"
        "wych"
      ];
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  services = {
    # Explicitly required for Selfhost-Switch and break-glass SSM Session Manager (the nixos-host decision).
    amazon-ssm-agent.enable = true;

    # Authoritative time sync locked to Amazon Time Sync Service (NFR-OPS-004).
    chrony = {
      enable = true;
      servers = [ "169.254.169.123" ];
      serverOption = "iburst";
      extraConfig = ''
        server 169.254.169.123 prefer iburst minpoll 4 maxpoll 4
      '';
    };

    # Privacy-bounded journal retention (NFR-PRIV-001).
    journald.settings.Journal = {
      SystemMaxUse = "256M";
      MaxRetentionSec = "14day";
    };
  };
  environment.systemPackages = with pkgs; [
    wych
    git
    jq
    curl
    sqlite
    zstd
    wireguard-tools
  ];
  system.stateVersion = "26.11";
}
