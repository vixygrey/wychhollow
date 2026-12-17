# VM test for the wych host (#105). Boots the real server configuration in QEMU with AWS
# stubbed out (fixture secrets instead of SSM/IMDS, no SSM agent) and the /srv data disk
# hot-plugged late, then asserts:
#
#   - /srv mounts from the late disk and every stateful consumer is hard-ordered after it;
#   - /run/secrets is 0711 and the admin authorized keys are readable by the wych user only;
#   - sshd accepts the admin key on the WireGuard address 10.8.0.1 and nowhere else;
#   - soft-serve rejects a force-push and default-branch deletion on a protected repo,
#     including one created while the service is running;
#   - a failed selfhost-secrets blocks its dependants from starting.
#
# Exposed as checks.aarch64-linux.host-vm-test (the guest is the aarch64 serverSystem, so
# it only runs natively on ARM CI; #104) and executed by `nix flake check`.
{
  nixpkgs,
  serverModules,
  serverSpecialArgs,
}:
let
  inherit (nixpkgs) lib;
in
{
  name = "wych-host-boot";

  # GitHub's ARM runners have no /dev/kvm; run the VM under TCG emulation instead.
  requiredFeatures.kvm = false;

  # Make the flake's specialArgs (inputs, ports, hostnames, hardening, flakeRev)
  # available to the server modules inside the VM.
  node.specialArgs = serverSpecialArgs;

  nodes.server =
    { pkgs, ... }:
    let
      # Fixture replacement for `wych secrets`: materializes the SECRET_SPECS allowlist
      # with test-only values (freshly generated keys, fixed test passwords), so the
      # boot makes no AWS call. Touching /run/wych-test-fail-secrets makes it fail, to
      # exercise the selfhost-secrets dependency blocking below.
      stubSecrets = pkgs.writeShellApplication {
        name = "wych-test-stub-secrets";
        runtimeInputs = with pkgs; [
          coreutils
          openssh
          wireguard-tools
        ];
        text = ''
          set -euo pipefail
          OUT=/run/secrets
          if [[ -e /run/wych-test-fail-secrets ]]; then
            echo "stub: forced selfhost-secrets failure" >&2
            exit 1
          fi
          umask 077
          chmod 0711 "$OUT"

          wg genkey > "$OUT/wg-server-private-key"
          ssh-keygen -q -t ed25519 -N "" -f /run/wych-test-ssh-host
          mv /run/wych-test-ssh-host "$OUT/ssh-host-ed25519-key"
          ssh-keygen -q -t ed25519 -N "" -f /run/wych-test-admin
          cp /run/wych-test-admin.pub "$OUT/ssh-admin-authorized-keys"
          mv /run/wych-test-admin /run/wych-test-admin-key
          ssh-keygen -q -t ed25519 -N "" -f /run/wych-test-softserve
          cp /run/wych-test-softserve.pub "$OUT/soft-serve-admin-pubkey"
          mv /run/wych-test-softserve /run/wych-test-softserve-key

          printf 'tk_wychhosttest' > "$OUT/ntfy-server-token"
          # miniflux-admin is a systemd EnvironmentFile (KEY=VALUE), not htpasswd format.
          printf 'ADMIN_USERNAME=owner\nADMIN_PASSWORD=test-secret-pass\n' > "$OUT/miniflux-admin"
          printf 'test-restic-password' > "$OUT/restic-password"
          printf 'test-stalwart-admin' > "$OUT/stalwart-admin-password"
          printf 'ses-smtp-user' > "$OUT/stalwart-ses-smtp-user"
          printf 'ses-smtp-password' > "$OUT/stalwart-ses-smtp-password"
          printf 'test-ente-smtp-password' > "$OUT/ente-smtp-password"
          printf 'test-atuin-db-password' > "$OUT/atuin-db-password"
          printf 'test-ente-db-password' > "$OUT/ente-db-password"
          printf 'test-ente-key-encryption' > "$OUT/ente-key-encryption"
          printf 'test-ente-key-hash' > "$OUT/ente-key-hash"
          printf 'test-ente-jwt-secret' > "$OUT/ente-jwt-secret"
          printf 'test-ente-smtp-password' > "$OUT/ente-smtp-password"
          # Keep ntfy's config loadable: the access line must not reference users that
          # no auth-users entry provisions (the real SSM values add password hashes).
          printf 'NTFY_AUTH_ACCESS=*:up*:write-only\n' > "$OUT/ntfy.env"

          chown root:root "$OUT/wg-server-private-key" "$OUT/ssh-host-ed25519-key" "$OUT/ntfy-server-token" "$OUT/ente-smtp-password"
          chown 1000:1000 "$OUT/ssh-admin-authorized-keys"
          chown 2002:2002 "$OUT/soft-serve-admin-pubkey"
          chown 2003:2003 "$OUT/ntfy.env"
          chown 2001:2001 "$OUT/stalwart-admin-password" "$OUT/stalwart-ses-smtp-user" "$OUT/stalwart-ses-smtp-password"
          chown 2008:2008 "$OUT/miniflux-admin"
          chown 2009:2009 "$OUT/atuin-db-password"
          chown 2007:2007 "$OUT/ente-db-password" "$OUT/ente-key-encryption" "$OUT/ente-key-hash" "$OUT/ente-jwt-secret" "$OUT/ente-smtp-password"
          chown 2010:2010 "$OUT/restic-password"
          chmod 0400 "$OUT"/*
          echo "stub: fixture secrets materialized into $OUT"
        '';
      };

      # VM variant of srv-volume-init: waits for the hot-plugged /dev/vdb and formats
      # it when provably blank. The EBS model guard of the real init script cannot apply
      # to a QEMU disk.
      vmSrvVolumeInit = pkgs.writeShellApplication {
        name = "wych-test-srv-volume-init";
        runtimeInputs = with pkgs; [
          coreutils
          e2fsprogs
          psmisc
          systemd
          util-linux
        ];
        text = ''
          set -euo pipefail
          DEVICE=/dev/vdb
          if ! udevadm wait --timeout=180 "$DEVICE"; then
            echo "ERROR: $DEVICE did not appear within 180s; /srv stays unmounted." >&2
            exit 1
          fi
          REAL="$(readlink -f "$DEVICE")"
          rc=0
          blkid -p "$REAL" >/dev/null 2>&1 || rc=$?
          if [[ $rc -eq 0 ]]; then
            echo "$DEVICE already carries a filesystem; nothing to do."
            exit 0
          fi
          if [[ $rc -ne 2 ]]; then
            echo "ERROR: blkid -p failed on $REAL with status $rc" >&2
            exit 1
          fi
          # Same holder race as the real srv-volume-init (udev blkid probe / fsck).
          i=0
          while fuser -s "$REAL" 2>/dev/null && [[ $i -lt 60 ]]; do
            i=$((i + 1))
            sleep 1
          done
          mkfs.ext4 -q -L srv -m 1 "$REAL"
          udevadm settle --timeout=30
        '';
      };

      # Node-level overrides: plain BIOS QEMU VM (not a Graviton UEFI instance), no AWS
      # services, /srv on the hot-plugged /dev/vdb, fixture secrets instead of SSM.
      testModule = {
        ec2.efi = lib.mkForce false;
        boot = {
          loader.grub.device = lib.mkForce "/dev/vda";
          initrd.availableKernelModules = lib.mkForce [
            "9p"
            "9pnet"
            "9pnet_virtio"
            "nvme"
            "overlay"
            "virtio_blk"
            "virtio_console"
            "virtio_net"
            "virtio_pci"
            "virtiofs"
          ];
          kernelModules = [ "wireguard" ];
        };
        virtualisation = {
          diskSize = lib.mkForce (4 * 1024);
          memorySize = lib.mkForce 3072;
          cores = lib.mkForce 2;
          # The /srv disk is declared at qemu start with if=none and attached later via
          # `device_add` in the test script, simulating the late CfnVolumeAttachment.
          # pcie.0 does not support hotplug on the aarch64 virt machine, so the disk is
          # attached through a dedicated pcie-root-port.
          qemu.options = [
            "-drive"
            "file=/tmp/wych-test-srv.img,if=none,id=srvdisk,format=raw"
            "-device"
            "pcie-root-port,id=pcieport,bus=pcie.0"
          ];
          # qemu-vm replaces config.fileSystems with virtualisation.fileSystems, so the
          # mounts the test asserts on must be declared here. Neither is baked into the
          # disk image: /srv comes from the hot-plugged /dev/vdb and /run/secrets is tmpfs.
          fileSystems = {
            "/srv" = {
              device = "/dev/vdb";
              fsType = "ext4";
              options = [
                "defaults"
                "noatime"
                "nofail"
                "x-systemd.device-timeout=2min"
                "x-systemd.requires=srv-volume-init.service"
                "x-systemd.after=srv-volume-init.service"
              ];
            };
            "/run/secrets" = {
              device = "tmpfs";
              fsType = "tmpfs";
              options = [
                "nosuid"
                "nodev"
                "noexec"
                "mode=0711"
                "size=16M"
              ];
            };
          };
        };

        services.amazon-ssm-agent.enable = lib.mkForce false;

        systemd.services = {
          fetch-ec2-metadata.wantedBy = lib.mkForce [ ];
          srv-volume-init.serviceConfig.ExecStart = lib.mkForce (lib.getExe vmSrvVolumeInit);
          selfhost-secrets.serviceConfig.ExecStart = lib.mkForce (lib.getExe stubSecrets);
          # VM counterpart of the srv.nix fsck ordering: the VM's /srv disk is /dev/vdb,
          # not cfg.device, so its fsck unit must wait for srv-volume-init too.
          "systemd-fsck@dev-vdb.service".after = [ "srv-volume-init.service" ];
        };

        # The test drives sshd and soft-serve over wg0, and re-applies the Stalwart
        # plan, from inside the VM.
        environment.systemPackages = with pkgs; [
          curl
          iproute2
          openssh
          stalwart-cli
          util-linux
        ];
      };
    in
    {
      imports = serverModules ++ [ testModule ];
    };

  testScript = ''
    # Create the blank /srv disk image before qemu opens it, then attach it while early
    # boot is still waiting for the device, the way the CfnVolumeAttachment delivers the
    # volume after the instance starts on EC2.
    with open("/tmp/wych-test-srv.img", "wb") as f:
        f.truncate(1024 ** 3)
    server.start()
    print(server.send_monitor_command("device_add virtio-blk-pci,drive=srvdisk,bus=pcieport,id=srvdev"))
    server.wait_until_succeeds("test -b /dev/vdb", timeout=120)

    server.wait_for_unit("run-secrets.mount")
    server.wait_for_unit("selfhost-secrets.service")
    server.wait_for_unit("srv.mount")
    server.wait_for_unit("wireguard-wg0.service")
    server.wait_for_unit("multi-user.target")

    # (a) /srv is mounted from the late disk, and every stateful consumer hard-requires
    # the mount (plus srv-tmpfiles) before it can start.
    server.succeed("findmnt -n -o SOURCE /srv | grep -q /dev/vdb")
    for unit in ["postgresql", "stalwart", "soft-serve", "ntfy-sh", "caddy", "miniflux", "atuin", "backup"]:
        server.succeed(f"systemctl show {unit}.service -p RequiresMountsFor | grep -q /srv")
        server.succeed(f"systemctl show {unit}.service -p Requires,After | grep -q srv-tmpfiles.service")
    for unit in ["postgresql", "soft-serve", "ntfy-sh", "miniflux", "atuin", "blocky", "sshd"]:
        server.wait_for_unit(f"{unit}.service")

    # (b) /run/secrets is traverse-only 0711; the admin authorized keys are 0400 wych and
    # readable by the wych user; root-owned key material is not.
    server.succeed('test "$(stat -c %a /run/secrets)" = 711')
    server.succeed('test "$(stat -c "%a %U %G" /run/secrets/ssh-admin-authorized-keys)" = "400 wych wych"')
    server.succeed("runuser -u wych -- test -r /run/secrets/ssh-admin-authorized-keys")
    server.fail("runuser -u wych -- test -r /run/secrets/wg-server-private-key")

    # (c) sshd answers on the WireGuard address only and accepts the admin key there.
    server.succeed("ip -4 addr show wg0 | grep -q 'inet 10.8.0.1/24'")
    server.succeed("ss -tln | grep -q '10.8.0.1:2222'")
    server.fail("ss -tln | grep -qE '0.0.0.0:2222|\\[::\\]:2222'")
    server.succeed(
        "ssh -i /run/wych-test-admin-key -p 2222 -o StrictHostKeyChecking=no "
        "-o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes wych@10.8.0.1 'echo ssh-ok' | grep -q ssh-ok"
    )

    # (d) soft-serve runs on wg0, accepts the admin key, and rejects a force-push and a
    # default-branch deletion on a protected repo created while the service is running.
    server.wait_for_unit("soft-serve.service")
    # Diagnostics first: exact port match ('10.8.0.1:22' also matches sshd's :2222).
    print("wg0:", server.execute("ip -4 addr show wg0"))
    print("listeners:", server.execute("ss -tlnp"))
    svc_pid = server.execute("systemctl show -p MainPID --value soft-serve.service")[1].strip()
    print("soft-serve props:", server.execute("systemctl show soft-serve.service --no-pager -p PrivateNetwork,PrivateUsers,NetworkNamespacePath,RestrictAddressFamilies,CapabilityBoundingSet,AmbientCapabilities"))
    print("svc-netns listeners:", server.execute(f"nsenter -t {svc_pid} -n ss -tlnp 2>&1 || true"))
    print("main-netns :22:", server.execute("ss -tlnH 'sport = :22' 2>&1 || true"))
    print("soft-serve journal:", server.execute("journalctl -u soft-serve.service -n 200 --no-pager 2>&1 | tail -40"))
    server.succeed("ss -tlnH 'sport = :22' | grep -q '10.8.0.1:22'")
    SSH="ssh -i /run/wych-test-softserve-key -p 22 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes"
    server.wait_until_succeeds(f"{SSH} admin@10.8.0.1 repo create secrets", timeout=90)
    server.wait_until_succeeds(
        "test -x /srv/soft-serve/repos/secrets.git/hooks/pre-receive.d/00-wych-protect",
        timeout=120,
    )
    server.succeed(f"cd /tmp && rm -rf secrets && GIT_SSH_COMMAND='{SSH}' git clone ssh://admin@10.8.0.1/secrets")
    server.succeed(
        "cd /tmp/secrets && git config user.email test@example.com && git config user.name test "
        "&& git checkout -b main && echo v1 > file && git add file && git commit -m init"
    )
    server.succeed(f"cd /tmp/secrets && GIT_SSH_COMMAND='{SSH}' git push -u origin main")
    # A fast-forward push still works.
    server.succeed("cd /tmp/secrets && echo v2 > file && git commit -am update")
    server.succeed(f"cd /tmp/secrets && GIT_SSH_COMMAND='{SSH}' git push origin main")
    # A non-fast-forward (force) push is rejected.
    server.succeed("cd /tmp/secrets && git reset --hard HEAD~1 && echo rewritten > file && git commit -am rewrite")
    server.fail(f"cd /tmp/secrets && GIT_SSH_COMMAND='{SSH}' git push --force origin main")
    # Deleting the protected default branch is rejected.
    server.fail(f"cd /tmp/secrets && GIT_SSH_COMMAND='{SSH}' git push origin :main")

    # (e) A failed selfhost-secrets blocks its dependants from starting, and clearing the
    # failure lets them start again.
    server.succeed("touch /run/wych-test-fail-secrets")
    server.succeed("systemctl stop sshd.service soft-serve.service")
    server.succeed("systemctl restart selfhost-secrets.service || true")
    server.succeed("systemctl is-failed selfhost-secrets.service")
    server.fail("systemctl start sshd.service")
    server.fail("systemctl start soft-serve.service")
    server.succeed("rm /run/wych-test-fail-secrets")
    server.succeed("systemctl reset-failed")
    server.succeed("systemctl start selfhost-secrets.service sshd.service soft-serve.service")
    server.wait_for_unit("selfhost-secrets.service")
    server.wait_for_unit("sshd.service")
    server.wait_for_unit("soft-serve.service")

    # (f) Stalwart 1.x boots on the generated config.json, the declarative plan applies
    # idempotently, and the SMTP/IMAP/HTTP listeners answer (#122). ACME/S3/SES are inert
    # in the VM (no AWS), so only listener binding and plan application are asserted.
    server.wait_for_unit("stalwart.service")
    server.wait_for_unit("stalwart-apply.service")
    for port in [25, 465, 587, 993]:
        server.succeed(f"ss -tlnH 'sport = :{port}' | grep -q '\\[::\\]:{port}'")
    server.succeed("ss -tlnH 'sport = :8080' | grep -q '127.0.0.1:8080'")
    server.succeed("curl -fsS http://127.0.0.1:8080/api >/dev/null")
    # Applying the plan a second time is a no-op (upsert/update ops converge).
    server.succeed(
        "STALWART_URL=http://127.0.0.1:8080/api STALWART_USER=admin "
        "STALWART_PASSWORD=$(cat /run/secrets/stalwart-admin-password) "
        "stalwart-cli apply --file /run/stalwart-apply/plan.ndjson --quiet"
    )
    # The rendered plan exists only in tmpfs and carries the substituted secrets,
    # while the /nix/store template keeps placeholders (NFR-SEC-008).
    server.succeed("test -f /run/stalwart-apply/plan.ndjson")
    server.succeed("grep -q 'ses-smtp-password' /run/stalwart-apply/plan.ndjson")
    server.fail("grep -q '@SES_SMTP_PASSWORD@' /run/stalwart-apply/plan.ndjson")
    # The /nix/store template keeps the placeholder; only the tmpfs render has the value.
    server.succeed("grep -q '@SES_SMTP_PASSWORD@' /etc/stalwart/plan.ndjson.in")
  '';
}
