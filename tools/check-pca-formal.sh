#!/usr/bin/env bash
# The PCA's formal proofs (test/pca/run-formal.sh; TI-711 (4), TI-749):
# PI's script, run as it stands. Until rtl/pca/ holds the block it proves
# nothing and says so in its own line; this job passes on its exit status.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
mkdir -p build/pca-formal
log=build/pca-formal/run-formal.log
if PATH="$PWD/tools/shim:$PATH" bash test/pca/run-formal.sh >"$log" 2>&1; then
  say "PCA formal" "PASS ($(tail -1 "$log" | cut -c1-80))"
else
  say "PCA formal" "FAIL (see $log)"; tail -20 "$log" | sed 's/^/    /'; exit 1
fi
