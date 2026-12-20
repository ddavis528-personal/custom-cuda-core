#!/usr/bin/env bash
# Builds a RAU RTL unit's bench (test/rau/cg-units.json) under Verilator,
# assertions on, at the unit's parameters.
# Usage: test/rau/cg-build.sh <unit> <dir> [CCV_MUT_<name>]   (the bench is <dir>/tb)
# A CCV_MUT_ mutation (WI-53 R3) is built only by run-rtl.sh's mutant
# controls, never by check-cg, check-ngd or the SV-hosted build.
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2 mut=${3:-}
case "$mut" in ""|CCV_MUT_*) ;; *) echo "cg-build: $mut is not a CCV_MUT_ mutation" >&2; exit 2 ;; esac
mkdir -p "$dir"
vl() {   # top, -G params, -CFLAGS extras, RTL files..., bench
  local top=$1 g=$2 d=$3; shift 3
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style $g ${mut:+-D$mut} \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated $d" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$@"
}
case "$unit" in
  rau_kill)
    vl rau_kill "" "${mut:+-D$mut}" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/rau/rau_kill.sv" \
      "$PWD/test/rau/kill_tb.cpp" ;;
  rau_intake)
    vl rau_intake "" "" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" \
      "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rau/rau_intake.sv" "$PWD/test/rau/intake_tb.cpp" ;;
  rau_admit)
    vl rau_admit "" "" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" \
      "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rau/rau_admit.sv" "$PWD/test/rau/admit_tb.cpp" ;;
  rau_ctx|rau_ctx_conc0)   # conc0: run-rtl.sh's second build, the migration cap at one
    # FB_LIVE: the bench's longest victim wait, its migration (drained, 4 + 90)
    # and its free (the credit, 1 + 40), with the pick and the lead (4): 139
    g="-GFB_LIVE=139"; d=""
    [ "$unit" = rau_ctx_conc0 ] && g="$g -GCONC=0 -GPLACES=4" && d="-DCTX_CONC=0 -DCTX_PLACES=4"
    d="$d${mut:+ -D$mut}"
    vl rau_ctx "$g" "$d" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" \
      "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rau/rau_ctx.sv" "$PWD/test/rau/rau_ctx_in_chk.sv" "$PWD/test/rau/ctx_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
