#!/usr/bin/env bash
set -euo pipefail

# Verify that every requirement ID cited in the repository is defined in an
# area file in docs/requirements/, and that the former FR-* and NFR-* IDs
# appear only in the Former IDs table of docs/requirements/README.md.

REQ_DIR="docs/requirements"
if [[ ! -d "${REQ_DIR}" ]]; then
  echo "ERROR: ${REQ_DIR}/ not found." >&2
  exit 1
fi

mapfile -t AREA_FILES < <(
  find "${REQ_DIR}" -maxdepth 1 -name '*.md' ! -name README.md | sort
)
if [[ "${#AREA_FILES[@]}" -eq 0 ]]; then
  echo "ERROR: ${REQ_DIR}/ holds no area files." >&2
  exit 1
fi

# A requirement is defined by its list item: "- **NET-3:** ...".
mapfile -t DEFINED_IDS < <(
  grep -hoE '^- \*\*[A-Z][A-Z0-9]*-[1-9][0-9]*:\*\*' "${AREA_FILES[@]}" |
    sed -E 's/^- \*\*(.*):\*\*$/\1/' | sort -u
)
if [[ "${#DEFINED_IDS[@]}" -eq 0 ]]; then
  echo "ERROR: no requirement IDs are defined in ${REQ_DIR}/." >&2
  exit 1
fi

PREFIXES="$(printf '%s\n' "${DEFINED_IDS[@]}" | sed -E 's/-[0-9]+$//' | sort -u | paste -sd '|' -)"

is_defined() {
  local id="$1"
  local d
  for d in "${DEFINED_IDS[@]}"; do
    if [[ "${d}" == "${id}" ]]; then
      return 0
    fi
  done
  return 1
}

FAILED=0
while IFS= read -r id; do
  if ! is_defined "${id}"; then
    echo "ERROR: undefined requirement ID cited: ${id}" >&2
    git grep -nwE "${id}" >&2 || true
    FAILED=1
  fi
done < <(
  # An ID stands alone, with no letter, digit, or hyphen before it, so the
  # tail of a former ID isn't read as one.
  git grep -IhoE "(^|[^A-Za-z0-9-])(${PREFIXES})-[0-9]+" |
    sed -E 's/^[^A-Z]//' | sort -u
)

if git grep -nIE '\bN?FR-[A-Z]+-[0-9]{3}\b' -- ':!docs/requirements/README.md' >&2; then
  echo "ERROR: former requirement IDs are cited above; cite the IDs the Former IDs table in ${REQ_DIR}/README.md gives." >&2
  FAILED=1
fi

if [[ "${FAILED}" -ne 0 ]]; then
  exit 1
fi

echo "check-req-ids: OK (${#DEFINED_IDS[@]} requirement IDs in ${#AREA_FILES[@]} areas; every cited ID is defined)."
