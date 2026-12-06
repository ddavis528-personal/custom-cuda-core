#!/usr/bin/env bash
# The PCA model's unit tests (sim/pca/run-tests.sh; PI-1, TI-749). Its PASS
# line, 'pca-test: all passed (N tests)', is held, with N at least MIN: a
# run without it, with a failure, or with fewer tests than PI's 37 fails
# here. PI raises MIN with its tests; a drop below it is a lost test.
set -uo pipefail
cd "$(dirname "$0")/.."
MIN=37
say() { printf '  %-52s %s\n' "$1" "$2"; }
mkdir -p build/pca
log=build/pca/pca-test.log
if bash sim/pca/run-tests.sh >"$log" 2>&1 &&
   n=$(sed -n 's/^pca-test: all passed (\([0-9][0-9]*\) tests)$/\1/p' "$log" | tail -1) &&
   [ -n "$n" ] && [ "$n" -ge "$MIN" ]; then
  say "PCA unit tests" "PASS ($n tests)"
else
  say "PCA unit tests" "FAIL (want 'pca-test: all passed (N tests)', N >= $MIN; see $log)"
  tail -20 "$log" | sed 's/^/    /'; exit 1
fi
