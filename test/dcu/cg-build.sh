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
vb() {   # an SV bench (--binary), its top, then the files (PCA's test/pca/cg-build.sh)
  local top=$1; shift
  verilator --binary --timing --trace -j 0 --assert -Wno-fatal -Wno-lint -Wno-style \
    --top-module "$top" --Mdir "$dir" -o tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
    -I"$PWD/rtl/top/ports" "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$@"
}
# dcu_bctl's data SRAMs and their array gate (DI-87 (1)(a)): the macro views.
DAT="$PWD/rtl/common/ccv_common_array_scan.sv $PWD/rtl/macro/ccv_common_sram_1rw.sv $PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv $PWD/rtl/clk/ccv_common_array_cg.sv"
case "$unit" in
  dcu_pfcfg)
    vl dcu_pfcfg "" "" "$PWD/rtl/dcu/dcu_pfcfg.sv" "$PWD/test/dcu/pfcfg_tb.cpp" ;;
  dcu_pf_bq)
    vl dcu_pf_bq "" "" "$PWD/rtl/dcu/dcu_pf_bq.sv" "$PWD/test/dcu/pf_bq_tb.cpp" ;;
  dcu_pf_st)
    vl dcu_pf_st "" "" "$PWD/rtl/dcu/dcu_pf_st.sv" "$PWD/test/dcu/pf_st_tb.cpp" ;;
  dcu_pf_st_fm1)   # the control build: the first trigger at one degree, not two (MA rev 549)
    vl dcu_pf_st "-GFIRST_MUL=1" "" "$PWD/rtl/dcu/dcu_pf_st.sv" "$PWD/test/dcu/pf_st_tb.cpp" ;;
  dcu_pf_st_sfi)   # the control build: a trigger not refused when the sequencer is full (CCV-L23 sfull)
    vl dcu_pf_st "+define+CCV_CTL_ST_SFULL_IGNORED" "" "$PWD/rtl/dcu/dcu_pf_st.sv" "$PWD/test/dcu/pf_st_tb.cpp" ;;
  dcu_pf_st_rfwd)   # the control build: a refused trigger's end forwarded (MA rev 545)
    vl dcu_pf_st "+define+CCV_CTL_ST_REFUSED_FWD" "" "$PWD/rtl/dcu/dcu_pf_st.sv" "$PWD/test/dcu/pf_st_tb.cpp" ;;
  dcu_pf_seq)
    vl dcu_pf_seq "" "" "$PWD/rtl/dcu/dcu_pf_seq.sv" "$PWD/test/dcu/pf_seq_tb.cpp" ;;
  dcu_pf_seq8)   # the backlog at 8 (MA rev 547: 4 or 8 follows MA's grid)
    vl dcu_pf_seq "-GSEQ_TRIGS=8" "-DPF_SEQ_TRIGS=8" "$PWD/rtl/dcu/dcu_pf_seq.sv" "$PWD/test/dcu/pf_seq_tb.cpp" ;;
  dcu_pf_seq_noif)   # the control build: sfull without the triggers on their way (MA rev 544)
    vl dcu_pf_seq "+define+CCV_CTL_SEQ_NO_INFLIGHT" "" "$PWD/rtl/dcu/dcu_pf_seq.sv" "$PWD/test/dcu/pf_seq_tb.cpp" ;;
  dcu_pf_tin)
    vl dcu_pf_tin "" "" "$PWD/rtl/dcu/dcu_pf_tin.sv" "$PWD/test/dcu/pf_tin_tb.cpp" ;;
  dcu_wake)
    vl dcu_wake "" "" "$PWD/rtl/dcu/dcu_wake.sv" "$PWD/test/dcu/wake_tb.cpp" ;;
  dcu_wake_nwb)   # the control build: the writeback buffer's term dropped (MA rev 498 (2))
    vl dcu_wake "+define+CCV_CTL_WAKE_NO_WB" "" "$PWD/rtl/dcu/dcu_wake.sv" "$PWD/test/dcu/wake_tb.cpp" ;;
  dcu_mon)
    vl dcu_mon "" "" "$PWD/rtl/dcu/dcu_mon.sv" "$PWD/test/dcu/mon_tb.cpp" ;;
  dcu_mon_nprb)   # the control build: the probe port's compare dropped
    vl dcu_mon "+define+CCV_CTL_MON_NO_PRB" "" "$PWD/rtl/dcu/dcu_mon.sv" "$PWD/test/dcu/mon_tb.cpp" ;;
  dcu_cap)
    vl dcu_cap "" "" "$PWD/rtl/dcu/dcu_cap.sv" "$PWD/test/dcu/cap_tb.cpp" ;;
  dcu_cap_dcrd)   # the control build: a dropped lookup's credit withheld (DI-278 (1))
    vl dcu_cap "+define+CCV_CTL_CAP_DROP_NO_CREDIT" "" "$PWD/rtl/dcu/dcu_cap.sv" "$PWD/test/dcu/cap_tb.cpp" ;;
  dcu_cred)
    vl dcu_cred "" "" "$PWD/rtl/dcu/dcu_cred.sv" "$PWD/test/dcu/cred_tb.cpp" ;;
  dcu_cred_eo)   # the control build: the valid sees only the entry returns (MA 636 (2))
    vl dcu_cred "+define+CCV_CTL_CRED_ENT_ONLY" "" "$PWD/rtl/dcu/dcu_cred.sv" "$PWD/test/dcu/cred_tb.cpp" ;;
  dcu_btag)
    vl dcu_btag "" "" "$PWD/rtl/common/ccv_common_array_scan.sv" "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" \
      "$PWD/rtl/dcu/dcu_btag.sv" \
      "$PWD/test/dcu/btag_tb.cpp" ;;
  dcu_rslot)
    vl dcu_rslot "--trace-max-width 16384" "" "$PWD/rtl/dcu/dcu_rslot.sv" "$PWD/test/dcu/rslot_tb.cpp" ;;
  dcu_rslot_nl)   # the control build: the payload gated on last cycle's valid (no lead)
    vl dcu_rslot "--trace-max-width 16384 +define+CCV_CTL_RSLOT_NO_LEAD" "" "$PWD/rtl/dcu/dcu_rslot.sv" "$PWD/test/dcu/rslot_tb.cpp" ;;
  dcu_rslot_bm)   # the control build: a dcu_bstm source routed from its bank's raw read
    vl dcu_rslot "--trace-max-width 16384 +define+CCV_CTL_RSLOT_BSTM_RAW" "" "$PWD/rtl/dcu/dcu_rslot.sv" "$PWD/test/dcu/rslot_tb.cpp" ;;
  dcu_rarb)
    vl dcu_rarb "" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_rbf)   # the control build: a re-read's go while a fill answer is owed
    vl dcu_rarb "+define+CCV_CTL_RARB_REREAD_BEFORE_FILL" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_h1)   # the control build: a fill holds every go one cycle past CCV_DCU_FILL_HOLD (DI-170)
    vl dcu_rarb "+define+CCV_CTL_RARB_HOLD_ONE_MORE" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_lu)   # the control build: the lead's fill answers left out of the go's count (DI-169 (a))
    vl dcu_rarb "+define+CCV_CTL_RARB_LEAD_UNCOUNTED" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_gb)   # the control build: a go held by its bank's answer (go-blocked, MA rev 571 (4a))
    vl dcu_rarb "+define+CCV_CTL_RARB_GO_BLOCKED" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_gk)   # the control build: a go over dcu_bctl's bkw and fhq (go-booked, MA rev 576-579)
    vl dcu_rarb "+define+CCV_CTL_RARB_GO_BOOKED" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_rarb_ac)   # the control build: an ack dropped beside its bank's answer (ack-lane-collide, DI-189 (6))
    vl dcu_rarb "+define+CCV_CTL_RARB_ACK_COLLIDE" "" "$PWD/rtl/dcu/dcu_rarb.sv" "$PWD/test/dcu/rarb_tb.cpp" ;;
  dcu_park)
    vl dcu_park "${PARK_G:-}" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_pb)   # the control build: the write-in rows not compared (park-pin-bypass)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_PIN_BYPASS" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_nc)   # the control build: the answers at D3 and D4 not compared (park-pin-no-carry)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_NO_CARRY" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_nl)   # the control build: a fill lead's cycle checked against vck (park-pin-no-lead)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_NO_LEAD" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_cc)   # the control build: CE entries left out of the cap (park-cap-ignores-ce)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_CAP_IGNORES_CE" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_ck)   # the control build: a CE entry kept past its second re-read, its pin leaked (park-ce-keeps)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_CE_KEEPS" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_nm)   # the control build: a read's CE written beside its lost entry (park-no-merge)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_NO_MERGE" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_park_rc)   # the control build: a re-read's CE ignored, its entry retired (park-reread-ce-retires)
    vl dcu_park "${PARK_G:-} +define+CCV_CTL_PARK_REREAD_CE_RETIRES" "${PARK_D:-}" "$PWD/rtl/dcu/dcu_park.sv" "$PWD/test/dcu/park_tb.cpp" ;;
  dcu_bctl)
    vl dcu_bctl "" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_bk[1-7])   # the bench at bank k (MA 649: the strap bank_cr00h tied at k; one netlist for every bank)
    k=${unit#dcu_bctl_bk}
    vl dcu_bctl "" "-DBCTL_BK=$k" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_vhp)   # the control build: a read on a fill's victim answers in the no-park window (victim-hit-parks)
    vl dcu_bctl "+define+CCV_CTL_BCTL_VICTIM_HIT_PARKS" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_rel)   # the control build: a write's reservation released at its grant
    vl dcu_bctl "+define+CCV_CTL_BCTL_REL_AT_GRANT" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_ayl)   # the control build: a held fill yields to the port every time
    vl dcu_bctl "+define+CCV_CTL_BCTL_ALWAYS_YIELD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_pnw)   # the control build: the port's head writes over the fill's
    vl dcu_bctl "+define+CCV_CTL_BCTL_PORT_NOWAIT" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_lb)   # the control build: the lead's order compare skips the hit FIFO (bord-lead-bypass, DI-189)
    vl dcu_bctl "+define+CCV_CTL_BCTL_LEAD_BYPASS" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_ng2)   # the control build: the lead compare's G + 2 term dropped (no-g2, DI-190 (C), MA rev 516 (ii))
    vl dcu_bctl "+define+CCV_CTL_BCTL_NO_G2" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_san)   # the control build: a store lead's kept access answers (store-answer, MA rev 515 (i))
    vl dcu_bctl "+define+CCV_CTL_BCTL_STORE_ANSWER" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_nst)   # the control build: no tag-stale marking (DI-70)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NOSTALE" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_nrw)   # the control build: the tag-stale window W alone (DI-72)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NARROW" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_nsd)   # the control build: a loser whose set is in the no-park window at its D2 queued fresh (DI-232)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NO_NSD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_pnh)   # the control build: a payload snapshots past an older same-set waiter (MA rev 566, DI-243)
    vl dcu_bctl "+define+CCV_CTL_BCTL_PAY_NOHOLD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_mcm)   # the control build: stale marks on every take of the offer (DI-73)
    vl dcu_bctl "+define+CCV_CTL_BCTL_MC_MARK" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" \
      "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_rhd)   # the control build: a mispredict's re-read goes ahead of a held fill (reread-held, MA rev 565)
    vl dcu_bctl "+define+CCV_CTL_BCTL_REREAD_HELD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_rbk)   # the control build: a mispredict's re-read ignores bh and bw (reread-book, DI-240 (a1))
    vl dcu_bctl "+define+CCV_CTL_BCTL_REREAD_BOOK" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_exh)   # the control build: a re-read held by a booking or a held fill not kept out of the pick (exm-held, DI-158)
    vl dcu_bctl "+define+CCV_CTL_BCTL_EXM_HELD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_wfo)   # the control build: an other slot's payload keeps the write's fields held, mwq stale (DI-242)
    vl dcu_bctl "+define+CCV_CTL_BCTL_WFH_OTHER" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_fnk)   # the control build: the rewrite's cancel ignored (a replaced line's old data written)
    vl dcu_bctl "+define+CCV_CTL_BCTL_FIX_NOKILL" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_pos)   # the control build: dcu_park's old bit ignored, store reads go past an old entry (MA rev 569 (4c))
    vl dcu_bctl "+define+CCV_CTL_BCTL_PARK_OLD_STORES" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_clv)   # the control build: every victim taken as clean (a dirty victim's fill writes unread: DI-256)
    vl dcu_bctl "+define+CCV_CTL_BCTL_CLEAN_VICTIM" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_khd0)  # the control build: khd tied to 0 (a check's line live in a writeback buffer not held: DI-245)
    vl dcu_bctl "+define+CCV_CTL_BCTL_KHD0" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_novf)  # the control build: no victim hold on khd (a check of a dirty victim's set between its write and dcu_wb's live bit not held: MA rev 569)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NOVF" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_wcki)  # the control build: wck tied to 0 (dcu_park checks the wrong way for the booked write: MA rev 571 (4b))
    vl dcu_bctl "+define+CCV_CTL_BCTL_WCK_IGNORED" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_pgu)  # the control build: the park's want holds nothing free, a go meets a grant at the bank (park-unheld, MA revs 576-579)
    vl dcu_bctl "+define+CCV_CTL_BCTL_PARK_UNHELD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_snb)  # the control build: a store read never held for bord's book (CCV-L23 bk0/bk1, DI-190 (C))
    vl dcu_bctl "+define+CCV_CTL_BCTL_STORE_NOBOOK" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_mui)  # the control build: the merge read's UE never withholds the booked write (CCV-L23 mue)
    vl dcu_bctl "+define+CCV_CTL_BCTL_MUE_IGNORED" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_ncp)  # the control build: park's cap never holds a lookup (CCV-L23 pcap)
    vl dcu_bctl "+define+CCV_CTL_BCTL_NOCAP" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_snh)  # the control build: a store read never held for a late answer before its rarb decision (MA rev 575)
    vl dcu_bctl "+define+CCV_CTL_BCTL_STORE_NOHOLD" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bctl_snp)  # the control build: a store read never held for a pinned line (store-nopin, MA rev 578 (4))
    vl dcu_bctl "+define+CCV_CTL_BCTL_STORE_NOPIN" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_bstd|dcu_bstd_hi|dcu_bstd_dw)   # the store data; its controls: the highest free entry, a dropped store's entry
    case "$unit" in dcu_bstd_hi) d="+define+CCV_CTL_BSTD_HIGHEST" ;; dcu_bstd_dw) d="+define+CCV_CTL_BSTD_DROPWRITE" ;; *) d="" ;; esac
    vl dcu_bstd "--trace-max-width 16384 $d" "" "$PWD/rtl/common/ccv_common_array_scan.sv" "$PWD/rtl/macro/ccv_common_rf_1r1w.sv" \
      "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_array_cg.sv" \
      "$PWD/rtl/dcu/dcu_bstd.sv" "$PWD/test/dcu/bstd_tb.cpp" ;;
  dcu_bord|dcu_bord_g6|dcu_bord_nd|dcu_bord_3)   # store bookings and dirty bits; at gap 6; controls: no dirty bit, a third booking (gap 6)
    case "$unit" in dcu_bord_g6) g="-GGAP=6" c="-DBORD_GAP=6" ;; dcu_bord_nd) g="+define+CCV_CTL_BORD_NODIRTY" c="" ;;
      dcu_bord_3) g="-GGAP=6 +define+CCV_CTL_BORD_THREE" c="-DBORD_GAP=6" ;; *) g="" c="" ;; esac
    vl dcu_bord "$g" "$c" "$PWD/rtl/dcu/dcu_bord.sv" "$PWD/test/dcu/bord_tb.cpp" ;;
  dcu_bstm|dcu_bstm_nf|dcu_bstm_wh|dcu_bstm_cm)   # the store merge; its controls: no correction, the mask ignored, a re-read merged
    case "$unit" in dcu_bstm_nf) d="+define+CCV_CTL_BSTM_NOFIX" ;; dcu_bstm_wh) d="+define+CCV_CTL_BSTM_WHOLE" ;;
      dcu_bstm_cm) d="+define+CCV_CTL_BSTM_CR_MERGE" ;; *) d="" ;; esac
    vl dcu_bstm "--trace-max-width 16384 $d" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bstm.sv" "$PWD/test/dcu/bstm_tb.cpp" ;;
  dcu_prb|dcu_prb_nd|dcu_prb_fx|dcu_prb_nf)   # the probe buffers; its controls: a dirty line's ack without its data, acks by buffer, a write in the look's cycle lost
    case "$unit" in dcu_prb_nd) d="+define+CCV_CTL_PRB_NODIRTY" ;; dcu_prb_fx) d="+define+CCV_CTL_PRB_FIXED" ;;
                    dcu_prb_nf) d="+define+CCV_CTL_PRB_NOFW" ;; *) d="" ;; esac
    vl dcu_prb "--trace-max-width 16384 $d" "" "$PWD/rtl/dcu/dcu_prb.sv" "$PWD/test/dcu/prb_tb.cpp" ;;
  dcu_wb|dcu_wb_nf|dcu_wb_fx|dcu_wb_ea|dcu_wb_nw)   # the writeback buffers; its controls: no correction, fixed-priority offers, the line's window a cycle early, offered before the line
    case "$unit" in dcu_wb_nf) d="+define+CCV_CTL_WB_NOFIX" ;; dcu_wb_fx) d="+define+CCV_CTL_WB_FIXED" ;;
                    dcu_wb_ea) d="+define+CCV_CTL_WB_EARLY" ;; dcu_wb_nw) d="+define+CCV_CTL_WB_NOWAIT" ;; *) d="" ;; esac
    vl dcu_wb "--trace-max-width 16384 $d" "" "$PWD/rtl/common/ccv_common_secded_fix.sv" \
      "$PWD/rtl/dcu/dcu_wb.sv" "$PWD/test/dcu/wb_tb.cpp" ;;
  dcu_fix)
    vl dcu_fix "--trace-max-width 16384" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_fix.sv" "$PWD/test/dcu/fix_tb.cpp" ;;
  dcu_fix_nc)   # the control build: an entry's cancel ignored
    vl dcu_fix "--trace-max-width 16384 +define+CCV_CTL_FIX_NOCANCEL" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_fix.sv" "$PWD/test/dcu/fix_tb.cpp" ;;
  dcu_fix_3)   # the control build: a third rewrite taken over a held pair (ce-rewrite-unbounded)
    vl dcu_fix "--trace-max-width 16384 +define+CCV_CTL_FIX_THREE" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_fix.sv" "$PWD/test/dcu/fix_tb.cpp" ;;
  dcu_bdat)
    vl dcu_bdat "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/common/ccv_common_secded_fix.sv" \
      "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_nx)   # the control build: the stored check bits left out of the syndrome
    vl dcu_bdat "+define+CCV_CTL_BDAT_NOXOR" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_cf)   # the control build: the lowest nonzero code word named over a UE
    vl dcu_bdat "+define+CCV_CTL_BDAT_CE_FIRST" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_fc)   # the control build: dcu_fix's read raises the CE it rewrites again (MA rev 498 (1)(f))
    vl dcu_bdat "+define+CCV_CTL_BDAT_FIXCE" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_er)   # the control build: the EvictR's read raises its errors here too (DI-256)
    vl dcu_bdat "+define+CCV_CTL_BDAT_EVRAISE" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bdat_c2)   # the control build: the second-answer flop set on any nonzero code word, UE too
    vl dcu_bdat "+define+CCV_CTL_BDAT_CE2_ANY" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" \
      "$PWD/rtl/common/ccv_common_secded_fix.sv" "$PWD/rtl/dcu/dcu_bdat.sv" "$PWD/test/dcu/bdat_tb.cpp" ;;
  dcu_bctl_wds)   # the control build: a fill's write takes the next buffer's line (DI-88)
    vl dcu_bctl "+define+CCV_CTL_BCTL_WDSEL" "" $DAT "$PWD/rtl/dcu/dcu_bctl.sv" "$PWD/test/dcu/bctl_tb.cpp" ;;
  dcu_mshr)
    vl dcu_mshr "" "" "$PWD/rtl/common/ccv_common_wayfold.sv" "$PWD/rtl/dcu/dcu_mshr.sv" "$PWD/test/dcu/mshr_tb.cpp" ;;
  dcu_mshr_bk5)   # bank 5's instance (MA-34): its strap at 5, the bank in its ids and lines
    vl dcu_mshr "" "-DMSHR_BK=5" "$PWD/rtl/common/ccv_common_wayfold.sv" "$PWD/rtl/dcu/dcu_mshr.sv" "$PWD/test/dcu/mshr_tb.cpp" ;;
  dcu_fill_mpick)   # dcu_fill's cross-bank picks (g_mpick; DI-67, MA rev 229)
    vl dcu_fill "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/dcu/dcu_fill.sv" \
      "$PWD/test/dcu/mpick_tb.cpp" ;;
  dcu_fill)
    vl dcu_fill "" "" "$PWD/rtl/common/ccv_common_secded_enc.sv" "$PWD/rtl/dcu/dcu_fill.sv" \
      "$PWD/test/dcu/fill_tb.cpp" ;;
  dcu_clk)   # ccv_common_clk at ccv_dcu's u_cg (the block sums)
    vb tb_cg_dcu_clk "$PWD/rtl/ctech/sim/ccv_common_ctech_icg.sv" "$PWD/rtl/clk/ccv_common_clk.sv" \
      "$PWD/test/dcu/tb_cg_dcu_clk.sv" ;;
  dcu_hdr)   # ccv_common_csr_hdr at ccv_dcu's u_csr_hdr (the block sums)
    vb tb_cg_dcu_hdr "$PWD/rtl/generated/ccv_csr_pkg.sv" "$PWD/rtl/common/ccv_common_csr_hdr.sv" \
      "$PWD/test/dcu/tb_cg_dcu_hdr.sv" ;;
  ccv_dcu)   # the block top (IN-168 (3)): the whole block runs, the unit measures the top's own flops
    vb tb_cg_dcu -y "$PWD/rtl/common" -y "$PWD/rtl/macro" -y "$PWD/rtl/ctech/sim" -y "$PWD/rtl/clk" \
      -y "$PWD/rtl/dcu" "$PWD/rtl/dcu/ccv_dcu.sv" "$PWD/test/dcu/tb_cg_dcu.sv" ;;
  *) echo "cg-build: no unit $unit" >&2; exit 2 ;;
esac
