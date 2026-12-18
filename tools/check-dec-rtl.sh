#!/usr/bin/env bash
# The DEC RTL benches (EI's test/dec/run-rtl.sh; FA-33): each DEC RTL
# module (dec_slot, dec_emit, dec_ctl, the parent ccv_dec; DEC D13) under
# Verilator, assertions on, against its value model at its
# units' sizes, with each bench's named controls each caught. Its own
# PASS/FAIL lines are EI's; a failing run fails here.
#
# NO DEC RTL YET: until rtl/dec/ holds a module this job has nothing to run,
# says so in its own line ('no DEC RTL yet'), and passes, checking nothing,
# so EI's first RTL push runs here without a gate change. RTL without its
# bench script fails: a module in rtl/dec/ is never in the tree unbenched.
# The control, run every time: that rule, on a stand-in tree, must refuse.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
# decide <tree>: none (no RTL), unbenched (RTL, no bench script) or run.
decide() {
  if ! compgen -G "$1/rtl/dec/*.sv" >/dev/null; then echo none
  elif [ ! -e "$1/test/dec/run-rtl.sh" ]; then echo unbenched
  else echo run; fi
}
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/rtl/dec"; : >"$T/rtl/dec/dec_x.sv"
if [ "$(decide "$T")" = unbenched ]; then
  say "control: DEC RTL with no bench script fails" "caught"
else
  say "control: DEC RTL with no bench script fails" "NOT CAUGHT ($(decide "$T"))"; exit 1
fi
case "$(decide .)" in
  none)
    say "DEC RTL benches" "PASS (no DEC RTL yet: rtl/dec/ holds no module, nothing run)"
    exit 0 ;;
  unbenched)
    say "DEC RTL benches" "FAIL (rtl/dec/ holds RTL, but test/dec/run-rtl.sh is absent)"
    exit 1 ;;
esac
exec ./test/dec/run-rtl.sh
