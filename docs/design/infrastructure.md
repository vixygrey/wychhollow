---
status: partly-built
decisions: [bedrock, certificates, ente-s3-auth, file-storage, mail-storage, nixos-host, region, services]
specs: [operations]
---

# 2. AWS CDK Infrastructure Design (`cdk/`)

## 2.1 Typed Configuration Contract (`cdk/lib/props.ts`)

`cdk/config.json` (or an alternate file passed via `-c configFile=config.staging.json`, copied from `cdk/config.example.json`) is validated at synthesis time:

```typescript
export interface VpnPeerConfig {
  readonly name: string;               // e.g. "phone", "desktop", "spare"
  readonly address: string;            // e.g. "10.8.0.2/32"
  readonly publicKeySsmPath: string;   // e.g. "/wychhollow/wireguard/peer_phone_pubkey"
}

export interface SelfhostConfig {
  readonly accountId: string;          // e.g. "123456789012" in examples
  readonly domainName: string;         // e.g. "example.com" in examples
  readonly bucketPrefix: string;       // dot-free, non-identifying prefix e.g. "vc-000000"
  readonly awsRegion: string;          // "us-west-2" (D10)
  readonly sesRegion: string;          // "us-west-2" (D10)
  readonly replicaRegion: string;      // "us-east-2" (D12)
  readonly alertEmail: string;         // e.g. "admin@example.com" in examples
  readonly serviceHostnames: Array<{
    readonly name: string;             // e.g. "mail", "ntfy", "git", "rss", "photos-api", "atuin"
    readonly exposure: 'public' | 'vpn'; // "public" -> Route 53 A record + Blocky; "vpn" -> Blocky only
  }>;
  readonly amiId: string;              // private flake-built NixOS ARM64 AMI ID (placeholder "ami-0123456789abcdef0")
  readonly githubRepo: string;         // e.g. "vixygrey/wychhollow" for branch-locked OIDC trust
  readonly bedrockRegions: string[];   // e.g. ["us-west-2", "us-east-1", "us-east-2"]
  readonly monthlyCostBudgetUsd: number;      // default: 50
  readonly monthlyBedrockBudgetUsd: number;   // default: 50
  readonly vpnPeers: VpnPeerConfig[];
  readonly createEnteS3IamUser?: boolean;     // fallback flag ([ente-s3-auth](../decisions/ente-s3-auth.md)), default false
  readonly createStalwartIamUsers?: boolean;  // fallback flag ([certificates](../decisions/certificates.md), [mail-storage](../decisions/mail-storage.md)), default false
  readonly createPhoneDriveIamUser?: boolean; // documented fallback exception ([file-storage](../decisions/file-storage.md)), default false
  readonly dmarcPolicy?: 'none' | 'quarantine' | 'reject'; // start "none" during warm-up
  readonly enableMailDnsRecords?: boolean;    // Phase 1: false (A records only); Phase 2: true (MX/SPF/DMARC/SRV/SES)
  readonly ssoInstanceArn?: string;           // optional: if set, synthesize BedrockInvoke, DriveSync & ArchiveWrite permission sets
}
```

Validation rules enforced in `loadConfig()`:

- `bucketPrefix` matches `/^[a-z0-9][a-z0-9-]{2,28}[a-z0-9]$/` (lowercase, no dots, no domain substring), so bucket names work with virtual-hosted-style TLS and don't give away the apex domain.
- `serviceHostnames` is non-empty and deduplicated; `DnsMailConstruct` publishes Route 53 A records **only** for `exposure === 'public'` (`mail` and `ntfy` only, which `loadConfig()` enforces), while Blocky (`nix/lib/hostnames.nix`) maps **all** `public` and `vpn` entries to `10.8.0.1` so public and split-horizon DNS come from one list (NET-6).

## 2.2 Multi-Stack Entrypoint (`cdk/bin/app.ts`)

1. `WychHollowReplicaStack` in `env: { account: config.accountId, region: config.replicaRegion }` (`us-east-2`):
   - Provisions `${config.bucketPrefix}-ente-photos-replica` and `${config.bucketPrefix}-drive-replica` ([region](../decisions/region.md), [file-storage](../decisions/file-storage.md)).
