#!/usr/bin/env bash
# Refuse to cut a release that would ship a wrong artifact.
#
# The release process is hand-typed from context/PROJECT.md and has been executed
# correctly four times on discipline alone. This is the part a script can hold:
# the mirror, the portable harnesses, the document counts, and the two questions
# discipline is worst at - is this build stamped, and does the stamp agree with
# the changelog. Everything a GPU has to answer (selftest, probe, the exported
# PNG, the hosted hash) still runs by hand, on real hardware, and is listed at
# the end so nothing is skipped by forgetting it.
set -eu
cd "$(dirname "$0")/.."
fail=0
say() { printf '%s\n' "$*"; }
bad() { printf '  FAIL  %s\n' "$*" >&2; fail=1; }
ok()  { printf '  ok    %s\n' "$*"; }

say "SQUINT release check"

# 1. The mirror rule, in the working tree and in the commit.
if cmp -s squint.html index.html; then ok "index.html is byte-identical to squint.html"
else bad "index.html is NOT a byte copy of squint.html"; fi
if git rev-parse --quiet --verify HEAD >/dev/null 2>&1; then
  a=$(git rev-parse HEAD:squint.html 2>/dev/null || echo none)
  b=$(git rev-parse HEAD:index.html  2>/dev/null || echo none)
  if [ "$a" = "$b" ] && [ "$a" != none ]; then ok "both files are the same blob at HEAD"
  else bad "squint.html and index.html are different blobs at HEAD"; fi
fi

# 2. The portable harnesses.
if node tools/test-cabinets-node.js squint.html >/dev/null 2>&1; then ok "cabinet geometry harness"
else bad "cabinet geometry harness"; fi
if node tools/test-reduce-stages-node.js squint.html >/dev/null 2>&1; then ok "reduce-stage harness"
else bad "reduce-stage harness"; fi

# 3. Documents must not contradict the code about the probe.
if bash tools/check-docs.sh >/dev/null 2>&1; then ok "no document contradicts the probe row count"
else bad "a document states a stale probe row count (run tools/check-docs.sh)"; fi

# 4. The build stamp, and its agreement with the changelog.
build=$(grep -oE "const BUILD *= *'[^']+'" squint.html | grep -oE "'[^']+'" | tr -d "'")
if [ -z "${build:-}" ]; then
  bad "squint.html defines no BUILD constant - every copy would be anonymous"
else
  say "  build  $build"
  case "$build" in
    *-dev) bad "BUILD is a development stamp; set it to the version you are cutting" ;;
    *)
      head=$(grep -m1 -oE "^## v[0-9]+\.[0-9]+" CHANGELOG.md | grep -oE "v[0-9]+\.[0-9]+" || true)
      if [ "$build" = "$head" ]; then ok "BUILD agrees with the CHANGELOG head ($head)"
      else bad "BUILD is $build but the CHANGELOG head is ${head:-missing}"; fi ;;
  esac
fi

echo
if [ "$fail" -ne 0 ]; then
  say "REFUSED - fix the above before cutting."
  exit 1
fi
say "Automated checks pass. These still have to be done by hand, on real hardware:"
say "  - SQUINT.selftest() and SQUINT.probe() in a browser console, at the pinned row count"
say "  - one comparison PNG exported and looked at, including its caption"
say "  - after Pages rebuilds: hash the live URL against this file, then run both again on it"
say "  - re-download the published release asset and hash it"
say "  - retrofit the superseded banner on every earlier release, quoting its real numbers"
