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
vb() {   # an SV bench (--binary), its top, then the files
  local top=$1; shift
  verilator --binary --timing --trace -j 0 --assert -Wno-fatal -Wno-lint -Wno-style \
    ${mut:+-D$mut} --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$@"
}
case "$unit" in
  # ccv_rau's children from rtl/common and rtl/clk at the parent's
  # parameters, so check-ngd's block check times each instance (TI's
  # test/cg units are at other parameters): its clock gate and CSR header.
  rau_clk)
    vb tb_cg_rau_clk "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/test/rau/tb_cg_rau_clk.sv" ;;
  rau_hdr)
    vb tb_cg_rau_hdr "$PWD/rtl/generated/ccv_csr_pkg.sv" "$PWD/rtl/common/ccv_common_csr_hdr.sv" \
      "$PWD/test/rau/tb_cg_rau_hdr.sv" ;;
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
  rau|rau_cg)   # the parent, ccv_rau, twice in test/rau/rau_tb.cpp (gated and overridden); its clock
    # gate (CCV_CHECK: clk_gated) and CSR header; the bench reads rau_kill's
    # quiesced terms by Verilator's flat names (--public-flat-rw), not by an RTL edit.
    # -j 2: a parent build beside a running gate (4 cores). ccv_rau.sv waits in
    # sim/rau/rtl-wip/ until TI and IN take a hand-written RAU top (its stub,
    # the DPI wrapper, the SV-hosted run, the partition and its gate scope).
    # rau_cg: the same, with --trace, for the unit ccv_rau's scenarios
    # (rau_tb --cg <scenario> <vcd>, A's trace).
    tr=""; [ "$unit" = rau_cg ] && tr="--trace"
    verilator --cc --exe --build $tr -j 2 -O2 --assert --public-flat-rw -Wno-fatal -Wno-lint -Wno-style \
      -DCCV_CHECK ${mut:+-D$mut} \
      --top-module ccv_rau --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" -I"$PWD/rtl/top/ports" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated" \
      "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_csr_pkg.sv" \
      $(python3 tools/ccv_ctech.py | sed "s|^|$PWD/|") "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/rtl/common/ccv_common_csr_hdr.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" \
      "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" \
      "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/rau/rau_kill.sv" "$PWD/rtl/rau/rau_intake.sv" \
      "$PWD/rtl/rau/rau_admit.sv" "$PWD/rtl/rau/rau_ctx.sv" "$PWD/test/rau/rau_ctx_in_chk.sv" \
      "$PWD/sim/rau/rtl-wip/ccv_rau.sv" "$PWD/test/rau/rau_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
