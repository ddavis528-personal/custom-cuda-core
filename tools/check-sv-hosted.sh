#!/usr/bin/env bash
# The C++ skeleton's blocks, hosted by the SV top.
#
# ccv_top built from rtl/top/dpi/ -- a DPI shim per block type, same
# module names and port lists as the stubs -- so every block is the C++
# skeleton's functional stub and every connection between two blocks is a net
# in the generated Verilog. The same kernels, run by the C++ skeleton's own
# loop (build/skel/ccv-skel), must come out the same:
#
#   clean                                        negative control
#   every S1 kernel: KERNEL, UNUSED and XFER     +ccv_shim_delay=u_dec: DEC's
#     lines identical, event trace the same        outputs one cycle late --
#     records cycle by cycle                       every port still obeys the
#   every S1 kernel control (--break): the         protocol, and the run must
#     same KERNEL line from both hosts             not compare equal
#   the build refuses to elaborate without       +ccv_shim_delay=u_lane_05:
#     CCV_TRACE                                    one lane of 32
#
# What it proves: the swap boundary is the SV port list. A C++ block reads
# only what the Verilog carried to its ports, so a shim, a stub and a real RTL
# block are interchangeable one file at a time -- and a C++ block that
# depended on sharing state with another behind the ports would diverge here.
# The skew control is the partner that makes "the same" mean something: a
# comparison too coarse to see a block running one cycle late would pass it.
#
# Verilator only: Icarus has no DPI-C.
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
B="$R/build"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }

if ! command -v verilator >/dev/null 2>&1; then
  say "SV-hosted C++" "SKIP -- verilator not installed"
  exit 0
fi
SKEL="$B/skel/ccv-skel"
BLOCKS=$(grep -v '^#' sim/skel/blocks.list | sed "s|^|$R/|" | tr '\n' ' ')
if [ ! -x "$SKEL" ] || [ ! -f "$B/oracle/vadd/oracle.jsonl" ]; then
  bad "SV-hosted C++" "no $SKEL or oracles -- tools/check-skel.sh and check-kernel.sh first"
  exit 1
fi

CHK="rtl/if/ccv_common_chk_credit.sv rtl/if/ccv_common_chk_atomic.sv rtl/if/ccv_common_chk_lockstep.sv rtl/if/ccv_common_chk_binding.sv rtl/if/ccv_common_chk_outstanding.sv rtl/if/ccv_common_chk_notice.sv rtl/if/ccv_common_chk_wake.sv rtl/if/ccv_common_chk_hold.sv rtl/generated/ccv_common_chk_bank.sv"
GATE="rtl/clk/ccv_common_clk.sv $(python3 tools/ccv_ctech.py | tr '\n' ' ')"
SV="rtl/ccv_assert_pkg.sv $CHK $GATE rtl/top/dpi/*.sv rtl/phys/ccv_common_rpt.sv rtl/top/wrap/*.sv rtl/top/ccv_top.sv test/top/tb_ext.sv test/top/tb_sv_hosted.sv"
INC="-Irtl/include -Irtl/generated -Irtl/top/ports"

# -- lint and build ----------------------------------------------------------
if verilator --lint-only --assert --timing -Wall -Wno-DECLFILENAME -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE $INC --top-module tb $SV >"$B/svh_lint.log" 2>&1; then
  say "verilator -Wall: shims, top, testbench" "PASS"
else
  bad "verilator -Wall: shims, top, testbench" "$(grep -m1 -E '%(Warning|Error)' "$B/svh_lint.log")"
fi
if verilator --lint-only --timing -Wno-fatal -DCCV_CHECK $INC --top-module tb $SV \
     >"$B/svh_notrace.log" 2>&1; then
  bad "shims refuse a build without CCV_TRACE" "it elaborated"
else
  grep -q "ccv_sv_hosted_needs_CCV_TRACE" "$B/svh_notrace.log" &&
    say "  ...and refuse a build without CCV_TRACE" "PASS" ||
    bad "shims refuse a build without CCV_TRACE" "$(grep -m1 %Error "$B/svh_notrace.log")"
fi
if ! verilator --binary -j 0 --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE $INC --top-module tb --Mdir "$B/svh_vo" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SV "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_build.log" 2>&1; then
  bad "SV-hosted build" "$(grep -m1 -iE '%Error|error:' "$B/svh_build.log")"
  exit 1
fi
SVH="$B/svh_vo/ccv-svh"
say "SV-hosted build: 45 blocks + EXTERNAL as shims" "PASS"
# --build-only: the binary alone, for tools/regen.sh (the walkthrough runs it).
[ "${1:-}" = "--build-only" ] && exit $fail

# One run on each host. $1 kernel, $2 tag, then extra args as "cpp|sv" pairs.
cpp() { "$SKEL" --kernel "$B/oracle/$1/oracle.jsonl" "${@:2}" 2>/dev/null; }
svh() { "$SVH" "+ccv_oracle=$B/oracle/$1/oracle.jsonl" "${@:2}" 2>/dev/null; }
lines() { grep -E '^(KERNEL|UNUSED|XFER|COVER) ' "$1"; }
field() { tr ' ' '\n' <"$1" | sed -n "s/^$2=//p" | head -1; }

