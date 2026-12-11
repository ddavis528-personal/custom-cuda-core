#!/usr/bin/env bash
# The RAU RTL benches (WI's test/rau/run-rtl.sh; WI-45): each RAU RTL
# module under Verilator, assertions on, against its value model at its
# units' sizes, with each bench's named controls each caught. Its own
# PASS/FAIL lines are WI's; a failing run fails here.
#
# NO RAU RTL YET: until rtl/rau/ holds a module this job has nothing to run,
# says so in its own line ('no RAU RTL yet'), and passes, checking nothing,
# so WI's first RTL push runs here without a gate change. RTL without its
# bench script fails: a module in rtl/rau/ is never in the tree unbenched.
# The control, run every time: that rule, on a stand-in tree, must refuse.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
# decide <tree>: none (no RTL), unbenched (RTL, no bench script) or run.
decide() {
  if ! compgen -G "$1/rtl/rau/*.sv" >/dev/null; then echo none
  elif [ ! -e "$1/test/rau/run-rtl.sh" ]; then echo unbenched
  else echo run; fi
}
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/rtl/rau"; : >"$T/rtl/rau/rau_x.sv"
if [ "$(decide "$T")" = unbenched ]; then
  say "control: RAU RTL with no bench script fails" "caught"
else
  say "control: RAU RTL with no bench script fails" "NOT CAUGHT ($(decide "$T"))"; exit 1
fi
case "$(decide .)" in
  none)
    say "RAU RTL benches" "PASS (no RAU RTL yet: rtl/rau/ holds no module, nothing run)"
    exit 0 ;;
  unbenched)
    say "RAU RTL benches" "FAIL (rtl/rau/ holds RTL, but test/rau/run-rtl.sh is absent)"
    exit 1 ;;
esac
exec ./test/rau/run-rtl.sh
