#!/usr/bin/env bash
# Verifies every pinned GitHub Action in .github/workflows/ resolves to the exact commit
# of the tag named in its trailing comment:
#
#   uses: owner/repo[/path]@<40-hex sha> # <tag>
#
# A SHA that is not the tag's commit (a typo, or a commit that exists only in a fork,
# which GitHub still resolves through the parent repository) fails the check.
#
# Requires `gh` authenticated (GH_TOKEN in CI). Usage: scripts/check-action-pins.sh
set -euo pipefail

WORKFLOW_DIR="${1:-.github/workflows}"
FAILED=0
CHECKED=0

resolve_tag_commit() {
  local repo="$1" tag="$2" sha type
  sha="$(gh api "repos/${repo}/git/ref/tags/${tag}" --jq '.object.sha')" || return 1
  type="$(gh api "repos/${repo}/git/ref/tags/${tag}" --jq '.object.type')" || return 1
  # Annotated tags point at a tag object; follow it to the commit.
  while [[ "${type}" == "tag" ]]; do
    read -r sha type < <(gh api "repos/${repo}/git/tags/${sha}" --jq '.object.sha + " " + .object.type') || return 1
  done
  printf '%s\n' "${sha}"
}

while IFS= read -r line; do
  file="${line%%:*}"
  rest="${line#*:}"
  if ! [[ "${rest}" =~ uses:[[:space:]]+([^@[:space:]]+)@([0-9a-f]{40})[[:space:]]+#[[:space:]]+([^[:space:]]+) ]]; then
    echo "ERROR: ${file}: pinned action without a '# <tag>' comment: ${rest}" >&2
    FAILED=1
    continue
  fi
  action="${BASH_REMATCH[1]}"
  pinned="${BASH_REMATCH[2]}"
  tag="${BASH_REMATCH[3]}"
  repo="$(awk -F/ '{print $1 "/" $2}' <<<"${action}")"
  CHECKED=$((CHECKED + 1))

  if ! real="$(resolve_tag_commit "${repo}" "${tag}")"; then
    echo "ERROR: ${file}: ${repo} has no tag '${tag}'." >&2
    FAILED=1
    continue
  fi
  if [[ "${real}" != "${pinned}" ]]; then
    echo "ERROR: ${file}: ${repo}@${pinned} is not ${tag} (${tag} is ${real})." >&2
    FAILED=1
  fi
done < <(grep -rHE 'uses:[[:space:]]+[^@[:space:]]+@[0-9a-f]{40}' "${WORKFLOW_DIR}")

# Any non-local action must be pinned by full SHA.
while IFS= read -r line; do
  echo "ERROR: action not pinned to a full commit SHA: ${line}" >&2
  FAILED=1
done < <(grep -rHE 'uses:[[:space:]]+[^.][^@[:space:]]*@' "${WORKFLOW_DIR}" | grep -vE '@[0-9a-f]{40}([[:space:]]|$)' || true)

if [[ "${FAILED}" -ne 0 ]]; then
  echo "check-action-pins: FAILED." >&2
  exit 1
fi
echo "check-action-pins: OK (${CHECKED} pinned actions match their tags)."