# -- every S1 kernel, both hosts --------------------------------------------
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  cpp "$k" --trace "$B/svh_cpp_$k.ccvtrace" >"$B/svh_cpp_$k.log"
  svh "$k" "+ccv_trace=$B/svh_sv_$k.ccvtrace" >"$B/svh_sv_$k.log"
  why=""
  grep -q "^SVHOST shims=46/46 skewed=none" "$B/svh_sv_$k.log" ||
    why="not every block hosted: $(grep ^SVHOST "$B/svh_sv_$k.log")"
  grep -q " violations=0$" "$B/svh_sv_$k.log" || why="$why; checker violations"
  grep -q "match=yes" "$B/svh_sv_$k.log" || why="$why; bank XFER != launches"
  [ "$(lines "$B/svh_cpp_$k.log")" = "$(lines "$B/svh_sv_$k.log")" ] ||
    why="$why; summary lines differ"
  tr=$(python3 tools/compare-traces.py "$B/svh_cpp_$k.ccvtrace" "$B/svh_sv_$k.ccvtrace")
  echo "$tr" | head -1 | grep -q "equal=yes" || why="$why; $(echo "$tr" | sed -n 2p | xargs)"
  n=$(echo "$tr" | head -1 | grep -oE 'records=[0-9]+' | cut -d= -f2)
  if [ -z "$why" ]; then
    say "$k: SV-hosted == C++-hosted" "PASS ($n events, $(grep -oE 'cycles=[0-9]+' "$B/svh_sv_$k.log"))"
  else
    bad "$k: SV-hosted == C++-hosted" "${why#; }"
  fi
done

# -- the swap (TI-24), both hosts: RAU, OOE, RCU, FET and PCA each move a
# warp out and back through their own ports only, so the SV top must agree
# event for event. stall and swap are built to park and restore their warp
# 0, so they must; vadd4 parks only where its stalls reach the threshold,
# and the hosts must agree on it either way (their summary lines). provswap
# restores provisionally and demotes the provisional warp again
# (CCV_RAU_READY=0, RAU spec rev 25), at OOE's thresholds as check-kernel
# runs it. The policy is pinned to the serial evict-on-trigger RAU these
# runs were written for, as check-kernel pins it (DA rev 139 made concurrent
# occmo3 the default, under which stall demotes nothing).
for k in stall vadd4 swap provswap; do
  t="${k}_demote"
  cfg=""
  rdy=1
  [ "$k" = provswap ] && cfg=demote_mlc_miss=150,demote_fallback=150 rdy=0
  CCV_RAU_READY=$rdy CCV_OOE_CONFIG=$cfg CCV_RAU_DEMOTE=mlc \
    CCV_RAU_RULE=evict CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64 cpp "$k" --trace "$B/svh_cpp_$t.ccvtrace" >"$B/svh_cpp_$t.log"
  CCV_RAU_READY=$rdy CCV_OOE_CONFIG=$cfg CCV_RAU_DEMOTE=mlc \
    CCV_RAU_RULE=evict CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64 svh "$k" "+ccv_trace=$B/svh_sv_$t.ccvtrace" >"$B/svh_sv_$t.log"
  why=""
  grep -q " violations=0$" "$B/svh_sv_$t.log" || why="$why; checker violations"
  [ "$k" = vadd4 ] || grep -qE '(^| )restored=[1-9]' "$B/svh_sv_$t.log" || why="$why; nothing restored"
  [ "$(lines "$B/svh_cpp_$t.log")" = "$(lines "$B/svh_sv_$t.log")" ] ||
    why="$why; summary lines differ"
  tr=$(python3 tools/compare-traces.py "$B/svh_cpp_$t.ccvtrace" "$B/svh_sv_$t.ccvtrace")
  echo "$tr" | head -1 | grep -q "equal=yes" || why="$why; $(echo "$tr" | sed -n 2p | xargs)"
  n=$(echo "$tr" | head -1 | grep -oE 'records=[0-9]+' | cut -d= -f2)
  if [ -z "$why" ]; then
    say "$k swapping: SV-hosted == C++-hosted" "PASS ($n events, $(grep -oE 'restored=[0-9]+' "$B/svh_sv_$t.log" | head -1))"
  else
    bad "$k swapping: SV-hosted == C++-hosted" "${why#; }"
  fi
done

# -- every kernel control, both hosts ----------------------------------------
# The failure paths too: each control's KERNEL line -- which checks fired,
# how many, what the final state compare found, the bank's violation count --
# must be the one the C++ host prints.
diffs=""
nctl=0
for spec in vadd:corrupt-fetch vadd:corrupt-load vadd:drop-store \
            vadd:corrupt-req-id:3000 vadd:corrupt-disp vadd:itlb-double:3000 \
            vadd:drop-negate vadd:corrupt-echo vadd:movi-in-lane \
            vadd:srd-selector sel:drop-pred-data srd:corrupt-ctaid \
            vadd:late-lead pguard:ignore-mask pguard:conflate-pred \
            vadd:corrupt-ckpt vadd:stale-free vadd:attr-store-as-load:3000 \
            merge:dirty-zero merge:wrong-merge mload:skip-copy \
            mload:late-copy mload:copy-from-new unal:one-line unal:skip-read-partial loop:free-new \
            vadd:corrupt-group-mask loop:stale-epoch pguard:swap-prat0 \
            hit:early-hit hit:late-hit-data hit:no-rcu-bypass hit:dcu-lead-req-id \
            vadd:drop-src-valid plog:arch-pred-srcs vadd:no-resource-cap \
            vadd:bad-pos vadd:narrow-pipes vadd:ordering-on-load vadd:memop-ordering \
            callret:slot-field-aux callret:lead-corrupt vadd:sfu-valid-stray vadd:nop-real-op \
            vadd:cor-late vadd:cor-drop vadd:at-end; do
  IFS=: read -r k brk cap <<<"$spec"
  a=$(cpp "$k" --break "$brk" ${cap:+--cycles "$cap"} | grep ^KERNEL)
  s=$(svh "$k" "+ccv_break=$brk" ${cap:++ccv_cycles=$cap} | grep ^KERNEL)
  nctl=$((nctl + 1))
  [ -n "$a" ] && [ "$a" = "$s" ] || diffs="$diffs $k:$brk"
