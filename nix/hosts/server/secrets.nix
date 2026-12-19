{ config, pkgs, ... }:
let
  # Root lists; everyone else may only traverse (matches wych SECRETS_DIR_MODE). sshd opens
  # AuthorizedKeysFile as the target user and soft-serve reads its admin key as soft-serve,
  # so both need +x on the directory. Each file is 0400 and owned by its one consumer.
  secretsDirMode = "mode=0711";
in
{
  assertions = [
    {
      assertion = builtins.elem secretsDirMode config.fileSystems."/run/secrets".options;
      message = "/run/secrets must be mounted ${secretsDirMode} (traverse-only for non-root consumers).";
    }
  ];

  # Mount /run/secrets on tmpfs so runtime secrets never touch disk or /nix/store (NFR-SEC-008).
  fileSystems."/run/secrets" = {
    device = "tmpfs";
    fsType = "tmpfs";
    options = [
      "nosuid"
      "nodev"
      "noexec"
      secretsDirMode
      "size=16M"
    ];
  };

  # Materializes SSM /wychhollow/secrets/* (isolated from CI-writable /wychhollow/deploy/*)
  # onto tmpfs /run/secrets with atomic mode 0400 and pinned service UID ownership (the services decision).
  systemd.services.selfhost-secrets = {
    description = "Materialize SSM /wychhollow/secrets/* onto tmpfs /run/secrets via wych";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network-online.target"
      "run-secrets.mount"
    ];
    wants = [ "network-online.target" ];
    requires = [ "run-secrets.mount" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      UMask = "0077";
      ExecStart = "${pkgs.wych}/bin/wych secrets --prefix /wychhollow/secrets --output-dir /run/secrets";
    };
  };
}
