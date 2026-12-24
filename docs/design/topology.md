---
status: partly-built
decisions: []
areas: [hardening, secrets]
---

# 1. System Topology and Trust Boundaries

## 1.1 Network and Trust Zones

The clients are a terminal-first Linux or macOS desktop on split-tunnel WireGuard, with a full-tunnel profile on demand, and a de-Googled Android phone (CalyxOS or GrapheneOS) on full-tunnel WireGuard.

| Zone | Network / Interface | Permitted Traffic | Enforcement Layers |
|---|---|---|---|
| **Public Edge** | Internet -> Elastic IP (uplink ENI, e.g. `ens5`) | TCP `25`, `443` (TCP only; `mail.` public JMAP/DAV & `ntfy.` only), `465`, `587`, `993`; UDP `51820` (WireGuard). **No public TCP `22` or `80`.** | 1. AWS Security Group (6 rules, IPv4 only)<br>2. Native NixOS `networking.nftables` `input` allowlist<br>3. Reverse proxy public-path allowlists & wildcard DNS-01 TLS<br>4. Route 53 public health checks (`mail.` HTTPS/TCP25, `ntfy.` HTTPS) |
| **VPN Plane** | WireGuard `wg0` (`10.8.0.0/24`, server `10.8.0.1`) | Host `sshd` (`10.8.0.1:2222`), `soft-serve` SSH (`10.8.0.1:22`), Blocky DNS (`10.8.0.1:53`), Reverse proxy VPN-only hosts (`git.`, `rss.`, `photos-api.`, `atuin.`) & admin paths (`remote_ip 10.8.0.0/24`) | 1. Encrypted WireGuard tunnel<br>2. Native `nftables` (`iifname "wg0" ip saddr 10.8.0.0/24 accept`)<br>3. Uplink-only masquerade (`oifname "${uplinkInterface}"`, preserving `10.8.0.x` to local services)<br>4. Socket bind address (`10.8.0.1`)<br>5. Blocky split-horizon DNS -> `10.8.0.1` (VPN-only names absent from Route 53)<br>6. Reverse proxy `@vpn remote_ip 10.8.0.0/24` |
| **Host Loopback (`127.0.0.1`)** | 9 native NixOS systemd services | Reverse proxy -> upstreams (`127.0.0.1:*`); shared PostgreSQL (`/run/postgresql` for Ente, Miniflux, Atuin); internal SMTP `:587` to Stalwart (`ente@`); host alerts & digest -> `127.0.0.1:2586` (ntfy) | Systemd sandboxing (`ProtectSystem=strict`, `NoNewPrivileges`, exposure `<= 4.0` unless `HARDEN-6` allows more, `HARDEN-3`); `/run/secrets` tmpfs (`0400`, `SECRETS-3`); zero public container ports |
| **AWS Control Plane & Direct Client S3** | IAM + VPC S3 Gateway Endpoint + IMDSv2 (host); direct HTTPS + `rclone crypt` (devices) | Host: S3 R/W on server buckets (`ente-photos`, `mail-blobs`, `ec2-backups`), read on `${bucketPrefix}-nix-cache`, SSM `/secrets` reads, Route 53 `_acme-challenge` TXT, CloudWatch metrics & read-only Cost Explorer/CloudWatch for weekly digest. Devices: Bedrock + encrypted S3 (`-drive`, `-archive`) via IAM Identity Center | `EC2-WychHollow-Role` has explicit `Deny` on S3 version deletion and **zero** access to `-drive`, `-drive-replica`, `-archive`, or `-ente-photos-replica`; IMDSv2 hop limit `1` (zero containers); GitHub OIDC deploy role scoped strictly to `main` |

```mermaid
flowchart TB
    subgraph Internet["Public Internet"]
        PubUser["Public / UnifiedPush / Mail Client"]
        ExtMTA["External MTA"]
    end

    subgraph VPN["WireGuard Tunnel (10.8.0.0/24)"]
        VpnPeer["Desktop (10.8.0.3) / Phone (10.8.0.2)"]
    end

    subgraph Host["wych - EC2 t4g.medium (NixOS nixos-26.11, wg0: 10.8.0.1)"]
        Blocky["Blocky DNS (10.8.0.1:53)"]
        Sshd["Host sshd (10.8.0.1:2222)"]
        SoftServeSsh["soft-serve SSH (10.8.0.1:22)"]
        Caddy["Caddy (:443/tcp only, *.example.com DNS-01)"]
        StalwartMail["Stalwart 1.x (:25, :465, :587, :993)"]

        subgraph Loopback["Host Loopback (127.0.0.1 / /run/postgresql)"]
            SoftServeHttp["soft-serve HTTP (127.0.0.1:23232)"]
            StalwartHttp["Stalwart HTTP/DAV/JMAP (127.0.0.1:8080)"]
            EnteMuseum["Ente museum API (127.0.0.1:8082)"]
            Miniflux["Miniflux RSS (127.0.0.1:8081)"]
            Atuin["Atuin sync (127.0.0.1:8888)"]
            Ntfy["ntfy (127.0.0.1:2586)"]
            Postgres["PostgreSQL 19 (/run/postgresql)"]
        end
    end

    VpnPeer -->|"DNS query"| Blocky
    Blocky -.->|"Resolves public + VPN hostnames -> 10.8.0.1"| VpnPeer
    VpnPeer -->|"Admin SSH 10.8.0.1:2222"| Sshd
    VpnPeer -->|"Git SSH 10.8.0.1:22"| SoftServeSsh
    VpnPeer -->|"HTTPS 10.8.0.1:443 (src 10.8.0.x preserved)"| Caddy
    PubUser -->|"HTTPS EIP:443 (mail. public + ntfy. only)"| Caddy
    ExtMTA -->|"SMTP :25"| StalwartMail

    Caddy -->|"VPN only: git."| SoftServeHttp
    Caddy -->|"Public DAV/JMAP + VPN admin"| StalwartHttp
    Caddy -->|"VPN only: photos-api."| EnteMuseum
    Caddy -->|"VPN only: rss."| Miniflux
    Caddy -->|"VPN only: atuin."| Atuin
    Caddy -->|"Public: ntfy."| Ntfy
    EnteMuseum --> Postgres
    Miniflux --> Postgres
    Atuin --> Postgres
```