done
if [ -z "$diffs" ]; then
  say "every kernel control: the same KERNEL line" "PASS ($nctl controls)"
else
  bad "every kernel control: the same KERNEL line" "differ:$diffs"
fi

# -- credit on receipt: a late or dropped take fails in the SV top itself ------
# AR's rev 322 (b) 3, RA-41: at a credit-on-receipt end (params/links.json;
# miu_rcu_data@rcu alone since RA-43)
# the wrapper's repeater returns the credit from its boundary valid flop, so
# a block that takes a landed message a cycle late, or drops it, must fail
# in the SV-hosted run by name -- not only as a divergence from the oracle.
# A configuration with no such end has nothing for the control to hold
# late: said so, never passed.
ncor=$(python3 -c 'import json, os
print(len(json.load(open(os.environ.get("CCV_LINKS", "params/links.json"))).get("credit_on_receipt", [])))')
[ "$ncor" -gt 0 ] || say "SV top: credit on receipt, late or dropped" "SKIP -- no credit_on_receipt end in this configuration"
for brk in $([ "$ncor" -gt 0 ] && echo cor-late cor-drop); do
  out=$("$SVH" "+ccv_oracle=$B/oracle/vadd/oracle.jsonl" "+ccv_break=$brk" 2>&1)
  n=$(grep ^KERNEL <<<"$out" | grep -oE ' cor_late=[0-9]+' | cut -d= -f2)
  if grep -q '^CHECK ccv_miu_rcu_data: credit on receipt, slot' <<<"$out" &&
     [ "${n:-0}" -gt 0 ] && ! grep -q ' check_failures=0 ' <<<"$(grep ^KERNEL <<<"$out")"; then
    say "SV top: --break $brk fails on credit on receipt" "PASS (cor_late=$n)"
  else
    bad "SV top: --break $brk fails on credit on receipt" "not caught: $(grep ^KERNEL <<<"$out" | grep -oE 'check_failures=[0-9]+ .*cor_late=[0-9]+')"
  fi
done

# -- OOE's bypass on, both hosts ---------------------------------------------
# The lane-local bypass (A-59, TI-8): with OOE waking lane dependants at
# CCV_LAT_LANE_BYP, the lanes forward through operand_byp. Every kernel, and
# the control that drops the forwarding, must print the same KERNEL and
# COVER lines on both hosts.
diffs=""
nbyp=0
for spec in $(ls -d test/kernels/*/ | xargs -n1 basename) byp:no-lane-bypass; do
  IFS=: read -r k brk <<<"$spec"
  a=$(CCV_OOE_CONFIG=bypass=1 cpp "$k" ${brk:+--break "$brk"} | grep -E '^(KERNEL|COVER) ')
  s=$(CCV_OOE_CONFIG=bypass=1 svh "$k" ${brk:++ccv_break=$brk} | grep -E '^(KERNEL|COVER) ')
  nbyp=$((nbyp + 1))
  [ -n "$a" ] && [ "$a" = "$s" ] || diffs="$diffs $spec"
done
if [ -z "$diffs" ]; then
  say "with OOE's bypass: the same KERNEL line" "PASS ($nbyp runs, no-lane-bypass among them)"
else
  bad "with OOE's bypass: the same KERNEL line" "differ:$diffs"
fi

# -- an L1 hit's injected syndrome, both hosts --------------------------------
# An L1 hit's injected CE is answered twice (DI-134; MA revs 441 (2), 443,
# 445; TI-729): MIU withholds the first answer, with its single-bit
# syndrome, and takes DCU's re-read through its corrector. Every hit a CE
# (CCV_DCU_ECC_INJECT=1) must run the same on both hosts, clean, the second
# answers counted (ce_second_answer), and so must its control
# ce-close-first, which takes the first answer uncorrected and fails on both.
diffs=""
for spec in hit transp4 spinwait hit:ce-close-first; do
  IFS=: read -r k brk <<<"$spec"
  a=$(CCV_DCU_ECC_INJECT=1 cpp "$k" ${brk:+--break "$brk"} | grep -E '^(KERNEL|COVER) ')
  s=$(CCV_DCU_ECC_INJECT=1 svh "$k" ${brk:++ccv_break=$brk} | grep -E '^(KERNEL|COVER) ')
  fix=$(grep '^COVER' <<<"$s" | tr ' ' '\n' | sed -n 's/^ce_second_answer=//p')
  clean=$(grep '^KERNEL' <<<"$s" | grep -c ' gpr_mismatch=0 .*check_failures=0 ')
  want=1; [ -n "$brk" ] && want=0
  [ -n "$a" ] && [ "$a" = "$s" ] && { [ -n "$brk" ] || [ "${fix:-0}" -gt 0 ]; } && [ "$clean" = "$want" ] || diffs="$diffs $spec"
done
if [ -z "$diffs" ]; then
  say "injected L1 syndromes: the same KERNEL line" "PASS (hit, transp4, spinwait clean; ce-close-first fails on both)"
else
  bad "injected L1 syndromes: the same KERNEL line" "differ, unclean or no second answer:$diffs"
fi

# -- a level that holds a channel, both hosts (TI-718) ------------------------
# DCU's slot_guar (AR 497, MI-141) raised by CCV_DCU_FORCE_SLOT_GUAR=1: vadd6
# runs the same on both hosts, clean, lookups held (slot_guar_held), and its
# control miu-ignores-level fails on both, the bank's level_hold in the SV
# top on the real slot_guar net as in the skeleton.
diffs=""
for spec in vadd6 vadd6:miu-ignores-level; do
  IFS=: read -r k brk <<<"$spec"
  a=$(CCV_DCU_FORCE_SLOT_GUAR=1 cpp "$k" ${brk:+--break "$brk"} | grep -E '^(KERNEL|COVER) ')
  s=$(CCV_DCU_FORCE_SLOT_GUAR=1 svh "$k" ${brk:++ccv_break=$brk} | grep -E '^(KERNEL|COVER) ')
  held=$(grep '^COVER' <<<"$s" | tr ' ' '\n' | sed -n 's/^slot_guar_held=//p')
  v=$(grep '^KERNEL' <<<"$s" | tr ' ' '\n' | sed -n 's/^violations=//p')
  if [ -n "$brk" ]; then ok=$([ "${v:-0}" -gt 0 ] && echo 1); else ok=$([ "${v:-1}" = 0 ] && [ "${held:-0}" -gt 0 ] && echo 1); fi
  [ -n "$a" ] && [ "$a" = "$s" ] && [ "$ok" = 1 ] || diffs="$diffs $spec"
done
if [ -z "$diffs" ]; then
  say "slot_guar level hold: the same KERNEL line" "PASS (vadd6 clean, lookups held; miu-ignores-level fails on both)"
else
  bad "slot_guar level hold: the same KERNEL line" "differ, unclean or uncaught:$diffs"
fi

# -- DEC's remainder two cycles on, both hosts (FA rev 259 on EI-52) ---------
# DEC's model (CCV_DEC_IMPL=model) in its RTL's form, (c1) with the head
# state a cycle late (CCV_DEC_C1=1, CCV_DEC_C1_PARTS=15; D15 rev 75,
# EI-27 (2)), with lanes L and up uncredited (CCV_DEC_LANES, EI-28's
# withheld credits). remtwo's chwidth.multi of 16 and its pred memops of 4
# crack wider than L = 6 and L = 3, and DEC's end-of-run check (atEnd,
# sim/dec/dec_block.cpp) holds each to k = ceil(n/L) placements three cycles
# apart, each but the last filling L lanes, 3k - 2 cycles first to last,
# and c1_rem2 to the k - 1 remainders. Both hosts must give the same
# KERNEL line, clean; the control CCV_DEC_BREAK=c1-rem1 (the one-cycle
# wait, 2k - 1) must fail on both, with the same line. EI's section.
diffs=""
for spec in 6 3 6:c1-rem1 3:c1-rem1; do
  IFS=: read -r L brk <<<"$spec"
  a=$(CCV_DEC_IMPL=model CCV_DEC_C1=1 CCV_DEC_C1_PARTS=15 CCV_DEC_LANES=$L CCV_DEC_BREAK=$brk cpp remtwo | grep -E '^(KERNEL|COVER) ')
  s=$(CCV_DEC_IMPL=model CCV_DEC_C1=1 CCV_DEC_C1_PARTS=15 CCV_DEC_LANES=$L CCV_DEC_BREAK=$brk svh remtwo | grep -E '^(KERNEL|COVER) ')
  cf=$(grep '^KERNEL' <<<"$s" | tr ' ' '\n' | sed -n 's/^check_failures=//p')
  clean=$(grep '^KERNEL' <<<"$s" | grep -c ' finished=1 .* gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 .*violations=0$')
  if [ -n "$brk" ]; then ok=$([ "${cf:-0}" -gt 0 ] && echo 1); else ok=$([ "${cf:-1}" = 0 ] && [ "$clean" = 1 ] && echo 1); fi
  [ -n "$a" ] && [ "$a" = "$s" ] && [ "$ok" = 1 ] || diffs="$diffs L=$spec"
done
if [ -z "$diffs" ]; then
  say "DEC remainder at 3k - 2: the same KERNEL line" "PASS (remtwo at L = 6, 3 clean; c1-rem1 fails on both)"
else
  bad "DEC remainder at 3k - 2: the same KERNEL line" "differ, unclean or uncaught:$diffs"
fi

# -- the machine check, both hosts (AR 370) -----------------------------------
# DCU's injected uncorrectable errors (CCV_DCU_UE_INJECT=1): swap recovers a
# clean line under every MIU and DCU (MI-14; vadd recovers none under the MIU
# model, its lookups landing while the miss is open); hit's hard error and predswap's dirty line end the core (CRU's
# MACHINE_CHECK, RAU's kill, F-MACHINE in every record). Each must print the
# same KERNEL and COVER lines on both hosts, clean, and so must the control
# mce-ignore, which fails on both.
diffs=""
for spec in swap hit predswap predswap:mce-ignore; do
  IFS=: read -r k brk <<<"$spec"
  a=$(CCV_DCU_UE_INJECT=1 cpp "$k" ${brk:+--break "$brk"} | grep -E '^(KERNEL|COVER) ')
  s=$(CCV_DCU_UE_INJECT=1 svh "$k" ${brk:++ccv_break=$brk} | grep -E '^(KERNEL|COVER) ')
  ue=$(grep '^COVER' <<<"$s" | tr ' ' '\n' | grep -cE '^ue_(recover|fatal)=[1-9]')
  clean=$(grep '^KERNEL' <<<"$s" | grep -c ' gpr_mismatch=0 .*check_failures=0 ')
  want=1; [ -n "$brk" ] && want=0
  [ -n "$a" ] && [ "$a" = "$s" ] && [ "$ue" -gt 0 ] && [ "$clean" = "$want" ] || diffs="$diffs $spec"
done
if [ -z "$diffs" ]; then
  say "machine check: the same KERNEL line" "PASS (swap, hit, predswap clean; mce-ignore fails on both)"
else
  bad "machine check: the same KERNEL line" "differ, unclean or no UE:$diffs"
fi

# -- the partner: one block one cycle late must not compare equal ------------
for inst in u_dec u_lane_05; do
  svh vadd "+ccv_trace=$B/svh_skew.ccvtrace" "+ccv_shim_delay=$inst" >"$B/svh_skew.log"
  if ! grep -q "^SVHOST .* skewed=$inst$" "$B/svh_skew.log"; then
    bad "skew control: $inst one cycle late" "the delay did not reach $inst"
  elif [ "$(lines "$B/svh_cpp_vadd.log")" != "$(lines "$B/svh_skew.log")" ] &&
       ! python3 tools/compare-traces.py "$B/svh_cpp_vadd.ccvtrace" "$B/svh_skew.ccvtrace" >/dev/null; then
    say "  ...$inst one cycle late: caught" \
        "PASS ($(python3 tools/compare-traces.py "$B/svh_cpp_vadd.ccvtrace" "$B/svh_skew.ccvtrace" | grep -oE 'differing_cycles=[0-9]+'))"
  else
    bad "skew control: $inst one cycle late" "the comparison did not see it"
  fi
done

# -- RCU's RTL in the top (CCV_RCU_RTL; RI-42/44, TI rev 422) -----------------
# The top built with rtl/rcu/ in place of RCU's shim: test/rcu/ccv_rcu_svh.sv
# takes the name ccv_rcu, drives the top from the RTL and runs the model
# beside it as a shadow (rtl/top/dpi-shadow/rcu_dpi.sv, gen-top), whose
# outputs only the compare reads, but for the trace ids the RTL does not
# carry. Every kernel: the KERNEL line the C++ host prints (its end-of-run
# compare reads the RTL's register files, Kernel::gprAt), no checker
# violation, and RTL == shadow port for port, cycle for cycle, under the block
# lock-step's care masks, events too (test/rcu/svh.py compare: "rcu=rtl
# divergences=0"). The clock gate is overridden on in the wrapper (the shims'
# wake outputs are 0 here); the block lock-step holds it to the model.
# CCV_SVH_RCU_RTL=0 skips it: check-links runs this script whole on its split
# tree, where the repeaters' stages move the links' latencies (CCV_LAT_LANE
# 7 -> 11), and RCU's RTL is timed at the base links only (its MIU data
# capture fails fixed_latency_prompt there; open with RI and RA, TI rev 426).
# It skips PCA's section below too, whose RTL is timed at the base links alike.
if [ "${CCV_SVH_RCU_RTL:-1}" = 0 ]; then
  say "RCU, PCA RTL in the SV top" "SKIP (CCV_SVH_RCU_RTL=0: a split tree)"
  exit $fail
fi
RG="$B/svh_rtl_gen"; RV="$B/svh_rtl"
if ! RSRC=$(python3 test/rcu/svh.py prep --out "$RG" 2>"$B/svh_rtl_prep.log"); then
  bad "RCU RTL in the SV top: builds" "svh.py prep: $(head -1 "$B/svh_rtl_prep.log")"
  exit 1
fi
SVR=$(echo "$SV" | sed 's| rtl/top/dpi/\*\.sv | |')
SVR="$SVR $(ls rtl/top/dpi/*.sv | grep -v '/ccv_rcu\.sv$' | tr '\n' ' ') rtl/top/dpi-shadow/rcu_dpi.sv $(echo "$RSRC" | tr '\n' ' ')"
if ! verilator --binary -j 0 --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE -DCCV_RCU_RTL $INC --top-module tb --Mdir "$B/svh_rtl_vo" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -DCCV_RCU_RTL -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SVR "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_rtl_build.log" 2>&1; then
  bad "RCU RTL in the SV top: builds" "$(grep -m1 -iE '%Error|error:' "$B/svh_rtl_build.log")"
  exit 1
fi
SVHR="$B/svh_rtl_vo/ccv-svh"
rm -rf "$RV"; mkdir -p "$RV"
rtl() { local k=$1 t=$2; shift 2
  CCV_RCU_EVLOG="$RV/$t.ev" "$SVHR" "+ccv_oracle=$B/oracle/$k/oracle.jsonl" "+ccv_rcu_svh=$RV/$t" "$@" >"$RV/$t.log" 2>/dev/null
  python3 test/rcu/svh.py compare "$RV/$t" 2>/dev/null | tail -1 >"$RV/$t.cmp"; }
nk=0; fails=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  rtl "$k" "$k"; nk=$((nk + 1))
  why=""
  grep -q "^SVHOST shims=46/46 skewed=none" "$RV/$k.log" || why="$why hosted"
  grep -q " violations=0$" "$RV/$k.log" || why="$why violations"
  # Not XFER: the C++ runs above are traced, these are not.
  [ "$(lines "$B/svh_cpp_$k.log" | grep -v '^XFER ')" = "$(lines "$RV/$k.log")" ] || why="$why KERNEL"
  grep -qx "rcu=rtl divergences=0" "$RV/$k.cmp" || why="$why $(cat "$RV/$k.cmp")"
  [ -z "$why" ] || fails="$fails $k:${why# }"
done
if [ -z "$fails" ]; then
  say "RCU RTL in the SV top: == C++, == model" "PASS ($nk kernels, rcu=rtl divergences=0)"
else
  bad "RCU RTL in the SV top" "${fails# }"
fi
# Controls, on vadd: the compare's own (an event, the gate, a row changed in
# the RTL's record: test/rcu/lockstep.py --control), the shadow a cycle late
# (one shim delay, as above), and a bit of an RTL register-file row flipped
# under the end-of-run compare (+ccv_rcu_svh_flip: the first GPR the host
# reads, and the stored row at the next edge).
missed=""
for c in ev gate row; do
  # Captured first: compare exits 1 on a divergence, and pipefail is on.
  out=$(python3 test/rcu/svh.py compare "$RV/vadd" --control "$c" 2>/dev/null)
  echo "$out" | tail -1 | grep -qx "rcu=rtl divergences=[1-9][0-9]*" || missed="$missed $c"
done
rtl vadd skew "+ccv_shim_delay=u_rcu"
grep -q "^SVHOST .* skewed=u_rcu$" "$RV/skew.log" && grep -qx "rcu=rtl divergences=[1-9][0-9]*" "$RV/skew.cmp" ||
  missed="$missed shadow-late"
rtl vadd flip "+ccv_rcu_svh_flip"
[ "$(field "$RV/flip.log" gpr_mismatch)" = 1 ] || missed="$missed flip"
if [ -z "$missed" ]; then
  say "  ...controls: ev, gate, row, shadow late, flip" "PASS (each caught)"
else
  bad "RCU RTL in the SV top: controls" "not caught:$missed"
fi
rm -f "$RV"/*.vcd "$RV"/*.obs "$RV"/*.ev

# -- PCA's RTL in the top (CCV_PCA_RTL; TI-827 (c), PI-34 (2)) ---------------
# As RCU's: test/pca/ccv_pca_svh.sv takes the name ccv_pca, drives the top
# from rtl/pca/ and runs the model beside it as a shadow
# (rtl/top/dpi-shadow/pca_dpi.sv, gen-top), whose outputs only the compare
# reads, but for the trace ids. PI's test/pca/run-svh.sh is the pattern.
# Every kernel at the default config, the swap configs above (where PCA
# moves warps), transp4 (concurrent, demote at:760) and contend (concurrent,
# mlc), each against a C++ run under the same environment: every shim
# hosted, no checker violation, the same KERNEL/UNUSED/COVER lines, and RTL
# == shadow every cycle under the care masks (test/pca/svh.py compare:
# "pca=rtl divergences=0"). A kernel that kills runs on the RAU stub, which
# holds the kill's mask and epoch to the next kill (PI-34 (1)). Controls, on
# swap: the compare's own (msg), the shadow a cycle late, and the flip
# (+ccv_pca_svh_flip: a restored row's bit 0 wrong on the top's net; the
# KERNEL lines must differ).
pca_section() {
PG="$B/svh_pca_gen"; PV="$B/svh_pca"
if ! PSRC=$(python3 test/pca/svh.py prep --out "$PG" 2>"$B/svh_pca_prep.log"); then
  bad "PCA RTL in the SV top: builds" "svh.py prep: $(head -1 "$B/svh_pca_prep.log")"
  exit 1
fi
SVP=$(echo "$SV" | sed 's| rtl/top/dpi/\*\.sv | |')
SVP="$SVP $(ls rtl/top/dpi/*.sv | grep -v '/ccv_pca\.sv$' | tr '\n' ' ') rtl/top/dpi-shadow/pca_dpi.sv $(echo "$PSRC" | tr '\n' ' ')"
if ! verilator --binary -j 0 --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE -DCCV_PCA_RTL $INC --top-module tb --Mdir "$B/svh_pca_vo" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SVP "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_pca_build.log" 2>&1; then
  bad "PCA RTL in the SV top: builds" "$(grep -m1 -iE '%Error|error:' "$B/svh_pca_build.log")"
  exit 1
fi
SVHP="$B/svh_pca_vo/ccv-svh"
rm -rf "$PV"; mkdir -p "$PV"
plines() { grep -E '^(KERNEL|UNUSED|COVER) ' "$1"; }
# One run: $1 kernel, $2 tag, then the RTL top's extra plusargs; the config
# is the caller's environment, for both hosts.
prun() { local k=$1 t=$2; shift 2
  cpp "$k" >"$PV/$t.cpp.log"
  "$SVHP" "+ccv_oracle=$B/oracle/$k/oracle.jsonl" "+ccv_pca_svh=$PV/$t" "$@" >"$PV/$t.log" 2>/dev/null
  python3 test/pca/svh.py compare "$PV/$t" >"$PV/$t.cmpfull" 2>&1
  tail -1 "$PV/$t.cmpfull" >"$PV/$t.cmp"; }
pcheck() { local t=$1 why=""
  grep -q "^SVHOST shims=46/46 skewed=none" "$PV/$t.log" || why="$why hosted"
  grep -q " violations=0$" "$PV/$t.log" || why="$why violations"
  [ "$(plines "$PV/$t.cpp.log")" = "$(plines "$PV/$t.log")" ] || why="$why KERNEL"
  grep -qx "pca=rtl divergences=0" "$PV/$t.cmp" || why="$why $(cat "$PV/$t.cmp")"
  [ -z "$why" ] || fails="$fails $t:${why# }"; }
nk=0; fails=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  prun "$k" "$k"; pcheck "$k"; nk=$((nk + 1))
done
for k in stall vadd4 swap provswap; do
  rdy=1; cfg=""
  [ "$k" = provswap ] && cfg=demote_mlc_miss=150,demote_fallback=150 rdy=0
  CCV_RAU_READY=$rdy CCV_OOE_CONFIG=$cfg CCV_RAU_DEMOTE=mlc CCV_RAU_RULE=evict \
    CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64 prun "$k" "${k}_demote"
  pcheck "${k}_demote"; nk=$((nk + 1))
done
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 prun transp4 transp4_at760; pcheck transp4_at760; nk=$((nk + 1))
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=mlc prun contend contend_mlc; pcheck contend_mlc; nk=$((nk + 1))
msgs=$(cat "$PV"/*.cmpfull | grep -oE '[0-9]+ messages' | awk '{s += $1} END {print s + 0}')
if [ -z "$fails" ]; then
  say "PCA RTL in the SV top: == C++, == model" "PASS ($nk runs, $msgs PCA messages, pca=rtl divergences=0)"
else
  bad "PCA RTL in the SV top" "${fails# }"
fi
missed=""
out=$(python3 test/pca/svh.py compare "$PV/swap_demote" --control msg 2>/dev/null)
echo "$out" | tail -1 | grep -qx "pca=rtl divergences=[1-9][0-9]*" || missed="$missed msg"
pctl() { ( export CCV_RAU_READY=1 CCV_RAU_DEMOTE=mlc CCV_RAU_RULE=evict CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64
           prun swap "$@" ); }
pctl skew +ccv_shim_delay=u_pca
grep -q "^SVHOST .* skewed=u_pca$" "$PV/skew.log" && grep -qx "pca=rtl divergences=[1-9][0-9]*" "$PV/skew.cmp" ||
  missed="$missed shadow-late"
pctl flip +ccv_pca_svh_flip
[ "$(plines "$PV/flip.cpp.log")" != "$(plines "$PV/flip.log")" ] || missed="$missed flip"
if [ -z "$missed" ]; then
  say "  ...controls: msg, shadow late, flip" "PASS (each caught)"
else
  bad "PCA RTL in the SV top: controls" "not caught:$missed"
fi
rm -f "$PV"/*.vcd "$PV"/*.obs
}
if [ ! -f test/pca/ccv_pca_svh.sv ] || [ ! -f rtl/pca/ccv_pca.sv ]; then
  say "PCA RTL in the SV top" "SKIP (no PCA block top or test/pca/ccv_pca_svh.sv)"
else
  pca_section
fi

# -- DCU's RTL in the top (CCV_DCU_RTL; DI-276, DI-279, MA 630, MA 635) -------
# As PCA's: test/dcu/ccv_dcu_svh.sv takes the name ccv_dcu and drives the top
# from the interim rtl/dcu/ccv_dcu.sv (svh.py prep renames it ccv_dcu_rtl,
# its test ports tied 0), with the model beside it as a shadow
# (rtl/top/dpi-shadow/dcu_dpi.sv, gen-top). Phase 2d is the L1-hit path
# only (MA 630), so one kernel, hit, with both its lines resident at reset
# (CCV_DCU_WARM, the bench knob of MA 635 (a), the same lines preloaded in
# the model and, by svh.py warm, in the RTL's arrays): the same
# KERNEL/UNUSED/COVER lines as the C++ run, no violation, RTL == shadow
# every cycle ("dcu=rtl divergences=0"), and the shadow's own statistics
# (CCV_DCU_STATS, written at the SV host's teardown, DI-279 (c)) show no
# miss and no fill: nothing reached the tied-off test ports' paths.
# Controls, each must fail: the compare's own (msg), cold (no line warm: the
# first load misses, which the interim cannot fill), one-warm (0x30000
# only: hit's last load, at 0x30080, misses; MA 635 (b)), the shadow a
# cycle late, and the flip (+ccv_dcu_svh_flip, bit 0 of slot 0's responses
# on the top's net, after the record: the KERNEL lines must differ).
dcu_section() {
DG="$B/svh_dcu_gen"; DV="$B/svh_dcu"
if ! DSRC=$(python3 test/dcu/svh.py prep --out "$DG" 2>"$B/svh_dcu_prep.log"); then
  bad "DCU RTL in the SV top: builds" "svh.py prep: $(head -1 "$B/svh_dcu_prep.log")"
  return
fi
SVD=$(echo "$SV" | sed 's| rtl/top/dpi/\*\.sv | |')
SVD="$SVD $(ls rtl/top/dpi/*.sv | grep -v '/ccv_dcu\.sv$' | tr '\n' ' ') rtl/top/dpi-shadow/dcu_dpi.sv $(echo "$DSRC" | tr '\n' ' ')"
if ! verilator --binary -j 0 --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE -DCCV_DCU_RTL $INC --top-module tb --Mdir "$B/svh_dcu_vo" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SVD "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_dcu_build.log" 2>&1; then
  bad "DCU RTL in the SV top: builds" "$(grep -m1 -iE '%Error|error:' "$B/svh_dcu_build.log")"
  return
fi
SVHD="$B/svh_dcu_vo/ccv-svh"
rm -rf "$DV"; mkdir -p "$DV"
dlines() { grep -E '^(KERNEL|UNUSED|COVER) ' "$1"; }
# One run of hit: $1 tag, $2 CCV_DCU_WARM's lines (empty: none), then the
# RTL top's extra plusargs. Both hosts run DCU's model, warmed alike.
drun() { local t=$1 w=$2 o="$B/oracle/hit/oracle.jsonl"; shift 2
  [ -z "$w" ] || python3 test/dcu/svh.py warm "$o" "$w" "$DV/$t.warm" >/dev/null 2>&1
  CCV_DCU_IMPL=model CCV_DCU_WARM=$w CCV_DCU_STATS="$DV/$t.cpp.stats" cpp hit >"$DV/$t.cpp.log"
  CCV_DCU_IMPL=model CCV_DCU_WARM=$w CCV_DCU_STATS="$DV/$t.stats" "$SVHD" "+ccv_oracle=$o" \
    "+ccv_dcu_svh=$DV/$t" ${w:++ccv_dcu_svh_warm=$DV/$t.warm} "$@" >"$DV/$t.log" 2>/dev/null
  python3 test/dcu/svh.py compare "$DV/$t" >"$DV/$t.cmpfull" 2>&1
  tail -1 "$DV/$t.cmpfull" >"$DV/$t.cmp"; }
# A statistics file's counter, or "none" when the file or counter is missing.
dstat() { python3 -c 'import json, sys
try: print(json.load(open(sys.argv[1]))["counters"][sys.argv[2]])
except Exception: print("none")' "$1" "$2"; }
WARM=0x30000,0x30080
drun warm "$WARM"
why=""
grep -q "^SVHOST shims=46/46 skewed=none" "$DV/warm.log" || why="$why hosted"
grep -q " violations=0$" "$DV/warm.log" || why="$why violations"
[ "$(dlines "$DV/warm.cpp.log")" = "$(dlines "$DV/warm.log")" ] || why="$why KERNEL"
grep -qx "dcu=rtl divergences=0" "$DV/warm.cmp" || why="$why $(cat "$DV/warm.cmp")"
dm=$(dstat "$DV/warm.stats" misses); df=$(dstat "$DV/warm.stats" fills)
[ "$dm" = 0 ] && [ "$df" = 0 ] || why="$why stats(misses=$dm fills=$df)"
if [ -z "$why" ]; then
  say "DCU RTL in the SV top: hit warm, == C++, == model" "PASS ($(grep -oE '[0-9]+ messages' "$DV/warm.cmpfull" | head -1 || echo 'compare'), divergences=0, misses=0 fills=0)"
else
  bad "DCU RTL in the SV top: hit warm" "${why# }"
fi
missed=""
# The compare exits nonzero on a divergence: its line, not its status.
out=$(python3 test/dcu/svh.py compare "$DV/warm" --control msg 2>/dev/null)
echo "$out" | tail -1 | grep -qx "dcu=rtl divergences=[1-9][0-9]*" || missed="$missed msg"
drun cold ""
grep -qx "dcu=rtl divergences=[1-9][0-9]*" "$DV/cold.cmp" || missed="$missed cold"
drun onewarm 0x30000
grep -qx "dcu=rtl divergences=[1-9][0-9]*" "$DV/onewarm.cmp" || missed="$missed one-warm"
drun skew "$WARM" +ccv_shim_delay=u_dcu
grep -q "^SVHOST .* skewed=u_dcu$" "$DV/skew.log" && grep -qx "dcu=rtl divergences=[1-9][0-9]*" "$DV/skew.cmp" ||
  missed="$missed shadow-late"
drun flip "$WARM" +ccv_dcu_svh_flip
[ "$(dlines "$DV/flip.cpp.log")" != "$(dlines "$DV/flip.log")" ] || missed="$missed flip"
if [ -z "$missed" ]; then
  say "  ...controls: msg, cold, one-warm, shadow late, flip" "PASS (each caught)"
else
  bad "DCU RTL in the SV top: controls" "not caught:$missed"
fi
rm -f "$DV"/*.vcd "$DV"/*.obs
}
if [ ! -f test/dcu/ccv_dcu_svh.sv ] || [ ! -f rtl/dcu/ccv_dcu.sv ]; then
  say "DCU RTL in the SV top" "SKIP (no DCU interim top or test/dcu/ccv_dcu_svh.sv)"
else
  dcu_section
fi

# -- SYU's RTL in the top (CCV_SYU_RTL; TI-958, SA-31, SI-34) ---------------
# As PCA's: SI's test/syu/run-svh.sh builds the top with test/syu/ccv_syu_svh.sv
# (svh.py prep --shim) in SYU's DPI shim's place, runs every kernel with SYU's
# model in both hosts, and requires each run hosted, clean, its KERNEL lines
# equal to the C++ skeleton's and "syu=rtl divergences=0"; then its controls
# (msg, the shadow a cycle late, the flip) must each be caught. A receiving
# end's credit is compared a cycle later than the shadow's: the RTL drives it
# into the wrapper's boundary flop, where a DPI host registers its own.
if [ ! -f test/syu/run-svh.sh ] || [ ! -f rtl/syu/ccv_syu.sv ]; then
  say "SYU RTL in the SV top" "SKIP (no SYU block top or test/syu/run-svh.sh)"
else
  if bash test/syu/run-svh.sh >"$B/svh_syu.log" 2>&1; then
    say "SYU RTL in the SV top: every kernel, model and controls" \
        "PASS ($(grep -c 'PASS' "$B/svh_syu.log") lines)"
  else
    bad "SYU RTL in the SV top" "$(grep -m3 'FAIL' "$B/svh_syu.log" | tr -s ' ' | tr '\n' ';')"
  fi
fi

exit $fail
