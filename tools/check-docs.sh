#!/usr/bin/env bash
# Fail if any document states a probe row count that disagrees with the code.
#
# This exists because the count drifted once and the gate's own instructions were
# the document that drifted: context/PROJECT.md told a session to expect 82 rows
# for three releases after the code had 116, so a probe that silently shrank by a
# third would have read as correct. The constant in squint.html is the authority.
set -eu
cd "$(dirname "$0")/.."

rows=$(grep -oE "const PROBE_ROWS *= *[0-9]+" squint.html | grep -oE "[0-9]+$")
if [ -z "${rows:-}" ]; then
  echo "check-docs: PROBE_ROWS is not defined in squint.html" >&2
  exit 1
fi
echo "check-docs: squint.html defines PROBE_ROWS = $rows"

# Any other bare row count claimed about probe() is a drift. Fixture counts are
# allowed to differ from the total (the total includes the row that asserts it),
# so this looks only for numbers presented as the probe's own row count.
status=0
while IFS= read -r hit; do
  n=$(printf '%s' "$hit" | grep -oE "[0-9]+" | head -1)
  if [ "$n" != "$rows" ] && [ "$n" != "$((rows - 1))" ]; then
    echo "check-docs: stale probe row count -> $hit" >&2
    status=1
  fi
done < <(grep -rnoE "(all|over) [0-9]+ rows|probe\(\) \([0-9]+ (rows|checks)|[0-9]+ (rows|checks|fixtures)[^0-9]*(of )?probe" \
           README.md README.txt CHANGELOG.md context/PROJECT.md tools/*.js 2>/dev/null || true)

if [ "$status" -eq 0 ]; then
  echo "check-docs: no document contradicts the code"
fi
exit "$status"
