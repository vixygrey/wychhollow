#!/usr/bin/env bash
set -euo pipefail

# Verify that every requirement ID cited in the repository is defined in an
# area file in docs/requirements/, and that the former FR-* and NFR-* IDs
# appear only in the Former IDs table of docs/requirements/README.md.
# An area's History section may also name an ID that some area's History
# retires ("retired <ID>, now ...", one ID per line), as Muniment's
# requirement-ids sets out; nothing else may.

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

# The lines of a History section, which runs from a line that is "## History",
# ignoring trailing whitespace, to the next heading of level 1 or 2 or the end
# of the file; or every other line. Area files hold no fenced headings.
# shellcheck disable=SC2016 # awk, not the shell, expands these.
HISTORY_AWK='FNR == 1 { h = 0 } /^##? / { l = $0; sub(/[ \t]+$/, "", l); h = (l == "## History") }'
history_of() { awk "${HISTORY_AWK} h" "$@"; }
body_of() { awk "${HISTORY_AWK} !h" "$@"; }

# An ID stands alone, with no letter, digit, or hyphen before it, so the
# tail of a former ID isn't read as one.
CITATION="(^|[^A-Za-z0-9-])(${PREFIXES})-[0-9]+"

mapfile -t RETIRED_IDS < <(
  history_of "${AREA_FILES[@]}" |
    grep -oE "(^|[^A-Za-z])retired (${PREFIXES})-[0-9]+" |
    sed -E 's/^.*retired //' | sort -u || true
)

is_retired() {
  local id="$1"
  local r
  for r in "${RETIRED_IDS[@]}"; do
    if [[ "${r}" == "${id}" ]]; then
      return 0
    fi
  done
  return 1
}

FAILED=0
while IFS= read -r id; do
  if ! is_defined "${id}" && ! is_retired "${id}"; then
    echo "ERROR: undefined requirement ID cited in a History section: ${id}" >&2
    git grep -nwE "${id}" -- "${REQ_DIR}" >&2 || true
    FAILED=1
  fi
done < <(
  history_of "${AREA_FILES[@]}" | grep -oE "${CITATION}" |
    sed -E 's/^[^A-Z]//' | sort -u || true
)

while IFS= read -r id; do
  if ! is_defined "${id}"; then
    echo "ERROR: undefined requirement ID cited: ${id}" >&2
    git grep -nwE "${id}" >&2 || true
    FAILED=1
  fi
done < <(
  {
    git grep -IhoE "${CITATION}" -- . "${AREA_FILES[@]/#/:!}" || true
    body_of "${AREA_FILES[@]}" | grep -oE "${CITATION}" || true
  } | sed -E 's/^[^A-Z]//' | sort -u
)

if git grep -nIE '\bN?FR-[A-Z]+-[0-9]{3}\b' -- ':!docs/requirements/README.md' >&2; then
  echo "ERROR: former requirement IDs are cited above; cite the IDs the Former IDs table in ${REQ_DIR}/README.md gives." >&2
  FAILED=1
fi

if [[ "${FAILED}" -ne 0 ]]; then
  exit 1
fi

echo "check-req-ids: OK (${#DEFINED_IDS[@]} requirement IDs in ${#AREA_FILES[@]} areas; every cited ID is defined)."
