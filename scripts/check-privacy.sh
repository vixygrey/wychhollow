#!/usr/bin/env bash
set -euo pipefail

# Scans repository files for secrets and environment-identifying metadata that
# must never enter this public repository (AGENTS.md, "Public repository privacy").
#
#   check-privacy.sh                 every tracked file, as it is in the working tree
#   check-privacy.sh --staged        the staged files (pre-commit, before a git commit)
#   check-privacy.sh --range A..B    each commit in A..B, its own changed files as they
#                                    are in that commit (pre-push, and `jj push`); an
#                                    empty range (`..`) checks every tracked file

MODE="tracked"
RANGE=""
case "${1:-}" in
  "") ;;
  --staged) MODE="staged" ;;
  --range)
    RANGE="${2:-}"
    if [[ "${RANGE}" != *..* ]]; then
      echo "Usage: $0 [--staged | --range FROM..TO]" >&2
      exit 2
    fi
    # pre-commit gives no range when it runs on every file, as `jj push` does on a
    # branch's first push: check every tracked file instead.
    if [[ "${RANGE}" == ".." ]]; then
      RANGE=""
    else
      MODE="range"
    fi
    ;;
  *)
    echo "Usage: $0 [--staged | --range FROM..TO]" >&2
    exit 2
    ;;
esac

FAILURES=0
SCANNED=0
# Prefixed to each reported file: the commit it was found in, in range mode.
WHERE=""

report_violation() {
  local rule="$1"
  local file="$2"
  local detail="$3"
  echo "PRIVACY/SECURITY VIOLATION [${rule}] in ${WHERE}${file}: ${detail}" >&2
  FAILURES=$((FAILURES + 1))
}

