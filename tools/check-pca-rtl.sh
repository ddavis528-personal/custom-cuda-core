#!/usr/bin/env bash
# The PCA RTL benches (PI's test/pca/run-rtl.sh; PI-20): each PCA RTL
# module under Verilator, assertions on, against its value model at its
# units' sizes, with each bench's named controls each caught. Its own
# PASS/FAIL lines are PI's; a failing run fails here.
#
# NO PCA RTL YET: until rtl/pca/ holds a module this job has nothing to run,
# says so in its own line ('no PCA RTL yet'), and passes, checking nothing,
# so PI's first RTL push runs here without a gate change. RTL without its
# bench script fails: a module in rtl/pca/ is never in the tree unbenched.
# The control, run every time: that rule, on a stand-in tree, must refuse.
set -uo pipefail
cd "$(dirname "$0")/.."
say() { printf '  %-52s %s\n' "$1" "$2"; }
# decide <tree>: none (no RTL), unbenched (RTL, no bench script) or run.
decide() {
  if ! compgen -G "$1/rtl/pca/*.sv" >/dev/null; then echo none
  elif [ ! -e "$1/test/pca/run-rtl.sh" ]; then echo unbenched
  else echo run; fi
}
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/rtl/pca"; : >"$T/rtl/pca/pca_x.sv"
if [ "$(decide "$T")" = unbenched ]; then
  say "control: PCA RTL with no bench script fails" "caught"
else
  say "control: PCA RTL with no bench script fails" "NOT CAUGHT ($(decide "$T"))"; exit 1
fi
case "$(decide .)" in
  none)
    say "PCA RTL benches" "PASS (no PCA RTL yet: rtl/pca/ holds no module, nothing run)"
    exit 0 ;;
  unbenched)
    say "PCA RTL benches" "FAIL (rtl/pca/ holds RTL, but test/pca/run-rtl.sh is absent)"
    exit 1 ;;
esac
exec ./test/pca/run-rtl.sh
