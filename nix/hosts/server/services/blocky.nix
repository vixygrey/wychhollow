{
  config,
  lib,
  ports,
  hostnames,
  ...
}:
let
  inherit (config.wych.site) domain;
  vpnIp = "10.8.0.1";
in
{
  # Split-horizon DNS resolver strictly on WireGuard 10.8.0.1:53 (NET-7, the public-surface decision).
  # Maps BOTH public (mail, ntfy, autoconfig) and vpn-only (git, rss, photos-api, atuin) hostnames
  # from nix/lib/hostnames.nix to 10.8.0.1 so clients never hairpin through AWS EIP.
  services.blocky = {
    enable = true;
    enableConfigCheck = true;
    settings = {
      ports = {
        dns = "${vpnIp}:${toString ports.vpn.blocky}";
      };
      upstreams = {
        groups = {
          default = [
            "https://dns.quad9.net/dns-query"
            "https://cloudflare-dns.com/dns-query"
          ];
        };
      };
      bootstrapDns = [
        {
          upstream = "https://dns.quad9.net/dns-query";
          ips = [
            "9.9.9.9"
            "149.112.112.112"
          ];
        }
      ];
      customDNS = {
        customTTL = "5m";
        mapping = hostnames.blockyMapping domain vpnIp;
      };
      blocking = {
        denylists = {
          ads = [
            "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
            "https://small.oisd.nl/domainswild"
          ];
        };
        clientGroupsBlock = {
          default = [ "ads" ];
        };
      };
      caching = {
        minTime = "5m";
        maxTime = "30m";
        prefetching = true;
      };
      # Privacy-first: disable query logging so browsing DNS queries are never persisted (docs/requirements/privacy.md).
      queryLog = {
        type = "none";
      };
    };
  };

  systemd.services.blocky = {
    unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];
    serviceConfig = {
      MemoryMax = lib.mkDefault "160M";
    };
  };
}
