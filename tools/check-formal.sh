#!/usr/bin/env bash
# Formal PROOFS of the channel protocol, in the gate (test/formal/fv_link.sv).
#
# Until this, formal in the regression meant cover runs on the checkers --
# a vacuity guard, proving nothing about any design. This proves, for ALL
# time, not a bounded window: unbounded model checking by PDR (ABC), on one
# credited link -- a protocol-following sender and receiver, N sequential
# repeater stages (rtl/phys/ccv_common_rpt.sv), the credit checker at both ends.
#
#   proved                                     must fail (counterexample)
#   safety, N = 0, 1, 2, any traffic: data     a receiver consuming two for
#     in order, no overflow, one credit per      one credit (the S0 bug):
#     message, conservation, and every           credit_per_msg, conservation
#     credit-checker property at both ends     the repeater's enable-now and
#                                                lead-late mutants:
#                                                data_in_order
#   full_bandwidth, N = 0, 1, 2: a launch      the same at a credit depth one
#     every cycle at the credit-loop depth       short of the loop (Q-43)
#     (Q-43)
#   credit on receipt (FV_COR), N = 0-2:       a receiver's own credit flop in
#     safety, full rate at 4 + 2N              series (FV_COR_SERIES): full
#                                                bandwidth fails; one taking a
#                                                message late: credit_per_msg
#   the common credit ends (rtl/common/        a FLOPPED 0 sender or receiver
#     ccv_common_cr_*), N = 0-2: safety and      behind a flopped end: full
#     their bounds; each form full rate at its   bandwidth fails; a spend
#     depth (COMB flopped, REG no_flop at        dropped, REG_LATE's ok_q at
#     4 + 2N, REG_LATE flopped at 4 + 2N + 1)    next >= 1, a send on zero
#     and not one less                           credits, a phantom credit:
#                                                cr_bound; a credit lost:
#                                                credit_per_msg; owed not
#                                                paid: owed_bound
#   non-vacuity: messages flow and the         (reach_* are asserted false:
#     buffer fills, under the safety proofs'     their counterexamples ARE
#     (absent) assumptions                       the witnesses)
#   bounded response, under a receiver that
#     drains (FV_FAIR) -- the ONE property that
#     needs an assumption, proved on its own
#
# The block clock gate (rtl/clk/ccv_common_clk.sv) is proved after it, on
# the multiclock model, and the SECDED code (rtl/common/ccv_common_secded_*)
# last, exhaustively at both widths; see those sections.
#
# SBY 0.69's ABC integration crashes on Yosys 0.33's witness files, even on a
# trivially true property, so the model is built the way SBY builds it and
# yosys-abc runs PDR directly. PDR reports only THAT the miter fired, so a
# control keeps just the assertion it targets (chformal), and the verdict is
# about that property by name.
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
B="$R/build/formal"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }

if ! command -v yosys >/dev/null 2>&1 || ! command -v yosys-abc >/dev/null 2>&1; then
  say "formal proofs" "SKIP -- needs yosys and yosys-abc"
  exit 0
fi
rm -rf "$B" && mkdir -p "$B"
LOOP=$(sed -n 's/.*localparam int CCV_CREDIT_DEPTH = \([0-9]*\);/\1/p' rtl/generated/ccv_params_pkg.sv)

# prove NAME N DEPTH "DEFINES" TARGET [RPT_FILE]
#   TARGET "all" keeps every assertion, "-PAT" every one but those ending in
#   PAT, "PAT" only those. Prints "proved", "cex <frame>", or "error".
#   CR_MUT=<file> replaces the common credit module of that file's name (a
#   control's mutant: ccv_common_cr_nxt, _cr_go or _cr_dst).
prove_now() {
  local name=$1 n=$2 depth=$3 defs=$4 target=$5 rpt=${6:-$R/rtl/phys/ccv_common_rpt.sv}
  local nxt=$R/rtl/common/ccv_common_cr_nxt.sv go=$R/rtl/common/ccv_common_cr_go.sv
  local dst=$R/rtl/common/ccv_common_cr_dst.sv
  case "${CR_MUT:-}" in
    *cr_nxt*) nxt=$CR_MUT ;; *cr_go*) go=$CR_MUT ;; *cr_dst*) dst=$CR_MUT ;;
  esac
  local d="$B/$name"
  mkdir -p "$d"
  local keep=""
  case "$target" in
    all) ;;
    -*)  # -A,-B,...: every assertion but those ending in A or B or ...
         local sel="" p
         for p in ${target//,/ }; do sel="$sel c:*${p#-}${sel:+ %u}"; done
         keep="chformal -assert -remove t:\$assert t:\$check %u$sel %i" ;;
    *)   keep="chformal -assert -remove t:\$assert t:\$check %u c:*$target %d" ;;
  esac
  local sdefs=""
  for x in $defs; do sdefs="$sdefs -D $x"; done
  cat >"$d/m.ys" <<YS
$(python3 $R/tools/ccv_slang.py --top fv_link $sdefs -G N=$n -G DEPTH=$depth \
    $R/rtl/ccv_assert_pkg.sv $R/rtl/if/ccv_common_chk_credit.sv $rpt $nxt \
    $R/rtl/common/ccv_common_cr_cnt.sv $go $R/rtl/common/ccv_common_cr_src.sv $dst \
    $R/test/formal/fv_link.sv)
