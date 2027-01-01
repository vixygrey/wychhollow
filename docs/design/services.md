---
status: partly-built
decisions: [certificates, client-docs, ente-s3-auth, file-storage, instance, mail-storage, nixos-host, pinned-dependencies, public-surface, rust-components, services]
specs: [capacity, hardening, privacy]
---

# Native services, sandboxing, and the theme

## 4. Native NixOS Services, Systemd Sandboxing, and Estate Theme

### 4.1 Native Module Matrix, Memory Budget (~1.3 GB), and Systemd Hardening (`HARDEN-1`, `HARDEN-3`, `CAP-1`)

- **100% Native NixOS Modules (Zero OCI Containers):** Dropping FreshRSS, Linkding, and Ente web leaves every host service on a native `nixos-26.11` module. [rust-components](../decisions/rust-components.md) C4 (`youki`) is N/A unless an OCI container is added later.
- **If a container is ever needed:** it is declared through `virtualisation.oci-containers` with the Podman backend, pinned to a version and `@sha256:` digest, and its image changes only through a reviewed pull request ([pinned-dependencies](../decisions/pinned-dependencies.md)).
- **Hardening preset (`nix/lib/hardening.nix`):** Every native service applies `ProtectSystem = "strict"`, `PrivateTmp = true`, `NoNewPrivileges = true`, `ProtectHome = true`, `ProtectKernelTunables = true`, `ProtectControlGroups = true`, minimal `CapabilityBoundingSet`, `ReadWritePaths = [ "/srv/<service>" ]`, `MemoryMax = "<cap>"`, `OnFailure = [ "notify-ntfy@%n.service" ]` (except `ntfy-sh`), and `DynamicUser = true` where persistent ownership permits. Target `systemd-analyze security <unit>` exposure score `<= 4.0`.
- **Loopback Port Registry (`nix/lib/ports.nix`):** Single attrset defining every loopback/VPN service port (`stalwartHttp = 8080`, `miniflux = 8081`, `enteMuseum = 8082`, `atuin = 8888`, `ntfy = 2586`, `softServeHttp = 23232`, `softServeSsh = 22`, `sshd = 2222`, `blocky = 53`) with an evaluation-time Nix assertion that fails `nix flake check` when two services in one group share a port (HOST-14).
- **Verified `nixos-26.11` Service Matrix & ~1.3 GB Memory Budget:**

| Service | NixOS Module (`nixos-26.11`) | `MemoryMax` | Exposure / Listener | State Dir (`/srv`) | Notes |
|---|---|---|---|---|---|
| **Reverse Proxy** | `services.caddy` (`2.11.9`, Route 53 DNS-01) | `64M` | Public `:443/tcp` (`mail.`, `ntfy.`); VPN `:443/tcp` (`git.`, `rss.`, `photos-api.`, `atuin.`) | `/srv/caddy` | `httpPort = null`; wildcard `*.<domain>` cert; themed HTML error pages; `ferron` deferred in App. A |
| **Stalwart** | `services.stalwart` *(1.x overlay in `nix/pkgs/`)* | `384M` | Public `:25,:465,:587,:993`; `127.0.0.1:8080` | `/srv/stalwart` + S3 `mail-blobs` | ACME DNS-01 ([certificates](../decisions/certificates.md)); S3 blobs; SES `:587`; CalDAV VTODO tasks; `/healthz/live` |
| **Git Hosting** | `services.soft-serve` (`0.12.4`) | `64M` | VPN `10.8.0.1:22` (SSH); `127.0.0.1:23232` (HTTPS Git) | `/srv/soft-serve` | Secrets, Obsidian vault, `chezmoi`, private repos; `pre-receive` hook; per-device users |
| **ntfy** | `services.ntfy-sh` (`2.38.3`) | `48M` | Public `ntfy.` (via proxy); `127.0.0.1:2586` | `/srv/ntfy` | `environmentFile = "/run/secrets/ntfy.env"`; UnifiedPush `*:up*:wo`, `server` (`alerts`/`digest`), `desktop` (`agents`/`alerts`) |
| **Blocky DNS** | `services.blocky` (`0.20.0`) | `160M` | VPN `10.8.0.1:53` (TCP/UDP) | — | Pinned to `nixos-26.11` `0.20.0` (overlay if newer features needed); split-horizon from tagged list |
| **Ente API** | `services.ente` (`museum` only; web dropped) | `192M` | VPN `photos-api.` (`127.0.0.1:8082`) | S3 `ente-photos` + Postgres | API-only; IMDSv2 test ([ente-s3-auth](../decisions/ente-s3-auth.md)); SMTP OTP via Stalwart |
| **PostgreSQL** | `services.postgresql` (`postgresql_19`) | `256M` | Local `/run/postgresql` socket only | `/srv/postgresql` | Shared DB for Ente, Miniflux, and Atuin (`pg_dumpall` nightly) |
| **Miniflux** | `services.miniflux` (`2.3.6`) | `64M` | VPN `rss.` (`127.0.0.1:8081`) | Postgres (`miniflux` DB) | Native + Fever + GReader APIs; Estate CSS via API |
| **Atuin** | `services.atuin` (`18.26.0`) | `64M` | VPN `atuin.` (`127.0.0.1:8888`) | Postgres (`atuin` DB) | E2E encrypted shell history; `openRegistration = false` |
| **Core Infra** | `wireguard`, `nftables`, `openssh` (`10.8.0.1:2222`), `amazon-ssm-agent`, `chrony`, `journald`, `backup.nix`, `wych` | OS | UDP `51820`; VPN `10.8.0.1:2222` | `/srv/_dumps` -> S3 | Total service caps = **1,296 MB (~1.3 GB)**; Phase 5 7-day sizing check for `t4g.small` option |

