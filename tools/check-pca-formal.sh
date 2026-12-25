#!/usr/bin/env bash
# The PCA's formal proofs (test/pca/run-formal.sh; TI-711 (4), TI-749):
# PI's script, run as it stands. Until rtl/pca/ holds the block it proves
# nothing and says so in its own line; this job passes on its exit status.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
# The log sits beside build/pca-formal, not in it: run-formal.sh starts with
# rm -rf build/pca-formal, which unlinked a log there and left a red section
# naming no proof (SW-19, SWEEP-19). A missing log fails the section.
mkdir -p build
log=build/pca-formal.log
PATH="$PWD/tools/shim:$PATH" bash test/pca/run-formal.sh >"$log" 2>&1; rc=$?
if [ ! -s "$log" ]; then
  say "PCA formal" "FAIL (its log $log is missing or empty; exit $rc)"; exit 1
elif [ $rc -eq 0 ]; then
  say "PCA formal" "PASS ($(tail -1 "$log" | cut -c1-80))"
else
  say "PCA formal" "FAIL (see $log)"; tail -20 "$log" | sed 's/^/    /'; exit 1
fi
