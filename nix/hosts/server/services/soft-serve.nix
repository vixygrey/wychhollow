{
  config,
  lib,
  pkgs,
  ports,
  ...
}:
let
  inherit (config.wych.site) domain;

  # Flake-managed server-side pre-receive hook rejecting non-fast-forward (force-push) updates
  # and default-branch deletion on protected repositories (secrets, vault, chezmoi).
  preReceiveHook = pkgs.writeShellApplication {
    name = "wych-soft-serve-pre-receive";
    runtimeInputs = [ pkgs.git ];
    text = ''
      set -euo pipefail

      ZERO_OID="0000000000000000000000000000000000000000"
      while read -r old_oid new_oid ref_name; do
        case "''${ref_name}" in
          refs/heads/main|refs/heads/master)
            if [[ "''${new_oid}" == "''${ZERO_OID}" ]]; then
              echo "REJECTED: Deleting protected default branch ''${ref_name} is prohibited on wych." >&2
              exit 1
            fi
            if [[ "''${old_oid}" != "''${ZERO_OID}" ]]; then
              if ! git merge-base --is-ancestor "''${old_oid}" "''${new_oid}"; then
                echo "REJECTED: Non-fast-forward push to protected branch ''${ref_name} is prohibited on wych." >&2
                exit 1
              fi
            fi
            ;;
        esac
      done
    '';
  };

  # Installs the protection hook into each protected repo's pre-receive.d directory.
  # soft-serve generates its own hooks/pre-receive dispatcher on every start and on every
  # repo creation, and runs everything in pre-receive.d/ (exiting on the first non-zero
  # hook), so the protection must live there, never in hooks/pre-receive itself (#85).
  installProtectionHook = pkgs.writeShellApplication {
    name = "wych-soft-serve-install-protection-hook";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      set -euo pipefail
      for repo in secrets vault chezmoi; do
        REPO_DIR="/srv/soft-serve/repos/''${repo}.git"
        if [[ -d "''${REPO_DIR}" ]]; then
          HOOK_DIR="''${REPO_DIR}/hooks/pre-receive.d"
          mkdir -p "''${HOOK_DIR}"
          ln -sfn /etc/wych/soft-serve/hooks/pre-receive "''${HOOK_DIR}/00-wych-protect"
        fi
      done
    '';
  };

  # Optional allowlisted post-receive GitHub mirror hook (disabled unless repo name is listed).
  postReceiveMirrorHook = pkgs.writeShellApplication {
    name = "wych-soft-serve-post-receive-mirror";
    runtimeInputs = [ pkgs.git ];
    text = ''
      set -euo pipefail

      ALLOWLIST="/etc/wych/soft-serve/mirror-allowlist"
      if [[ ! -r "''${ALLOWLIST}" ]]; then
        exit 0
      fi

      REPO_NAME="$(basename "''${PWD}" .git)"
      if grep -Fxq "''${REPO_NAME}" "''${ALLOWLIST}"; then
        if git remote get-url github-mirror >/dev/null 2>&1; then
          git push --mirror github-mirror >/dev/null 2>&1 || true
        fi
      fi
    '';
  };

  welcomeReadme = pkgs.writeText "wych-soft-serve-welcome.md" ''
    # 🍄 wych · private git sanctum

    VPN-only Git hosting (`git.${domain}:22` SSH · `https://git.${domain}` HTTPS).

    ## Protected repositories
    - `secrets` — encrypted Git-synced secret manager vault (non-FF and deletion blocked)
    - `vault` — Obsidian notes and bookmarks vault (non-FF and deletion blocked)
    - `chezmoi` — workstation dotfiles (non-FF and deletion blocked)

    ## Access model
    - Anonymous access is disabled (`no-access`).
    - Every device uses a dedicated collaborator account scoped strictly to the repositories it needs.
  '';
