#!/usr/bin/env bash
# Builds a DCU RTL unit's bench (test/dcu/cg-units.json) under Verilator,
# assertions on, at the unit's parameters.
# Usage: test/dcu/cg-build.sh <unit> <dir>   (the bench is <dir>/tb)
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2
mkdir -p "$dir"
vl() {   # top, -G params, -D defines, RTL files..., bench
  local top=$1 g=$2 d=$3; shift 3
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style $g \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated -I$PWD/sim/skel -I$PWD/sim/dcu -I$PWD/sim/include $d" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$@"
}
# dcu_bctl's data SRAMs and their array gate (DI-87 (1)(a)): the macro views.
DAT="$PWD/rtl/common/ccv_common_array_scan.sv $PWD/rtl/macro/ccv_common_sram_1rw.sv $PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv $PWD/rtl/clk/ccv_common_array_cg.sv"
case "$unit" in
  dcu_cap)
    vl dcu_cap "" "" "$PWD/rtl/dcu/dcu_cap.sv" "$PWD/test/dcu/cap_tb.cpp" ;;
  dcu_btag)
    vl dcu_btag "" "" "$PWD/rtl/common/ccv_common_array_scan.sv" "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" \
      "$PWD/rtl/dcu/dcu_btag.sv" \
      "$PWD/test/dcu/btag_tb.cpp" ;;
  dcu_park)
    vl dcu_park "" "" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_pb)   # the control build: an entry written in a check's cycle not compared (DCU tab rev 209)
    vl dcu_park "+define+CCV_CTL_PARK_PIN_BYPASS" "" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_ce)   # the control build: CE entries left out of the cap's count (DCU tab rev 209)
    vl dcu_park "+define+CCV_CTL_PARK_CAP_IGNORES_CE" "" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_rarb)
    vl dcu_rarb "" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_rbf)   # the control build: a re-read's go while a fill answer is owed
    vl dcu_rarb "+define+CCV_CTL_RARB_REREAD_BEFORE_FILL" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_bctl)
    vl dcu_bctl "" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_rel)   # the control build: a write's reservation released at its grant
    vl dcu_bctl "+define+CCV_CTL_BCTL_REL_AT_GRANT" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_ayl)   # the control build: a held fill yields to the port every time
    vl dcu_bctl "+define+CCV_CTL_BCTL_ALWAYS_YIELD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_pnw)   # the control build: the port's head writes over the fill's
    vl dcu_bctl "+define+CCV_CTL_BCTL_PORT_NOWAIT" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_nst)   # the control build: no tag-stale marking (DI-70)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NOSTALE" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_nrw)   # the control build: the tag-stale window W alone (DI-72)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NARROW" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_mcm)   # the control build: stale marks on every take of the offer (DI-73)
    vl dcu_bctl "+define+CCV_CTL_BCTL_MC_MARK" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bdat)
    vl dcu_bdat "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/common/ccv_common_secded_fix.sv" \
      "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_nx)   # the control build: the stored check bits left out of the syndrome
    vl dcu_bdat "+define+CCV_CTL_BDAT_NOXOR" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_cf)   # the control build: the lowest nonzero code word named over a UE
    vl dcu_bdat "+define+CCV_CTL_BDAT_CE_FIRST" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bctl_wds)   # the control build: a fill's write takes the next buffer's line (DI-88)
    vl dcu_bctl "+define+CCV_CTL_BCTL_WDSEL" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_mshr)
    vl dcu_mshr "" "" "$PWD/rtl/dcu/dcu_mshr.sv" "$PWD/test/dcu/mshr_tb.cpp" ;;
  dcu_mshr_bk5)   # bank 5's instance (MA-34): the bank in its ids and lines
    vl dcu_mshr "-GBK=5" "-DMSHR_BK=5" "$PWD/rtl/dcu/dcu_mshr.sv" "$PWD/test/dcu/mshr_tb.cpp" ;;
  dcu_fill_mpick)   # dcu_fill's cross-bank picks (g_mpick; DI-67, MA rev 229)
    vl dcu_fill "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/dcu/dcu_fill.sv" \
      "$PWD/test/dcu/mpick_tb.cpp" ;;
  dcu_fill)
    vl dcu_fill "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/dcu/dcu_fill.sv" \
      "$PWD/test/dcu/fill_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
