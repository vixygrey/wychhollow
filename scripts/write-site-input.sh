#!/usr/bin/env bash
# Writes the private `site` flake input for deploy and AMI builds.
#
# Usage: WYCH_SITE_JSON='<json>' scripts/write-site-input.sh <output-dir>
#
# WYCH_SITE_JSON comes from the GitHub Actions secret of the same name, so GitHub
# masks it in public logs. This script never prints field values: on invalid input it
# reports only which field failed. Build with:
#   nix build --override-input site "path:<output-dir>" ...
#
# Schema (all strings, no extra keys):
#   domain        apex domain, e.g. "example.com"
#   bucketPrefix  S3 bucket prefix from cdk/config.json, e.g. "vc-000000"
#   awsRegion     primary region, e.g. "us-west-2"
#   sesRegion     SES region, e.g. "us-west-2"
#   alertEmail    ACME contact, e.g. "admin@example.com"
#   nixCachePublicKey  public half of NIX_CACHE_SIGNING_KEY, "<name>:<base64>"
#                      (print it with: nix key convert-secret-to-public < key)
set -euo pipefail

OUT_DIR="${1:-}"
if [[ -z "${OUT_DIR}" ]]; then
  echo "Usage: WYCH_SITE_JSON='<json>' $0 <output-dir>" >&2
  exit 2
fi

if [[ -z "${WYCH_SITE_JSON:-}" ]]; then
  echo "ERROR: WYCH_SITE_JSON is empty. Set the WYCH_SITE_JSON Actions secret (schema in $0)." >&2
  exit 1
fi

# Each check: field name, then a jq expression that must evaluate to true.
CHECKS=(
  'keys|(keys) == ["alertEmail","awsRegion","bucketPrefix","domain","nixCachePublicKey","sesRegion"]'
  'domain|.domain | type == "string" and test("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}$")'
  'bucketPrefix|.bucketPrefix | type == "string" and test("^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$")'
  'awsRegion|.awsRegion | type == "string" and test("^[a-z]{2}(-[a-z]+)+-[0-9]$")'
  'sesRegion|.sesRegion | type == "string" and test("^[a-z]{2}(-[a-z]+)+-[0-9]$")'
  'alertEmail|.alertEmail | type == "string" and test("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")'
  'nixCachePublicKey|.nixCachePublicKey | type == "string" and test("^[A-Za-z0-9._-]+:[A-Za-z0-9+/]{43}=$")'
)

if ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"${WYCH_SITE_JSON}"; then
  echo "ERROR: WYCH_SITE_JSON is not a JSON object." >&2
  exit 1
fi

FAILED=0
for check in "${CHECKS[@]}"; do
  field="${check%%|*}"
  expr="${check#*|}"
  if ! jq -e "${expr}" >/dev/null 2>&1 <<<"${WYCH_SITE_JSON}"; then
    echo "ERROR: WYCH_SITE_JSON field '${field}' is missing or invalid." >&2
    FAILED=1
  fi
done
if [[ "${FAILED}" -ne 0 ]]; then
  exit 1
fi

if jq -e '.domain == "example.com" or .bucketPrefix == "vc-000000" or (.nixCachePublicKey | endswith(":AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="))' >/dev/null 2>&1 <<<"${WYCH_SITE_JSON}"; then
  echo "ERROR: WYCH_SITE_JSON still holds the public placeholder values." >&2
  exit 1
fi

mkdir -p "${OUT_DIR}"
umask 077
jq -S . <<<"${WYCH_SITE_JSON}" >"${OUT_DIR}/site.json"
echo "Wrote validated site input to ${OUT_DIR}/site.json."
