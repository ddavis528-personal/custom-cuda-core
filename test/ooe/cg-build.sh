#!/usr/bin/env bash
# Builds an OOE clock-gating unit's bench (test/ooe/cg-units.json): the
# module's live-model bench with tracing on, at the parameters
# test/ooe/run-rtl.sh derives, so a unit and the lockstep run cannot drift.
# Usage: test/ooe/cg-build.sh <unit> <dir>   (the bench is <dir>/tb)
set -euo pipefail
cd "$(dirname "$0")/../.."
unit=$1 dir=$2
pkg=rtl/generated/ccv_params_pkg.sv
val() { sed -n "s/.*localparam int $1 = \([0-9]*\);.*/\1/p" "$pkg"; }
n_rcu=$(val CCV_P_RS_RCU) n_miu=$(val CCV_P_RS_MIU) width=$(val CCV_ISSUE_WIDTH)
n=$((n_rcu + n_miu))
mkdir -p "$dir"
vl() {   # top, -G params, -D defines, RTL files..., bench
  local top=$1 g=$2 d=$3; shift 3
  verilator --cc --exe --build --trace -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style $g \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -CFLAGS "-std=c++17 -O2 $d -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
    "$PWD/rtl/ccv_assert_pkg.sv" "$@" "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp"
}
case "$unit" in
  ooe_wake)
    read -r g d < <(python3 test/ooe/wake-params.py)
    vl ooe_wake "${g//,/ }" "${d//,/ }" "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_wake.sv" "$PWD/rtl/ooe/ooe_confirm.sv" \
      "$PWD/test/ooe/wake_tb.cpp" ;;
  ooe_age_rcu|ooe_age_miu)
    if [ "$unit" = ooe_age_rcu ]; then cls=0 na=$n_rcu off=0; else cls=1 na=$n_miu off=$n_rcu; fi
    wi=$(python3 -c "import math; print(math.ceil(math.log2($n)))")   # ooe_rs's entry index
    vl ooe_age "-GN=$na -GA=$width -GOFF=$off -GWI=$wi" "-DAGE_N=$na -DAGE_A=$width -DAGE_CLS=$cls -DAGE_OFF=$off -DAGE_WI=$wi" \
      "$PWD/rtl/ooe/ooe_age.sv" "$PWD/test/ooe/age_tb.cpp" ;;
  ooe_rs|ooe_rspay_rcu|ooe_rspay_miu)
    nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
    # ooe_rs and its payload units (OA 669 (1)) in one bench, test/ooe/ooe_rs_tb.sv;
    # the units' scopes are u_rs, u_rspr and u_rspm.
    vl ooe_rs_tb "--trace-max-width 16384 -GN=$n -GNR=$n_rcu -GA=$width -GNC=$nc -GPW=182 -GPT=1" "-DRS_N=$n -DRS_NR=$n_rcu -DRS_A=$width -DRS_NC=$nc -DRS_PW=182" \
      "$PWD/rtl/ooe/ooe_rs.sv" "$PWD/rtl/ooe/ooe_rspay.sv" "$PWD/test/ooe/ooe_rs_tb.sv" "$PWD/test/ooe/rs_tb.cpp" ;;
  ooe_cmcap)
    nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
    slots=$(val CCV_TIER1_WARPS) pw=$(sed -n 's/.*kWRobTag = \([0-9]*\);.*/\1/p' sim/generated/ccv_params.h)
    vl ooe_cmcap "-GNC=$nc -GPW=$pw -GR=$slots" "-DCM_NC=$nc -DCM_PW=$pw -DCM_R=$slots" \
      "$PWD/rtl/ooe/ooe_cmcap.sv" "$PWD/test/ooe/cmcap_tb.cpp" ;;
  ooe_decq|ooe_decq_pay_lo|ooe_decq_pay_fill)
    slots=$(val CCV_TIER1_WARPS) dq=$(val CCV_P_DECQ) dqw=$(val CCV_P_DECQ_WARP_MAX)
    uops=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_dec_ooe_uop'))")
    vl ooe_decq_tb "-GS=$slots -GQ=$dq -GD=$dqw -GE=$uops -GR=$width -GP=220 -GPA=9 -GPX=17 -GPF=131 -GPK=16 -GFXB=117 -GSRB=120" \
      "-DDQ_S=$slots -DDQ_Q=$dq -DDQ_D=$dqw -DDQ_E=$uops -DDQ_R=$width -DDQ_P=220 -DDQ_PA=9 -DDQ_PX=17 -DDQ_PF=131 -DDQ_PK=16 -DDQ_FXB=117 -DDQ_SRB=120" \
      "$PWD/rtl/ooe/ooe_decq.sv" "$PWD/rtl/ooe/ooe_decq_pay.sv" "$PWD/test/ooe/ooe_decq_tb.sv" "$PWD/test/ooe/decq_tb.cpp" ;;
  ooe_decrx)
    slots=$(val CCV_TIER1_WARPS) ep=$(val CCV_P_W_FETCH_EPOCH)
    uops=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_dec_ooe_uop'))")
    vl ooe_decrx_tb "-GS=$slots -GE=$uops -GNW=32 -GEP=$ep" "-DRX_S=$slots -DRX_E=$uops" \
      "$PWD/rtl/ooe/ooe_decrx.sv" "$PWD/rtl/ooe/ooe_decrx_keep.sv" "$PWD/test/ooe/ooe_decrx_tb.sv" \
      "$PWD/test/ooe/decrx_tb.cpp" ;;
  ooe_slot)
    slots=$(val CCV_TIER1_WARPS)
    vl ooe_slot_tb "-GS=$slots -GA=$slots -GD=1" "-DSL_S=$slots -DSL_A=$slots -DSL_D=1" \
      "$PWD/rtl/ooe/ooe_slot.sv" "$PWD/test/ooe/ooe_slot_tb.sv" "$PWD/test/ooe/slot_tb.cpp" ;;
  ooe_rcupl|ooe_mempl)
    # One bench for both formatters (test/ooe/pl_tb.cpp), with the channels' layout from the schema.
    ns=$(val CCV_SECTIONS) adir=$(cd "$dir" && pwd)
    python3 test/ooe/pl-fields.py "$adir/pl_fields.h"
    vl ooe_pl_tb "--trace-max-width 16384 -GNS=$ns" "-DPL_NS=$ns -I$adir" \
      "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_rsread.sv" "$PWD/rtl/ooe/ooe_rcupl.sv" "$PWD/rtl/ooe/ooe_mempl.sv" \
      "$PWD/test/ooe/ooe_pl_tb.sv" "$PWD/test/ooe/pl_tb.cpp" ;;
  ooe_freelist_gpr|ooe_freelist_gsec|ooe_freelist_pred|ooe_freelist_gsec_fs1|ooe_freelist_pred_fs1)
    # _fs1: one free source, as ooe_rename instantiates them at its own unit's FS (TI 397, re:RI-25).
    fs=""; case $unit in *_fs1) fs=1 unit=${unit%_fs1} ;; esac
    ns=0
    if [ "$unit" = ooe_freelist_pred ]; then pool=1 nf=$(val CCV_P_PRED_REGS); else pool=0 nf=$(val CCV_P_PHYS_REGS); fi
    # The GPR rows' sections (OI-81): CCV_W_PHYS_POS bits of position, a section each.
    if [ "$unit" = ooe_freelist_gsec ]; then ns=$((1 << $(val CCV_W_PHYS_POS))); fi
    fb=$(sed -n 's/.*unsigned fl_buf = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
    fk=$(sed -n 's/.*unsigned fl_banks = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
    slots=$(val CCV_TIER1_WARPS); fs=${fs:-$slots}
    vl ooe_freelist "-DCCV_CHECK -GN=$nf -GA=$width -GB=$fb -GK=$fk -GS=$slots -GFS=$fs -GNS=$ns" \
      "-DFL_N=$nf -DFL_A=$width -DFL_B=$fb -DFL_K=$fk -DFL_S=$slots -DFL_FS=$fs -DFL_POOL=$pool -DFL_NS=$ns" \
      "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" "$PWD/test/ooe/freelist_tb.cpp" ;;
  ooe_rat)
    read -r g d < <(python3 test/ooe/rat-params.py)
    vl ooe_rat_read "-DCCV_CHECK_RAT ${g//,/ }" "${d//,/ }" "$PWD/rtl/ooe/ooe_rat.sv" "$PWD/test/ooe/ooe_ratread.sv" \
      "$PWD/test/ooe/ooe_rat_read.sv" "$PWD/test/ooe/rat_tb.cpp" ;;
  ooe_ratmap)
    read -r g d < <(python3 test/ooe/ratmap-params.py)
    vl ooe_ratmap "-DCCV_CHECK_RATMAP ${g//,/ }" "${d//,/ }" "$PWD/rtl/ooe/ooe_ratmap.sv" "$PWD/test/ooe/ratmap_tb.cpp" ;;
  ooe_sched)
    # The assembled trio (test/ooe/trio_tb.cpp): ooe_sched's leads are ooe_wake's
    # and ooe_rs's, in their own frame.
    slots=$(val CCV_TIER1_WARPS)
    fb=$(sed -n 's/.*unsigned pick_fallback = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
    nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
    read -r g d < <(python3 test/ooe/wake-params.py)
    cdly=$(echo "$d" | tr ',' '\n' | sed -n 's/-DWAKE_CMPL_DLY=//p')
    lmiss=$(echo "$d" | tr ',' '\n' | sed -n 's/-DWAKE_LAT_MISS=//p')
    vl ooe_trio "--trace-max-width 8192 -DCCV_CHECK_SCHED --public-flat-rw ${g//,/ } -GNR=$n_rcu -GA=$width -GS=$slots -GFB=$fb" \
      "-DTR_N=$n -DTR_NR=$n_rcu -DTR_A=$width -DTR_S=$slots -DTR_NC=$nc -DTR_CMPL_DLY=$cdly -DTR_LAT_MISS=$lmiss" \
      "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_confirm.sv" "$PWD/rtl/ooe/ooe_rs.sv" "$PWD/rtl/ooe/ooe_rspay.sv" "$PWD/rtl/ooe/ooe_rsread.sv" "$PWD/rtl/ooe/ooe_wake.sv" \
      "$PWD/rtl/ooe/ooe_ready.sv" "$PWD/rtl/ooe/ooe_pick.sv" "$PWD/rtl/ooe/ooe_select.sv" "$PWD/rtl/ooe/ooe_sched.sv" \
      "$PWD/test/ooe/ooe_trio.sv" "$PWD/test/ooe/trio_tb.cpp" ;;
  ooe_prodmap)
    ng=$(( $(val CCV_P_PHYS_REGS) * 4 )) np=$(val CCV_P_PRED_REGS)
    vl ooe_prodmap "--trace-max-width 8192 -GN=$n -GNR=$n_rcu -GA=$width -GNG=$ng -GNP=$np" \
      "-DPM_N=$n -DPM_NR=$n_rcu -DPM_A=$width -DPM_NG=$ng -DPM_NP=$np" \
      "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/test/ooe/prodmap_tb.cpp" ;;
  ooe_rendep)
    # Beside the ooe_prodmap it reads (test/ooe/ooe_rendep_tb.sv); the
    # unit's scope is u_dep.
    ng=$(( $(val CCV_P_PHYS_REGS) * 4 )) np=$(val CCV_P_PRED_REGS)
    vl ooe_rendep_tb "--trace-max-width 8192 -GN=$n -GNR=$n_rcu -GA=$width -GNG=$ng -GNP=$np" \
      "-DRD_N=$n -DRD_NR=$n_rcu -DRD_A=$width -DRD_NG=$ng -DRD_NP=$np" \
      "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/rtl/ooe/ooe_rendep.sv" "$PWD/test/ooe/ooe_rendep_tb.sv" \
      "$PWD/test/ooe/rendep_tb.cpp" ;;
  ooe_rename)
    # Beside the ooe_rat it reads and writes (test/ooe/ooe_rename_tb.sv);
    # the unit's scope is u_rename. Sectioned, as ooe_rename's default (NS 4,
    # OA rev 273).
    read -r g d < <(RENAME_SECTIONS=1 python3 test/ooe/rename-params.py)
    adir=$(cd "$dir" && pwd)
    python3 test/ooe/pl-fields.py "$adir/pl_fields.h"
    vl ooe_rename_tb "-DCCV_CHECK_RENAME -DCCV_CHECK_RAT ${g//,/ }" "${d//,/ } -I$adir" "$PWD/rtl/ooe/ooe_rat.sv" "$PWD/rtl/ooe/ooe_go.sv" \
      "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" "$PWD/rtl/ooe/ooe_headrd.sv" "$PWD/rtl/ooe/ooe_ren1.sv" \
      "$PWD/rtl/ooe/ooe_ren1n.sv" "$PWD/rtl/ooe/ooe_rendep.sv" "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/rtl/ooe/ooe_ren2.sv" "$PWD/rtl/ooe/ooe_rename.sv" "$PWD/test/ooe/ooe_rename_tb.sv" \
      "$PWD/test/ooe/rename_tb.cpp" ;;
  ooe_rob_w)
    # The ROB (test/ooe/rob_tb.cpp), at the pool's and the channels' sizes:
    # the four per-warp instances in the bench harness (OA-24), the unit
    # warp 0's.
    gw=$(( $(val CCV_P_W_PHYS_REG) + $(val CCV_W_PHYS_POS) )) ns=$(( 1 << $(val CCV_W_PHYS_POS) ))
    p="S=$(val CCV_TIER1_WARPS) D=$(val CCV_P_ROB_DEPTH) RP=$(val CCV_RETIRE_PER_ROB) A=$width ND=7 NM=4 NK=$(val CCV_P_BR_CKPTS) PCW=$(val CCV_ADDR_BITS) GW=$gw"
    p="$p GR=$(val CCV_P_W_PHYS_REG) NG=$(val CCV_P_PHYS_REGS) NS=$ns PW=$(val CCV_P_W_PHYS_PRED) NP=$(val CCV_P_PRED_REGS) CW=$(val CCV_W_FAULT_CAUSE)"
    vl ooe_rob_tb "$(for kv in $p; do printf -- '-G%s ' "$kv"; done)" "$(for kv in $p; do printf -- '-DRB_%s ' "$kv"; done)" \
      "$PWD/rtl/ooe/ooe_rob_w.sv" "$PWD/rtl/ooe/ooe_redir.sv" "$PWD/test/ooe/ooe_rob_tb.sv" "$PWD/test/ooe/rob_tb.cpp" ;;
  ooe_go)
    slots=$(val CCV_TIER1_WARPS)
    vl ooe_go "-GS=$slots -GR=$width" "-DGO_S=$slots -DGO_R=$width" \
      "$PWD/rtl/ooe/ooe_go.sv" "$PWD/test/ooe/go_tb.cpp" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