prep -top fv_link
hierarchy -smtcheck
flatten
$keep
select -assert-min 1 t:\$assert t:\$check r:FLAVOR=assert %i %u
chformal -cover -remove
async2sync
formalff -assume
setundef -undriven -anyseq
setattr -unset keep
opt -full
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
  if [ -n "${BMC:-}" ]; then
    # Bounded: no counterexample within BMC frames is "bounded <n>", not a proof.
    timeout 900 yosys-abc -c "read_aiger $d/m.aig; fold; strash; bmc3 -F $BMC" >"$d/abc.log" 2>&1
    if f=$(grep -oE "asserted in frame [0-9]+" "$d/abc.log"); then echo "cex ${f##* }"
    elif grep -q "No output asserted in $BMC frames" "$d/abc.log"; then echo "bounded $BMC"
    else echo error; fi
    return
  fi
  timeout 900 yosys-abc -c "read_aiger $d/m.aig; fold; strash; pdr" >"$d/abc.log" 2>&1
  if grep -q "Property proved" "$d/abc.log"; then echo proved
  elif f=$(grep -oE "asserted in frame [0-9]+" "$d/abc.log"); then echo "cex ${f##* }"
  else echo error; fi
}

prove_bmc_now() { BMC=40 prove_now "$@"; }

prove_cg_now() {  # NAME "DEFINES" TARGET HQ HS HOLD [GATE_FILE] [ICG_FILE]
  local name=$1 defs=$2 target=$3 hq=$4 hs=$5 hold=$6
  local gate=${7:-$R/rtl/clk/ccv_common_clk.sv} icg=${8:-$R/rtl/ctech/sim/ccv_common_ctech_icg.sv}
  local d="$B/$name"
  mkdir -p "$d"
  local keep=""
  case "$target" in
    all) ;;
    -*)  keep="chformal -assert -remove t:\$assert t:\$check %u c:*${target#-} %i" ;;
    *)   keep="chformal -assert -remove t:\$assert t:\$check %u c:*$target %d" ;;
  esac
  local sdefs=""
  for x in $defs; do sdefs="$sdefs -D $x"; done
  cat >"$d/m.ys" <<YS
read_verilog -formal $R/test/formal/fv_gclk.v
$(python3 $R/tools/ccv_slang.py --top fv_clk_gate $sdefs -G HQ=$hq -G HS=$hs -G HOLD=$hold \
    $R/rtl/ccv_assert_pkg.sv $R/rtl/if/ccv_common_chk_wake.sv $icg $gate \
    $R/test/formal/fv_clk_gate.sv)
prep -top fv_clk_gate
flatten
$keep
select -assert-min 1 t:\$assert t:\$check r:FLAVOR=assert %i %u
chformal -cover -remove
clk2fflogic
setundef -undriven -anyseq
setattr -unset keep
opt -full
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
  timeout 900 yosys-abc -c "read_aiger $d/m.aig; fold; strash; pdr" >"$d/abc.log" 2>&1
  if grep -q "Property proved" "$d/abc.log"; then echo proved
  elif f=$(grep -oE "asserted in frame [0-9]+" "$d/abc.log"); then echo "cex ${f##* }"
  else echo error; fi
}

prove_secded_now() {  # NAME K "DEFINES" TARGET [ENC] [SYN] [FIX] [INC]
  # The SECDED code (test/formal/fv_secded.sv): combinational, no state, so
  # the proof is one SAT query (iprove, below). ENC/SYN/FIX replace a helper's file and
  # INC the directory ccv_secded.svh is read from (a control's mutant).
  local name=$1 k=$2 defs=$3 target=$4
  local enc=${5:-$R/rtl/common/ccv_common_secded_enc.sv}
  local syn=${6:-$R/rtl/common/ccv_common_secded_syn.sv}
  local fix=${7:-$R/rtl/common/ccv_common_secded_fix.sv}
  local inc=${8:-$R/rtl/include}
  local d="$B/$name"
  mkdir -p "$d"
  local keep=""
  [ "$target" = all ] || keep="chformal -assert -remove t:\$assert t:\$check %u c:*$target %d"
  local sdefs=""
  for x in $defs; do sdefs="$sdefs -D $x"; done
  cat >"$d/m.ys" <<YS
$(python3 $R/tools/ccv_slang.py --top fv_secded $sdefs -I $inc -G K=$k \
    $enc $syn $fix $R/test/formal/fv_secded.sv)
prep -top fv_secded
flatten
$keep
select -assert-min 1 t:\$assert t:\$check r:FLAVOR=assert %i %u
chformal -cover -remove
# No clock to lower its immediate asserts (async2sync and clk2fflogic do
# in the other flows), so lower them here: write_aiger takes no \$check.
chformal -lower
setundef -undriven -anyseq
setattr -unset keep
opt -full
techmap
opt -fast
simplemap
aigmap
opt_clean
select -assert-count 0 t:\$_*FF*_ t:\$_*LATCH*_
select -assert-min 1 t:\$_AND_ t:\$_NOT_
write_aiger -I -B -zinit -no-startoffset $d/m.aig
YS
  if ! yosys -q "$d/m.ys" >"$d/yosys.log" 2>&1; then echo error; return; fi
  # One combinational query, so a SAT engine, not PDR: on read_slang's
  # netlist PDR ran out its 1500 s at K = 128 (either ABC), where iprove
  # (fraiging, then SAT) proves it in about 6 min and K = 64 in 7 s. The
  # proof's own directory is its working one: iprove may leave a miter file.
  (cd "$d" && timeout 1500 yosys-abc -c "read_aiger m.aig; fold; strash; orpos; iprove") \
    >"$d/abc.log" 2>&1
  if grep -q "^UNSATISFIABLE" "$d/abc.log"; then echo proved
  elif grep -q "^SATISFIABLE" "$d/abc.log"; then echo "cex 0"
  else echo error; fi
}

