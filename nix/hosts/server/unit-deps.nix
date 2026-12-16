{ config, lib, ... }:
let
  cfg = config.wych;

  # Hard dependency: Requires= propagates failure (dependants end as "dependency failed"
  # instead of starting without their inputs) and propagates explicit stops/restarts.
  # BindsTo= is deliberately avoided: it would stop sshd on any transient wg0 restart and
  # never start it again.
  hardDep = unit: {
    requires = [ unit ];
    after = [ unit ];
  };

  definedService =
    name:
    let
      unit = config.systemd.services.${name};
    in
    (unit.serviceConfig ? ExecStart) || unit.script != "";

  consumerAssertions =
    listName: names:
    map (name: {
      assertion = definedService name;
      message = "wych.${listName} lists '${name}', but no such service is defined.";
    }) names;
in
{
  options.wych = {
    secrets.consumers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Services that read /run/secrets and must not start unless selfhost-secrets succeeded.";
    };

    vpn.consumers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Services that bind 10.8.0.1 and must not start unless wg0 is up.";
    };
  };

  config = {
    wych = {
      secrets.consumers = [
        "wireguard-wg0"
        "sshd"
        "soft-serve"
        "ntfy-sh"
        "stalwart"
        "stalwart-apply"
        "miniflux"
        "miniflux-theme-sync"
        "backup"
        "backup-verify"
        "wych-digest"
      ];

      vpn.consumers = [
        "sshd"
        "soft-serve"
        "blocky"
      ];
    };

    assertions =
      consumerAssertions "secrets.consumers" cfg.secrets.consumers
      ++ consumerAssertions "vpn.consumers" cfg.vpn.consumers;

    systemd.services = lib.mkMerge [
      (lib.genAttrs cfg.secrets.consumers (_: hardDep "selfhost-secrets.service"))
      (lib.genAttrs cfg.vpn.consumers (_: hardDep "wireguard-wg0.service"))
    ];
  };
}
