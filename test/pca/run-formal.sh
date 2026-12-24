#!/usr/bin/env bash
# The PCA's formal proofs: the gate job check-pca-formal (TI-711 (4); WA rev
# 81, PI-6 M). TI adds the job and maps rtl/pca/ and test/pca/ to it in
# tools/gate-scope.py once this script is on PI's branch.
#
# Every module in rtl/pca/ has its proofs here, or this fails: a module
# with none is named, and the job is red until they are written.
#
# pca_eng's divergence landing (C), merged from pca_div (WA's ruling A on
# PI-28; test/pca/fv_div.sv; docs/pca-rtl-partition.md), at full
# parameters, against a shadow of the landing in the model's terms, on the
# whole pca_eng with its rows, restores and senders held idle, in FA-8's
# beats (NRF beats of a state, 212 bits each, FET's order), under three
# assumptions (RAU's one open demotion a warp, E14, and E14's beat form):
#   proved (a proof a target)                 control that must fail
#   credit_bound: the credit at L+1 for       CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT
#     every beat, never else (R10, progress
#     bound 1)
#   write_exact, write_place: each beat's RF  -
#     write at L+1 for an open warp, at its
#     place; a dead warp's beats dropped
#   write_beat: PCA's beat count is FET's     -
#   div_in_exact, div_in_hot (R7), after a    -
#     state's last beat
#   eng_div_cmd_on_open: the open set holds   CCV_MUT_ENG_DIV_NO_CLEAR (a
#     no warp a direction-0 command opens       write leaves its warp open:
#     (Q8's agreement, now one table)           unseen at the ports, as E14
#                                               sends no second state)
#   eng_div_e14: a drop only for a dead warp  FV_NO_E14 (the assumption off)
#   eng_div_e14_beat: no command for a warp   FV_NO_E14B (the beat form off)
#     after its state's beat 0
#   eng_div_place, eng_div_credit_at_release, -
#     eng_div_write_live, eng_div_beat,
#     eng_div_beat_warp
#   non-vacuity (FV_REACH; each must fail): a write, a drop, a write in its
#     command's cycle, div_in taken by a kill, a dead warp reopened, a
#     last beat's write, a kill in the middle of a state.
#
# The plan for the rest of the block, the job's work as its modules land:
#
# Each proof runs at the reduced harness parameters that AR 494 allows: 4
# places (2 of each parity), 4 warps, 17 rows, credit depth 4, MIG_MAX 4, a
# 2-bit epoch, and 2 or more SECDED slices. The bench asserts every params
# require that names a shrunk parameter, and every report names its
# parameter set. It runs PDR, else BMC to 56 cycles (M4), at 900 s a proof
# (M8); prove() tries k-induction first, whose base is that BMC, so a
# proof it closes is unbounded too. Logic whose behavior depends on a count (pickers, encoders,
# counters, pointers, wrap) also gets a full-parameter BMC of 56 cycles or
# more, or the report names the sim bin that covers it.
#
# Environment: test/pca/pca_env_chk.sv instantiated as assumes, including
# the credit-liveness assume (RA 195) and the FET guarantees (AR 490).
#
#   proof (M1)                         mutant that must fail it (M6)
#   (a) no read before written         read-before-written
#   (b) a restore's rows contiguous     pca-interleave
#   (c) done after every credit home   early-done
#   (d) no valid after a ue            ecc-off
#   (e) bank rule (the macro's         bank-turn
#       sram_ce_every_other: free)
#   (f) write wait <= 6, tail <= 1,    kill-early-ack
#       kill ack <= 28
#   (k) a kill's rows dropped, never   kill-held-live, kill-ack-held
#       written, credits sent; the ack
#       after the union's last held row,
#       with its epoch (FV_KILL)
#   (h) enable off => idle             (the clock-gate miter, M5)
#   reported, not exit items: (g) the tracked row; M5 the gating miter.
#   SECDED (137,128) exhaustive is TI's, in tools/check-formal.sh (TI-711 (6)).
set -uo pipefail
cd "$(dirname "$0")/../.."
R=$(pwd)
B="$R/build/pca-formal"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
if ! ls rtl/pca/*.sv >/dev/null 2>&1; then
  echo "check-pca-formal: no rtl/pca yet (Phase 2): nothing proved, nothing claimed"
  exit 0
fi
if ! command -v yosys >/dev/null 2>&1 || ! command -v yosys-abc >/dev/null 2>&1; then
  echo "check-pca-formal: FAIL -- needs yosys and yosys-abc"; exit 1
fi
rm -rf "$B" && mkdir -p "$B"

# The modules proved here; any other in rtl/pca/ fails the job.
PROVED="pca_eng pca_csr ccv_pca"
for f in rtl/pca/*.sv; do
  m=$(basename "$f" .sv)
  case " $PROVED " in *" $m "*) ;; *) say "$m" "FAIL -- no proofs written"; fail=1 ;; esac
done

# prove NAME TOP "DEFINES" TARGET FILES...
#   TARGET "all" keeps every assertion, else only those ending in TARGET.
#   Prints "proved <how>", "cex <frame>" or "error".
#   IND_F, IND_T: k-induction's depth and timeout (8, 120 s). BMC_F,
#   BMC_T: its base's depth and timeout (56, 900 s; 56 is M4's bound, kept
#   for its own sake, as the base needs only IND_F frames). COMB=1: the
#   design has no flops; no skipped cycles, and the combinational check
#   (dprove) alone decides it.
prove() {
  local name=$1 top=$2 defs=$3 target=$4; shift 4
  local d="$B/$name" keep="" rd="" x f bb="" cut=""
  # BBOX: macro files read as empty shells and their cells deleted before
  # hierarchy -smtcheck (which refuses a blackbox cell), so what they drive is free in every cycle (setundef below):
  # pca_eng's SRAMs (MACRO-4, PI-28), whose rdata is free as srd was.
  for x in ${BBOX:-}; do bb="$bb --blackbox $x"; cut="$cut
delete t:$(basename "$x" .sv)"; done
  local skip="chformal -assert -skip 2"; [ -n "${COMB:-}" ] && skip=""
  mkdir -p "$d"
  # A target must name an assertion that exists: one in a generate branch
  # the parameters leave out would otherwise leave none, proved vacuously.
  # HELP: a name prefix whose assertions (the harness's helpers) are kept
  # beside the target and proved with it.
  local also=""; [ -n "${HELP:-}" ] && also=" c:*${HELP}* %u"
  [ "$target" = all ] || keep="select -assert-min 1 t:\$assert t:\$check %u c:*$target %i
chformal -assert -remove t:\$assert t:\$check %u c:*$target$also %d"
  if [ -f "$R/tools/ccv_slang.py" ]; then
    local sdefs=""
    for x in $defs; do sdefs="$sdefs -D $x"; done
    rd=$(python3 "$R/tools/ccv_slang.py" --top "$top" $sdefs $bb "$R/rtl/ccv_assert_pkg.sv" "$@")
  else
    for f in "$R/rtl/ccv_assert_pkg.sv" "$@"; do
      rd="$rd
read_verilog -sv -formal $(for x in $defs; do printf -- '-D%s ' "$x"; done)-I$R/rtl/include -I$R/rtl/generated $f"
    done
    for x in ${BBOX:-}; do rd="$rd
read_verilog -sv -lib -I$R/rtl/include -I$R/rtl/generated $x"; done
  fi
  # setundef -anyseq after opt -full: opt_muxtree marks a mux input it finds
  # never selected as x, which write_aiger refuses (pca_eng's tail, step
  # 3b). A free value there only widens the model, so a proof stays sound.
  cat >"$d/m.ys" <<YS
$rd
prep -top $top$cut
hierarchy -smtcheck
flatten
# A harness's own outputs are no properties: write_aiger writes them as
# POs, which ABC reads as bad states (fv_top re-exports ccv_pca's ports).
delete -port $top/o:*
$skip
$keep
chformal -cover -remove
async2sync
formalff -assume
setundef -undriven -anyseq
setattr -unset keep
opt -full
setundef -anyseq
techmap
opt -fast
memory_map -formal
formalff -clk2ff -ff2anyinit
simplemap
dffunmap
aigmap
opt_clean
select -assert-min 1 t:\$_AND_ t:\$_NOT_
write_aiger -I -B -zinit -no-startoffset $d/m.aig
YS
  if ! yosys -q "$d/m.ys" >"$d/yosys.log" 2>&1; then echo error; return; fi
  # Each ABC call runs in the proof's own directory: dprove (cec) may leave
  # a miter file, cecmiter.aig, in its working directory, which must never
  # be the repository root (Daniel, 2026-12-16).
  if [ -n "${COMB:-}" ]; then
    (cd "$d" && exec timeout 600 yosys-abc -c "read_aiger m.aig; strash; dprove") >"$d/abc-comb.log" 2>&1
    if grep -q "^UNSATISFIABLE" "$d/abc-comb.log"; then echo "proved combinational"
    elif grep -q "^SATISFIABLE" "$d/abc-comb.log"; then echo "cex 0"
    else echo error; fi
    return
  fi
  # k-induction first: the step on every assertion at once (ind, up to
  # IND_F frames), its base by BMC to 56 cycles from the reset (M4). Sound only
  # together; either alone proves nothing. A step it cannot close goes to
  # PDR, which also finds the counterexample of a control.
  if (cd "$d" && exec timeout "${IND_T:-120}" yosys-abc -c "read_aiger m.aig; fold; orpos; strash; ind -F ${IND_F:-8}") >"$d/ind.log" 2>&1 \
     && grep -q "Networks are equivalent" "$d/ind.log"; then
    local bf=${BMC_F:-56}
    (cd "$d" && exec timeout "${BMC_T:-900}" yosys-abc -c "read_aiger m.aig; fold; strash; bmc3 -F $bf") >"$d/bmc.log" 2>&1
    if grep -q "No output asserted in $bf frames" "$d/bmc.log"; then echo "proved k-induction"; return
    elif f=$(grep -oE "asserted in frame [0-9]+" "$d/bmc.log"); then echo "cex ${f##* }"; return; fi
  fi
  # A control's counterexample is shallow: BMC finds it at once where PDR
  # on the whole engine can take past its timeout.
  if [ -n "${CTRL:-}" ] \
     && (cd "$d" && exec timeout 300 yosys-abc -c "read_aiger m.aig; fold; strash; bmc3 -F 30") >"$d/bmc.log" 2>&1 \
     && f=$(grep -oE "asserted in frame [0-9]+" "$d/bmc.log"); then echo "cex ${f##* }"; return; fi
  (cd "$d" && exec timeout 900 yosys-abc -c "read_aiger m.aig; fold; strash; pdr") >"$d/abc.log" 2>&1
  if grep -q "Property proved" "$d/abc.log"; then echo "proved PDR"
  elif f=$(grep -oE "asserted in frame [0-9]+" "$d/abc.log"); then echo "cex ${f##* }"
  # A property synthesis folds to a constant leaves no latch: PDR calls it
  # undecided, and the combinational check decides it.
  elif grep -q "Property UNDECIDED" "$d/abc.log" \
       && (cd "$d" && exec timeout 300 yosys-abc -c "read_aiger m.aig; fold; strash; dprove") >"$d/abc-comb.log" 2>&1 \
       && grep -q "network has no latches" "$d/abc-comb.log" \
       && grep -q "^UNSATISFIABLE" "$d/abc-comb.log"; then echo "proved combinational"
  else echo error; fi
}

# pca_eng, step 1 (the demotion's write side; test/pca/fv_eng.sv), the same
# way: free reset, every flop anywhere; 4 warps (FV_WARPS, AR 494), every
# other parameter full.
ENG=("$R/test/pca/fv_eng.sv" "$R/rtl/common/ccv_common_cr_dst.sv"
     "$R/rtl/common/ccv_common_cr_go.sv" "$R/rtl/common/ccv_common_cr_nxt.sv" "$R/rtl/common/ccv_common_secded_enc.sv"
     "$R/rtl/common/ccv_common_secded_syn.sv" "$R/rtl/common/ccv_common_secded_fix.sv" "$R/rtl/pca/pca_eng.sv")
ENG_BB="$R/rtl/macro/ccv_common_sram_1rw.sv $R/rtl/macro/ccv_common_rf_1r1w.sv $R/rtl/clk/ccv_common_array_cg.sv"
eproof() {    # name, target: must prove
  local r; r=$(BBOX="$ENG_BB" prove "eng_$1" fv_eng "" "$2" "${ENG[@]}")
  if [ "${r%% *}" = proved ]; then say "pca_eng $1" "$r"; else say "pca_eng $1" "FAIL -- $r ($B/eng_$1)"; fail=1; fi
}
econtrol() {  # name, defines, target: must fail with a counterexample
  local r; r=$(CTRL=1 BBOX="$ENG_BB" prove "eng_$1" fv_eng "$2" "$3" "${ENG[@]}")
  case "$r" in
    cex*) say "pca_eng control $1" "caught ($3, frame ${r#cex })" ;;
    *)    say "pca_eng control $1" "NOT CAUGHT -- $r ($B/eng_$1)"; fail=1 ;;
  esac
}
# pca_eng's landing (fv_div.sv on pca_eng). Every flop starts anywhere, the
# reset's own stages too; the harness drives rst_n low for cycles 0 and 1
# and holds no lead until the flopped reset has cleared every flop that has
# one (IN-36). No assertion counts in cycles 0 and 1 (chformal -skip 2 in
# prove()), where the reset stages are still unknown. A proof a target:
# opt_clean trims pca_eng to that target's cone, which the rows' and
# restores' idle side leaves small, with fv_div's eight fvh_* helpers kept
# beside it (HELP=fvh_), which make the landing inductive. The controls and
# witnesses run without them, so a counterexample lands on the target.
# restores' idle side leaves small. pca_eng's other assertions are fv_eng's
# (they need its helpers), so "all" is not proved here.
DIV=("$R/test/pca/fv_div.sv" "${ENG[@]:1}")
proof() {     # name, target: must prove
  local r; r=$(HELP=fvh_ BBOX="$ENG_BB" prove "div_$1" fv_div "" "$2" "${DIV[@]}")
  if [ "${r%% *}" = proved ]; then say "pca_eng div $1" "$r"; else say "pca_eng div $1" "FAIL -- $r ($B/div_$1)"; fail=1; fi
}
control() {   # name, defines, target: must fail with a counterexample
  local r; r=$(CTRL=1 BBOX="$ENG_BB" prove "div_$1" fv_div "$2" "$3" "${DIV[@]}")
  case "$r" in
    cex*) say "pca_eng div control $1" "caught ($3, frame ${r#cex })" ;;
    *)    say "pca_eng div control $1" "NOT CAUGHT -- $r ($B/div_$1)"; fail=1 ;;
  esac
}
for t in credit_bound write_exact write_place div_in_exact div_in_hot eng_div_e14 \
         eng_div_cmd_on_open eng_div_credit_at_release eng_div_write_live eng_div_place \
         eng_div_beat eng_div_beat_warp eng_div_e14_beat; do
  proof "$t" "$t"
done
proof write_beat fvh_beat
control drop_keeps_credit CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT credit_bound
control no_clear CCV_MUT_ENG_DIV_NO_CLEAR eng_div_cmd_on_open
control no_e14 FV_NO_E14 eng_div_e14
control no_e14_beat FV_NO_E14B eng_div_e14_beat
for t in reach_write reach_drop reach_write_with_cmd reach_div_in_killed reach_dead_reopened \
         reach_last_write reach_kill_mid_state; do
  control "$t" FV_REACH "$t"
done

# Its properties hold only together, with the harness's helpers (h_*): one
# alone is not inductive, so every assertion is proved at once.
eproof all all
econtrol no_busy CCV_MUT_ENG_NO_BUSY eng_bank_rest
econtrol q2_late CCV_MUT_ENG_Q2_LATE write_exact
econtrol q2_early CCV_MUT_ENG_Q2_EARLY write_after
econtrol credit_at_land CCV_MUT_ENG_CREDIT_AT_LAND credit_exact
for t in reach_write reach_write_q2 reach_with_cmd reach_bank_wait reach_full reach_row16; do
  econtrol "$t" FV_REACH "$t"
done
# The kill on the write side (FV_KILL; fv_eng.sv): kills free, each with
# its epoch (ke follows kv), a kill's rows dropped, never written, their
# credits sent, the ack after the union's last held row and with its
# epoch. Every assertion at once, with the kill's helpers (h_kill, h_ack):
# k-induction closes in about 8 minutes, past the default timeout. Its
# base, BMC to 56 on the whole engine, took past 900 s under SWEEP-19's
# gate load (SW-19), so it gets dproof's 1800 s; the depth stays 56.
r=$(IND_T=900 BMC_T=1800 BBOX="$ENG_BB" prove eng_kill_all fv_eng "FV_KILL" all "${ENG[@]}")
if [ "${r%% *}" = proved ]; then say "pca_eng kill all" "$r"; else say "pca_eng kill all" "FAIL -- $r ($B/eng_kill_all)"; fail=1; fi
econtrol kill_held_live "FV_KILL CCV_MUT_ENG_KILL_HELD_LIVE" write_live
econtrol kill_ack_held "FV_KILL CCV_MUT_ENG_KILL_ACK_HELD" ack_quiet
for t in reach_drop reach_ack reach_kill_live reach_drop_held; do
  econtrol "kill_$t" "FV_KILL FV_REACH" "$t"
done
# Step 2's decode miter (FV_READ; fv_eng.sv): restores and both credits
# free, the *_dec assertions alone, together (Q3 and Q12 in the pipeline's
# form: the staged decode at s+4 is a one-stage decode of the word the
# macro returned at s+2, the stop and the ECC events with it). The boot
# (fv_eng's reset, 6 cycles) needs induction 6 frames deep: IND_F 7, with
# room for a loaded container (alone, about 75 s). Its base is 16 frames,
# more than twice IND_F and five past the first decode (frame 11), not 56:
# each frame from the first decode on costs BMC a minute or more (about
# 8 min to frame 16 alone).
dproof() {    # name, target: must prove
  local r; r=$(IND_F=7 IND_T=900 BMC_F=16 BMC_T=1800 BBOX="$ENG_BB" prove "eng_$1" fv_eng "FV_READ" "$2" "${ENG[@]}")
  if [ "${r%% *}" = proved ]; then say "pca_eng $1" "$r"; else say "pca_eng $1" "FAIL -- $r ($B/eng_$1)"; fail=1; fi
}
dproof dec _dec
econtrol syn_bank "FV_READ CCV_MUT_ENG_SYN_BANK" fix_dec
econtrol ecc_fix_late "FV_READ CCV_MUT_ENG_ECC_FIX_LATE" fix_dec
for t in reach_decode reach_ue; do
  econtrol "$t" "FV_READ FV_REACH" "$t"
done
# The code's side of the stop (test/pca/fv_ded.sv): pca_eng's early
# double-error term, from the word's parity, implies the fix's ded, for
# every word of a slice. Combinational: dprove.
DED=("$R/test/pca/fv_ded.sv" "$R/rtl/common/ccv_common_secded_syn.sv" "$R/rtl/common/ccv_common_secded_fix.sv")
r=$(COMB=1 prove ded fv_ded "" ded_code "${DED[@]}")
if [ "${r%% *}" = proved ]; then say "pca_eng ded_code" "$r"; else say "pca_eng ded_code" "FAIL -- $r ($B/ded)"; fail=1; fi
r=$(COMB=1 prove ded_np fv_ded FV_DED_NO_PARITY ded_code "${DED[@]}")
case "$r" in
  cex*) say "pca_eng control ded_no_parity" "caught (ded_code)" ;;
  *)    say "pca_eng control ded_no_parity" "NOT CAUGHT -- $r ($B/ded_np)"; fail=1 ;;
esac

# pca_csr (test/pca/fv_csr.sv): the event counters, the answer and the
# quiesce, against a record of the inputs in the harness. Every flop starts
# anywhere; the harness holds rst_n low for cycles 0 and 1 and gives no
# event before cycle 4, and each assertion counts from three cycles after
# the flopped reset clears (warm). Proved together, k-induction, N = 16:
#   csr_count: each counter is the saturating sum of its   CCV_MUT_CSR_NOSAT,
#     events (directions 0 and 1 of a done, ce, ue), or 0   CCV_MUT_CSR_NO_CLEAR
#     after a write to its own word
#   csr_answer: an own word answers its counter, no err;   CCV_MUT_CSR_PASS
#     any other word as u_err gave it
#   csr_quiet: quiesced only with no event in flight        CCV_MUT_CSR_QSC_LATE
#   non-vacuity (FV_REACH; each must fail): a counter saturated and still
#     counting, a clear of a nonzero counter, quiesced.
#   NOSAT and the saturation witness run with FV_CNT_NEAR_MAX: the
#     counters reset three below 2^32-1, in reach of the BMC.
CSR=("$R/test/pca/fv_csr.sv" "$R/rtl/generated/ccv_csr_pkg.sv" "$R/rtl/pca/pca_csr.sv")
cproof() {    # name, target: must prove
  local r; r=$(prove "csr_$1" fv_csr "" "$2" "${CSR[@]}")
  if [ "${r%% *}" = proved ]; then say "pca_csr $1" "$r"; else say "pca_csr $1" "FAIL -- $r ($B/csr_$1)"; fail=1; fi
}
ccontrol() {  # name, defines, target: must fail with a counterexample
  local r; r=$(CTRL=1 prove "csr_$1" fv_csr "$2" "$3" "${CSR[@]}")
  case "$r" in
    cex*) say "pca_csr control $1" "caught ($3, frame ${r#cex })" ;;
    *)    say "pca_csr control $1" "NOT CAUGHT -- $r ($B/csr_$1)"; fail=1 ;;
  esac
}
cproof all all
ccontrol nosat "CCV_MUT_CSR_NOSAT FV_CNT_NEAR_MAX" csr_count
ccontrol no_clear CCV_MUT_CSR_NO_CLEAR csr_count
ccontrol pass CCV_MUT_CSR_PASS csr_answer
ccontrol qsc_late CCV_MUT_CSR_QSC_LATE csr_quiet
ccontrol reach_saturate "FV_REACH FV_CNT_NEAR_MAX" reach_saturate
for t in reach_clear reach_quiet; do
  ccontrol "$t" FV_REACH "$t"
done

# ccv_pca (test/pca/fv_top.sv): the block top's wake wiring, that every
# event which needs a sub-block's clock lands on an edge ccv_common_clk
# delivers. pca_eng, pca_csr and the ICG are blackboxes (their outputs
# free), so the gated clock never reaches a flop the proof counts; the
# gate's state (u_cg), the CSR header, u_err and the alert's change
# detector run on core_clk. Every flop starts anywhere; the harness holds
# rst_n low for cycles 0 and 1, gives no wake before the flopped reset
# clears, and counts from three cycles after (warm). A channel's valid
# comes only CCV_WAKE_LAT cycles after its wake. The top_* assertions are
# proved together, k-induction; the common modules' own assertions are
# contracts on the blackboxes' free outputs, theirs to prove (TI's):
#   top_rcu_lands, top_fet_lands, top_rau_lands: a        CCV_MUT_PCA_NO_FET_WAKE
#     request lands on a delivered edge and the next
#   top_csr_turn: u_err's answer to an own word, and the  CCV_MUT_PCA_NO_OWN_WAKE
#     two cycles pca_csr takes it in, on delivered edges
#   top_alert: a change of ce_alert reaches pca_csr on    CCV_MUT_PCA_ALERT_MISWIRED
#     a delivered edge
#   non-vacuity (FV_REACH; each must fail): each of the five events lands
#     after the gate had closed.
TOP=("$R/test/pca/fv_top.sv" "$R/rtl/generated/ccv_csr_pkg.sv" "$R/rtl/clk/ccv_common_clk.sv"
     "$R/rtl/common/ccv_common_csr_hdr.sv" "$R/rtl/common/ccv_common_err.sv" "$R/rtl/pca/ccv_pca.sv")
TOP_BB="$R/rtl/pca/pca_eng.sv $R/rtl/pca/pca_csr.sv $R/rtl/ctech/sim/ccv_common_ctech_icg.sv"
tproof() {    # name, target: must prove
  local r; r=$(BBOX="$TOP_BB" prove "top_$1" fv_top "" "$2" "${TOP[@]}")
  if [ "${r%% *}" = proved ]; then say "ccv_pca $1" "$r"; else say "ccv_pca $1" "FAIL -- $r ($B/top_$1)"; fail=1; fi
}
tcontrol() {  # name, defines, target: must fail with a counterexample
  local r; r=$(CTRL=1 BBOX="$TOP_BB" prove "top_$1" fv_top "$2" "$3" "${TOP[@]}")
  case "$r" in
    cex*) say "ccv_pca control $1" "caught ($3, frame ${r#cex })" ;;
    *)    say "ccv_pca control $1" "NOT CAUGHT -- $r ($B/top_$1)"; fail=1 ;;
  esac
}
tproof all "top_*"
tcontrol no_fet_wake CCV_MUT_PCA_NO_FET_WAKE top_fet_lands
tcontrol no_own_wake CCV_MUT_PCA_NO_OWN_WAKE top_csr_turn
tcontrol alert_miswired CCV_MUT_PCA_ALERT_MISWIRED top_alert
for t in reach_rcu_wake reach_fet_wake reach_rau_wake reach_csr_wake reach_alert_wake; do
  tcontrol "$t" FV_REACH "$t"
done

if [ "$fail" = 0 ]; then
  echo "check-pca-formal: pca_eng's landing proved (13 properties and its beat helper, a proof each with 10 helpers, PDR or k-induction, full parameters); 4 controls and 7 witnesses fail as they must;" \
       "pca_eng step 1 proved (4 properties with pca_eng's own assertions, its credit registers' included, and 12 helpers, together, k-induction, 4 warps); 4 controls and 6 witnesses fail as they must;" \
       "pca_eng's decode proved (4 properties and 6 helpers, together, restores and credits free, no kill, k-induction 7 frames), its double-error stop by the code check (every word of a slice); 3 controls and 2 witnesses fail as they must;" \
       "pca_eng's kill on the write side proved (every assertion with the kill's helpers, kills free with their epochs, k-induction); 2 controls and 4 witnesses fail as they must;" \
       "pca_csr proved (3 properties, together, k-induction, 16 instances); 4 controls and 3 witnesses fail as they must;" \
       "ccv_pca's wake wiring proved (5 properties, together, k-induction, sub-blocks blackboxed); 3 controls and 5 witnesses fail as they must"
else
  echo "check-pca-formal: FAIL"
fi
exit $fail
