#!/usr/bin/env bash
# The DEC's formal proofs (EI's test/dec/run-formal.sh; FA-33), run as the
# script stands, on the shimmed Yosys. Until rtl/dec/ holds a module there
# is nothing to prove, and until EI's script exists there are no proofs:
# each says so in its own line ('no DEC RTL yet', 'no DEC proofs yet') and
# passes, so EI's first push runs here without a gate change. Lint, the
# stage check, check-cg and check-ngd read rtl/dec/ from its first module
# whatever this job says.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
if ! compgen -G "rtl/dec/*.sv" >/dev/null; then
  say "DEC formal" "PASS (no DEC RTL yet: rtl/dec/ holds no module, nothing proved)"
  exit 0
fi
if [ ! -e test/dec/run-formal.sh ]; then
  say "DEC formal" "PASS (no DEC proofs yet: test/dec/run-formal.sh absent)"
  exit 0
fi
mkdir -p build/dec-formal
log=build/dec-formal/run-formal.log
if PATH="$PWD/tools/shim:$PATH" bash test/dec/run-formal.sh >"$log" 2>&1; then
  say "DEC formal" "PASS ($(tail -1 "$log" | cut -c1-80))"
else
  say "DEC formal" "FAIL (see $log)"; tail -20 "$log" | sed 's/^/    /'; exit 1
fi
