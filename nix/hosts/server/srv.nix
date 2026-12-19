{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.wych.srv;

  # Must match DATA_VOLUME_DEVICE_NAME in cdk/lib/constructs/compute.ts (asserted below).
  # amazon-ec2-utils udev rules (enabled by amazon-image.nix) symlink each EBS NVMe disk
  # to the device name it was attached under, so this names exactly the CDK attachment
  # slot of the retained /srv volume, available in early boot without network access.
  cdkComputeSource = builtins.readFile ../../../cdk/lib/constructs/compute.ts;

  initScript = pkgs.writeShellApplication {
    name = "wych-srv-volume-init";
    runtimeInputs = with pkgs; [
      coreutils
      e2fsprogs
      gnused
      psmisc
      systemd
      util-linux
    ];
    text = ''
      DEVICE="${cfg.device}"

      # The volume is attached by a separate CfnVolumeAttachment after the instance
      # starts, so it routinely appears after early boot. Wait for exactly this slot.
      if ! udevadm wait --timeout=${toString cfg.waitSeconds} "$DEVICE"; then
        echo "ERROR: $DEVICE did not appear within ${toString cfg.waitSeconds}s; /srv stays unmounted." >&2
        exit 1
      fi

      REAL="$(readlink -f "$DEVICE")"
      MODEL="$(lsblk -dn -o MODEL "$REAL" | sed 's/[[:space:]]*$//')"
      if [[ "$MODEL" != "Amazon Elastic Block Store" ]]; then
        echo "ERROR: $DEVICE ($REAL) is not an EBS volume (model '$MODEL'); refusing to touch it." >&2
        exit 1
      fi

      ROOT_DISK="$(lsblk -no PKNAME "$(findmnt -n -o SOURCE /)" 2>/dev/null || true)"
      if [[ -n "$ROOT_DISK" && "$(basename "$REAL")" == "$ROOT_DISK" ]]; then
        echo "ERROR: $DEVICE resolves to the root disk ($REAL); refusing to touch it." >&2
        exit 1
      fi

      # Unfiltered low-level probe (filesystems AND partition tables). Without -s/-t
      # filters, blkid -p exits 2 only when the probe ran and found no signature at all;
      # any other non-zero status is an error and fails closed.
      rc=0
      PROBE="$(blkid -p -o export "$REAL")" || rc=$?
      case "$rc" in
        0)
          FS_TYPE="$(sed -n 's/^TYPE=//p' <<<"$PROBE")"
          PT_TYPE="$(sed -n 's/^PTTYPE=//p' <<<"$PROBE")"
          FS_LABEL="$(sed -n 's/^LABEL=//p' <<<"$PROBE")"
          if [[ "$FS_TYPE" == "ext4" && "$FS_LABEL" == "srv" && -z "$PT_TYPE" ]]; then
            echo "$DEVICE ($REAL) already carries ext4 label srv; nothing to do."
            exit 0
          fi
          echo "ERROR: $DEVICE ($REAL) carries an unexpected signature (type '$FS_TYPE', ptable '$PT_TYPE', label '$FS_LABEL'); refusing to mount or format it." >&2
          exit 1
          ;;
        2)
          # Independent second opinion: wipefs must also see zero signatures.
          SIGNATURES="$(wipefs --no-act --noheadings "$REAL")"
          if [[ -n "$SIGNATURES" ]]; then
            echo "ERROR: wipefs found signatures on $DEVICE ($REAL) that blkid did not; refusing to format." >&2
            exit 1
          fi
          echo "$DEVICE ($REAL) is a blank EBS volume; creating ext4 label srv."
          # A freshly appeared device is briefly held by udev's blkid probe and by the
          # mount's fsck; mkfs refuses while any holder exists. Wait (bounded) for the
          # device to be quiet first. The host VM test (#105) hit this race.
          i=0
          while fuser -s "$REAL" 2>/dev/null && [[ $i -lt 60 ]]; do
            i=$((i + 1))
            sleep 1
          done
          mkfs.ext4 -q -L srv -m 1 "$REAL"
          udevadm settle --timeout=30
          ;;
        *)
          echo "ERROR: blkid -p failed on $DEVICE ($REAL) with status $rc; refusing to format." >&2
          exit 1
          ;;
      esac
    '';
  };

  # State directories under /srv must be created on the mounted volume, never on the root
  # disk. systemd-tmpfiles-setup is ordered after srv.mount below; srv-tmpfiles re-applies
  # the /srv rules once the mount exists, for the case where the volume arrives late.
  consumerUnit = {
    requires = [ "srv-tmpfiles.service" ];
    after = [ "srv-tmpfiles.service" ];
    unitConfig.RequiresMountsFor = [ "/srv" ];
  };