# Every proof is independent, in its own directory, so they run CCV_JOBS at a
# time (default every core). The body below runs twice: first each prove /
# prove_cg only queues its proof, then the queue runs, the slowest known
# first; then each reads its verdict back, and the body reports in order.
PHASE=queue
Q="$B/queue"
prove()    { if [ $PHASE = queue ]; then { [ -n "${CR_MUT:-}" ] && printf 'CR_MUT=%q ' "$CR_MUT"; printf '%q ' prove_now "$@"; echo; } >>"$Q"; echo queued
             else cat "$B/$1/verdict"; fi; }
prove_cg() { if [ $PHASE = queue ]; then printf '%q ' prove_cg_now "$@" >>"$Q"; echo >>"$Q"; echo queued
             else cat "$B/$1/verdict"; fi; }
prove_bmc() { if [ $PHASE = queue ]; then printf '%q ' prove_bmc_now "$@" >>"$Q"; echo >>"$Q"; echo queued
             else cat "$B/$1/verdict"; fi; }
prove_secded() { if [ $PHASE = queue ]; then printf '%q ' prove_secded_now "$@" >>"$Q"; echo >>"$Q"; echo queued
             else cat "$B/$1/verdict"; fi; }
# The slowest proofs (about 9, 3, 2.5, 2, 2, 1.5 and 1 min), started first so
# none of them starts last.
SLOW="secded_k128 cg_episode safety_n2 response_n1 cgm_hyst_wrap response_n0 safety_n1"
run_queue() {
  local jobs=${CCV_JOBS:-$(nproc 2>/dev/null || echo 1)} line name n=0
  case "$jobs" in ''|*[!0-9]*|0) jobs=1 ;; esac
  { for name in $SLOW; do grep -E "^prove(_cg|_bmc|_secded)?_now $name " "$Q"; done
    grep -vE "^prove(_cg|_bmc|_secded)?_now ($(echo $SLOW | tr ' ' '|')) " "$Q"; } >"$Q.sorted"
  while IFS= read -r line; do
    local mut=""
    case "$line" in CR_MUT=*) mut=${line%% *}; line=${line#* } ;; esac
    eval "set -- $line"; name=$2
    mkdir -p "$B/$name"
    ( [ -n "$mut" ] && eval "export $mut"; "$@" >"$B/$name/verdict" ) &
    n=$((n + 1))
    if [ $n -ge "$jobs" ]; then wait -n; n=$((n - 1)); fi
  done <"$Q.sorted"
  wait
}

