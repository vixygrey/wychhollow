---
spec: secrets
paths: [nix/hosts/server/secrets.nix, agent/src/, scripts/, .gitignore]
anchored: false
---

# Secrets

Requirements for secrets and identifying values, in the format Muniment's [specs](https://github.com/vixygrey/muniment/blob/main/docs/decisions/specs.md) sets out.

## Purpose

The repository is public, so nothing in it, in the Nix store, or in CI output may give away a secret or identify the deployment, and keys that only devices hold never reach the server.

## Requirements

- **SECRETS-1:** The repository MUST NOT hold, in its files, commits, or pull requests, a secret, private key, password, token, real domain, AWS account ID, Elastic IP, private AMI ID, hosted zone ID, or encrypted secret blob.
  Check: `gitleaks` and `scripts/check-privacy.sh` pass on every commit and pull request.
- **SECRETS-2:** The server secrets MUST be seeded once into SSM Parameter Store as `SecureString` parameters under `/wychhollow/secrets/`, by `scripts/seed-secrets.sh`, without printing them.
  Check: review of `scripts/seed-secrets.sh`.
- **SECRETS-3:** When the host boots, `wych secrets` MUST write each secret to `/run/secrets/<name>` on tmpfs, mode `0400`, owned by the service that reads it, in a root-owned `0711` directory.
  Check: `mount` and `stat` on the host.
- **SECRETS-4:** The Nix store MUST hold no secret value.
  Check: a search of `/nix/store` for each SSM secret value finds nothing.
- **SECRETS-5:** The generated key material and rendered WireGuard client profiles MUST live only under `.secrets/`, which git ignores.
  Check: `.gitignore`.
- **SECRETS-6:** The `rclone crypt` passwords and salts and the Atuin key MUST be kept in the owner's Git-synced secret manager and in offline escrow with the backup password, and never in SSM or on the host.
  Check: `docs/runbooks/crypt-key-escrow.md`.
- **SECRETS-7:** The flake's evaluation MUST NOT read a file under `/run/secrets` or an SSM parameter's value.
  Check: `nix flake check` evaluates in CI, which holds no secret, and review finds no module reading a file under `/run/secrets` at evaluation.
- **SECRETS-8:** The services MUST read secrets through `*File` options, `LoadCredential=`, or `EnvironmentFile=` from `/run/secrets`.
  Check: review of each service module.
- **SECRETS-9:** `scripts/write-site-input.sh` MUST NOT write any part of the `WYCH_SITE_JSON` secret's value to standard output or standard error, itself or through a command it runs.
  Why: [nixos-host](../decisions/nixos-host.md).
  Check: inspection: the script's messages name only a field or its output path, it never enables `set -x`, and every `jq` that reads the secret sends its output to `/dev/null` or the output file and its errors to `/dev/null`.

## Non-goals

- Encrypted secrets in the repository, such as `sops-nix` or `agenix`.

## Related decisions

- [Secrets](../decisions/secrets.md)
- [NixOS host](../decisions/nixos-host.md)
- [Services](../decisions/services.md)

## History

- 2026-12-19: first recorded (#149).
- 2026-12-22: SECRETS-1, SECRETS-2, SECRETS-3, SECRETS-4, and SECRETS-5 open in the EARS form, because Muniment's requirement-areas asks for it (#177); [the old text](https://github.com/vixygrey/wychhollow/blob/b5d411a46f2f20098cedeb4d63235e8c98a25978/docs/requirements/secrets.md).
- 2026-12-24: SECRETS-4 splits off SECRETS-7, which names what evaluation must not read and gets its own check, and SECRETS-8, because each requirement should hold one testable behaviour (#178); [the old text](https://github.com/vixygrey/wychhollow/blob/056c66ea3979e84f3440123bfc6d74787e651d82/docs/requirements/secrets.md).
- 2026-12-31: SECRETS-9 added, because the design required that the WYCH_SITE_JSON secret's values never reach CI logs and no requirement did (#170); [the old text](https://github.com/vixygrey/wychhollow/blob/3150478b7e5dc6465bbd0c444209a206e114cfac/docs/specs/secrets.md).
