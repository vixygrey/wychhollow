---
area: infra
paths: [cdk/]
anchored: false
---

# Infrastructure

Requirements for the AWS infrastructure, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The AWS resources are declared in one CDK app, so the account can be rebuilt from the repository, and the instance and its data volume survive each other.

## Requirements

- **INFRA-1:** The AWS infrastructure MUST be one TypeScript CDK v2 app in `cdk/` that reads typed configuration from `cdk/config.json`, or from the file `--context configFile=...` names.
  Check: `pnpm cdk synth` succeeds with no warnings and no unresolved environment tokens.
- **INFRA-2:** The app MUST synthesize three stacks: `WychHollowStack` in `us-west-2`, `WychHollowReplicaStack` in `us-east-2` for the replica buckets, and `WychHollowHealthStack` in `us-east-1` for the public health checks.
  Check: `pnpm cdk deploy --all` provisions all three idempotently in a bootstrapped account.
- **INFRA-3:** The VPC MUST be a single-AZ, IPv4-only `/24` with one public subnet, no NAT gateway, and an S3 gateway endpoint on its route table.
  Check: a CDK assertion test finds no NAT gateway, one S3 gateway endpoint, and no IPv6 CIDR or rule.
- **INFRA-4:** The Elastic IP MUST be retained, so replacing the instance keeps its address.
  Check: replace the instance on staging and compare the address.
- **INFRA-5:** The security group MUST allow inbound IPv4 only on TCP 25, 443, 465, 587, and 993, and UDP 51820.
  Check: `scripts/verify.sh` runs an external `nmap -Pn -p-` and a UDP probe on 51820, and finds only those six open; TCP 22 and 80 are filtered.
- **INFRA-6:** The instance MUST be a `t4g.medium` booted from the private NixOS AMI built from the flake and named in configuration, never a public NixOS AMI.
  Check: a CDK assertion test on the instance type and AMI.
- **INFRA-7:** The launch template MUST require IMDSv2 with a hop limit of 1, unlimited CPU credits, an encrypted 30 GB `gp3` root volume, and constant UserData that the host never evaluates.
  Check: an IMDS query without a token fails with HTTP 401, and `virtualisation.amazon-init.enable` is false in the evaluated configuration.
- **INFRA-8:** `/srv` MUST live on its own encrypted, retained 40 GB `gp3` volume tagged for daily snapshots, and the host MUST mount it from its attachment slot, `/dev/sdf`.
  Check: a CDK assertion test, and `/srv` keeps its data and ownership across a deliberate instance replacement.
- **INFRA-9:** The host MUST wait for a late-attached `/srv` volume, MUST format it only when the slot holds a blank EBS volume, and MUST NOT start a stateful service before `/srv` is mounted.
  Check: the host VM test in `nix flake check` boots with a hot-plugged blank disk, and the init script refuses any disk carrying a signature.
- **INFRA-10:** The app SHOULD synthesize from an alternate configuration file, so a change can be tried in a throwaway staging account first.
  Check: `pnpm cdk synth -c configFile=config.example.json` synthesizes with placeholder inputs.

## Non-goals

- High availability across zones, or failover beyond EC2 auto-recovery and restoring from backup.
- IPv6.

## Related decisions

- [Region](../decisions/region.md)
- [Instance](../decisions/instance.md)
- [NixOS host](../decisions/nixos-host.md)
- [VPN](../decisions/vpn.md)
- [CDK in TypeScript](../decisions/cdk-typescript.md)

## History

- 2026-12-19: first recorded (#149).