in
{
  # Expose hook derivation for `nix flake check` bare-repo integration test.
  options.wych.softServe.preReceiveHook = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    default = preReceiveHook;
    description = "Server-side Git pre-receive hook blocking force-push and branch deletion.";
  };

  config = {
    services.soft-serve = {
      enable = true;
      settings = {
        name = "wych";
        log_format = "text";
        ssh = {
          listen_addr = "10.8.0.1:${toString ports.vpn.softServeSsh}";
          public_url = "ssh://git.${domain}:${toString ports.vpn.softServeSsh}";
          # max_timeout bounds a whole connection, not idle time, so at 30 s it cut off any
          # push or clone that took longer, such as a large vault over a slow link (#151).
          # An hour still bounds a connection; idle_timeout closes dead ones sooner.
          max_timeout = 3600;
          idle_timeout = 120;
        };
        http = {
          listen_addr = "127.0.0.1:${toString ports.loopback.softServeHttp}";
          public_url = "https://git.${domain}";
        };
        git = {
          enabled = false;
        };
        stats = {
          listen_addr = "127.0.0.1:23233";
        };
        db = {
          driver = "sqlite";
          data_source = "/srv/soft-serve/soft-serve.db?_pragma=busy_timeout(5000)&_pragma=foreign_keys(1)";
        };
        # No anonymous access; admin key is injected at runtime from /run/secrets/soft-serve-admin-pubkey.
        initial_admin_keys = [ ];
      };
    };

    environment.etc = {
      "wych/soft-serve/hooks/pre-receive".source = "${preReceiveHook}/bin/wych-soft-serve-pre-receive";
      "wych/soft-serve/hooks/post-receive-mirror".source =
        "${postReceiveMirrorHook}/bin/wych-soft-serve-post-receive-mirror";
      "wych/soft-serve/WELCOME.md".source = welcomeReadme;
    };

    systemd = {
      tmpfiles.rules = [
        "d /srv/soft-serve 0750 soft-serve soft-serve -"
        "d /srv/soft-serve/repos 0750 soft-serve soft-serve -"
      ];

      services.soft-serve = {
        unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];

        environment = {
          SOFT_SERVE_DATA_PATH = lib.mkForce "/srv/soft-serve";
        };

        serviceConfig = {
          DynamicUser = lib.mkForce false;
          # PrivateUsers=yes (the nixpkgs default) puts the process in a user
          # namespace, where CAP_NET_BIND_SERVICE does not apply to the main
          # network namespace, so binding the VPN SSH port 22 fails. The static
          # soft-serve user already replaces DynamicUser; drop PrivateUsers too.
          # The host VM test (#105) caught this.
          PrivateUsers = lib.mkForce false;
          User = "soft-serve";
          Group = "soft-serve";
          WorkingDirectory = lib.mkForce "/srv/soft-serve";
          ReadWritePaths = [ "/srv/soft-serve" ];
          ExecPaths = lib.mkForce "/srv/soft-serve/repos";
          AmbientCapabilities = lib.mkForce [ "CAP_NET_BIND_SERVICE" ];
          CapabilityBoundingSet = lib.mkForce [ "CAP_NET_BIND_SERVICE" ];
          MemoryMax = lib.mkDefault "64M";
          # soft-serve has no *_FILE env variant: export the admin pubkey read from
          # /run/secrets as SOFT_SERVE_INITIAL_ADMIN_KEYS at runtime (#85), so no key
          # material enters /nix/store.
          ExecStart = lib.mkForce (
            pkgs.writeShellScript "soft-serve-serve" ''
              IFS= read -r ADMIN_PUBKEY < /run/secrets/soft-serve-admin-pubkey || true
              export SOFT_SERVE_INITIAL_ADMIN_KEYS="''${ADMIN_PUBKEY}"
              exec ${lib.getExe config.services.soft-serve.package} serve
            ''
          );
          # Install the pre-receive.d protection hook onto protected repos present at
          # start; soft-serve-protect-repos.path covers repos created while running.
          ExecStartPre = "${installProtectionHook}/bin/wych-soft-serve-install-protection-hook";
        };
      };
      # Re-apply the protection hook when repos are created while soft-serve is running,
      # so a freshly created protected repo is protected without a restart (#85).
      paths.soft-serve-protect-repos = {
        description = "Install the pre-receive.d protection hook into newly created protected repos";
        pathConfig = {
          PathChanged = "/srv/soft-serve/repos";
          Unit = "soft-serve-install-protection-hook.service";
        };
        wantedBy = [ "multi-user.target" ];
      };
      services.soft-serve-install-protection-hook = {
        description = "Install the wych pre-receive.d protection hook into protected soft-serve repos";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${installProtectionHook}/bin/wych-soft-serve-install-protection-hook";
        };
      };
    };
  };
}
