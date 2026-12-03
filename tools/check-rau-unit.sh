#!/usr/bin/env bash
# The RAU model's unit tests (sim/rau/run-tests.sh; WI-1, task 118). Its
# PASS line, 'rau-test: all passed', is held exactly; a run without it, or
# with a failure, fails here.
#
# NO RAU MODEL YET: until WI pushes sim/rau/run-tests.sh this job has
# nothing to run, says so in its own line ('no RAU model yet'), and passes.
# That pass checks nothing; it exists so WI's first push runs in the gate
# without a gate change (rau-impl.md section 4). Once the script exists the
# exact line is required.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
if [ ! -e sim/rau/run-tests.sh ]; then
  say "RAU unit tests" "PASS (no RAU model yet: sim/rau/run-tests.sh absent, nothing run)"
  exit 0
fi
mkdir -p build/rau-unit
log=build/rau-unit/rau-test.log
if CCV_BUILD=build bash sim/rau/run-tests.sh >"$log" 2>&1 && grep -qx 'rau-test: all passed' "$log"; then
  say "RAU unit tests" "PASS"
else
  say "RAU unit tests" "FAIL (see $log)"; tail -20 "$log" | sed 's/^/    /'; exit 1
fi
