---
reviewed: 2026-12-31
---

# Threat model: Wychhollow

This document states what Wychhollow protects, from whom, and what it does not protect.
It covers the host `wych`, its AWS account, and the owner's devices only as holders of Wychhollow's keys, tokens, and VPN peers.
The owner is Grey, who accepts the risks marked Accepted.
Each threat has a plain ID, the requirements that counter it, and how strong that protection is; a threat with no requirement to counter it says Accepted, with a reason, who accepted it, and a review-by date.
A threat's type is security when someone could read, change, or destroy data, reach a service they shouldn't, or deny one, privacy when what leaks is metadata, meaning who, when, where, and which but not content, or data that an accepted design leaves readable, and safety when a failure, a mistake, or a loss could cost the owner data, access, or money, whoever causes it.
A strength starts with Strong, Partial, Best effort, Weak, or None, then may say what qualifies it, including a second strength for part of the threat; it judges the protection, and no test checks it.
The Protection column summarises the cited requirements, which hold the figures.

## Assets

| Asset | Where it lives |
| --- | --- |
| Mail, calendars, task lists, and contacts | Stalwart: metadata and indexes in RocksDB under `/srv`, bodies and attachments in the mail blob bucket; readable by the host |
| Photos and videos | The photo bucket and its replica, as Ente ciphertext; the keys stay on the devices |
| Documents, media, and cold archives | The drive bucket, its replica, and the archive bucket, as `rclone crypt` ciphertext; the keys stay on the devices |
| Shell history | Atuin's database on the host, as ciphertext; the key stays on the devices |
| Git repositories: private code, the secret manager's ciphertext, the Obsidian vault, and the `chezmoi` dotfiles | `soft-serve` under `/srv` |
| RSS subscriptions and reading state | Miniflux's database on the host |
| Server secrets: service passwords, tokens, signing keys, and the backup password | SSM Parameter Store, and `/run/secrets` on the host |
| Client keys: `rclone crypt` passwords and salts, the Atuin key, WireGuard keys, and device tokens | The devices, the owner's secret manager, and offline escrow |
| Backups | The backup bucket, as `rustic` repository ciphertext, and daily `/srv` volume snapshots |
| The owner's identity: the real domain, AWS account ID, and addresses | Configuration kept out of the repository |
| Availability of mail, sync, and the owner's access | The host, its volumes, and the VPN |

## Adversaries and trust boundaries

| Adversary | Capability assumed |
| --- | --- |
| A1: Internet attacker | Reaches the public ports: TCP 25, 443, 465, 587, and 993, and UDP 51820; sends crafted mail and requests |
| A2: Holder of a lost or stolen device | Has the phone or the desktop, with its WireGuard key, its `soft-serve` user, its tokens, and its `rclone crypt` keys, but not the owner's unlocked secret manager |
| A3: Attacker running code on the host | Exploited a service, and may have root; holds the instance role's credentials and what `/run/secrets` holds |
| A4: Supply-chain attacker | Ships a malicious change in an upstream package, a flake input, or a GitHub Action |
| A5: Attacker with access to the GitHub repository but not to merging into `main` | Pushes branches and opens pull requests |
| A6: The cloud provider | AWS, including SES and Bedrock: reads what it stores or processes unencrypted, and its own server-side keys |
| A7: Network observer | Sees and may tamper with traffic between the devices, the host, other mail servers, and AWS |

Not assumed: an attacker who controls the AWS account's root user or an administrator in IAM Identity Center, the owner's unlocked secret manager, or the owner's escrow.
The trust boundary is the VPN and the AWS account: the host trusts the VPN's peers and the instance role, and treats the internet, other mail servers, the public repository, and upstream code as untrusted.

## Threats

