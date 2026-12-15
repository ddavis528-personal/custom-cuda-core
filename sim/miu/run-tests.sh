#!/usr/bin/env bash
# The MIU model's unit tests (the check-miu-unit job, MI-1): build and run
# sim/miu/miu_test.cpp. Exit 0 only if every check passes.
set -euo pipefail
cd "$(dirname "$0")/../.."
B="${CCV_BUILD:-build}/miu-unit"
mkdir -p "$B"
${CXX:-g++} -std=c++17 -O1 -Wall -Wextra -Werror -o "$B/miu_test" sim/miu/miu_test.cpp
"$B/miu_test"
# MA-71's controls (MA rev 535): each must fail the unit cases it breaks.
# Their output goes to a log of its own, so the PASS line above stays the
# run's last line of that form.
for c in defer-blind credit-blind-count; do
  if CCV_MIU_BREAK=$c "$B/miu_test" >"$B/ctl-$c.log" 2>&1; then
    echo "miu unit: control $c passed the unit cases (must fail)" >&2
    exit 1
  fi
  echo "miu unit control $c: refused ($(grep -c FAIL "$B/ctl-$c.log") case(s))"
done