in
{
  options.wych.srv = {
    device = lib.mkOption {
      type = lib.types.strMatching "/dev/(sd|xvd)[f-p]";
      default = "/dev/sdf";
      description = "EBS attachment device name of the retained /srv volume (matches CDK).";
    };

    waitSeconds = lib.mkOption {
      type = lib.types.ints.between 30 900;
      default = 300;
      description = "How long boot waits for the late-attached /srv volume before degrading.";
    };

    consumers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        systemd services that keep state on /srv. Each one requires the /srv mount and
        srv-tmpfiles, so none can ever start against an unmounted /srv.
      '';
    };
  };

  config = {
    wych.srv.consumers = [
      "postgresql"
      "stalwart"
      "soft-serve"
      "ntfy-sh"
      "caddy"
      "miniflux"
      "atuin"
      "backup"
    ];

    assertions = [
      {
        assertion = lib.hasInfix "DATA_VOLUME_DEVICE_NAME = '${cfg.device}'" cdkComputeSource;
        message = "wych.srv.device (${cfg.device}) must match DATA_VOLUME_DEVICE_NAME in cdk/lib/constructs/compute.ts.";
      }
    ]
    ++ map (name: {
      assertion =
        let
          unit = config.systemd.services.${name};
        in
        (unit.serviceConfig ? ExecStart) || unit.script != "";
      message = "wych.srv.consumers lists '${name}', but no such service is defined.";
    }) cfg.consumers;

    # Mounted by attachment slot, not by label, so a restored snapshot volume attached
    # alongside (also labelled srv) can never be mounted in its place.
    # nofail: a missing volume must degrade (stateful services fail closed and alert)
    # rather than drop the instance into emergency mode with no SSM agent to repair it.
    fileSystems."/srv" = {
      inherit (cfg) device;
      fsType = "ext4";
      options = [
        "defaults"
        "noatime"
        "nofail"
        # As long as srv-volume-init waits for the volume, so a volume attached late but
        # within waitSeconds still mounts (#151).
        "x-systemd.device-timeout=${toString cfg.waitSeconds}s"
        "x-systemd.requires=srv-volume-init.service"
        "x-systemd.after=srv-volume-init.service"
      ];
    };

    systemd.services = lib.genAttrs cfg.consumers (_: consumerUnit) // {
      # systemd auto-starts fsck on a mount's device the moment the device appears;
      # without this ordering fsck races srv-volume-init's mkfs on a blank late-attached
      # volume and mkfs refuses ("device apparently in use"). The host VM test (#105)
      # caught this race.
      "systemd-fsck@dev-${lib.removePrefix "/dev/" cfg.device}.service" = {
        after = [ "srv-volume-init.service" ];
      };

      # Waits for the exact /srv attachment slot and formats it only when it is a
      # provably blank EBS volume (the instance decision). Pulled in by srv.mount.
      srv-volume-init = {
        description = "Wait for the /srv EBS volume and format it if provably blank";
        after = [
          "systemd-udevd.service"
          "systemd-udev-trigger.service"
        ];
        before = [ "srv.mount" ];
        unitConfig = {
          DefaultDependencies = false;
          OnFailure = [ "notify-ntfy@%n.service" ];
        };
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          TimeoutStartSec = cfg.waitSeconds + 120;
          ExecStart = lib.getExe initScript;
        };
      };

      # Hold early tmpfiles until srv.mount settles (mounted, or failed after the bounded
      # wait), so /srv/* rules land on the volume rather than the root disk.
      systemd-tmpfiles-setup.after = [ "srv.mount" ];

      srv-tmpfiles = {
        description = "Apply /srv tmpfiles rules on the mounted data volume";
        requires = [ "srv.mount" ];
        after = [
          "srv.mount"
          "systemd-tmpfiles-setup.service"
        ];
        unitConfig = {
          RequiresMountsFor = [ "/srv" ];
          OnFailure = [ "notify-ntfy@%n.service" ];
        };
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${config.systemd.package}/bin/systemd-tmpfiles --create --prefix=/srv";
        };
      };
    };
  };
}