2. `WychHollowStack` in `env: { account: config.accountId, region: config.awsRegion }` (`us-west-2`):
   - `mainStack.addDependency(replicaStack)` ensures both replica buckets exist before primary replication rules are attached.
   - Composes the constructs described in §2.3 through §2.12.
3. `WychHollowHealthStack` (`cdk/lib/health-stack.ts`) in `env: { account: config.accountId, region: 'us-east-1' }`:
   - Provisions the 3 Route 53 public endpoint health checks, their `us-east-1` CloudWatch `HealthCheckStatus` alarms (Route 53 publishes health-check metrics strictly in `us-east-1`), and a `us-east-1` SNS alert topic subscribed to `config.alertEmail` ([services](../decisions/services.md)).

## 2.3 `NetworkingConstruct` (`cdk/lib/constructs/networking.ts`)

- **VPC (`ec2.Vpc`):**
  - `ipAddresses: ec2.IpAddresses.cidr('10.42.0.0/24')`, `maxAzs: 1`, `natGateways: 0`, one public subnet, IPv4 only; no AAAA record is published for any name.
- **S3 Gateway Endpoint:**
  - `vpc.addGatewayEndpoint('S3GatewayEndpoint', { service: ec2.GatewayVpcEndpointAwsService.S3 })`, so the host's S3 traffic stays on the AWS network with no data-transfer charge.
- **Security Group (`ec2.SecurityGroup`):**
  - `allowAllOutbound: true`, IPv4 only (zero IPv6 rules).
  - Exactly 6 inbound rules from `ec2.Peer.anyIpv4()` (public TCP `22` and TCP `80` removed per [services](../decisions/services.md)):
    - TCP `25` (`Stalwart Inbound SMTP`)
    - TCP `443` (`Reverse Proxy HTTPS, TCP only: mail. public paths & ntfy.`)
    - TCP `465` (`Stalwart SMTPS Submission`)
    - TCP `587` (`Stalwart STARTTLS Submission`)
    - TCP `993` (`Stalwart IMAPS`)
    - UDP `51820` (`WireGuard VPN`)
- **Elastic IP (`ec2.CfnEIP` + `ec2.CfnEIPAssociation`):**
  - `domain: 'vpc'`, `applyRemovalPolicy(cdk.RemovalPolicy.RETAIN)`.

## 2.4 `StorageConstruct` (`cdk/lib/constructs/storage.ts`) & `WychHollowReplicaStack` (`cdk/lib/replica-stack.ts`)

### Primary Buckets (`us-west-2`)

All five primary buckets enforce `BlockPublicAccess.BLOCK_ALL`, `BucketEncryption.S3_MANAGED`, `enforceSSL: true`, `versioned: true`, `RemovalPolicy.RETAIN`, and incomplete multipart abort at `7 days`:

| Construct Property | Bucket Name | Principal Access | Lifecycle & Extra Configuration |
|---|---|---|---|
| `entePhotosBucket` | `${bucketPrefix}-ente-photos` | EC2 role (or `ente-s3` fallback) | Noncurrent expire `30d`; web CORS (`photos.`, `albums.`) removed ([services](../decisions/services.md)); conditional single narrow CORS rule only if Phase 4 ([#18](https://github.com/vixygrey/wychhollow/issues/18)) verifies Ente Electron desktop direct upload requires it (upstream `ente/ente#1853`); S3 CRR to `us-east-2` |
| `mailBlobsBucket` | `${bucketPrefix}-mail-blobs` | EC2 role (or `stalwart-s3` fallback) | Noncurrent expire `30d`; S3 Standard |
| `backupsBucket` | `${bucketPrefix}-ec2-backups` | EC2 role | Noncurrent expire `30d`; S3 Standard only (no Glacier transitions) |
| `driveBucket` | `${bucketPrefix}-drive` | **Desktop/Phone (`DriveSync`) ONLY; zero EC2 role access** | Day-0 transition to `INTELLIGENT_TIERING` (large media tiers down on its own; objects under 128 KB stay in the frequent tier); noncurrent expire `30d`; no CORS; S3 CRR to `${bucketPrefix}-drive-replica` as `INTELLIGENT_TIERING` ([file-storage](../decisions/file-storage.md)) |
| `archiveBucket` | `${bucketPrefix}-archive` | **Desktop (`ArchiveWrite`) ONLY; zero EC2 or phone access** | **S3 Object Lock** enabled at creation (`objectLockEnabled: true`, `objectLockDefaultRetention: ObjectLockRetention.governance(Duration.days(365))`); direct `DEEP_ARCHIVE` uploads (180-day minimum billing; a restore takes hours); noncurrent expire `366d`; no CRR by default ([file-storage](../decisions/file-storage.md)) |

### Replica Buckets (`us-east-2`) and Cross-Region Replication ([region](../decisions/region.md), [file-storage](../decisions/file-storage.md))

- `WychHollowReplicaStack` creates both `${bucketPrefix}-ente-photos-replica` and `${bucketPrefix}-drive-replica` with `versioned: true`, `S3_MANAGED`, `BLOCK_ALL`, `enforceSSL: true`, `RETAIN`, and `noncurrentVersionExpiration: 90 days`.
- `StorageConstruct` creates dedicated `s3.amazonaws.com` service roles (`EntePhotosReplicationRole` and `DriveReplicationRole`), each scoped strictly to its primary/replica pair:
  - `s3:GetReplicationConfiguration`, `s3:ListBucket` on primary bucket.
  - `s3:GetObjectVersionForReplication`, `s3:GetObjectVersionAcl`, `s3:GetObjectVersionTagging` on primary bucket `/*`.
  - `s3:ReplicateObject`, `s3:ReplicateTags`, `s3:ObjectOwnerOverrideToBucketOwner` on replica bucket `/*`, with no `s3:ReplicateDelete`, so deletions don't replicate (STORAGE-6).
- Both replication rules set `Status: 'Enabled'`, `Priority: 1`, `Filter: { Prefix: '' }`, and `DeleteMarkerReplication: { Status: 'Disabled' }`. The drive replication destination sets `StorageClass: 'INTELLIGENT_TIERING'`.
- Neither `EC2-WychHollow-Role` nor device permission sets (`DriveSync`, `ArchiveWrite`, `phone-drive`) have any permissions on either replica bucket.

## 2.5 `SecretsConstruct` (`cdk/lib/constructs/secrets.ts`)

### SSM Parameter Store Schema (`/wychhollow/secrets/*` vs `/wychhollow/deploy/*`)

Deploy parameters (`String`, CI-writable by the branch-locked GitHub OIDC role) are isolated under `/wychhollow/deploy/*`:

- `/wychhollow/deploy/system-path`: Updated on every `main` Nix CI build (`nix.yml`) with the signed NixOS store path realized by `Selfhost-Switch`.

All runtime secrets live outside CDK and Git as `SecureString` parameters under `/wychhollow/secrets/*`, created by `scripts/seed-secrets.sh` and materialized onto tmpfs `/run/secrets/` (`0400`) by `wych secrets`:

| SSM Parameter Path | Description | Consumer (`/run/secrets/...`) |
|---|---|---|
| `/wychhollow/secrets/wireguard/server_private_key` | WireGuard `wg0` server private key | `wg-server-private-key` |
| `/wychhollow/secrets/wireguard/server_public_key` | WireGuard `wg0` server public key | Client profiles / verify |
| `/wychhollow/secrets/wireguard/peer_phone_pubkey` | Phone (`10.8.0.2/32`) public key | `wireguard.nix` |
| `/wychhollow/secrets/wireguard/peer_desktop_pubkey` | Desktop (`10.8.0.3/32`) public key | `wireguard.nix` |
| `/wychhollow/secrets/wireguard/peer_spare_pubkey` | Spare (`10.8.0.4/32`) public key | `wireguard.nix` |
| `/wychhollow/secrets/restic/password` | Shared `rustic`/`restic` repository password | `restic-password` |
| `/wychhollow/secrets/soft-serve/admin_ssh_pubkey` | Owner admin SSH public key for `soft-serve` | `soft-serve.nix` |
| `/wychhollow/secrets/ntfy/admin_password_hash` | Bcrypt hash for ntfy owner user (`read` on `alerts`, `digest`, `agents`) | `ntfy.env` (`NTFY_AUTH_USERS`) |
| `/wychhollow/secrets/ntfy/server_password_hash` | Bcrypt hash for ntfy `server` user | `ntfy.env` (`NTFY_AUTH_USERS`) |
| `/wychhollow/secrets/ntfy/server_token` | Plaintext ntfy token (`tk_...`) bound to `server` (`alerts` + `digest`) | `ntfy.env` (`NTFY_AUTH_TOKENS`) + `wych` |
| `/wychhollow/secrets/ntfy/desktop_password_hash` | Bcrypt hash for ntfy `desktop` user (required by ntfy before token binding) | `ntfy.env` (`NTFY_AUTH_USERS`) |
| `/wychhollow/secrets/ntfy/desktop_token` | Plaintext ntfy token (`tk_...`) bound to `desktop` (`write-only` on `agents` & `alerts`; revocable; kept out of Git and `/nix/store` (SECRETS-1, SECRETS-4); client copy in owner's secret manager) | `ntfy.env` (`NTFY_AUTH_TOKENS`) |
| `/wychhollow/secrets/stalwart/admin_password` | Stalwart admin/recovery password | Stalwart declarative apply |
| `/wychhollow/secrets/stalwart/api_key` | Stalwart management API key | Backup & provisioning |
| `/wychhollow/secrets/stalwart/ses_smtp_user` | `ses-smtp-relay` IAM access key ID | `stalwart.env` |
| `/wychhollow/secrets/stalwart/ses_smtp_password` | Region-derived SigV4 SES SMTP password | `stalwart.env` |
| `/wychhollow/secrets/stalwart/s3_access_key` | Optional `stalwart-s3` key ID ([mail-storage](../decisions/mail-storage.md)) | `stalwart.env` |
| `/wychhollow/secrets/stalwart/s3_secret_key` | Optional `stalwart-s3` secret key ([mail-storage](../decisions/mail-storage.md)) | `stalwart.env` |
| `/wychhollow/secrets/stalwart/acme_access_key` | Optional `stalwart-acme` key ID ([certificates](../decisions/certificates.md)) | `stalwart.env` |
| `/wychhollow/secrets/stalwart/acme_secret_key` | Optional `stalwart-acme` secret key ([certificates](../decisions/certificates.md)) | `stalwart.env` |
| `/wychhollow/secrets/miniflux/admin_credentials` | `ADMIN_USERNAME` + `ADMIN_PASSWORD` env file | `miniflux-admin` (`adminCredentialsFile`) |
| `/wychhollow/secrets/ente/db_password` | PostgreSQL `ente` role password | `ente-db.env` + `museum.yaml` |
| `/wychhollow/secrets/ente/key_encryption` | Ente 32-byte base64 encryption key | `museum.yaml` |
| `/wychhollow/secrets/ente/key_hash` | Ente 64-byte base64 hash key | `museum.yaml` |
| `/wychhollow/secrets/ente/jwt_secret` | Ente 32-byte base64 JWT secret | `museum.yaml` |
| `/wychhollow/secrets/ente/smtp_password` | Ente internal SMTP password (`ente@`) | `museum.yaml` + Stalwart plan |
| `/wychhollow/secrets/ssh/host_ed25519_key` | Persisted host SSH Ed25519 private key | `ssh-host-ed25519-key` |

*(Client-only encryption keys — `drive-crypt` password/salt, `archive-crypt` password/salt, and **Atuin** shell history encryption key — stay off SSM and `wych` (SECRETS-6).)*

### Scoped IAM Users

- `ses-smtp-relay`: Always created. Inline policy permitting `ses:SendRawEmail` and `ses:SendEmail` on `arn:aws:ses:${sesRegion}:${account}:identity/${domainName}`. Access keys are created outside CloudFormation by `scripts/seed-secrets.sh`, which derives the region-specific SigV4 SES SMTP password and uploads both to SSM.
- Optional single-purpose fallback users (feature-flagged per [certificates](../decisions/certificates.md), [ente-s3-auth](../decisions/ente-s3-auth.md), [mail-storage](../decisions/mail-storage.md), [file-storage](../decisions/file-storage.md)): `stalwart-s3` (R/W on `${bucketPrefix}-mail-blobs`), `stalwart-acme` (condition-scoped Route 53 `_acme-challenge.*` TXT), `ente-s3` (R/W on `${bucketPrefix}-ente-photos`), and `wychhollow-phone-drive` (documented mobile fallback exception scoped strictly to the `DriveSync` policy on `${bucketPrefix}-drive`, zero archive or replica access).

## 2.6 `NixCacheConstruct` (`cdk/lib/constructs/nix-cache.ts`, [nixos-host](../decisions/nixos-host.md))

Replaces the legacy `ConfigBundleConstruct` S3 asset bundle:

- Provisions private, SSE-S3 encrypted S3 bucket `${bucketPrefix}-nix-cache` (`BlockPublicAccess.BLOCK_ALL`, `enforceSSL: true`).
- Configures lifecycle expiration for objects older than `90 days` (paired with an optional periodic binary-cache GC job) so store closures do not grow unbounded.
- Grants **read-only** access (`s3:GetObject`, `s3:ListBucket`) to `EC2-WychHollow-Role` and **read/write** access to the GitHub OIDC CI deploy role (§2.12).

## 2.7 `ComputeConstruct` (`cdk/lib/constructs/compute.ts`)

### IAM Instance Role (`EC2-WychHollow-Role`)

1. **SSM Agent (no managed policy):** `ssm:UpdateInstanceInformation` and `ssmmessages:{Create,Open}{Control,Data}Channel` on `*`, the minimum Session Manager and Run Command need (HOST-6, HOST-13), in place of `AmazonSSMManagedInstanceCore`, whose `ssm:GetParameter*` on `*` broke IAM-3.
2. **Server-Accessed Primary S3 Buckets Read/Write (3 buckets only):**
   - `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject`, `s3:AbortMultipartUpload` on `${bucketPrefix}-{ente-photos,mail-blobs,ec2-backups}/*` only.
   - `s3:ListBucket`, `s3:ListBucketMultipartUploads`, `s3:GetBucketLocation` on those three bucket ARNs only.
   - **Zero access** to `${bucketPrefix}-drive`, `${bucketPrefix}-drive-replica`, `${bucketPrefix}-archive`, or `${bucketPrefix}-ente-photos-replica` ([file-storage](../decisions/file-storage.md)).
3. **Nix Binary Cache Read-Only ([nixos-host](../decisions/nixos-host.md)):**
   - `s3:GetObject`, `s3:ListBucket` on `${bucketPrefix}-nix-cache` so `Selfhost-Switch` can realize CI-signed store paths.
4. **Explicit S3 Version-Purge and Tamper Deny:**
   - `Effect: Deny` for `s3:DeleteObjectVersion`, `s3:PutBucketVersioning`, `s3:PutLifecycleConfiguration`, `s3:PutBucketPolicy`, `s3:DeleteBucket` on `${bucketPrefix}-{ente-photos,mail-blobs,ec2-backups}` and `/*`.
5. **SSM Parameter Store Secrets & Deploy Path (isolated prefixes):**
   - `ssm:GetParameter`, `ssm:GetParameters`, `ssm:GetParametersByPath` on **both**:
     - `arn:aws:ssm:${region}:${account}:parameter/wychhollow/secrets`
     - `arn:aws:ssm:${region}:${account}:parameter/wychhollow/secrets/*`
   - `ssm:GetParameter` strictly on `arn:aws:ssm:${region}:${account}:parameter/wychhollow/deploy/system-path` (for `Selfhost-Switch`).
   - `kms:Decrypt` on `*` conditioned on `kms:ViaService = ssm.${region}.amazonaws.com`.
6. **Route 53 ACME DNS-01 ([certificates](../decisions/certificates.md), [services](../decisions/services.md) — shared by Stalwart and Wildcard Proxy Cert):**
   - `route53:ChangeResourceRecordSets` on `arn:aws:route53:::hostedzone/${hostedZoneId}` with:
     - `ForAllValues:StringLike`: `{ 'route53:ChangeResourceRecordSetsNormalizedRecordNames': ['_acme-challenge.*'] }`
     - `ForAllValues:StringEquals`: `{ 'route53:ChangeResourceRecordSetsRecordTypes': ['TXT'] }`
   - `route53:GetChange`, `route53:ListResourceRecordSets` on the hosted zone, plus `route53:ListHostedZonesByName` on `*`.
7. **CloudWatch Metrics & Weekly Digest Read-Only Telemetry ([services](../decisions/services.md)):**
   - `cloudwatch:PutMetricData` on `*` conditioned on `cloudwatch:namespace = WychHollow`.
   - Read-only digest grants: `ce:GetCostAndUsage`, `ce:GetCostForecast`, `cloudwatch:GetMetricData`, and `cloudwatch:DescribeAlarms`.
8. **Zero Bedrock permissions:** `EC2-WychHollow-Role` has no `bedrock:*` grants ([bedrock](../decisions/bedrock.md)).

### Launch Template, Instance, Custom NixOS AMI, and `/srv` Volume

- **Launch Template:** `t4g.medium` (2 vCPU, 4 GiB, ARM64), private flake-built NixOS ARM64 AMI (not a public NixOS AMI, which expires after 90 days; INFRA-6) (`ec2.MachineImage.genericLinux({ [config.awsRegion]: config.amiId })`), `requireImdsv2: true`, **`httpPutResponseHopLimit: 1`** (tightened with zero OCI containers; raise to `2` only if an OCI container is ever introduced), `creditSpecification: UNLIMITED`, encrypted **30 GB** `gp3` root volume (`/dev/xvda`, seen by the kernel as `/dev/nvme0n1`; `deleteOnTermination: true`) for `/nix` and generations.
- **UserData:** Empty or constant, and not evaluated as Nix config, because `virtualisation.amazon-init.enable = false` is baked into the custom AMI (INFRA-7). Day-to-day updates flow through `Selfhost-Switch` (§2.12, §3.1, HOST-6) with zero instance replacement.
- **Instance Tags:** `Name: wych`, `Project: wychhollow`, `selfhost: server` (target tag for `Selfhost-Switch` SSM Run Command).
- **Standalone `/srv` Data Volume (`ec2.Volume` + `ec2.CfnVolumeAttachment`):** 40 GB `gp3`, encrypted, `RemovalPolicy.RETAIN`, tagged `Name: wych-srv` and `DlmSnapshot: daily`, attached at `DATA_VOLUME_DEVICE_NAME` (`/dev/sdf`). `nix/hosts/server/srv.nix` identifies the volume by that attachment slot (the `amazon-ec2-utils` udev symlink, asserted to match the CDK constant, INFRA-8), not by "first unidentified disk" or by label. `srv-volume-init` waits for the slot (`udevadm wait`, bounded by `wych.srv.waitSeconds`), refuses anything that is not an EBS volume or resolves to the root disk, and runs `mkfs.ext4 -L srv` only when `blkid -p` reports exit status `2` (no filesystem or partition-table signature). An existing `ext4` label `srv` is accepted, and any other signature or probe error fails closed. `fileSystems."/srv"` mounts the slot device with `nofail` (a missing volume degrades instead of entering emergency mode without SSM) plus an `x-systemd.device-timeout` equal to `wych.srv.waitSeconds`, so the mount waits as long as `srv-volume-init` does. `systemd-tmpfiles-setup` is ordered after `srv.mount`, and every unit in `wych.srv.consumers` (PostgreSQL, Stalwart, soft-serve, ntfy, Caddy, Miniflux, Atuin, backup, and Ente when added) carries `RequiresMountsFor=/srv` plus `Requires`/`After=srv-tmpfiles.service`. That unit re-applies `/srv` tmpfiles rules on the mounted volume, so no stateful service can start against an unmounted `/srv` (INFRA-9).

## 2.8 `DnsMailConstruct` (`cdk/lib/constructs/dns-mail.ts`)

- Looks up the existing zone via `route53.HostedZone.fromLookup(this, 'Zone', { domainName })`.
- **Phase 1 (Always provisioned — public records ONLY per [services](../decisions/services.md)):** Creates `A` records (`TTL: 300s` -> Elastic IP) strictly for hostnames tagged `exposure: 'public'` (`mail` and `ntfy`). **No public A records** are created for `autoconfig`, `git`, `rss`, `photos-api`, `atuin`, `files`, `photos`, `albums`, or `links`.
- **Phase 2 (when `enableMailDnsRecords: true`):**
  - Apex `MX`: `10 mail.${domainName}`
  - Apex `TXT` (SPF): `"v=spf1 include:amazonses.com -all"`
  - `_dmarc.${domainName}` `TXT`: `"v=DMARC1; p=${dmarcPolicy}; rua=mailto:dmarc@${domainName}; adkim=s; aspf=r"`
  - Discovery `SRV` records: `_caldavs._tcp`, `_carddavs._tcp` (`0 1 443 mail.${domainName}`), `_imaps._tcp` (`0 1 993 mail.${domainName}`), `_submissions._tcp` (`0 1 465 mail.${domainName}`).
  - `ses.EmailIdentity` for `ses.Identity.publicHostedZone(zone)` with `mailFromDomain: bounce.${domainName}` (auto-publishes 3 Easy DKIM CNAMEs + `bounce.` MX & SPF TXT).

## 2.9 `MonitoringConstruct` (`cdk/lib/constructs/monitoring.ts`)

- **SNS Alert Topic:** Subscribes `config.alertEmail`.
- **CloudWatch Alarms (prefixed `wych-` per [services](../decisions/services.md)):**
  1. `wych-status-check-system`: `StatusCheckFailed_System` (period 1 min, eval 2, >= 1) -> EC2 `RECOVER` action + SNS.
  2. `wych-status-check-instance`: `StatusCheckFailed_Instance` (period 1 min, eval 3, >= 1) -> SNS.
  3. `wych-cpu-surplus-credits`: `CPUSurplusCreditsCharged` (period 5 min, eval 1, > 0) -> SNS.
  4. `wych-backup-heartbeat`: `WychHollow` / `BackupSuccess` (`Maximum`, period 26 h, eval 1, < 1, `TreatMissingData.BREACHING`) -> SNS.
- **Route 53 Public Endpoint Health Checks (`WychHollowHealthStack` in `us-east-1`, `cdk/lib/health-stack.ts`, `OPS-4`):**
  - Dedicated `us-east-1` stack owning a `us-east-1` SNS topic subscribed to `config.alertEmail` and three Route 53 health checks + `HealthCheckStatus < 1` CloudWatch alarms:
    1. `wych-health-mail-https`: HTTPS check on `mail.${domainName}:443` path `/healthz/live` (unauthenticated Stalwart liveness probe returning `200`, explicitly allowlisted in Caddy) -> `us-east-1` alarm -> SNS.
    2. `wych-health-mail-smtp`: TCP check on `mail.${domainName}:25` -> `us-east-1` alarm -> SNS.
    3. `wych-health-ntfy-https`: HTTPS check on `ntfy.${domainName}:443` path `/v1/health` -> `us-east-1` alarm -> SNS.
- **DLM Daily Snapshot Policy:** Targets `DlmSnapshot: daily` (`/srv` volume), runs at `04:00 UTC`, retains `7` snapshots.

## 2.10 `BudgetsConstruct` (`cdk/lib/constructs/budgets.ts`)

1. **`MonthlyTotalCostBudget` (`COST`):** Limit `config.monthlyCostBudgetUsd` (`$50`), alerts `alertEmail` at `80%` `ACTUAL` and `100%` `FORECASTED`.
2. **`MonthlyDataTransferOutBudget` (`USAGE`):** Limit `100 GB`, filtered using `UsageTypeGroup` internet egress groups (`EC2: Data Transfer - Internet (Out)`, `S3: Data Transfer - Internet (Out)`) rather than unprefixed `DataTransfer-Out-Bytes`, alerting at `70%` (`70 GB`) and `90%` (`90 GB`) `ACTUAL`.
3. **`MonthlyBedrockMarketplaceCostBudget` (`COST`):** Limit `config.monthlyBedrockBudgetUsd`, covering third-party model charges billed via AWS Marketplace (`BillingEntity: ['AWS Marketplace']`) alongside `Service: ['Amazon Bedrock']` (or two paired filters / Cost Category so Anthropic Claude spend is counted; OPS-10), alerting at `50%`, `80%`, and `100%` `ACTUAL` + `100%` `FORECASTED`.

### AWS AI Cost Budget

> **Target design, not built:** #21.

A deploy runbook step, or an optional custom resource or CLI call, configures an account-level AWS **AI Cost Budget** (`PublicOnDemandCost`, `Bedrock: Inference Model (Token)`, **All models**, zero additional filters; OPS-11) notifying the SNS alert topic within minutes of usage, with **Block Bedrock requests (SCP)** enabled when deployed in an AWS Organizations member account.

## 2.11 IAM Identity Center Device Permission Sets (`cdk/lib/constructs/sso-device-access.ts`, [bedrock](../decisions/bedrock.md), [file-storage](../decisions/file-storage.md))

When `ssoInstanceArn` is provided in config, CDK synthesizes three least-privilege `sso.CfnPermissionSet` resources alongside auditable JSON policy templates under `clients/desktop/` (for accounts where IAM Identity Center lives in a separate management account):

| Permission Set | Allow Actions & Resources | Explicit Deny Actions | Consumers |
|---|---|---|---|
| `BedrockInvoke` | `bedrock:InvokeModel`, `InvokeModelWithResponseStream`, `Converse`, `ConverseStream` on target inference-profile and foundation-model ARNs in `bedrockRegions` | — | Desktop AI harnesses ([bedrock](../decisions/bedrock.md)) |
| `DriveSync` | `s3:ListBucket`, `s3:ListBucketMultipartUploads` on `${bucketPrefix}-drive`; `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject`, `s3:AbortMultipartUpload` on `${bucketPrefix}-drive/*` | `s3:DeleteObjectVersion`, `s3:PutBucket*`, `s3:PutLifecycleConfiguration`, `s3:PutBucketVersioning` | Desktop `rclone` SSO profile; Phone Termux SSO device-code login (or `wychhollow-phone-drive` fallback IAM user) |
| `ArchiveWrite` | `s3:ListBucket`, `s3:ListBucketMultipartUploads` on `${bucketPrefix}-archive`; `s3:PutObject`, `s3:GetObject`, `s3:RestoreObject`, `s3:AbortMultipartUpload` on `${bucketPrefix}-archive/*` | `s3:DeleteObject*`, `s3:PutObjectRetention`, `s3:BypassGovernanceRetention`, `s3:PutBucket*` | Desktop `rclone` archive profile only (not the phone, CLIENT-6, or EC2, IAM-2) |

The desktop signs in for Bedrock with `aws sso login --profile bedrock`.

## 2.12 `DeployConstruct` (`cdk/lib/constructs/deploy.ts`, [nixos-host](../decisions/nixos-host.md))

- **GitHub OIDC Provider & Deploy Role:**
  - CI builds `.#nixosConfigurations.server.config.system.build.toplevel` on a GitHub-hosted ARM64 runner before assuming this role.
  - Creates (or imports) the `token.actions.githubusercontent.com` OIDC provider and an IAM Role trusted strictly by `sub = repo:${config.githubRepo}:ref:refs/heads/main`.
  - Scoped strictly to:
    1. Read/write on `${bucketPrefix}-nix-cache` (pushing CI-signed closures).
    2. `ssm:PutParameter` on `arn:aws:ssm:${region}:${account}:parameter/wychhollow/deploy/*`.
    3. `ssm:SendCommand` restricted strictly to document `Selfhost-Switch` and EC2 instances matching tag `selfhost=server`, plus `ssm:GetCommandInvocation` / `ssm:ListCommandInvocations`.
- **`Selfhost-Switch` SSM Document (`ssm.CfnDocument`):**
  - Reads `/wychhollow/deploy/system-path` from SSM.
  - Runs `nix-store --realise "${SYSTEM_PATH}"` against `s3://${BUCKET_PREFIX}-nix-cache?region=${AWS_REGION}` (Nix verifies store signatures against `trusted-public-keys`).
  - Activates cleanly: `nix-env -p /nix/var/nix/profiles/system --set "${SYSTEM_PATH}"` and `"${SYSTEM_PATH}/bin/switch-to-configuration" switch`.
  - Checks whether `/run/booted-system/kernel` differs from `/run/current-system/kernel`; if so, schedules a post-backup reboot for `05:30 UTC` via systemd timer/transient unit respecting backup shutdown inhibitors.
  - Reports switch success or failure to loopback ntfy (`http://127.0.0.1:2586/alerts`).
- **Manual AMI Build Role:**
  - Separate GitHub OIDC role (manual `workflow_dispatch` only) plus AWS `vmimport` service role granting strictly the S3 staging bucket, `ec2:ImportSnapshot`, `ec2:DescribeImportSnapshotTasks`, and `ec2:RegisterImage` permissions needed to publish private NixOS ARM64 AMIs.