# Checks the given files, relative to the current directory.
scan_files() {
  SCANNED=$((SCANNED + $#))
  # 1. Forbidden file paths (real configs, keys, secret staging dirs)
  for f in "$@"; do
    case "${f}" in
      cdk/config.json | cdk/cdk.context.json | cdk.context.json | .secrets/* | secrets/* | *.key | *.pem | *.priv | *.p12 | *.pfx | *restic*password*)
        report_violation "FORBIDDEN_PATH" "${f}" "environment-specific or secret file must never be tracked"
        ;;
      cdk/config.*.json)
        if [[ "${f}" != "cdk/config.example.json" ]]; then
          report_violation "FORBIDDEN_CONFIG" "${f}" "only cdk/config.example.json may be tracked"
        fi
        ;;
      clients/*.conf)
        report_violation "FORBIDDEN_CLIENT_CONF" "${f}" "rendered client profiles must stay in gitignored .secrets/clients/"
        ;;
    esac
  done

  # 2. Content checks across text files
  for f in "$@"; do
    [[ -f "${f}" ]] || continue
    # Skip self so regex patterns in this script do not self-trigger
    [[ "${f}" == "scripts/check-privacy.sh" ]] && continue
    # Skip binary files
    if ! grep -Iq . "${f}" 2>/dev/null; then
      continue
    fi

    # 2a. Private key headers
    if grep -En -- '-----BEGIN ([A-Z0-9 ]+ )?PRIVATE KEY-----' "${f}" >/dev/null 2>&1; then
      report_violation "PRIVATE_KEY" "${f}" "contains PEM/OpenSSH private key header"
    fi

    # 2b. AWS access key IDs
    if grep -En -- '\b(AKIA|ASIA)[0-9A-Z]{16}\b' "${f}" >/dev/null 2>&1; then
      report_violation "AWS_ACCESS_KEY" "${f}" "contains AWS access key ID"
    fi

    # 2c. Non-placeholder 12-digit AWS account IDs in ARN or accountId contexts
    while IFS= read -r match; do
      if [[ "${match}" =~ ([0-9]{12}) ]]; then
        acct="${BASH_REMATCH[1]}"
        if [[ "${acct}" != "123456789012" && "${acct}" != "000000000000" ]]; then
          report_violation "AWS_ACCOUNT_ID" "${f}" "non-placeholder AWS account ID detected (${acct})"
        fi
      fi
    done < <(grep -En -- '(arn:aws:[a-z0-9-]+:[a-z0-9-]*:[0-9]{12}:|"(account|accountId)"[[:space:]]*:[[:space:]]*"[0-9]{12}")' "${f}" || true)

    # 2d. Non-placeholder Route 53 Hosted Zone IDs
    while IFS= read -r match; do
      if [[ "${match}" =~ (Z[A-Z0-9]{10,32}) ]]; then
        zid="${BASH_REMATCH[1]}"
        if [[ "${zid}" != "Z00000000000000000000" && "${zid}" != "Z1234567890ABC" ]]; then
          report_violation "HOSTED_ZONE_ID" "${f}" "non-placeholder Route 53 hosted zone ID detected (${zid})"
        fi
      fi
    done < <(grep -En -- '(hostedzone/Z[A-Z0-9]{10,32}|"(hostedZoneId|zoneId)"[[:space:]]*:[[:space:]]*"Z[A-Z0-9]{10,32}")' "${f}" || true)

    # 2e. Literal WireGuard private keys (44-char base64 ending in '=')
    if grep -En -- '^[[:space:]]*PrivateKey[[:space:]]*=[[:space:]]*[A-Za-z0-9+/]{42,43}=[[:space:]]*$' "${f}" >/dev/null 2>&1; then
      report_violation "WIREGUARD_PRIVATE_KEY" "${f}" "contains literal WireGuard PrivateKey"
    fi

    # 2f. Non-example domain, domainName, or alertEmail values in JSON/YAML configs
    #     (cdk/config.example.json, nix/site/site.json, nix/tests/site-fixture/site.json)
    while IFS= read -r match; do
      if ! grep -Eq 'example\.(com|org|net)|<domain>|\$\{' <<<"${match}"; then
        report_violation "REAL_DOMAIN_OR_EMAIL" "${f}" "config field uses non-placeholder domain/email: ${match}"
      fi
    done < <(grep -En -- '"(domain|domainName|alertEmail)"[[:space:]]*:[[:space:]]*"[^"]+"' "${f}" || true)
  done
}

if [[ "${MODE}" == "range" ]]; then
  ROOT="$(git rev-parse --show-toplevel)"
  WORK="$(mktemp -d)"
  trap 'rm -rf "${WORK}"' EXIT
  while IFS= read -r commit; do
    FILES=()
    while IFS= read -r line; do
      [[ -n "${line}" ]] && FILES+=("${line}")
    done < <(git -C "${ROOT}" diff-tree --no-commit-id --name-only -r --root --diff-filter=ACMR "${commit}")
    [[ "${#FILES[@]}" -eq 0 ]] && continue
    # Each file as this commit has it, so a value added in one commit and removed
    # in a later one is still found.
    rm -rf "${WORK:?}/tree"
    for f in "${FILES[@]}"; do
      mkdir -p "${WORK}/tree/$(dirname -- "${f}")"
      git -C "${ROOT}" show "${commit}:${f}" >"${WORK}/tree/${f}"
    done
    WHERE="commit ${commit:0:12}: "
    # Not in a subshell, so the counts scan_files keeps survive it.
    cd "${WORK}/tree"
    scan_files "${FILES[@]}"
    cd "${ROOT}"
  done < <(git -C "${ROOT}" rev-list --reverse "${RANGE}")
else
  FILES=()
  if [[ "${MODE}" == "staged" ]]; then
    while IFS= read -r line; do
      [[ -n "${line}" ]] && FILES+=("${line}")
    done < <(git diff --cached --name-only --diff-filter=ACMR)
  else
    while IFS= read -r line; do
      [[ -n "${line}" ]] && FILES+=("${line}")
    done < <(git ls-files)
  fi
  if [[ "${#FILES[@]}" -eq 0 ]]; then
    echo "check-privacy: no files to inspect."
    exit 0
  fi
  scan_files "${FILES[@]}"
fi

if [[ "${FAILURES}" -gt 0 ]]; then
  echo "check-privacy: FAILED with ${FAILURES} violation(s)." >&2
  exit 1
fi

echo "check-privacy: OK (${SCANNED} files scanned in ${MODE} mode)."
