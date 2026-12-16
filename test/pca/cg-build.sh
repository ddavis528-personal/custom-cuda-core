#!/usr/bin/env bash
# Builds a PCA RTL unit's bench (test/pca/cg-units.json) under Verilator,
# assertions on, at the unit's parameters; the bench reads the module's
# state for Q8 (--public-flat-rw).
# Usage: test/pca/cg-build.sh <unit> <dir> [CCV_MUT_<name>]   (the bench is <dir>/tb)
# A CCV_MUT_ mutation is built only by test/pca/run-rtl.sh's mutant
# controls, never by check-cg, check-ngd or the SV-hosted build.
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2 mut=${3:-}
case "$mut" in ""|CCV_MUT_*) ;; *) echo "cg-build: $mut is not a CCV_MUT_ mutation" >&2; exit 2 ;; esac
mkdir -p "$dir"
vl() {   # top, RTL files..., bench
  local top=$1; shift
  verilator --cc --exe --build --trace -j 0 -O2 --assert --public-flat-rw -Wno-fatal -Wno-lint -Wno-style \
    ${mut:+-D$mut} --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$@"
}
case "$unit" in
  pca_div)
    vl pca_div "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/pca/pca_div.sv" "$PWD/test/pca/div_tb.cpp" ;;
  pca_eng)
    vl pca_eng "$PWD/rtl/common/ccv_common_cr_dst.sv" \
      "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" \
      "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/common/ccv_common_secded_syn.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" \
      "$PWD/rtl/common/ccv_common_array_scan.sv" "$PWD/rtl/macro/ccv_common_sram_1rw.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" \
      "$PWD/rtl/pca/pca_eng.sv" "$PWD/test/pca/eng_tb.cpp" -CFLAGS "-I$PWD/sim/skel" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
