#!/usr/bin/env bash
# Builds an SYU RTL unit's bench (test/syu/cg-units.json) under Verilator,
# assertions on, at the unit's parameters (as test/rau/cg-build.sh).
# Usage: test/syu/cg-build.sh <unit> <dir> [CCV_MUT_<name>]   (the bench is <dir>/tb)
# A CCV_MUT_ mutation is built only by test/syu/run-rtl.sh's mutant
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
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated -I$PWD/sim/syu $d" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$@"
}
# The bar trace (S18) twice: at the model's own timing (trace/, D takes a
# report the cycle after it lands) and at the top's (trace1/, bnd_rx 1: D
# takes it at landing, P6), which is the RTL's (S19).
bartraces() {
  rm -rf "$dir/trace" "$dir/trace1" && mkdir -p "$dir/trace" "$dir/trace1"
  "$dir/syu-test" --trace-bar "$dir/trace" >/dev/null
  "$dir/syu-test" --trace-top "$dir/trace1" >/dev/null
  rm -f "$dir"/trace1/*.syct "$dir"/trace1/*.syft
}

case "$unit" in
  syu_ctx)
    # The bench's stimulus: the model's unit-test traces, beside it.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    rm -rf "$dir/trace" && mkdir -p "$dir/trace" && "$dir/syu-test" --trace "$dir/trace" >/dev/null
    vl syu_ctx_tb "" "" "$PWD/rtl/syu/syu_ctx.sv" "$PWD/test/syu/syu_ctx_tb.sv" "$PWD/test/syu/ctx_tb.cpp" ;;
  syu_ans)
    # The bench's stimulus: the model's unit-test traces with the ends
    # modelled (syu_ans holds them), beside it.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    rm -rf "$dir/trace" && mkdir -p "$dir/trace" && "$dir/syu-test" --trace-ends "$dir/trace" >/dev/null
    vl syu_ans_tb "" "" "$PWD"/rtl/common/ccv_common_cr_{nxt,cnt}.sv "$PWD/rtl/syu/syu_ctx.sv" \
      "$PWD/rtl/syu/syu_ans.sv" "$PWD/test/syu/syu_ans_tb.sv" "$PWD/test/syu/ans_tb.cpp" ;;
  syu_front)
    # The bench's stimulus: the model's unit-test traces with each message
    # taken at landing (S17's flopped ends), beside it.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    rm -rf "$dir/trace" && mkdir -p "$dir/trace" && "$dir/syu-test" --trace-front "$dir/trace" >/dev/null
    vl syu_front_tb "" "" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/syu/syu_front.sv" \
      "$PWD/test/syu/syu_front_tb.sv" "$PWD/test/syu/front_tb.cpp" ;;
  syu_bar_row)
    # The bench's stimulus: the model's unit-test traces of syu_bar (S18),
    # beside it.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    bartraces
    vl syu_bar_row_tb "" "" "$PWD/rtl/syu/syu_bar_row.sv" "$PWD/test/syu/syu_bar_row_tb.sv" "$PWD/test/syu/bar_tb.cpp" ;;
  syu_bar_cnt)
    # The same bar trace (S18), beside it.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    bartraces
    vl syu_bar_cnt_tb "" "" "$PWD/rtl/syu/syu_bar_cnt.sv" "$PWD/test/syu/syu_bar_cnt_tb.sv" "$PWD/test/syu/cnt_tb.cpp" ;;
  syu_bar_pipe)
    # The same bar trace (S18), beside it; the arrays are the macro's
    # behavioural view and the array gate's.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    bartraces
    vl syu_bar_pipe_tb "" "" "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" "$PWD/rtl/common/ccv_common_array_scan.sv" \
      "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" "$PWD/rtl/syu/syu_bar_pipe.sv" \
      "$PWD/test/syu/syu_bar_pipe_tb.sv" "$PWD/test/syu/pipe_tb.cpp" ;;
  syu_bar)
    # Not a unit (no cg-units entry): the wiring-only parent of row, cnt and
    # pipe, with its bench (bartop_tb.cpp), run by test/syu/run-rtl.sh.
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    bartraces
    vl syu_bar_tb "" "" "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" "$PWD/rtl/common/ccv_common_array_scan.sv" \
      "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" "$PWD"/rtl/syu/syu_bar_{row,cnt,pipe}.sv "$PWD/rtl/syu/syu_bar.sv" \
      "$PWD/test/syu/syu_bar_tb.sv" "$PWD/test/syu/bartop_tb.cpp" ;;
  ccv_syu)
    # SYU's top (S19): the block at its ports, every child, the gate and
    # the CSR header, with its bench (top_tb.cpp) over the model's port
    # traces (syu-test --trace-top), beside it. The top is staged in
    # test/syu/top/ until TI's swap commit moves it to rtl/syu/ with
    # links.json's boundary flops (SA-31, TI-954; AR rev 287 (1)).
    top=rtl/syu/ccv_syu.sv; [ -f "$top" ] || top=test/syu/top/ccv_syu.sv
    g++ -std=c++17 -O2 -Isim/generated -Isim/syu sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$dir/syu-test"
    rm -rf "$dir/trace" && mkdir -p "$dir/trace" && "$dir/syu-test" --trace-top "$dir/trace" >/dev/null
    vl syu_top_tb "-DCCV_CHECK -I$PWD/rtl/top/ports -I$PWD/test/syu/top" "" "$PWD/rtl/generated/ccv_csr_pkg.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/rtl/clk/ccv_common_array_cg.sv" "$PWD/rtl/common/ccv_common_array_scan.sv" \
      "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" "$PWD"/rtl/common/ccv_common_{cr_dst,cr_nxt,cr_cnt,csr_hdr}.sv \
      "$PWD"/rtl/syu/syu_{ctx,ans,front}.sv "$PWD"/rtl/syu/syu_bar_{row,cnt,pipe}.sv "$PWD/rtl/syu/syu_bar.sv" \
      "$PWD/$top" "$PWD/test/syu/syu_top_tb.sv" "$PWD/test/syu/top_tb.cpp" ;;
  *) echo "cg-build: no SYU unit $unit" >&2; exit 2 ;;
esac
