{
  lib,
  pkgs,
  ports,
  ...
}:
{
  boot.kernel.sysctl."net.ipv4.ip_forward" = 1;

  # The nixpkgs module orders wireguard-wg0 before network.target (its postSetup may
  # resolve endpoint hostnames). wg0 has no endpoints here (peers are set by public
  # key), and wg0 requires selfhost-secrets (secrets consumer), which waits for
  # network-online.target after network.target: keeping `before network.target`
  # makes that a cycle, so wg0 never starts. The host VM test (#105) caught this.
  systemd.services.wireguard-wg0.before = lib.mkForce [ ];

  networking.wireguard.interfaces.wg0 = {
    ips = [ "10.8.0.1/24" ];
    listenPort = ports.public.wireguard;
    privateKeyFile = "/run/secrets/wg-server-private-key";

    # Load peer public keys from tmpfs /run/secrets so no client key material enters /nix/store.
    postSetup = ''
      set -euo pipefail
      if [[ -s /run/secrets/wg-peer-phone-pubkey ]]; then
        ${pkgs.wireguard-tools}/bin/wg set wg0 peer "$(cat /run/secrets/wg-peer-phone-pubkey)" allowed-ips 10.8.0.2/32
      fi
      if [[ -s /run/secrets/wg-peer-desktop-pubkey ]]; then
        ${pkgs.wireguard-tools}/bin/wg set wg0 peer "$(cat /run/secrets/wg-peer-desktop-pubkey)" allowed-ips 10.8.0.3/32
      fi
      if [[ -s /run/secrets/wg-peer-spare-pubkey ]]; then
        ${pkgs.wireguard-tools}/bin/wg set wg0 peer "$(cat /run/secrets/wg-peer-spare-pubkey)" allowed-ips 10.8.0.4/32
      fi
    '';
  };
}