| ID | Threat | Type | Countered by | Protection | Strength | Source |
| --- | --- | --- | --- | --- | --- | --- |
| THREAT-1 | A1 reaches an admin page or a VPN-only service | security | INFRA-5, FIREWALL-1, FIREWALL-3, FIREWALL-4, NET-10, NET-12, NET-16 | The security group and `nftables` admit only the public ports, admin and VPN-only listeners bind `10.8.0.1` or `127.0.0.1`, and the proxy answers 404 off the VPN | Strong: three independent layers | [public-surface](decisions/public-surface.md) and [vpn](decisions/vpn.md) |
| THREAT-2 | A1 passes as a VPN client with a forged forwarded header | security | NET-9, NET-3 | The proxy trusts only the TCP peer address, and masquerading keeps VPN peers' `10.8.0.x` addresses | Strong | [vpn](decisions/vpn.md) |
| THREAT-3 | A1 guesses a mail account's password over IMAPS, submission, JMAP, or DAV | security | HARDEN-4, HARDEN-9, HARDEN-10, CLIENT-8 | The owner's account needs a TOTP code at the web admin and refuses its password on every client protocol, each device signs in with its own random app password, and Auto-ban blocks an address after repeated failures | Strong | [services](decisions/services.md) and [public-surface](decisions/public-surface.md) |
| THREAT-4 | A1 exploits a flaw in a public service: Stalwart, ntfy, the proxy, or WireGuard | security | HARDEN-1, HARDEN-3, HARDEN-6, OPS-9 | Native modules with systemd sandboxing, and a weekly `flake.lock` update | Partial: the sandbox bounds what a flaw reaches, and fixes arrive only as fast as the weekly update is merged | [nixos-host](decisions/nixos-host.md) and [pinned-dependencies](decisions/pinned-dependencies.md) |
| THREAT-5 | A1 floods the public ntfy topics, or reads the alerts | security | SVC-9, SVC-10 | Access is denied by default; only `up*` topics take anonymous writes, and `alerts`, `digest`, and `agents` need tokens | Strong for the alerts; Partial against flooding `up*` topics, which UnifiedPush needs open | [services](decisions/services.md) |
| THREAT-6 | A3 destroys or encrypts the data the host can write to | security | IAM-1, IAM-2, STORAGE-2, STORAGE-3, STORAGE-6, BACKUP-12 | The instance role can't delete versions or change the buckets, and has no access to the drive, archive, or replica buckets; earlier versions stay 30 days, and the photo and drive replicas keep them 90 | Strong for 30 days, if the loss is noticed within them | [file-storage](decisions/file-storage.md) and [region](decisions/region.md) |
| THREAT-7 | A3 reads the server's secrets | security | SECRETS-3, IAM-3, SECRETS-6 | Secrets sit on tmpfs, each readable only by its service; the instance role reads only its own SSM path, and the client keys never reach the host | Partial: root reads every server secret, but none of them decrypts photos, documents, archives, or shell history | [secrets](decisions/secrets.md) |
| THREAT-8 | A3 reads mail, calendars, contacts, RSS, and Git repositories | privacy | Accepted: Stalwart, Miniflux, and `soft-serve` must read these to serve them, so they are not end-to-end encrypted, though the secret manager's repository holds only ciphertext; by Grey; review by 2027-12-31 | None | None | [mail-storage](decisions/mail-storage.md) and [services](decisions/services.md) |
| THREAT-9 | A6 reads what it stores or processes in the clear: mail bodies, Bedrock prompts, and outbound mail through SES | privacy | Accepted: S3-managed encryption keeps the keys with AWS, and SES and Bedrock must read what they relay or answer, while photos, documents, archives, shell history, and backups are encrypted before AWS sees them; by Grey; review by 2027-12-31 | None | None | [mail-storage](decisions/mail-storage.md) and [bedrock](decisions/bedrock.md) |
| THREAT-10 | A2 uses a lost device's access | security | SVC-2, CLIENT-3, CLIENT-8, CLIENT-9, IAM-9 | Each device has its own `soft-serve` user, ntfy token, and Stalwart app password, and the lost-device runbook cuts them off, with its WireGuard peer, Atuin session, and IAM Identity Center sessions, within 2 hours | Strong once the owner follows the runbook; the device's `rclone crypt` keys are THREAT-31 | [secrets](decisions/secrets.md) and [vpn](decisions/vpn.md) |
| THREAT-11 | A2, or a compromised device, rewrites or wipes the secrets, vault, or dotfiles history | security | SVC-3, SVC-2, BACKUP-3 | The `pre-receive` hook refuses force pushes to and deletion of the default branch, and nightly backups keep earlier states | Strong against rewriting history; Partial against new commits that delete content, which backups undo | [services](decisions/services.md) |
| THREAT-12 | A2, or a sync fault, deletes or corrupts synced documents | safety | CLIENT-2, IAM-5, STORAGE-3, STORAGE-6 | `bisync` refuses a run that would delete over 10% of the files; devices can't delete versions; earlier versions stay 30 days, and the photo and drive replicas keep them 90, without delete markers | Strong within 30 days | [file-storage](decisions/file-storage.md) |
| THREAT-13 | Anyone with device credentials deletes or shortens the retention of the cold archives | security | IAM-6, STORAGE-8 | Object Lock holds each version for 365 days in governance mode, and `ArchiveWrite` denies every delete, retention change, and governance bypass | Strong against device credentials; an account administrator can still bypass governance mode | [file-storage](decisions/file-storage.md) |
| THREAT-14 | A4's malicious change reaches the host | security | HARDEN-5, HARDEN-7, HARDEN-8, HOST-5, HOST-9, HOST-2, OPS-9 | Every input is pinned, updates arrive only as reviewed `flake.lock` pull requests, CI builds and signs the closure, and the host runs only store paths signed with the cache's key | Partial: the host runs only what was reviewed and built, but review can miss a malicious upstream release | [nixos-host](decisions/nixos-host.md) and [pinned-dependencies](decisions/pinned-dependencies.md) |
| THREAT-15 | A5 deploys from a branch, or takes the deploy role | security | IAM-4, HOST-6 | The deploy role trusts only `main` through GitHub OIDC, and only a merge to `main` deploys | Strong for every branch but `main`; who can merge to `main` rests on the repository's branch protection | [nixos-host](decisions/nixos-host.md) |
| THREAT-16 | A secret reaches the public repository | security | SECRETS-1, SECRETS-5 | Nothing secret is committed, and generated keys live under an ignored `.secrets/` | Partial: CI's scanners catch the patterns they know, and a novel secret format can pass them | [secrets](decisions/secrets.md) |
| THREAT-17 | The owner's identity, such as the real domain, the AWS account ID, or an address, reaches the public repository | privacy | SECRETS-1, STORAGE-1 | Nothing identifying is committed, and bucket names carry no domain | Partial: the privacy check catches the values it lists, and a new identifier can pass it | [secrets](decisions/secrets.md) |
| THREAT-18 | A secret leaks through the world-readable Nix store | security | SECRETS-4, SECRETS-7, SECRETS-8 | Evaluation never reads a secret, and services read them from `/run/secrets` at run time | Strong | [secrets](decisions/secrets.md) and [nixos-host](decisions/nixos-host.md) |
| THREAT-19 | A3 takes the instance role's credentials through the metadata service | security | INFRA-7, HARDEN-1, IAM-1, IAM-2 | IMDSv2 with a hop limit of 1 and no containers stop request-forgery and container access, and the role's limits bound what its credentials do | Partial: code running on the host still gets the role, which THREAT-6 bounds | [instance](decisions/instance.md) |
| THREAT-20 | A7 reads or changes traffic | security | NET-1, NET-8, STORAGE-2, CLIENT-1 | WireGuard for VPN traffic, HTTPS only on 443, TLS required by every bucket, and `rclone crypt` before upload | Strong for traffic to the host and AWS; mail between servers is THREAT-21 and THREAT-22 | [vpn](decisions/vpn.md) and [certificates](decisions/certificates.md) |
| THREAT-21 | A7 reads mail between Wychhollow and other mail servers | privacy | Accepted: SMTP between servers uses TLS only when both sides offer it, and nothing requires MTA-STS or DANE; by Grey; review by 2027-12-31 | None | None | [mail-storage](decisions/mail-storage.md) |
| THREAT-22 | A7 changes mail between Wychhollow and other mail servers | security | Accepted: SMTP between servers uses TLS only when both sides offer it, and nothing requires MTA-STS or DANE, though DKIM shows changes to signed mail; by Grey; review by 2027-12-31 | None | None | [mail-storage](decisions/mail-storage.md) |
| THREAT-23 | Someone sends mail as the owner's domain | security | SVC-13, SVC-6 | SPF, DKIM through SES, and DMARC are published | Partial: other servers decide what to do with mail that fails them, and DMARC starts at `p=none` | [mail-storage](decisions/mail-storage.md) |
| THREAT-24 | Logs or DNS queries keep the owner's activity | privacy | PRIV-1, PRIV-2, PRIV-3, NET-7 | The journal keeps 256 MB and 14 days at most, public routes keep no access log, Stalwart logs no message bodies, and Blocky resolves over DNS-over-HTTPS | Partial: the upstream resolver sees every query not on the hostname list | [public-surface](decisions/public-surface.md) and [vpn](decisions/vpn.md) |
| THREAT-25 | The host or its `/srv` volume is lost | safety | BACKUP-1, BACKUP-2, BACKUP-3, BACKUP-7, BACKUP-8, BACKUP-13, OPS-6, INFRA-4, INFRA-8 | Nightly `rustic` backups, daily volume snapshots, a retained address and volume, and a drilled rebuild within 2 hours | Strong: at most 24 hours lost | [instance](decisions/instance.md) |
| THREAT-26 | Backups fail, or can't be restored, without anyone noticing | safety | BACKUP-5, BACKUP-6, BACKUP-9, BACKUP-14, OPS-5 | Each run reports its result, a missing heartbeat raises an alarm, the repository is checked weekly, and a restore is drilled before go-live and then each quarter, alternating between `rustic` and `restic` | Strong | [instance](decisions/instance.md) |
| THREAT-27 | The owner loses the client keys or the backup password | safety | SECRETS-6 | The keys are kept in the secret manager and in offline escrow | Partial: escrow works only if the owner keeps it current, and a lost `rclone crypt` key loses its data for good | [secrets](decisions/secrets.md) and [file-storage](decisions/file-storage.md) |
| THREAT-28 | A broken update takes services down | safety | HOST-8, HOST-7, OPS-7, HOST-9, HOST-2 | Every update is a reviewed, checked pull request, a failed switch or unit alerts, and a documented command rolls back one of the last 10 generations | Strong | [nixos-host](decisions/nixos-host.md) |
| THREAT-29 | A broken VPN locks the owner out of administration | safety | HOST-13, NET-2, FIREWALL-3 | The owner can open an SSM Session Manager shell with WireGuard down, and a spare WireGuard peer is kept offline | Strong | [nixos-host](decisions/nixos-host.md) and [vpn](decisions/vpn.md) |
| THREAT-30 | Abuse or a fault runs up the AWS bill | safety | OPS-10, OPS-11, IAM-7 | Budgets alert on total cost, egress, and Bedrock, and devices can invoke only the configured models | Partial: budgets alert, and nothing stops spending | [bedrock](decisions/bedrock.md) and [instance](decisions/instance.md) |
| THREAT-31 | A2 decrypts the drive, or with the desktop the archive, using a lost device's `rclone crypt` keys | security | Accepted: rotating the keys means downloading and re-encrypting every object, so it is left to the owner's judgement, and the lost-device runbook says how (CLIENT-10); by Grey; review by 2027-12-31 | None | None | [file-storage](decisions/file-storage.md) |

## Out of scope

- An attacker who controls the AWS account's root user or an IAM Identity Center administrator: they can bypass every bucket policy, Object Lock in governance mode, and the instance role's limits.
- The owner's unlocked secret manager, or malware running as the owner on a device, which reads every key the owner can.
- Volumetric flooding of the public ports or AWS endpoints to deny service; flooding an ntfy topic (THREAT-5) and running up the bill (THREAT-30) are in scope.
- Flaws in the upstream projects' own code, beyond the counters in THREAT-4 and THREAT-14: Stalwart, Ente, ntfy, Miniflux, Atuin, `soft-serve`, WireGuard, and NixOS.
- Physical access to AWS hardware.

## Review

The owner reviews this model when a decision record or spec it cites changes, when a service is added, and at least every 12 months, then updates `reviewed`.

## History

- 2026-12-31: first recorded ([#170](https://github.com/vixygrey/wychhollow/issues/170)).
