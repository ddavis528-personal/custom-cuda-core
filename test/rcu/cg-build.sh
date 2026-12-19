#!/usr/bin/env bash
# Builds an RCU RTL unit's bench (test/rcu/cg-units.json) under Verilator,
# assertions on, at the unit's parameters.
# Usage: test/rcu/cg-build.sh <unit> <dir>   (the bench is <dir>/tb)
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2
mkdir -p "$dir"
vl() {   # top, -G params, -D defines, RTL files..., bench
  local top=$1 g=$2 d=$3; shift 3
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style $g \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated -I$PWD/sim/skel -I$PWD/sim/rcu -I$PWD/sim/include $d" \
    "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/rcu/rcu_dec_pkg.sv" "$@"
}
case "$unit" in
  rcu_bank_slice_r32|rcu_bank_slice|rcu_bank_slice_r32_sec|rcu_bank_slice_r32_k3|rcu_bank_slice_k[023])
    rows=192 k=1 fr=1
    case "$unit" in *_r32*) rows=32 ;; esac
    case "$unit" in *_k0) k=0 ;; *_k2) k=2 ;; *_k3) k=3 ;; esac
    case "$unit" in *_sec) fr=0 ;; esac
    vl rcu_bank_slice "-GROWS=$rows -GK=$k -GFULL_ROW=$fr" \
      "-DBS_ROWS=$rows -DBS_K=$k -DBS_FULL_ROW=$fr" \
      "$PWD/rtl/rcu/rcu_bank_slice.sv" "$PWD/test/rcu/bank_slice_tb.cpp" ;;
  rcu_r)
    vl rcu_r "--public-flat-rw" "" "$PWD/rtl/rcu/rcu_xbar.sv" "$PWD/rtl/rcu/rcu_r.sv" "$PWD/test/rcu/r_tb.cpp" ;;
  rcu_pred)
    vl rcu_pred "" "" "$PWD/rtl/rcu/rcu_pred.sv" "$PWD/test/rcu/pred_tb.cpp" ;;
  rcu_isd|rcu_isd_s)
    ls=0; [ "$unit" = rcu_isd_s ] && ls=1
    vl rcu_isd "-GLS=$ls" "-DISD_LS=$ls" "$PWD/rtl/rcu/rcu_isd.sv" "$PWD/test/rcu/isd_tb.cpp" ;;
  ccv_rcu_killsleep|ccv_rcu)   # ccv_rcu: the same bench, the unit's --cg scenarios; the whole block on its gate: a kill while asleep (RA rev 127)
    verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style --public-flat-rw \
      --top-module ccv_rcu --Mdir "$dir" -o tb -DCCV_CHECK -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -I"$PWD/rtl/top/ports" -CFLAGS "-std=c++17 -O2 -I$PWD/sim/generated" \
      "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/rcu/rcu_dec_pkg.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD"/rtl/common/ccv_common_cr_{nxt,go,cnt,src,dst}.sv "$PWD/rtl/common/ccv_common_csr_hdr.sv" \
      $(ls "$PWD"/rtl/rcu/*.sv | grep -v rcu_dec_pkg) "$PWD/test/rcu/killsleep_tb.cpp" ;;
  rcu_kill)
    vl rcu_kill "" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_kill.sv" "$PWD/test/rcu/kill_tb.cpp" ;;
  rcu_mig)
    vl rcu_mig "" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_nokq)   # mig_tb's control build: quiet without the pairing credits (RA 183 (10))
    vl rcu_mig "-GKQ_CR=0" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_nold)   # mig_tb's control build: a killed warp's late map or command kept (RA 185 (2))
    vl rcu_mig "-GLATE_DROP=0" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_nokd)   # mig_tb's control build: the ack without a killed demotion's credits (RA 185 (3))
    vl rcu_mig "-GKQ_DM=0" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_nod1)   # mig_tb's control build: a killed warp's stale restore command kept (RA 198)
    vl rcu_mig "-GDIR1_DROP=0" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_nobc)   # mig_tb's control build: busy low with a demotion credit out (RA 202 (1))
    vl rcu_mig "-GBUSY_DC=0" "-I$PWD/sim/generated" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mig_cd3)
    vl rcu_mig "-GCD=3" "-I$PWD/sim/generated -DMIG_CD=3" "$PWD/rtl/common/ccv_common_cr_dst.sv" "$PWD/rtl/common/ccv_common_cr_nxt.sv" "$PWD/rtl/common/ccv_common_cr_go.sv" "$PWD/rtl/common/ccv_common_cr_cnt.sv" "$PWD/rtl/common/ccv_common_cr_src.sv" "$PWD/rtl/rcu/rcu_mig.sv" "$PWD/test/rcu/mig_tb.cpp" ;;
  rcu_mem|rcu_mem_c4)
    cp=32; [ "$unit" = rcu_mem_c4 ] && cp=4
    vl rcu_mem "-GCOPIES=$cp" "-DMM_COPIES=$cp" \
      "$PWD/rtl/rcu/rcu_mem.sv" "$PWD/test/rcu/mem_tb.cpp" ;;
  rcu_lanes|rcu_lanes_c4|rcu_lanes_sm)
    # rcu_lanes_sm: 4 copies, FULL_ROW 0 (LW writes secmask(dst); RA-236).
    cp=32; fr=1; [ "$unit" != rcu_lanes ] && cp=4; [ "$unit" = rcu_lanes_sm ] && fr=0
    vl rcu_lanes "-GCOPIES=$cp -GFULL_ROW=$fr" "-I$PWD/sim/generated -DLN_COPIES=$cp -DLN_FULL_ROW=$fr" \
      "$PWD/rtl/rcu/rcu_lanes.sv" "$PWD/test/rcu/lanes_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
