---
area: secrets
paths: [nix/hosts/server/secrets.nix, agent/src/, scripts/, .gitignore]
anchored: false
---

# Secrets

Requirements for secrets and identifying values, in the format Muniment's [requirement-areas](https://github.com/vixygrey/muniment/blob/main/docs/decisions/requirement-areas.md) sets out.

## Purpose

The repository is public, so nothing in it, in the Nix store, or in CI output may give away a secret or identify the deployment, and keys that only devices hold never reach the server.

## Requirements

- **SECRETS-1:** No secret, private key, password, token, real domain, AWS account ID, Elastic IP, private AMI ID, or hosted zone ID MAY appear in the repository, its commits, or its pull requests, nor any encrypted secret blob.
  Check: `gitleaks` and `scripts/check-privacy.sh` pass on every commit and pull request.
- **SECRETS-2:** Server secrets MUST be seeded once into SSM Parameter Store as `SecureString` parameters under `/wychhollow/secrets/`, by `scripts/seed-secrets.sh`, without printing them.
  Check: review of `scripts/seed-secrets.sh`.
- **SECRETS-3:** At boot, `wych secrets` MUST write each secret to `/run/secrets/<name>` on tmpfs, mode `0400`, owned by the service that reads it, in a root-owned `0711` directory.
  Check: `mount` and `stat` on the host.
- **SECRETS-4:** No secret value MAY enter the Nix store or flake evaluation; services MUST read secrets through `*File` options, `LoadCredential=`, or `EnvironmentFile=` from `/run/secrets`.
  Check: a search of `/nix/store` for each SSM secret value finds nothing.
- **SECRETS-5:** Generated key material and rendered WireGuard client profiles MUST live only under `.secrets/`, which git ignores.
  Check: `.gitignore`.
- **SECRETS-6:** The `rclone crypt` passwords and salts and the Atuin key MUST be kept in the owner's Git-synced secret manager and in offline escrow with the backup password, and never in SSM or on the host.
  Check: `docs/runbooks/crypt-key-escrow.md`.

## Non-goals

- Encrypted secrets in the repository, such as `sops-nix` or `agenix`.

## Related decisions

- [Secrets](../decisions/secrets.md)
- [NixOS host](../decisions/nixos-host.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
