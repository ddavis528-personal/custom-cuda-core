#!/usr/bin/env bash
# Builds a PCA RTL unit's bench (test/pca/cg-units.json) under Verilator,
# assertions on, at the unit's parameters; the bench reads the module's
# state (--public-flat-rw).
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
vb() {   # an SV bench (--binary), its top, then the files
  local top=$1; shift
  verilator --binary --timing --trace -j 0 --assert -Wno-fatal -Wno-lint -Wno-style \
    ${mut:+-D$mut} --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -I"$PWD/rtl/top/ports" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$@"
}
eng=("$PWD/rtl/common/ccv_common_cr_dst.sv" \
  "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" \
  "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/common/ccv_common_secded_syn.sv" \
  "$PWD/rtl/common/ccv_common_secded_fix.sv" \
  "$PWD/rtl/common/ccv_common_array_scan.sv" "$PWD/rtl/macro/ccv_common_sram_1rw.sv" \
  "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" \
  "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" \
  "$PWD/rtl/pca/pca_eng.sv")
case "$unit" in
  # The block top, the whole block simulated; the unit measures the top's
  # own flops (test/pca/tb_cg_pca.sv).
  ccv_pca)
    vb tb_cg_pca "$PWD/rtl/generated/ccv_csr_pkg.sv" "${eng[@]}" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/rtl/common/ccv_common_csr_hdr.sv" "$PWD/rtl/common/ccv_common_err.sv" \
      "$PWD/rtl/pca/pca_csr.sv" "$PWD/rtl/pca/ccv_pca.sv" "$PWD/test/pca/tb_cg_pca.sv" ;;
  # ccv_pca's children from rtl/common and rtl/clk at the top's parameters,
  # so check-ngd's block check times each instance (TI's test/cg units are
  # at other parameters).
  pca_clk)
    vb tb_cg_pca_clk "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/test/pca/tb_cg_pca_clk.sv" ;;
  pca_hdr)
    vb tb_cg_pca_hdr "$PWD/rtl/generated/ccv_csr_pkg.sv" "$PWD/rtl/common/ccv_common_csr_hdr.sv" \
      "$PWD/test/pca/tb_cg_pca_hdr.sv" ;;
  pca_err)
    vb tb_cg_pca_err "$PWD/rtl/common/ccv_common_err.sv" "$PWD/test/pca/tb_cg_pca_err.sv" ;;
  pca_eng)
    vl pca_eng "${eng[@]}" "$PWD/test/pca/eng_tb.cpp" -CFLAGS "-I$PWD/sim/skel" ;;
  pca_csr)
    vl pca_csr "$PWD/rtl/generated/ccv_csr_pkg.sv" "$PWD/rtl/pca/pca_csr.sv" "$PWD/test/pca/csr_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
