# Security policy

## Status and supported versions

Wychhollow is partly built and not yet deployed.
No release is tagged; only the current `main` branch is supported, and security fixes land there.

## Reporting a vulnerability

Report vulnerabilities privately, through GitHub's [private vulnerability reporting](https://github.com/vixygrey/wychhollow/security/advisories/new).
Do not open a public issue, pull request, or discussion for a suspected vulnerability.

A useful report says what the problem is, which commit it affects, how to reproduce it, and what an attacker gains.
If an AI tool helped you find or write it up, confirm the problem yourself first and include a working reproduction.

## What to expect

Wychhollow is maintained by one person, so these are targets, not guarantees:

- an acknowledgement within 7 days;
- a fix prepared privately, released, then published as a GitHub security advisory that credits you unless you prefer otherwise.

If you hear nothing after 7 days, follow up on the advisory.

## Scope

This repository is public, and it describes a private host, so the worst finding is anything that exposes that host or its secrets through the repository itself.
In scope is anything that breaks the promises the repository makes:

- a secret, key, or environment-identifying value (real domain name, AWS account ID, Elastic IP address, Route 53 hosted zone ID, private AMI ID, personal email address, or client device identifier) reaching Git, a commit message, a pull request, the Nix store, or a log;
- a CDK, IAM, NixOS, or `nftables` change that weakens the host's edge: the six-port public allowlist, the VPN-only personal services, the `/run/secrets` isolation of server secrets, or the branch-locked OIDC deploy role;
- the `wych` agent writing a secret into a log, an error message, an argument, or an environment variable;
- the `soft-serve` pre-receive hook accepting a push that is not signed or not authorized.

Out of scope: vulnerabilities in GitHub, AWS, nixpkgs, or the Rust and Node dependencies themselves, which go to their own projects; and anything that needs control of the live host, of your machine, or of your GitHub account already.

## Dependencies and scanning

Dependabot keeps the CDK packages, the `agent/` crates, the Rust toolchain, and the workflow actions current.
CI and the pre-push hooks run gitleaks and the repository's privacy check, CodeQL scans the Rust, TypeScript, and workflow files, and the `agent/` checks run `cargo deny` and `cargo audit`.