body() {
# -- safety: every property, any traffic, no assumption --------------------------
# All but response_within_n, which is a promise about the RECEIVER: it holds
# only for one that drains, and is proved next under that assumption. Proved
# here with no assumption at all, so the full buffer is among the states.
for n in 0 1 2; do
  depth=$((LOOP + 2 * n))
  r=$(prove "safety_n$n" $n $depth "" -response_within_n)
  [ "$r" = proved ] && say "safety, N=$n: every property, for all time" "PASS (proved)" ||
    bad "safety, N=$n" "$r ($B/safety_n$n/abc.log)"
  # Bounded response at N = 0 and 1: the checker's per-message age counters
  # make it the costly proof (~40 s and ~3.5 min; N = 2 does not converge in
  # 15), and N adds only a fixed latency the two cases already cover.
  if [ $n -lt 2 ]; then
    r=$(prove "response_n$n" $n $depth "FV_FAIR" response_within_n)
    [ "$r" = proved ] && say "  ...bounded response, receiver draining" "PASS (proved)" ||
      bad "bounded response, N=$n" "$r ($B/response_n$n/abc.log)"
  fi
done

# -- a target that names no assertion is an error, never a proof ---------------
# Each proof keeps the assertions its target names and asserts one is left
# (Yosys 0.39+ makes them $check cells, which a selection of t:$assert alone
# misses: every target then named nothing, or everything).
r=$(prove "no_target" 0 $LOOP "" no_such_assertion)
[ "$r" = error ] && say "a proof whose target names no assertion" "refused (error)" ||
  bad "a proof whose target names no assertion" "$r: an error, not a verdict, is due"

# -- full bandwidth at the credit-loop depth, and not one short -----------------
for n in 0 1 2; do
  depth=$((LOOP + 2 * n))
  r=$(prove "bw_n$n" $n $depth "FV_GREEDY" full_bandwidth)
  r2=$(prove "bw_short_n$n" $n $((depth - 1)) "FV_GREEDY" full_bandwidth)
  if [ "$r" = proved ] && [ "${r2%% *}" = cex ]; then
    say "full bandwidth, N=$n, depth $depth" "PASS (proved; depth $((depth - 1)): cex)"
  else
    bad "full bandwidth, N=$n" "depth $depth: $r; depth $((depth - 1)): $r2"
  fi
done

# -- the boundary flops built (FV_BUILT): Daniel, 2026-11-05; AR's rev 285 ---
# The end repeaters hold the blocks' boundary flops (ccv_common_rpt BOUNDARY
# 1): the sender drives its port from logic and takes credit and stall off
# its interface flop, the receiver takes its port into logic, the checkers
# sit on the wrapper's side as in the top. AR's test: full rate at the same
# depth, 4 + 2N, and not one less. The stall reaches the sender a cycle later,
# which the checker counts with SRC_BOUNDARY 1 (AR's rev 289; gen-skel sets it
# at every flopped source end): its stall_honoured holds here, and the
# abutted rule (FV_CHK_BND0) fails. Conservation is bounded here (PDR does
# not converge in 15 min; dc2;scorr;pdr proved it at N=0 in 968 s, ad hoc).
for n in 0 1; do
  depth=$((LOOP + 2 * n))
  r=$(prove "built_safety_n$n" $n $depth "FV_BUILT" -response_within_n,-conservation)
  [ "$r" = proved ] && say "built, N=$n: safety, stall rule +1" "PASS (proved)" ||
    bad "built safety, N=$n" "$r ($B/built_safety_n$n/abc.log)"
  r=$(prove_bmc "built_cons_n$n" $n $depth "FV_BUILT" conservation)
  [ "$r" = "bounded 40" ] && say "  ...conservation" "PASS (bounded, 40 cycles)" ||
    bad "built conservation, N=$n" "$r ($B/built_cons_n$n/abc.log)"
  r=$(prove "built_stall1_n$n" $n $depth "FV_BUILT FV_CHK_BND0" stall_honoured)
  [ "${r%% *}" = cex ] && say "  ...the abutted stall rule: stall_honoured fails" "PASS ($r)" ||
    bad "built stall_honoured, N=$n" "$r: the sender's interface flop did not delay the stall"
done
for n in 0 1 2; do
  depth=$((LOOP + 2 * n))
  r=$(prove "built_bw_n$n" $n $depth "FV_BUILT FV_GREEDY" full_bandwidth)
  r2=$(prove "built_bw_short_n$n" $n $((depth - 1)) "FV_BUILT FV_GREEDY" full_bandwidth)
  if [ "$r" = proved ] && [ "${r2%% *}" = cex ]; then
    say "built, full bandwidth, N=$n, depth $depth" "PASS (proved; depth $((depth - 1)): cex)"
  else
    bad "built full bandwidth, N=$n" "depth $depth: $r; depth $((depth - 1)): $r2"
  fi
done

# -- credit on receipt (FV_COR; AR's rev 322, RA-41) ------------------------------
# The destination end's boundary stage loads its credit from its own valid flop
# (ccv_common_rpt CREDIT_ON_RECEIPT), the receiver taking every message the
# cycle it lands: safety, and full rate at the same depth, 4 + 2N, not one less.
# Its controls: a receiver that registers its own credit behind the boundary
# flop (rcu_kill's flop, FV_COR_SERIES) -- the register in series credit on
# receipt removes -- runs below full rate at that depth; and one that takes a
# landed message late or never (FV_COR_LATE) breaks credit_per_msg.
for n in 0 1; do
  depth=$((LOOP + 2 * n))
  r=$(prove "cor_safety_n$n" $n $depth "FV_BUILT FV_COR" -response_within_n,-conservation)
  [ "$r" = proved ] && say "credit on receipt, N=$n: safety" "PASS (proved)" ||
    bad "credit on receipt safety, N=$n" "$r ($B/cor_safety_n$n/abc.log)"
  r=$(prove_bmc "cor_cons_n$n" $n $depth "FV_BUILT FV_COR" conservation)
  [ "$r" = "bounded 40" ] && say "  ...conservation" "PASS (bounded, 40 cycles)" ||
    bad "credit on receipt conservation, N=$n" "$r ($B/cor_cons_n$n/abc.log)"
done
for n in 0 1 2; do
  depth=$((LOOP + 2 * n))
  r=$(prove "cor_bw_n$n" $n $depth "FV_BUILT FV_COR FV_GREEDY" full_bandwidth)
  r2=$(prove "cor_bw_short_n$n" $n $((depth - 1)) "FV_BUILT FV_COR FV_GREEDY" full_bandwidth)
  r3=$(prove "cor_series_n$n" $n $depth "FV_BUILT FV_COR_SERIES FV_GREEDY" full_bandwidth)
  if [ "$r" = proved ] && [ "${r2%% *}" = cex ] && [ "${r3%% *}" = cex ]; then
    say "credit on receipt, full bandwidth, N=$n" "PASS (proved at $depth; $((depth - 1)): cex; flop in series: cex)"
  else
    bad "credit on receipt full bandwidth, N=$n" \
        "depth $depth: $r; depth $((depth - 1)): $r2; flop in series at $depth: $r3"
  fi
done
r=$(prove "cor_late" 1 $((LOOP + 2)) "FV_BUILT FV_COR FV_COR_LATE" credit_per_msg)
[ "${r%% *}" = cex ] && say "  ...a message taken late: credit_per_msg fails" "PASS ($r)" ||
  bad "credit on receipt, taken late" "$r: not refuted"

# -- the common credit ends (rtl/common/ccv_common_cr_*; TI-537) ---------------
# Under FV_BUILT the sender is ccv_common_cr_src and the receiver's credit
# ccv_common_cr_dst (so every built and credit-on-receipt proof above runs on
# them), in each sending form, at a flopped end (FLOPPED 1, the boundary flop
# the wrapper's) and at a no_flop end (FV_SRC_NOFLOP: cr_src FLOPPED 0, its
# own valid, lead and payload registers, credit and stall off the wire).
# Safety at N = 0 and 1 (cr_bound and owed_bound, the modules' own bounds,
# with every property of the link); full rate at the depth each form takes,
# N = 0 to 2, and a counterexample one less: COMB (flopped) and REG
# (no_flop) at 4 + 2N, REG_LATE (flopped) at 4 + 2N + 1, as params/links.json's
# form gives the depth (AR 428). Measured too: REG at a flopped end needs
# 4 + 2N + 1, a second register behind the boundary flop, so
# tools/ccv_links.py refuses that pairing; COMB at a no_flop end runs full
# at 3 + 2N (a slack of one, RA 163), not at 2 + 2N; REG_LATE at a no_flop
# end runs full at 4 + 2N, its +1 a slack there.
for n in 0 1; do
  for spec in "comb::$((LOOP + 2 * n))" "reg:FV_AVAIL_REG:$((LOOP + 2 * n + 1))" \
              "late:FV_AVAIL_LATE:$((LOOP + 2 * n + 1))" \
              "nf_comb:FV_SRC_NOFLOP:$((LOOP + 2 * n))" "nf_reg:FV_SRC_NOFLOP FV_AVAIL_REG:$((LOOP + 2 * n))" \
              "nf_late:FV_SRC_NOFLOP FV_AVAIL_LATE:$((LOOP + 2 * n + 1))"; do
    IFS=: read -r nm def depth <<<"$spec"
    r=$(prove "cr_safety_${nm}_n$n" $n $depth "FV_BUILT $def" -response_within_n,-conservation)
    [ "$r" = proved ] && say "credit ends $nm, N=$n: safety, bounds" "PASS (proved)" ||
      bad "credit ends $nm safety, N=$n" "$r ($B/cr_safety_${nm}_n$n/abc.log)"
  done
done
# name:defines:proved at (+ to 4 + 2N):refuted at
for spec in "comb::0:-1" "late:FV_AVAIL_LATE:1:0" "nf_reg:FV_SRC_NOFLOP FV_AVAIL_REG:0:-1" \
            "reg:FV_AVAIL_REG:1:0" "nf_comb:FV_SRC_NOFLOP:-1:-2" "nf_late:FV_SRC_NOFLOP FV_AVAIL_LATE:0:-1"; do
  IFS=: read -r nm def up down <<<"$spec"
  for n in 0 1 2; do
    d1=$((LOOP + 2 * n + up)); d0=$((LOOP + 2 * n + down))
    r=$(prove "cr_bw_${nm}_n$n" $n $d1 "FV_BUILT FV_GREEDY $def" full_bandwidth)
    r2=$(prove "cr_bw_short_${nm}_n$n" $n $d0 "FV_BUILT FV_GREEDY $def" full_bandwidth)
    if [ "$r" = proved ] && [ "${r2%% *}" = cex ]; then
      say "credit ends $nm, full rate, N=$n" "PASS (proved at $d1; $d0: cex)"
    else
      bad "credit ends $nm full rate, N=$n" "depth $d1: $r; depth $d0: $r2"
    fi
  done
done
# A no_flop end's register in series with the wrapper's boundary flop: the
# sender's (cr_src FLOPPED 0 behind a flopped end) and the receiver's
# (cr_dst FLOPPED 0, its credit doubled): a stage no depth counts, below full
# rate at 4 + 2N.
for n in 0 1 2; do
  depth=$((LOOP + 2 * n))
  r=$(prove "cr_src_flop0_n$n" $n $depth "FV_BUILT FV_GREEDY FV_CR_SRC_FLOP0" full_bandwidth)
  r2=$(prove "cr_dst_flop0_n$n" $n $depth "FV_BUILT FV_GREEDY FV_CR_DST_FLOP0" full_bandwidth)
  if [ "${r%% *}" = cex ] && [ "${r2%% *}" = cex ]; then
    say "  ...a FLOPPED 0 end behind a flopped one, N=$n" "PASS (sender $r; receiver $r2)"
  else
    bad "credit ends FLOPPED 0 behind a flopped end, N=$n" "sender: $r; receiver: $r2 (must be cex)"
  fi
done
# The modules' controls, each a mutant that must break its bound: a spend
# dropped (cr_bound), the late form's ok_q = next >= 1 under the late spend
# at 4 + 2N + 1 (cr_bound), a send on zero credits (cr_go's avail stuck at
# 1: cr_bound), a credit lost (cr_dst drops a release: credit_per_msg), a
# credit not taken off what is owed (owed_bound), and a phantom credit out
# of the receiver (FV_CR_PHANTOM: cr_bound).
M="$B/cr_mut"; mkdir -p "$M"
sed "s/ + refund - NW'(spend_n);/ + refund;/" rtl/common/ccv_common_cr_nxt.sv >"$M/cr_nxt_nospend.sv"
sed "s/  wire          ok_d   = LATE_COUNT ? (nxt >= NW'(2) || (nxt == NW'(1) \&\& !ok_q))/  wire          ok_d   = LATE_COUNT ? (nxt >= NW'(1))/" \
  rtl/common/ccv_common_cr_nxt.sv >"$M/cr_nxt_lateok1.sv"
sed "s/    assign avail = ok_q;/    assign avail = 1'b1;/" rtl/common/ccv_common_cr_go.sv >"$M/cr_go_zero.sv"
sed "s/ + TW'(land_rel) + TW'(rel_n);/ + TW'(land_rel);/" rtl/common/ccv_common_cr_dst.sv >"$M/cr_dst_lost.sv"
sed "s/  wire  \[TW-1:0\] owed_d = total - ret;/  wire  [TW-1:0] owed_d = total;/" \
  rtl/common/ccv_common_cr_dst.sv >"$M/cr_dst_noret.sv"
for spec in "cr_nxt_nospend:FV_AVAIL_REG:1:cr_bound:a spend dropped" \
            "cr_nxt_lateok1:FV_AVAIL_LATE:1:cr_bound:REG_LATE's ok_q = next >= 1" \
            "cr_go_zero:FV_AVAIL_REG:1:cr_bound:a send on zero credits" \
            "cr_dst_lost::0:credit_per_msg:a credit lost" \
            "cr_dst_noret::0:owed_bound:a credit not taken off owed_q" \
            ":FV_CR_PHANTOM:0:cr_bound:a phantom credit"; do
  IFS=: read -r mut def up tgt what <<<"$spec"
  depth=$((LOOP + 2 + up))
  if [ -n "$mut" ]; then
    src=rtl/common/ccv_common_${mut%_*}.sv
    if cmp -s "$src" "$M/$mut.sv"; then bad "credit-end mutant $mut" "did not apply"; continue; fi
    r=$(CR_MUT="$M/$mut.sv" prove "crm_$mut" 1 $depth "FV_BUILT $def" "$tgt")
  else
    r=$(prove "crm_phantom" 1 $depth "FV_BUILT $def" "$tgt")
  fi
  [ "${r%% *}" = cex ] && say "  ...$what: $tgt fails" "PASS ($r)" ||
    bad "credit-end control: $what" "$r: not refuted"
done

# -- the properties can fail: mutants ---------------------------------------
for spec in "double_pop:FV_MUT_DOUBLE_POP:credit_per_msg" \
            "double_pop_cons:FV_MUT_DOUBLE_POP:conservation"; do
  IFS=: read -r nm def tgt <<<"$spec"
  r=$(prove "mut_$nm" 1 $((LOOP + 2)) "$def" "$tgt")
  [ "${r%% *}" = cex ] && say "  ...two consumed, one credit: $tgt fails" "PASS ($r)" ||
    bad "mutant double-pop vs $tgt" "$r: not refuted"
done
mkdir -p "$B/rpt"
sed 's/        if (pay_en\[j\]) pay_q <= /        if (v[k*S+j]) pay_q <= /' \
  rtl/phys/ccv_common_rpt.sv >"$B/rpt/enable_now.sv"
sed 's/            if (lead_en) lead_q <= /            if (pay_en[j]) lead_q <= /' \
  rtl/phys/ccv_common_rpt.sv >"$B/rpt/lead_late.sv"
# lead_late on a link of two stages: the first stage's lead has no enable (its
# valid is an input), so only a later stage's lead can be taken late.
for spec in enable_now:1 lead_late:2; do
  m=${spec%%:*}; n=${spec##*:}
  if cmp -s rtl/phys/ccv_common_rpt.sv "$B/rpt/$m.sv"; then bad "repeater mutant $m" "did not apply"; continue; fi
  r=$(prove "mut_$m" $n $((LOOP + 2 * n)) "" data_in_order "$B/rpt/$m.sv")
  [ "${r%% *}" = cex ] && say "  ...repeater $m: data_in_order fails" "PASS ($r)" ||
    bad "repeater mutant $m" "$r: not refuted"
done

# -- non-vacuity: the proofs are about traffic that happens ------------------
for tgt in reach_three reach_full; do
  r=$(prove "$tgt" 1 $((LOOP + 2)) "FV_REACH" "$tgt")
  [ "${r%% *}" = cex ] && say "  ...witness: $tgt" "PASS (${r#cex } frames)" ||
    bad "non-vacuity $tgt" "$r: unreachable -- the assumptions may be too strong"
done

# == The block clock gate: rtl/clk/ccv_common_clk.sv ============================
# test/formal/fv_clk_gate.sv, on Yosys's MULTICLOCK model (clk2fflogic):
# clk is an input toggling at global steps, each phase one step or two, so
# the ctech ICG's latch and AND are modelled as they switch -- the glitch an
# AND gate makes is representable, and must be refuted, not assumed away.
#
#   proved                                     must fail (counterexample)
#   the gated clock is clean, every input      the ICG with no latch, or a
#     free to move at any step                   latch open on the high phase
#   cycle behaviour against a model built      the wake a cycle later still,
#     from input histories: the edge is the      or back on the enable path
#     decision, a wake (registered, Q-49)        unregistered; hysteresis one
#     opens the edge ending the NEXT cycle       short; reset left off the
#     and WAKE_HOLD more, override / reset /     enable
#     te open it
#   Q-33 with ccv_common_chk_wake: the sender's   a wake hold one short of
#     half assumed, the receiver's half          CCV_WAKE_LAT + 1:
#     (wake_keeps_rx, through T + LAT + 2;       wake_keeps_rx; the old hold,
#     AR rev 343), "no valid meets a withheld    CCV_WAKE_LAT - 1:
#     edge", and a lead valid's payload, a       q33_lead_payload
#     cycle after a valid at T + LAT, is
#     captured (q33_lead_payload) proved
#   episode: the thresholds free, as CSRs     a threshold sampled only in
#     (Q-59); wherever one held its value       reset; a count that wraps at
#     through the current run, `gated` is       the largest threshold
#     what that value gives
#   non-vacuity: the gate closes; a valid is
#     captured right after a sleep

clog2() { local v=$(($1 - 1)) n=0; while [ $v -gt 0 ]; do v=$((v >> 1)); n=$((n + 1)); done; echo $n; }
sd_r() { echo $(( $(clog2 $(($1 + $(clog2 $1) + 1))) + 1 )); }   # the helpers' R
pkgval() { sed -n "s/.*localparam int $1 = \([0-9]*\);/\1/p" rtl/generated/ccv_params_pkg.sv; }
LAT=$(pkgval CCV_WAKE_LAT)
HOLD=$((LAT + 1))       # the gate's default: registered wake, then LAT + 1 (AR rev 343)
# Two configurations: small hysteresis (the corners close together), and the
# CSR reset values every block gets. The clean-clock and Q-33 proofs leave
# the thresholds free (FV_FREE_HYST): any value, changing at any time.
for cfg in "3 5 $HOLD" "$(pkgval CCV_CG_HYST_QUIESCE) $(pkgval CCV_CG_HYST_STALL) $HOLD"; do
  read -r hq hs hold <<<"$cfg"
  tag="q${hq}s${hs}h${hold}"
  ok=1; what=""
  for spec in "glitch:FV_ASYNC FV_FREE_HYST:all" "cycle::all" \
              "q33_rx:FV_Q33 FV_FREE_HYST:wake_keeps_rx" \
              "q33_valid:FV_Q33 FV_FREE_HYST:q33_valid_meets_clock" \
              "q33_lead:FV_Q33 FV_FREE_HYST:q33_lead_payload"; do
    IFS=: read -r nm def tgt <<<"$spec"
    r=$(prove_cg "cg_${nm}_$tag" "$def" "$tgt" $hq $hs $hold)
    [ "$r" = proved ] || { ok=0; what="$what $nm: $r ($B/cg_${nm}_$tag/abc.log)"; }
  done
  [ $ok = 1 ] &&
    say "clock gate ($hq/$hs/$hold): glitch, cycle, Q-33, lead payload" "PASS (proved)" ||
    bad "clock gate ($hq/$hs/$hold)" "${what# }"
done

# The thresholds as CSRs: free, moving as flops do, promised from the start
# of a run they hold through (Daniel, 2026-10-17; Q-59). Independent of HQ/HS.
r=$(prove_cg "cg_episode" "FV_EPISODE FV_FREE_HYST" episode 3 5 $HOLD)
[ "$r" = proved ] &&
  say "clock gate: thresholds steady through a run" "PASS (proved)" ||
  bad "clock gate: thresholds steady through a run" "$r ($B/cg_episode/abc.log)"

mkdir -p "$B/cg_mut"
G=rtl/clk/ccv_common_clk.sv
I=rtl/ctech/sim/ccv_common_ctech_icg.sv
sed 's/^  wire           woke  = |wake;$/  logic          woke;\n  always_ff @(posedge clk) woke <= |wake;/' \
  $G >"$B/cg_mut/wake_late.sv"
sed 's/= !sleep || override_q || !rst_n_q;/= !sleep || (|wake) || override_q || !rst_n_q;/' \
  $G >"$B/cg_mut/wake_comb.sv"
sed "s/      hold_q <= woke ? OPEN : /      hold_q <= woke ? OPEN - 1'b1 : /" $G >"$B/cg_mut/hold_short.sv"
sed "s/      hold_q <= woke ? OPEN : /      hold_q <= woke ? OPEN - HW'(2) : /" $G >"$B/cg_mut/hold_old.sv"
sed "s/((CW+1)'(q_run_q) + 1'b1 >= (CW+1)'(hyst_quiesce))/((CW+1)'(q_run_q) + 2'd2 >= (CW+1)'(hyst_quiesce))/" $G >"$B/cg_mut/hyst_early.sv"
sed "s/((CW+1)'(q_run_q) + 1'b1 >= (CW+1)'(hyst_quiesce))/(q_run_q + 1'b1 >= CW'(hyst_quiesce))/" $G >"$B/cg_mut/hyst_wrap.sv"
sed "s/((CW+1)'(q_run_q) + 1'b1 >= (CW+1)'(hyst_quiesce))/((CW+1)'(q_run_q) + 1'b1 >= (CW+1)'(thr_rst))/; s/^  logic \[HW-1:0\] hold_q;\$/  logic [HW-1:0] hold_q;\n  logic [CW-1:0] thr_rst;\n  always_ff @(posedge clk) if (!rst_n) thr_rst <= hyst_quiesce;/" $G >"$B/cg_mut/thr_reset.sv"
sed 's/ || override_q || !rst_n_q;/ || override_q;/' $G >"$B/cg_mut/no_reset.sv"
awk '/always_latch begin/{print "  assign en_l = en | te;"; skip=2; next} skip>0{skip--; next} {print}' \
  $I >"$B/cg_mut/no_latch.sv"
sed 's/    if (!clk) en_l = en | te;/    if (clk) en_l = en | te;/' $I >"$B/cg_mut/high_latch.sv"
for spec in "wake_late:g::wake_second_edge:a wake a cycle later still" \
            "wake_comb:g::spec:the wake back on the enable path, unregistered" \
            "hold_short:g:FV_Q33:wake_keeps_rx:wake hold one short of CCV_WAKE_LAT + 1" \
            "hold_old:g:FV_Q33:q33_lead_payload:the old wake hold, CCV_WAKE_LAT - 1" \
            "hyst_early:g::spec:hysteresis one short" \
            "hyst_wrap:g:FV_EPISODE FV_FREE_HYST:episode:a count that wraps at the largest threshold" \
            "thr_reset:g:FV_EPISODE FV_FREE_HYST:episode:a threshold sampled only in reset" \
            "no_reset:g::reset_opens:reset left off the enable" \
            "no_latch:i:FV_ASYNC:all:an ICG with no latch" \
            "high_latch:i:FV_ASYNC:all:a latch open on the high phase"; do
  IFS=: read -r nm kind def tgt what <<<"$spec"
  src=$G; [ $kind = i ] && src=$I
  if cmp -s $src "$B/cg_mut/$nm.sv"; then bad "clock-gate mutant $nm" "did not apply"; continue; fi
  if [ $kind = g ]; then r=$(prove_cg "cgm_$nm" "$def" "$tgt" 3 5 $HOLD "$B/cg_mut/$nm.sv")
  else r=$(prove_cg "cgm_$nm" "$def" "$tgt" 3 5 $HOLD "" "$B/cg_mut/$nm.sv"); fi
  lbl=$tgt; [ "$tgt" = all ] && lbl="the clean-clock properties"
  [ "${r%% *}" = cex ] && say "  ...$what: $lbl fail" "PASS ($r)" ||
    bad "clock-gate mutant $nm" "$r: not refuted"
done
for spec in "reach_gated:FV_REACH" "reach_woken:FV_REACH FV_Q33"; do
  IFS=: read -r tgt def <<<"$spec"
  r=$(prove_cg "cg_$tgt" "$def" "$tgt" 3 5 $HOLD)
  [ "${r%% *}" = cex ] && say "  ...witness: $tgt" "PASS (${r#cex } frames)" ||
    bad "clock-gate non-vacuity $tgt" "$r: unreachable"
done
# == The SECDED code: rtl/common/ccv_common_secded_* (TI-711 (6), PI-8) ========
# test/formal/fv_secded.sv: enc, a stored word taking up to two flips at free
# positions, syn, fix. Every input free, the model combinational, so each
# proof is exhaustive: every K-bit word, every flip of weight 0, 1 and 2,
# data bits and check bits alike, at the two widths the design uses, (72,64)
# and (137,128) (CCV_MACRO_SRAM_MAX_W's).
#
#   proved, K = 64 and 128                     must fail (counterexample)
#   clean: no flip, syndrome zero, q the       an encoder whose rows are
#     data, no flag (no false alarm)             rotated: clean
#   single: one flip anywhere corrected,       sec blind to a check bit's
#     sec, not ded                               flip; a syndrome that drops
#   double: two flips flagged ded, not sec       the last data bit (K = 128,
#                                                a weight-5 column); columns
#                                                of weight 3 only, too few
#                                                for K: single
#                                              ded on odd syndromes: double
#                                              three flips (FV_TRIPLE), the
#                                                code's limit, not ded: triple
for k in 64 128; do
  r=$(prove_secded "secded_k$k" $k "" all)
  [ "$r" = proved ] && say "SECDED ($((k + $(sd_r $k))),$k): clean, single, double" "PASS (proved)" ||
    bad "SECDED K=$k" "$r ($B/secded_k$k/abc.log)"
done
mkdir -p "$B/sd_mut/inc"
E=$R/rtl/common/ccv_common_secded_enc.sv
S=$R/rtl/common/ccv_common_secded_syn.sv
F=$R/rtl/common/ccv_common_secded_fix.sv
H=$R/rtl/include/ccv_secded.svh
sed 's/ccv_secded_row(K, R, j);/ccv_secded_row(K, R, (j + 1) % R);/' $E >"$B/sd_mut/enc_rot.sv"
sed 's/assign sec = |flip | chk_err;/assign sec = |flip;/' $F >"$B/sd_mut/fix_nochk.sv"
sed 's/assign ded = |syn & ~sec;/assign ded = ^syn \& ~sec;/' $F >"$B/sd_mut/fix_odd.sv"
sed 's/assign syn\[j\] = ^(data & ROW\[K-1:0\]) ^ chk\[j\];/assign syn[j] = ^(data[K-2:0] \& ROW[K-2:0]) ^ chk[j];/' $S >"$B/sd_mut/syn_drop.sv"
sed 's/ccv_secded_pop(v, r) == w)/ccv_secded_pop(v, r) == 3)/' $H >"$B/sd_mut/inc/ccv_secded.svh"
for spec in "enc_rot:64:enc:$E:clean:an encoder with its rows rotated" \
            "fix_nochk:64:fix:$F:single:sec blind to a check bit's flip" \
            "syn_drop:128:syn:$S:single:a syndrome without the last data bit" \
            "w3_only:64:inc:$H:single:weight-3 columns only, too few for K" \
            "fix_odd:64:fix:$F:double:ded on an odd syndrome only"; do
  IFS=: read -r nm k kind src tgt what <<<"$spec"
  m="$B/sd_mut/$nm.sv"; [ $kind = inc ] && m="$B/sd_mut/inc/ccv_secded.svh"
  if cmp -s "$src" "$m"; then bad "SECDED mutant $nm" "did not apply"; continue; fi
  case $kind in
    enc) r=$(prove_secded "sdm_$nm" $k "" $tgt "$m") ;;
    syn) r=$(prove_secded "sdm_$nm" $k "" $tgt "" "$m") ;;
    fix) r=$(prove_secded "sdm_$nm" $k "" $tgt "" "" "$m") ;;
    inc) r=$(prove_secded "sdm_$nm" $k "" $tgt "" "" "" "$B/sd_mut/inc") ;;
  esac
  [ "${r%% *}" = cex ] && say "  ...$what: $tgt fails" "PASS ($r)" ||
    bad "SECDED mutant $nm" "$r: not refuted"
done
r=$(prove_secded "sd_triple" 64 "FV_TRIPLE" triple)
[ "${r%% *}" = cex ] && say "  ...three flips, past the code: not all ded" "PASS ($r)" ||
  bad "SECDED triple control" "$r: three flips all flagged? the harness is not looking"
}

body >/dev/null
run_queue
PHASE=report
fail=0
body

exit $fail
