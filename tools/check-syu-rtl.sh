#!/usr/bin/env bash
# The SYU RTL benches (SI's test/syu/run-rtl.sh; SI-10): each SYU RTL module
# under Verilator, assertions on, replayed over the SYU model's own traces
# (syu-test --trace), with the bench's control and its mutants each caught.
# Its own lines are SI's ('syu-rtl: all passed' last); a failing run fails
# here.
#
# NO SYU RTL YET: until rtl/syu/ holds a module this job has nothing to run,
# says so in its own line ('no SYU RTL yet'), and passes, checking nothing,
# so SI's first RTL push runs here without a gate change. RTL without its
# bench script fails: a module in rtl/syu/ is never in the tree unbenched.
# The control, run every time: that rule, on a stand-in tree, must refuse.
#
# The bench builds syu-test and writes its traces under $CCV_BUILD/syu;
# syu_unit (sim/syu/run-tests.sh) writes build/syu and may run beside this
# job, so this job's build root is build/syu-rtl, verify.sh's owns entry.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
# decide <tree>: none (no RTL), unbenched (RTL, no bench script) or run.
decide() {
  if ! compgen -G "$1/rtl/syu/*.sv" >/dev/null; then echo none
  elif [ ! -e "$1/test/syu/run-rtl.sh" ]; then echo unbenched
  else echo run; fi
}
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/rtl/syu"; : >"$T/rtl/syu/syu_x.sv"
if [ "$(decide "$T")" = unbenched ]; then
  say "control: SYU RTL with no bench script fails" "caught"
else
  say "control: SYU RTL with no bench script fails" "NOT CAUGHT ($(decide "$T"))"; exit 1
fi
case "$(decide .)" in
  none)
    say "SYU RTL benches" "PASS (no SYU RTL yet: rtl/syu/ holds no module, nothing run)"
    exit 0 ;;
  unbenched)
    say "SYU RTL benches" "FAIL (rtl/syu/ holds RTL, but test/syu/run-rtl.sh is absent)"
    exit 1 ;;
esac
CCV_BUILD=build/syu-rtl exec ./test/syu/run-rtl.sh