### 4.2 Blocky Split-Horizon DNS (`nix/hosts/server/services/blocky.nix`)

- Listens on `10.8.0.1:53` (TCP/UDP), with `Requires=` + `After=wireguard-wg0.service` (`wych.vpn.consumers`).
- `customDNS.mapping` is generated directly in Nix from `nix/lib/hostnames.nix` (matching CDK's tagged `serviceHostnames` list): maps **both** `public` (`mail`, `ntfy`) and `vpn` (`git`, `rss`, `photos-api`, `atuin`) names to `10.8.0.1`.
- Upstreams: DoH, Quad9 first (`https://dns.quad9.net/dns-query`) and Cloudflare second (`https://cloudflare-dns.com/dns-query`); blocklists: StevenBlack + OISD, so a blocked name answers `0.0.0.0` or `NXDOMAIN`.

### 4.3 Reverse Proxy & Wildcard DNS-01 TLS (`nix/hosts/server/services/caddy.nix`, Appendix A)

- **Active proxy:** `services.caddy` (`2.11.9`) with `httpPort = null` (no port `80`), terminating `:443/tcp` only (`protocols h1 h2`, zero HTTP/3 UDP `443`, access logs disabled per `PRIV-2`).
- **Wildcard Certificate (`*.<domain>`, plus the apex if needed, via DNS-01):** Obtained via `pkgs.caddy.withPlugins` (`github.com/caddy-dns/route53`) or NixOS native `security.acme` (`dnsProvider = "route53"`, `useACMEHost`) using the instance role's `_acme-challenge.*` `TXT`-only IAM scope. CT logs expose only `*.<domain>`, hiding internal subdomains (`git.`, `rss.`, `photos-api.`, `atuin.`).
- **Routing & Access Policy:**
  - `mail.<domain>` (public): `301` redirects `/.well-known/caldav` -> `/dav/cal/` and `/.well-known/carddav` -> `/dav/card/`; allowlists only `/.well-known/*`, `/jmap*`, `/dav/*`, `/auth/*`, and `/healthz/live` (unauthenticated Stalwart liveness probe for Route 53) off-VPN; gates `/admin*` and `/` to `@vpn` (`remote_ip 10.8.0.0/24`, else `404`); forwards direct TCP peer `X-Forwarded-For` to `127.0.0.1:8080`.
  - `ntfy.<domain>` (public): proxies to `127.0.0.1:2586` with unbuffered WebSocket/SSE streaming (>= 1 hour).
  - `git.<domain>` (VPN-only): requires `@vpn` (else `404`), proxies HTTPS Git to `127.0.0.1:23232`.
  - `rss.<domain>` (VPN-only): requires `@vpn` (else `404`), proxies to `127.0.0.1:8081` (Miniflux).
  - `photos-api.<domain>` (VPN-only): requires `@vpn` (else `404`), proxies unbuffered uploads/downloads to `127.0.0.1:8082` (Ente `museum`).
  - `atuin.<domain>` (VPN-only): requires `@vpn` (else `404`), proxies to `127.0.0.1:8888`.
  - Caddy serves no other site: an evaluation-time assertion fails the build if `services.caddy.virtualHosts` holds a name that isn't in `nix/lib/hostnames.nix`, and `loadConfig()` and `hostnames.nix` both refuse a `public` tag on any name but `mail` and `ntfy`. There is no `autoconfig.<domain>` site; mail clients are set up from the documented endpoints and SRV records ([client-docs](../decisions/client-docs.md)).
  - Static Estate HTML error pages (`403`, `404`, `502`, maintenance) generated from `palette.json` (`§4.10`) served via `handle_errors` with zero external assets.
- Validated in CI via `caddy validate --config ... --adapter caddyfile`.

### 4.4 `soft-serve` VPN-Only Git Hosting (`nix/hosts/server/services/soft-serve.nix`, [services](../decisions/services.md))

- Native `services.soft-serve` (`0.12.4`) replaces Forgejo, and the Obsidian vault and `chezmoi` dotfiles move onto it off GitHub. With WireGuard down, Git clients fail; there is no public fallback. State in `/srv/soft-serve` (SQLite DB + bare repositories) under pinned UID/GID:
  - `ssh.listen_addr = "10.8.0.1:22"` (`CAP_NET_BIND_SERVICE` only; `Requires=` + `After=wireguard-wg0.service` via `wych.vpn.consumers`).
  - `http.listen_addr = "127.0.0.1:23232"`, `http.public_url = "https://git.<domain>"` (proxied over VPN for token-authenticated HTTPS Git, supporting Obsidian mobile Git).
  - `git.enabled = false` (git-daemon off); `anon_access = "no-access"`.
- **Per-Device User Model:** Owner is admin (`initial_admin_keys`). Each device receives a dedicated `soft-serve` user added as a read-write collaborator **only** on the repositories that device requires (e.g. phone gets secrets repo + Obsidian vault, not `chezmoi`). Lost-device revocation deletes that single user.
- **Server-Side Hooks (flake-managed & CI-tested):**
  - `pre-receive` hook rejects non-fast-forward updates and ref deletions on the default branch for the secrets repo, Obsidian vault, and `chezmoi` dotfiles repo. Tested in CI against a throwaway bare repository.
  - Optional `post-receive` mirror hook pushes explicitly allowlisted repos to GitHub (disabled by default).
- **Welcome README:** `config` repo README renders a small 🍄 Estate banner and repository index.

### 4.5 `ntfy` 2.x Declarative Auth, UnifiedPush, `agents` & `digest` (`nix/hosts/server/services/ntfy.nix`)

- Native `services.ntfy-sh` (`2.38.3`) listening on `127.0.0.1:2586` (proxied publicly at `https://ntfy.<domain>` and called locally by `wych` and `OnFailure` units), state in `/srv/ntfy`.
- **Secret delivery (zero secrets in `/nix/store`):** `services.ntfy-sh.settings` contains only non-secret fields (`base-url`, `listen-http = "127.0.0.1:2586"`, `behind-proxy = true`, `auth-default-access = "deny-all"`, `enable-signup = false`). Because `ntfy` validates access tokens in plaintext (only passwords are bcrypt), `wych secrets` renders `/run/secrets/ntfy.env` (`0400`, owned by `ntfy-sh`), loaded via `services.ntfy-sh.environmentFile = "/run/secrets/ntfy.env"`, setting:
  - `NTFY_AUTH_USERS`: `admin:<bcrypt>:admin,server:<bcrypt>:user,desktop:<bcrypt>:user`
  - `NTFY_AUTH_ACCESS`: `*:up*:write-only,server:alerts:wo,server:digest:wo,desktop:agents:wo,desktop:alerts:wo`
  - `NTFY_AUTH_TOKENS`: `server:<server_token>:host-alerts,desktop:<desktop_token>:desktop`
- The `desktop` token is write-only on `agents` and `alerts` (serving both AI harness pushes and desktop `rclone bisync` failure alerts), individually revocable, stored as an SSM `SecureString` under `/wychhollow/secrets/ntfy/desktop_token` (kept out of Git and `/nix/store`, SECRETS-1, SECRETS-4), with the client's copy in the owner's secret manager.
- `agents` convention ([services](../decisions/services.md)): project-prefixed title; priorities `default` (done), `high` (needs input), `urgent` (failed); tags 🍄 `mushroom` (done / digest), ❓ (needs input), 🦇 `bat` (failed); optional click URL.

### 4.6 Stalwart 1.x Mail, Calendar, Contacts & CalDAV Tasks (`nix/hosts/server/services/stalwart.nix`)

> **Target design, not built:** #122.

- Native `services.stalwart` pinned to the **1.x** stable release via `nix/pkgs/` overlay, listening on `:25`, `:465`, `:587`, `:993` TCP and `127.0.0.1:8080`, state in `/srv/stalwart` + S3 `${bucketPrefix}-mail-blobs`.
- Declarative configuration (`config.json` RocksDB bootstrap + idempotent NDJSON plan):
  - Route 53 ACME DNS-01 certificate for `mail.<domain>` ([certificates](../decisions/certificates.md)); SES outbound relay to `email-smtp.<sesRegion>.amazonaws.com:587` with STARTTLS and Easy DKIM (no double-signing); S3 blob store (`verifyAfterWrite: false`, [mail-storage](../decisions/mail-storage.md)); built-in online RocksDB backup to `/srv/_dumps/stalwart`; `Auto-ban` enabled for repeated failed IMAP, SMTP, JMAP, and web sign-ins, with trusted proxy `X-Forwarded-For`; journal logging at `info` level (`PRIV-3`).
  - Internal SMTP relay account provisioned strictly for `ente@<domain>` (Forgejo and SFTPGo accounts removed).
  - **CalDAV VTODO Tasks ([services](../decisions/services.md)):** Default VTODO task list provisioned on Stalwart CalDAV; VTODO compatibility verified against pinned 1.x release and recorded with its date in §4.12.

### 4.7 Miniflux VPN-Only RSS Reader (`nix/hosts/server/services/miniflux.nix`, [services](../decisions/services.md))

- Native `services.miniflux` (`2.3.6`) replacing FreshRSS (Linkding dropped; bookmarks live in Obsidian vault):
  - Listens on `127.0.0.1:8081` (`LISTEN_ADDR = "127.0.0.1:8081"`, distinct from Stalwart HTTP `:8080`), proxied VPN-only at `https://rss.<domain>`.
  - Uses its own local database and role (`createDatabaseLocally = true`, `user=miniflux host=/run/postgresql dbname=miniflux`) on shared `postgresql_19`.
  - `adminCredentialsFile = "/run/secrets/miniflux-admin"` (`CREATE_ADMIN = 1`).
  - Exposes Miniflux native API (desktop), Fever API, and Google Reader API (phone).
  - Post-switch oneshot idempotently applies the Nix-generated Estate stylesheet (`§4.10`) to the owner's user via Miniflux API.

### 4.8 Shared PostgreSQL & Ente API-Only (`nix/hosts/server/services/{postgresql,ente}.nix`, [services](../decisions/services.md))

- **`services.postgresql` (`pkgs.postgresql_19` explicitly pinned):** State in `/srv/postgresql`, local Unix socket `/run/postgresql` only (no public/network listen). Hosts three databases: `ente`, `miniflux`, and `atuin` (all backed up nightly in one `pg_dumpall | zstd`, and upgraded together on major PostgreSQL upgrades).

#### Ente `museum`

> **Target design, not built:** #18.

- **`services.ente` (`museum` API only; web apps dropped):** Listens on `127.0.0.1:8082`, proxied VPN-only at `https://photos-api.<domain>`. `museum.yaml` sets API origin `https://photos-api.<domain>`, removes `apps.public-albums` and web origins, loads secrets from `/run/secrets`, relays OTP emails via local Stalwart `:587`, and targets `${bucketPrefix}-ente-photos` (testing IMDSv2 first per [ente-s3-auth](../decisions/ente-s3-auth.md), verifying Electron desktop direct-upload CORS per [services](../decisions/services.md)).

### 4.9 Atuin VPN-Only Shell History Sync (`nix/hosts/server/services/atuin.nix`, [services](../decisions/services.md))

- Native `services.atuin` (`18.26.0`), listening on `127.0.0.1:8888` (`openFirewall = false`), proxied VPN-only at `https://atuin.<domain>`.
- Backed by shared `postgresql_19` (`database.createLocally = true`, `postgresql:///atuin?host=/run/postgresql`, included automatically in nightly `pg_dumpall`).
- `openRegistration = false` once the owner's account is registered.
- Shell history is end-to-end encrypted client-side; the Atuin encryption key stays on devices, in the Git-synced secret manager, and in `docs/runbooks/crypt-key-escrow.md` (SECRETS-6).

### 4.10 Estate Theme & `wych` Identity (`nix/hosts/server/theme.nix`, [services](../decisions/services.md))

- **Single source of truth:** Pinned flake input `hallow` (`github:vixygrey/hallow`, `flake = false`) parsed via `builtins.fromJSON (builtins.readFile "${inputs.hallow}/theme/palette.json")`. Hallow generates that file from the estate's single colour source, Gildframe's `palettes/estate.kdl`. Zero hard-coded hex colors anywhere in `nix/`.
- **Generated surfaces:**
  1. **Host identity:** `networking.hostName = "wych"`, alarm prefix `wych-*`, ntfy titles, WireGuard peer comments.
  2. **Admin shell (Home Manager):** Applies `dotfiles/.config/starship.toml`, `btop/btop.conf` + `estate.theme`, and `bat/config` + `Estate.tmTheme` directly from `inputs.hallow`; an evaluation-time assertion fails the build if any of them is missing from the pinned input.
  3. **Dynamic MOTD:** `wych motd` invoked on interactive SSH login (`10.8.0.1:2222`).
  4. **Proxy error pages:** Static HTML `403`, `404`, `502`, and maintenance pages generated at Nix eval time from `palette.json` (`bg`, `panel`, `fg`, `rose`), zero external assets.
  5. **Miniflux stylesheet:** CSS generated from `palette.json` and pushed via API on switch.
  6. **ntfy & `soft-serve`:** Tag conventions (🍄 `mushroom`, 🦇 `bat`, ❓) and `soft-serve` welcome README banner.

### 4.11 Client-Side Encrypted File Storage and Cold Archive (`rclone crypt`, [file-storage](../decisions/file-storage.md))

Personal documents, on-demand video/media, and cold zipped archives bypass `wych` completely and talk directly to S3 over HTTPS using `rclone` (verified against `rclone v1.76.1`, AWS SDK for Go v2):

- **Two isolated crypt remotes (`clients/desktop/rclone.conf.example`):**
  - `drive-s3` (`type = s3`, `provider = AWS`, `env_auth = true`, `profile = wychhollow-drive`, `region = us-west-2`, `server_side_encryption = AES256`) wrapped by `drive-crypt` (`type = crypt`, `remote = drive-s3:${BUCKET_PREFIX}-drive`, `filename_encryption = standard`, `directory_name_encryption = true`, distinct `password` + `password2`).
  - `archive-s3` (`type = s3`, `provider = AWS`, `env_auth = true`, `profile = wychhollow-archive`, `region = us-west-2`, `storage_class = DEEP_ARCHIVE`, `server_side_encryption = AES256`) wrapped by `archive-crypt` (`type = crypt`, `remote = archive-s3:${BUCKET_PREFIX}-archive`, `filename_encryption = standard`, `directory_name_encryption = true`, independent `password` + `password2`).
  - `env_auth = true` with `profile` natively loads IAM Identity Center SSO profiles from `~/.aws/config` via AWS SDK for Go v2; `aws configure export-credentials` is documented as a fallback if needed.
- **Desktop scheduled document sync (`bisync`):**
  - User-level systemd timer (Linux) or `launchd` agent (macOS) runs every 10 minutes between `~/Documents` and `drive-crypt:docs` with `--check-access` (requires `RCLONE_TEST` sentinel on both sides), `--max-delete 10`, `--resilient`, `--recover`, and `--conflict-resolve none` (retains both conflicting files).
  - Initial setup runs `--resync --dry-run` then `--resync` once (`docs/runbooks/rclone-sync.md`).
  - Because there is no server-side heartbeat for client sync, the desktop timer's failure hook posts directly to `https://ntfy.${DOMAIN_NAME}/alerts` using the revocable write-only `desktop` ntfy token (`§4.5`).
- **Desktop media (not synced):** Uploaded once to `drive-crypt:media` and accessed via `rclone mount drive-crypt:media ~/Media --vfs-cache-mode full` or `rclone copy`. Note egress impact against the 100 GB/month AWS free transfer allowance.
- **Desktop cold archives:** Uploaded via `rclone copy <archive.zip> archive-crypt:<project>/ --s3-storage-class DEEP_ARCHIVE` (Object Lock buckets reject `PutObject` without checksum headers; verify both single-part and multipart uploads during [#59](https://github.com/vixygrey/wychhollow/issues/59) and [#24](https://github.com/vixygrey/wychhollow/issues/24)); restored via `rclone backend restore archive-crypt:<project>/<archive.zip> -o lifetime=7 -o priority=Standard` followed by `rclone copy` after thaw (`docs/runbooks/archive-restore.md`).
- **Phone (Termux):** On-demand `rclone ls` / `rclone copy` against `drive-crypt:` only (using IAM Identity Center device-code login, or the documented `wychhollow-phone-drive` fallback IAM user stored in the phone's secret manager entry). Zero background sync and zero archive access.
- **Key custody (`docs/runbooks/crypt-key-escrow.md`):** `drive-crypt` password/salt, `archive-crypt` password/salt, **Atuin** shell history encryption key ([services](../decisions/services.md)), and `rustic`/`restic` repository password are stored in the Git-synced secret manager AND in offline physical/hardware escrow. Client keys stay off AWS SSM and `wych` (SECRETS-6).

---

### 4.12 Measurements

These are the dated results of checks the [services](../decisions/services.md), [public-surface](../decisions/public-surface.md), [ente-s3-auth](../decisions/ente-s3-auth.md), and [instance](../decisions/instance.md) decisions set, which wait on a running host.
Each issue records its result here with its date, and with a History line in any decision it changes.

| Check | Cited by | Result |
| --- | --- | --- |
| Stalwart CalDAV task creation and sync on the pinned 1.x release | None | Not yet run: #222 |
| No required mail client needs plain-HTTP autoconfig on TCP 80 | None | Not yet run: #223 |
| Ente desktop direct S3 uploads, and whether they need one narrow CORS rule on `<bucket-prefix>-ente-photos` | STORAGE-5 | Not yet run: #18 |
| `soft-serve` HTTPS Git push and pull from Obsidian mobile | None | Not yet run: #224 |
| Whether Ente's `museum` works with the instance profile | SVC-14, SVC-15 | Not yet run: #18 |
| 7-day peak memory and swap across the 9 services, and the headroom on 2 GB | CAP-4, CAP-5 | Not yet run: #63 |

## Appendix A: Reverse Proxy Fallback Specification (Caddy / Ferron)

Per [rust-components](../decisions/rust-components.md) (C2), [nixos-host](../decisions/nixos-host.md), and [services](../decisions/services.md), whichever reverse proxy is not currently active stays documented here as the tested fallback so switching back requires zero redesign:

- **Active Reverse Proxy: Native NixOS Caddy (`nix/hosts/server/services/caddy.nix`):**
  - Retained as active after the [#43](https://github.com/vixygrey/wychhollow/issues/43) Ferron `2.8.1` PoC gate failed Criterion 8 (no offline config validation CLI; the evidence is in [ADR-0018's last text](https://github.com/vixygrey/wychhollow/blob/65fb971cdec571e1393d12cbdf7e04ec71811d08/docs/decisions/0018-rust-tooling.md#outcome)).
  - Native `services.caddy` (`2.11.9`, `MemoryMax=64M`, `httpPort = null`, `:443/tcp` only, `protocols h1 h2`, no access logs) with wildcard `*.<domain>` certificate via Route 53 DNS-01 (`pkgs.caddy.withPlugins` or `security.acme`), Estate static error pages, reusable `(vpn_only)` snippet (`not remote_ip 10.8.0.0/24` -> `404`), `(security_headers)`, and `header_up X-Forwarded-For {remote_host}` on `mail.${DOMAIN_NAME}`.
  - Validated in CI via `caddy validate --config ... --adapter caddyfile`.
- **Deferred Rust Candidate: Ferron (`pkgs.ferron` `2.8.1`):**
  - Passed 9/10 [rust-components](../decisions/rust-components.md) criteria (`13.73 MB` RSS, TCP-peer `is_not_remote_ip` ignoring spoofed `X-Forwarded-For`, unbuffered streaming, SSE continuity, `301` DAV redirects, `protocols "h1" "h2"`, no access logs), but failed Criterion 8 (no offline CLI config validator in `2.8.1`). Re-evaluate when upstream ships native config validation and Route 53 DNS-01 (or pair with NixOS `security.acme` DNS-01).
