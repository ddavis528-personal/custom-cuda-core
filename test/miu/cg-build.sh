#!/usr/bin/env bash
# Builds an MIU RTL unit's bench (test/miu/cg-units.json) under Verilator,
# assertions on, at the unit's parameters.
# Usage: test/miu/cg-build.sh <unit> <dir>   (the bench is <dir>/tb)
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2
mkdir -p "$dir"
vl() {   # top, -G params, -D defines, RTL files..., bench
  local top=$1 g=$2 d=$3; shift 3
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style $g \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated -I$PWD/sim/skel -I$PWD/sim/miu -I$PWD/sim/include $d" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$@"
}
vb() {   # an SV bench (--binary), its top, then the files (DCU's and PCA's form)
  local top=$1; shift
  verilator --binary --timing --trace -j 2 --assert -Wno-fatal -Wno-lint -Wno-style \
    --output-split 2000 --output-split-cfuncs 500 \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -I"$PWD/rtl/top/ports" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$@"
}
case "$unit" in
  miu_cap)
    vl miu_cap "" "" "$PWD/rtl/miu/miu_cap.sv" "$PWD/test/miu/cap_tb.cpp" ;;
  miu_pair)
    vl miu_pair "" "" "$PWD/rtl/miu/miu_pair.sv" "$PWD/test/miu/pair_tb.cpp" ;;
  miu_mq)
    vl miu_mq "--trace-max-width 16384 --output-split-cfuncs 500 --output-split 2000" "" "$PWD/rtl/miu/miu_kind_pkg.sv" "$PWD/rtl/miu/miu_mq.sv" "$PWD/test/miu/mq_tb.cpp" ;;
  miu_agu8)
    vl miu_agu8 "" "" "$PWD/rtl/miu/miu_agu8.sv" "$PWD/test/miu/agu8_tb.cpp" ;;
  miu_agu8_lc)
    vl miu_agu8 "-GLC=1" "-DCCV_AGU8_LC=1" "$PWD/rtl/miu/miu_agu8.sv" "$PWD/test/miu/agu8_tb.cpp" ;;
  miu_cred)
    vl miu_cred "" "" "$PWD/rtl/miu/miu_cred.sv" "$PWD/test/miu/cred_tb.cpp" ;;
  miu_form)
    vl miu_form "" "" "$PWD/rtl/miu/miu_form.sv" "$PWD/test/miu/form_tb.cpp" ;;
  miu_ids)
    vl miu_ids "" "" "$PWD/rtl/miu/miu_ids.sv" "$PWD/test/miu/ids_tb.cpp" ;;
  miu_ids_norr)   # control x_wait (MA, re:MI-87): the pick without its round robin
    vl miu_ids "+define+CCV_CTL_IDS_NORR" "-DCCV_IDS_NORR=1" "$PWD/rtl/miu/miu_ids.sv" "$PWD/test/miu/ids_tb.cpp" ;;
  miu_rcap)
    vl miu_rcap "" "" "$PWD/rtl/miu/miu_rcap.sv" "$PWD/test/miu/rcap_tb.cpp" ;;
  miu_pass)
    vl miu_pass "--trace-max-width 16384" "" "$PWD/rtl/miu/miu_kind_pkg.sv" "$PWD/rtl/miu/miu_pass.sv" "$PWD/test/miu/pass_tb.cpp" ;;
  miu_pass_pop)   # control pass-over-pass (MA rev 497): the A1 gate among candidates off
    vl miu_pass "--trace-max-width 16384 +define+CCV_CTL_PASS_OVER_PASS" "-DCCV_PASS_POP=1" "$PWD/rtl/miu/miu_kind_pkg.sv" "$PWD/rtl/miu/miu_pass.sv" "$PWD/test/miu/pass_tb.cpp" ;;
  miu_rec_r8)   # the same bench at 8 records, where every reservation can be out (records <= MQ entries)
    vl rec_top "--trace-max-width 16384 -GNR=8" "-DREC_NR=8" "$PWD/rtl/miu/miu_rec.sv" "$PWD/rtl/miu/miu_rec_rg.sv" "$PWD/rtl/miu/miu_snd.sv" \
      "$PWD/test/miu/rec_top.sv" "$PWD/test/miu/rec_tb.cpp" ;;
  miu_rec_80)   # the design point, 80 records (MA on MI-194): the bench at that size, past the MQ entries;
                  # cp_cm02h is 80 x 297 bits, so the trace is wider
    vl rec_top "--trace-max-width 32768 -GNR=80" "-DREC_NR=80" "$PWD/rtl/miu/miu_rec.sv" "$PWD/rtl/miu/miu_rec_rg.sv" "$PWD/rtl/miu/miu_snd.sv" \
      "$PWD/test/miu/rec_top.sv" "$PWD/test/miu/rec_tb.cpp" ;;
  miu_rec|miu_snd)   # one bench: miu_rec and the entries' miu_snd (test/miu/rec_top.sv)
    vl rec_top "--trace-max-width 16384" "" "$PWD/rtl/miu/miu_rec.sv" "$PWD/rtl/miu/miu_rec_rg.sv" "$PWD/rtl/miu/miu_snd.sv" \
      "$PWD/test/miu/rec_top.sv" "$PWD/test/miu/rec_tb.cpp" ;;
  miu_ext)
    vl miu_ext "--trace-max-width 8192" "" "$PWD/rtl/miu/miu_ext.sv" "$PWD/test/miu/ext_tb.cpp" ;;
  miu_out)   # with its inner helper miu_ecc (MA rev 441 (1))
    vl miu_out "--trace-max-width 16384" "" "$PWD/rtl/common/ccv_common_secded_syn.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" \
      "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/miu/miu_ecc.sv" "$PWD/rtl/miu/miu_out.sv" "$PWD/test/miu/out_tb.cpp" ;;
  miu_hitq)
    vl miu_hitq "" "" "$PWD/rtl/miu/miu_hitq.sv" "$PWD/test/miu/hitq_tb.cpp" ;;
  miu_rsp)
    vl miu_rsp "--trace-max-width 16384" "" "$PWD/rtl/miu/miu_rsp.sv" "$PWD/test/miu/rsp_tb.cpp" ;;
  miu_late)
    vl miu_late "--trace-max-width 4096" "" "$PWD/rtl/miu/miu_late.sv" "$PWD/test/miu/late_tb.cpp" ;;
  miu_lead)
    vl miu_lead "" "" "$PWD/rtl/miu/miu_lead.sv" "$PWD/test/miu/lead_tb.cpp" ;;
  miu_tlb)
    vl miu_tlb "-DCCV_CHECK" "" "$PWD/rtl/miu/miu_tlb.sv" "$PWD/test/miu/tlb_tb.cpp" ;;
  miu_a2)
    vl miu_a2 "--trace-max-width 8192" "" "$PWD/rtl/miu/miu_grp.sv" "$PWD/rtl/miu/miu_a2.sv" "$PWD/test/miu/a2_tb.cpp" ;;
  miu_a2_s64)   # MA-33 (3): 64 sets, the page offset's tag bits PA[15:13] in pa_fold
    vl miu_a2 "--trace-max-width 8192 -GDS=64" "-DCCV_A2_SETS=64" "$PWD/rtl/miu/miu_grp.sv" "$PWD/rtl/miu/miu_a2.sv" "$PWD/test/miu/a2_tb.cpp" ;;
  ccv_miu)   # the block top (IN-168 (3), DI-316): the whole block runs, the unit measures the top's own flops
    vb tb_cg_miu -y "$PWD/rtl/common" -y "$PWD/rtl/macro" -y "$PWD/rtl/ctech/sim" -y "$PWD/rtl/clk" \
      -y "$PWD/rtl/miu" "$PWD/rtl/miu/miu_kind_pkg.sv" "$PWD/rtl/miu/ccv_miu.sv" "$PWD/test/miu/tb_cg_miu.sv" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
