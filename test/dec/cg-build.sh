#!/usr/bin/env bash
# Builds a DEC RTL unit's bench (test/dec/cg-units.json) under Verilator,
# assertions on. The benches link the DEC model's decoder (sim/dec/
# dec_decode.cpp), which they hold the RTL to.
# Usage: test/dec/cg-build.sh <unit> <dir>   (the bench is <dir>/tb)
# DEC_VL_DEFINES: Verilator defines for a control build (+define+X). Every
# build defines CCV_CHECK (clk_gated, dec_kill_wake) and CCV_DEC_BENCH_CTL
# (ccv_dec's tp_ctl selects the bench's controls).
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2
mkdir -p "$dir"
vl() {   # top, RTL files..., bench
  local top=$1; shift
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
    +define+CCV_CHECK +define+CCV_DEC_BENCH_CTL ${DEC_VL_DEFINES:-} --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" -I"$PWD/rtl/top/ports" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated -I$PWD/sim/skel -I$PWD/sim/dec -I$PWD/sim/include" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" \
    "$PWD/rtl/generated/ccv_ops_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" \
    "$@" "$PWD/sim/dec/dec_decode.cpp" "$PWD/sim/skel/oracle.cpp"
}
case "$unit" in
  dec_slot | dec_emit | dec_ctl | ccv_dec | dec)
    vl dec_tbtop "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/rtl/common/ccv_common_csr_hdr.sv" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" \
      "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" \
      "$PWD/rtl/dec/dec_slot.sv" "$PWD/rtl/dec/dec_emit.sv" "$PWD/rtl/dec/dec_ctl.sv" \
      "$PWD/rtl/dec/ccv_dec.sv" "$PWD/test/dec/dec_tbtop.sv" \
      "$PWD/test/dec/dec_tb.cpp" "$PWD/sim/dec/dec_core.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
