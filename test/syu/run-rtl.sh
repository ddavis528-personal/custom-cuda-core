#!/usr/bin/env bash
# syu's RTL benches (test/syu/cg-units.wip.json; renamed cg-units.json when syu_ctx
# moves to rtl/syu/, where check-ngd reads its budgets (syu_ctx.ngd.json) and
# lint its signed feedback, since check-cg and check-ngd measure every
# test/**/cg-units.json): each built and replayed over
# the model's traces, then each CCV_MUT_ mutant control built and replayed,
# which must fail. The traces: `syu-test --trace` (sim/syu/run-tests.sh
# builds syu-test), into $CCV_BUILD/syu/trace.
# The last line, 'syu-rtl: all passed', comes only when every bench passes
# and every mutant fails.
# Usage: test/syu/run-rtl.sh [extra trace files...]   (CCV_BUILD, default build)
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${CCV_BUILD:-build}/syu"
mkdir -p "$out"
[ -x "$out/syu-test" ] || g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/syu \
    sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$out/syu-test"
rm -rf "$out/trace" && mkdir -p "$out/trace"
"$out/syu-test" --trace "$out/trace" >/dev/null
traces=("$out"/trace/*.syct "$@")
test/syu/cg-build.sh syu_ctx "$out/ctx" >"$out/ctx-build.log" 2>&1 || { tail -20 "$out/ctx-build.log"; exit 1; }
"$out/ctx/tb" "${traces[@]}" | tail -1
fail=0
if CCV_TB_CONTROL=stale-slot "$out/ctx/tb" "${traces[@]}" >"$out/ctx-stale-slot.log" 2>&1; then
  echo "syu-rtl: bench control stale-slot NOT caught"; fail=1
else
  echo "syu-rtl: bench control stale-slot caught: $(grep -m1 "front's slot" "$out/ctx-stale-slot.log" || tail -1 "$out/ctx-stale-slot.log")"
fi
for m in NOPARITY NODEFMASK FFINVERT KILLOP2; do
  test/syu/cg-build.sh syu_ctx "$out/ctx-$m" "CCV_MUT_$m" >"$out/ctx-$m-build.log" 2>&1 ||
    { echo "syu-rtl: mutant $m does not build"; tail -20 "$out/ctx-$m-build.log"; exit 1; }
  if "$out/ctx-$m/tb" "${traces[@]}" >"$out/ctx-$m.log" 2>&1; then
    echo "syu-rtl: mutant CCV_MUT_$m NOT caught"; fail=1
  else
    echo "syu-rtl: mutant CCV_MUT_$m caught: $(grep -m1 'the model\|the slices\|Assert\|%Error' "$out/ctx-$m.log" || tail -1 "$out/ctx-$m.log")"
  fi
done
[ $fail = 0 ] && echo 'syu-rtl: all passed'
