#!/usr/bin/env bash
# Stage 3 skeleton -- S0, the plumbing milestone.
#
# The whole machine wired from the schema -- 45 block instances, 103 channel
# instances, 340 credited slots -- every block running the exerciser stub,
# every slot judged by the SV credit checker Verilated in beside it. Before
# any block does anything real, this proves the machine is connected, every
# slot carries traffic under backpressure, the protocol holds, and every
# payload bit lands where both languages agree it should.
#
# Every "it is clean" result here has a partner that must NOT be clean, since
# a checker bank that is not connected produces exactly the same clean run as
# one that is:
#
#   clean                                       negative control
#   0 violations, 3 seeds                       phantom-all: all 347 fire
#                                               stall-all:   all 347 fire
#                                               fixed-all:   all 274 fixed-latency fire
#   EV_CH_XFER payloads == launched payloads    (the match is exact, so a
#                                                miswired payload bit fails it)
#   C++ field offsets == SV packed structs      --mutate: every shiftable
#                                                field must disagree
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
B="$R/build"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }

if ! command -v verilator >/dev/null 2>&1; then
  say "skeleton" "SKIP -- verilator not installed"
  exit 0
fi
mkdir -p "$B"

# -- build ---------------------------------------------------------------
# Block implementations, one list for both hosts (sim/skel/blocks.list).
VCOMMON="--cc --exe --build -j 0 -Wno-fatal -Wno-TIMESCALEMOD -Irtl/include -Irtl/generated"
# tools/build-skel.sh (its log $B/skel.log), shared with check-kernel's
# control builds.
if ! tools/build-skel.sh "$B/skel"; then
  bad "skeleton builds" "$(grep -m1 -i error "$B/skel.log")"
  exit 1
fi
if ! verilator $VCOMMON --top-module tb_layout_probe \
     --Mdir "$B/probe" -o layout-probe \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/skel -I$R/sim/generated" \
     sim/generated/tb_layout_probe.sv "$R/sim/skel/layout_probe.cpp" \
     >"$B/probe.log" 2>&1; then
  bad "layout probe builds" "$(grep -m1 -i error "$B/probe.log")"
  exit 1
fi
SKEL="$B/skel/ccv-skel"
say "skeleton builds (checker bank Verilated in)" "PASS"

# -- a Receiver's credit timing, alone (sim/skel/channel_test.cpp) ---------
# CreditAt::Pop credits a cycle after the pop, unchanged; CreditAt::Landing
# in the landing cycle, as an RTL receiver's <ch>_v_q (RI-36 (2), RI-37 (0)),
# with its controls (a late take counted; the modes distinguishable).
if g++ -std=c++17 -O1 -I"$R/sim/skel" -o "$B/channel-test" "$R/sim/skel/channel_test.cpp" \
     >"$B/channel-test.log" 2>&1 && "$B/channel-test" >>"$B/channel-test.log" 2>&1; then
  say "Receiver credit: Pop at landing+1, Landing at landing" "PASS (controls caught)"
else
  bad "Receiver credit timing" "$(grep -m1 -E 'FAIL|error' "$B/channel-test.log")"
fi

# -- the array macros' cycle model (sim/skel/sram.h) ----------------------
# AR's register rev 344, DA tab rev 123 and MA-16: alone, its contract and
# controls (sram_test.cpp: with them BIST's override, the spare row and
# column, and the model's error injection under SECDED, single errors
# corrected and the double-error test's detected); then in lockstep with the macros' RTL views
# (rtl/macro/, Verilated), every rdata compared before every edge on one
# random stream, which must also catch each control: a write-before-read
# register file (each of the two), an ignored wmask on the _be register file,
# a byte mask on the plain one (Daniel, 2026-11-17: only the _be one has
# byte enables), a 1rw read a cycle late and a cycle early,
# and a 1rw ce two cycles running, which the RTL's own assertion must stop
# by name (test/vl/vl_sram_tb.cpp).
# BIST and repair (DA rulings TI-474 to TI-476): three more instances with
# their BIST and repair pins driven, the spare row and column toggled and
# BIST's override on and off, against the model; its controls, each caught:
# the spare row selected and its mux not applied (norow), the spare column
# likewise (nocol), and BIST's override not applied to each port in turn
# (bist-<port>). The three that leave the pins off are the tie-off.
# Scan around the array (Daniel, 2026-11-28): the same three take scan_en in
# phases, rdata then the injection flops'; its control, the injection mux
# missing (noscan), caught. The shadow flops' gating is check-cg's.
SRAM_RAS_CONTROLS="norow nocol bist-ce bist-we bist-addr bist-wdata bist-re bist-raddr bist-waddr bist-wmask noscan"
if g++ -std=c++17 -O1 -I"$R/sim/skel" -I"$R/sim/generated" -o "$B/sram-test" "$R/sim/skel/sram_test.cpp" \
     >"$B/sram-test.log" 2>&1 && "$B/sram-test" >>"$B/sram-test.log" 2>&1; then
  say "SRAM model alone: its contract" "PASS (controls wbr, nomask, mask, early, b2b caught)"
  say "  BIST, repair; injected errors" "PASS ($(sed -n 's/^sram_test: injection //p' "$B/sram-test.log"); row, noinject, rawread caught)"
else
  bad "SRAM model alone" "$(grep -m1 -E 'FAIL|error' "$B/sram-test.log")"
fi
rm -rf "$B/vl-sram"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
     -Irtl/include -CFLAGS "-std=c++17 -I$R/sim/skel -I$R/sim/generated" --top-module vl_sram_top \
     --Mdir "$B/vl-sram" -o vl_sram rtl/ccv_assert_pkg.sv rtl/common/ccv_common_array_scan.sv \
     rtl/macro/ccv_common_sram_1rw.sv \
     rtl/macro/ccv_common_rf_1r1w.sv rtl/macro/ccv_common_rf_1r1w_be.sv test/vl/vl_sram_top.sv "$R/test/vl/vl_sram_tb.cpp" \
     >"$B/vl-sram.log" 2>&1; then
  bad "SRAM model == RTL, cycle for cycle" "the lockstep does not build ($B/vl-sram.log)"
elif ! out=$("$B/vl-sram/vl_sram" 100000 2>&1); then
  bad "SRAM model == RTL, cycle for cycle" "$(echo "$out" | head -2 | tr '\n' ' ')"
else
  missed=""
  for c in wbr wbr3 nomask mask late early $SRAM_RAS_CONTROLS; do
    VL_CONTROL=$c "$B/vl-sram/vl_sram" 20000 >/dev/null 2>&1 && missed="$missed $c"
  done
  # The RTL's assertion stops the run (non-zero), so read its output whole.
  b2b=$(VL_CONTROL=b2b "$B/vl-sram/vl_sram" 20000 2>&1 || true)
  case "$b2b" in *"CCV sram_ce_every_other failed"*) ;; *) missed="$missed b2b" ;; esac
  if [ -n "$missed" ]; then
    bad "SRAM model == RTL, cycle for cycle" "control(s) not caught:$missed"
  else
    say "SRAM model == RTL, cycle for cycle" "PASS ($(echo "$out" | tail -1 | sed 's/^agree //'); wbr, wbr3, nomask, mask, late, early, b2b caught)"
    say "  BIST override, spare row and column, scan" "PASS (controls caught: $SRAM_RAS_CONTROLS)"
  fi
fi

# -- the arrays' SECDED code (sim/skel/secded.h; rtl/common/) -------------
# DA rulings TI-474 to TI-476 (every SRAM holds SECDED ECC, its logic the
# block's): the encoder and the decoder's two halves (syndrome, fix) at 37 and 128 data bits and the
# C++ code on the same random words with none, one, two or three bits
# flipped: check bits, q, sec, ded and syndrome agree, one error corrected
# and two detected (test/vl/vl_secded_tb.cpp). Controls: the model's columns
# swapped (col), one error's q not corrected (nocorr), two errors taken as
# one (dedsec).
rm -rf "$B/vl-secded"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
     -Irtl/include -CFLAGS "-std=c++17 -I$R/sim/skel" --top-module vl_secded_top \
     --Mdir "$B/vl-secded" -o vl_secded rtl/common/ccv_common_secded_enc.sv \
     rtl/common/ccv_common_secded_syn.sv rtl/common/ccv_common_secded_fix.sv test/vl/vl_secded_top.sv "$R/test/vl/vl_secded_tb.cpp" \
     >"$B/vl-secded.log" 2>&1; then
  bad "SECDED model == RTL" "the lockstep does not build ($B/vl-secded.log)"
elif ! out=$("$B/vl-secded/vl_secded" 100000 2>&1); then
  bad "SECDED model == RTL" "$(echo "$out" | head -2 | tr '\n' ' ')"
else
  missed=""
  for c in col nocorr dedsec; do
    VL_CONTROL=$c "$B/vl-secded/vl_secded" 20000 >/dev/null 2>&1 && missed="$missed $c"
  done
  if [ -n "$missed" ]; then
    bad "SECDED model == RTL" "control(s) not caught:$missed"
  else
    say "SECDED model == RTL, one corrected, two detected" "PASS ($(echo "$out" | tail -1 | sed 's/^agree //'); col, nocorr, dedsec caught)"
  fi
fi

# -- the error-event sink (rtl/common/ccv_common_err.sv; AR 370 (6)) -------
# DA rev 124: its counters, first-error log, ERR_CTRL and INJECT on the CSR
# star, Verilated at 16 arrays and 8-bit counters against a value model of
# its registers (test/vl/vl_err_tb.cpp): random events on several arrays at
# once, reads, clears and ERR_CTRL writes, every response, ce_alert and
# inj_go compared. Controls, each built into the RTL (-DCCV_CTL_ERR_*) and
# each of which must differ: NOSAT (the counters wrap), OVERWRITE (a second
# error overwrites the log), HIGH_FIRST (the highest reporting array is
# logged, not the lowest), NOERR (err never set: an unmapped word or a
# write to ERR_ROW answers clean; TI-806).
errb() {  # errb <dir> [<control>]
  rm -rf "$1"
  verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
    -Irtl/include ${2:+-DCCV_CTL_ERR_$2} -GCNT_W=8 -CFLAGS "-std=c++17" \
    --top-module ccv_common_err --Mdir "$1" -o vl_err rtl/ccv_assert_pkg.sv \
    rtl/generated/ccv_params_pkg.sv rtl/common/ccv_common_err.sv "$R/test/vl/vl_err_tb.cpp" \
    >"$1.log" 2>&1
}
if ! errb "$B/vl-err"; then
  bad "ccv_common_err == its model" "the bench does not build ($B/vl-err.log)"
elif ! out=$("$B/vl-err/vl_err" 50000 2>&1); then
  bad "ccv_common_err == its model" "$(echo "$out" | tail -2 | tr '\n' ' ')"
else
  missed=""
  for c in NOSAT OVERWRITE HIGH_FIRST NOERR; do
    if ! errb "$B/vl-err-$c" "$c"; then missed="$missed $c(build)"; continue; fi
    "$B/vl-err-$c/vl_err" 50000 >/dev/null 2>&1 && missed="$missed $c"
  done
  if [ -n "$missed" ]; then
    bad "ccv_common_err == its model" "control(s) not caught:$missed"
  else
    say "ccv_common_err == its model" "PASS ($(echo "$out" | tail -1 | sed 's/^agree //'); NOSAT, OVERWRITE, HIGH_FIRST, NOERR caught)"
  fi
fi

# -- a CSR slot's responder and common header (rtl/common/ccv_common_csr_hdr.sv)
# TI-801 (d), AR 521 (d): BLK_ID, CG_CTRL and STATUS from ccv_csr_pkg, and
# the block's own words forwarded to it and answered back, Verilated at
# BLK_TYPE 7, INST 38 against a value model (test/vl/vl_csr_hdr_tb.cpp):
# random reads and writes of every word, idle random, own words answered at
# a random latency. Run as built (OWN, CG_LIVE), with OWN = 0 (words 4..63
# past the window) and with CG_LIVE = 0 (RCU's CG_CTRL, RA-26). Controls,
# each built into the RTL (-DCCV_CTL_HDR_*) and each of which must differ:
# RO_WRITE (a write to STATUS lands in CG_CTRL), NOERR (err never set),
# OWN_EARLY (an own word answered at once, without the block).
# The map's revision, which BLK_ID carries: the bench's model reads it here.
HDR_REV=$(python3 -c "import json; print(json.load(open('params/csr_map.json'))['revision'])")
hdrb() {  # hdrb <dir> <verilator -G/-D> <bench -D>
  rm -rf "$1"
  verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
    -Irtl/include -Irtl/generated $2 -GBLK_TYPE=7 -GINST=38 -CFLAGS "-std=c++17 -DHDR_REVISION=$HDR_REV $3" \
    --top-module ccv_common_csr_hdr --Mdir "$1" -o vl_hdr rtl/ccv_assert_pkg.sv \
    rtl/generated/ccv_params_pkg.sv rtl/generated/ccv_csr_pkg.sv \
    rtl/common/ccv_common_csr_hdr.sv "$R/test/vl/vl_csr_hdr_tb.cpp" >"$1.log" 2>&1
}
hdr_fail=""
hdr_out=""
for v in "base||" "own0|-GOWN=0|-DHDR_OWN=0" "cg0|-GCG_LIVE=0|-DHDR_CG_LIVE=0"; do
  IFS='|' read -r n g c <<<"$v"
  if ! hdrb "$B/vl-hdr-$n" "$g" "$c"; then hdr_fail="$hdr_fail $n(build: $B/vl-hdr-$n.log)"; continue; fi
  if ! o=$("$B/vl-hdr-$n/vl_hdr" 50000 2>&1); then
    hdr_fail="$hdr_fail $n: $(echo "$o" | tail -2 | tr '\n' ' ')"
  elif [ "$n" = base ]; then hdr_out=$(echo "$o" | tail -1 | sed 's/^agree //'); fi
done
if [ -n "$hdr_fail" ]; then
  bad "ccv_common_csr_hdr == its model" "$hdr_fail"
else
  missed=""
  # Each control as built (OWN 1), and RO_WRITE and NOERR again at OWN 0,
  # whose answer has its own form (DI-284, TI-934).
  for v in "RO_WRITE||" "NOERR||" "OWN_EARLY||" "RO_WRITE-own0|-GOWN=0|-DHDR_OWN=0" "NOERR-own0|-GOWN=0|-DHDR_OWN=0"; do
    IFS='|' read -r c g d <<<"$v"
    if ! hdrb "$B/vl-hdr-$c" "-DCCV_CTL_HDR_${c%-own0} $g" "$d"; then missed="$missed $c(build)"; continue; fi
    "$B/vl-hdr-$c/vl_hdr" 50000 >/dev/null 2>&1 && missed="$missed $c"
  done
  if [ -n "$missed" ]; then
    bad "ccv_common_csr_hdr == its model" "control(s) not caught:$missed"
  else
    say "ccv_common_csr_hdr == its model" "PASS ($hdr_out; OWN 0 and CG_LIVE 0 agree; RO_WRITE, NOERR, OWN_EARLY caught, RO_WRITE and NOERR at OWN 0)"
  fi
fi

# -- the way predictor's fold (sim/skel/wayfold.h; rtl/common/) ---------------
# MA-30, AR 405 and MA's response (MA tab rev 155): one fold of PA[47:16],
# MIU's TLB and DCU's fold table alike. The RTL at K = 4 and 5 (a last
# chunk zero-extended) and the C++ fold on random PAs and every one-hot tag
# agree (test/vl/vl_wayfold_tb.cpp). Controls: the C++ fold from PA bit 15
# (lo), K = 5's last chunk dropped (nozext), and the 64-set fold without PA[15:13] (nolow, MA-33 (3)).
rm -rf "$B/vl-wayfold"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
     -CFLAGS "-std=c++17 -I$R/sim/skel" --top-module vl_wayfold_top \
     --Mdir "$B/vl-wayfold" -o vl_wayfold rtl/common/ccv_common_wayfold.sv \
     test/vl/vl_wayfold_top.sv "$R/test/vl/vl_wayfold_tb.cpp" >"$B/vl-wayfold.log" 2>&1; then
  bad "way fold model == RTL" "the lockstep does not build ($B/vl-wayfold.log)"
elif ! out=$("$B/vl-wayfold/vl_wayfold" 100000 2>&1); then
  bad "way fold model == RTL" "$(echo "$out" | head -2 | tr '\n' ' ')"
else
  missed=""
  for c in lo nozext nolow; do
    VL_CONTROL=$c "$B/vl-wayfold/vl_wayfold" 20000 >/dev/null 2>&1 && missed="$missed $c"
  done
  if [ -n "$missed" ]; then
    bad "way fold model == RTL" "control(s) not caught:$missed"
  else
    say "way fold model == RTL (PA[47:16], K = 4, 5; 64 sets PA[15:13])" "PASS ($(echo "$out" | tail -1 | sed 's/^agree //'); lo, nozext, nolow caught)"
  fi
fi

# -- the common credit ends (rtl/common/ccv_common_cr_*; TI-537) --------------
# cr_src and cr_dst against channel.h's Sender and Receiver, cycle for cycle,
# in both FLOPPED modes (test/vl/vl_cr_tb.cpp): go, the count and the no-flop
# valid flop equal the Sender's in the REG form (a no_flop end as rcu_pca_mig's;
# its generated rtl/top/ports/ccv_rcu_cr.svh compiled in); a credit per release, owed a
# cycle when two meet, from logic and from the credit flop, equals the
# Receiver's CreditAt::Release; the pulse flop its CreditAt::Landing.
# Controls: the COMB and REG_LATE forms in REG's place (comb, late), a
# release withheld (lost), a credit from nowhere (phantom), the credit flop
# doubled (dbl), FLOPPED 1's lead not zeroed with valid clear (rawlead).
# Their depths and bounds are tools/check-formal.sh's.
rm -rf "$B/vl-cr"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wno-fatal -Wno-lint -Wno-style \
     -Irtl/include -Irtl/generated -Irtl/top/ports -CFLAGS "-std=c++17 -I$R/sim/skel" \
     --top-module vl_cr_top --Mdir "$B/vl-cr" -o vl_cr rtl/ccv_assert_pkg.sv \
     rtl/common/ccv_common_cr_nxt.sv rtl/common/ccv_common_cr_cnt.sv rtl/common/ccv_common_cr_go.sv \
     rtl/common/ccv_common_cr_src.sv \
     rtl/common/ccv_common_cr_dst.sv test/vl/vl_cr_top.sv "$R/test/vl/vl_cr_tb.cpp" \
     >"$B/vl-cr.log" 2>&1; then
  bad "credit ends == channel.h, cycle for cycle" "the lockstep does not build ($B/vl-cr.log)"
elif ! out=$("$B/vl-cr/vl_cr" 100000 2>&1); then
  bad "credit ends == channel.h, cycle for cycle" "$(echo "$out" | head -2 | tr '\n' ' ')"
else
  missed=""
  for c in comb late lost phantom dbl rawlead; do
    VL_CONTROL=$c "$B/vl-cr/vl_cr" 20000 >/dev/null 2>&1 && missed="$missed $c"
  done
  if [ -n "$missed" ]; then
    bad "credit ends == channel.h, cycle for cycle" "control(s) not caught:$missed"
  else
    say "credit ends == channel.h (FLOPPED 1 and 0)" "PASS ($(echo "$out" | tail -1 | sed 's/^agree //'); comb, late, lost, phantom, dbl, rawlead caught)"
  fi
fi
# The forms refused at elaboration (TI-595 v3, TI-598): COMB with SPEND_W > 1,
# and PULSE 1 with FLOPPED 1, REL_MAX > 0 or RET_MAX > 1, each must stop the
# build; the same modules at a legal form must not.
crerr=""
crelab() { verilator --lint-only -Irtl/include -Irtl/generated --top-module "$1" \
             rtl/ccv_assert_pkg.sv "rtl/common/$1.sv" "${@:2}" >/dev/null 2>&1; }
crelab ccv_common_cr_go '-GAVAIL="COMB"' -GSPEND_W=1 || crerr="$crerr COMB-legal"
crelab ccv_common_cr_go '-GAVAIL="COMB"' -GSPEND_W=2 && crerr="$crerr COMB-SPEND_W2"
crelab ccv_common_cr_go '-GAVAIL="FAST"' && crerr="$crerr AVAIL-unknown"
crelab ccv_common_cr_dst -GPULSE=1 -GFLOPPED=0 || crerr="$crerr PULSE-legal"
for p in "-GFLOPPED=1" "-GFLOPPED=0 -GREL_MAX=1" "-GFLOPPED=0 -GRET_MAX=2"; do
  crelab ccv_common_cr_dst -GPULSE=1 $p && crerr="$crerr PULSE($p)"
done
[ -z "$crerr" ] && say "  ...refused forms stop elaboration" "PASS (COMB at SPEND_W 2, PULSE with FLOPPED, REL_MAX, RET_MAX)" ||
  bad "credit ends: refused forms" "elaborated or refused wrongly:$crerr"

# Keys are matched WHOLE -- preceded by a space or the line start. A bare
# `violations=` also matches inside `class_violations=`, which comes first on
# the line, so a run with 186 checker violations read as 0: this gate would
# have failed OPEN. (The same trap caught `slots=` inside `idle_slots=`.)
field() {
  grep -oE "(^| )$2=[0-9a-z]+" "$1" | head -1 | sed 's/.*=//'
}

# -- every expected count, re-derived INDEPENDENTLY of tools/gen-skel.py ---
# The slot count is the one number a clean run does not validate: a wrong
# rate on a times-32 channel inflates it and every slot that exists is still
# checked. So it is recomputed here from the schema by separate code, and the
# binary, the generated bank and the derivation document must all agree.
eval "$(python3 tools/skel-expect.py)"
bank_cc=$(grep -c "^  ccv_common_chk_credit #" rtl/generated/ccv_common_chk_bank.sv)
bank_ac=$(grep -c "^  ccv_common_chk_atomic #" rtl/generated/ccv_common_chk_bank.sv)
bank_lc=$(grep -c "^  ccv_common_chk_lockstep #" rtl/generated/ccv_common_chk_bank.sv)
bank_bc=$(grep -c "^  ccv_common_chk_binding #" rtl/generated/ccv_common_chk_bank.sv)
bank_oc=$(grep -c "^  ccv_common_chk_outstanding #" rtl/generated/ccv_common_chk_bank.sv)
bank_nc=$(grep -c "^  ccv_common_chk_notice #" rtl/generated/ccv_common_chk_bank.sv)
bank_fx=$(grep -c "^  ccv_common_chk_credit #.*FIXED_LAT(1)" rtl/generated/ccv_common_chk_bank.sv)
bank_ns=$(grep -c "^  ccv_common_chk_credit #.*NO_STALL(1)" rtl/generated/ccv_common_chk_bank.sv)
bank_lv=$(grep -c "^  ccv_common_chk_credit #.*LEVEL(1)" rtl/generated/ccv_common_chk_bank.sv)
doc_n=$(grep -oE "\*\*[0-9]+ slots\*\*" docs/skeleton-slots.md | grep -oE "[0-9]+")
"$SKEL" --cycles 4 >"$B/skel_count.log" 2>&1
bin_n=$(field "$B/skel_count.log" slots)
if [ "$bank_cc" = "$X_SLOTS" ] && [ "$bin_n" = "$X_SLOTS" ] &&
   [ "$doc_n" = "$X_SLOTS" ] && [ "$bank_ac" = "$X_MULTI" ] &&
   [ "$bank_lc" = "$X_LOCKSTEP" ] && [ "$bank_bc" = "$X_BINDING" ] &&
   [ "$bank_oc" = "$X_OUTSTANDING" ] && [ "$bank_fx" = "$X_FIXED" ] &&
   [ "$bank_ns" = "$X_NOSTALL" ] && [ "$bank_lv" = "$X_LEVEL" ] &&
   [ "$bank_nc" = "$X_NOTICE" ] &&
   [ "$(field "$B/skel_count.log" chan_insts)" = "$X_INSTS" ] &&
   [ "$(field "$B/skel_count.log" chan_types)" = "$X_TYPES" ]; then
  say "slots re-derived: $X_TYPES types, $X_INSTS instances" \
      "PASS ($X_SLOTS slots, $X_MULTI groups)"
else
  bad "slot count re-derived from the schema" \
      "schema $X_SLOTS, binary $bin_n, bank $bank_cc, doc $doc_n; groups $bank_ac/$X_MULTI; lockstep $bank_lc/$X_LOCKSTEP; binding $bank_bc/$X_BINDING; outstanding $bank_oc/$X_OUTSTANDING; notice $bank_nc/$X_NOTICE; fixed latency $bank_fx/$X_FIXED; no stall $bank_ns/$X_NOSTALL; level $bank_lv/$X_LEVEL"
fi

# -- the trace sideband is invisible to synthesis --------------------------
# Instruction identity is trace-only: it must not exist without CCV_TRACE.
# Asked of Yosys itself, both ways round, so the check can see the port when
# it IS there.
ports() {   # $1 = a define (CCV_TRACE) or none
  yosys -p "$(python3 tools/ccv_slang.py --top ccv_common_chk_credit ${1:+-D $1} \
              rtl/ccv_assert_pkg.sv rtl/if/ccv_common_chk_credit.sv); \
            prep -top ccv_common_chk_credit; select -list i:*" 2>/dev/null \
    | grep -oE "ccv_common_chk_credit/[a-z_]+" | sed 's|.*/||' | sort | tr '\n' ' '
}
if command -v yosys >/dev/null 2>&1; then
  plain=$(ports ""); traced=$(ports CCV_TRACE)
  if ! grep -qw ch_tid <<<"$plain" && grep -qw ch_tid <<<"$traced"; then
    say "trace id absent from synthesis, present in trace" "PASS"
  else
    bad "trace id gated by CCV_TRACE" "without: {$plain} with: {$traced}"
  fi
fi

# -- the payload layout agrees across the two languages ------------------
if out=$("$B/probe/layout-probe" 2>&1); then
  say "C++ field offsets == SV packed structs" \
      "PASS ($(grep -o 'rounds=[0-9]*' <<<"$out"))"
else
  bad "C++ field offsets == SV packed structs" "$(echo "$out" | head -2)"
fi
if out=$("$B/probe/layout-probe" --mutate 2>&1); then
  n=$(grep -o 'caught=[0-9]*' <<<"$out" | cut -d= -f2)
  say "  ...a 1-bit offset shift is caught on every field" "PASS ($n fields)"
else
  bad "layout probe catches a shifted offset" "$(echo "$out" | head -1)"
fi

# -- clean runs: three seeds ----------------------------------------------
for seed in 1 2 3; do
  log="$B/skel_seed$seed.log"
  "$SKEL" --cycles 2000 --seed $seed --trace "$B/skel_seed$seed.ccvtrace" \
    >"$log" 2>&1
  rc=$?
  why=""
  [ $rc -eq 0 ] || why="exit $rc"
  [ "$(field "$log" violations)" = "0" ] || why="$why; $(field "$log" violations) checker violations"
  [ "$(field "$log" mismatches)" = "0" ] || why="$why; payload mismatches"
  [ "$(field "$log" overflows)" = "0" ]  || why="$why; receive overflow"
  [ "$(field "$log" credit_leaks)" = "0" ] || why="$why; $(field "$log" credit_leaks) credit(s) lost"
  [ "$(field "$log" cor_late)" = "0" ] || why="$why; credit on receipt: $(field "$log" cor_late) landed message-cycle(s) not taken"
  [ "$(field "$log" credits_home)" = "$X_SLOTS" ] || why="$why; credits home on $(field "$log" credits_home) of $X_SLOTS slots"
  [ "$(field "$log" idle_slots)" = "0" ] || why="$why; $(field "$log" idle_slots) idle slot(s)"
  [ "$(field "$log" sent)" = "$(field "$log" received)" ] || why="$why; sent != received"
  [ "$(field "$log" tid_mismatches)" = "0" ]   || why="$why; trace ids wrong"
  [ "$(field "$log" class_violations)" = "0" ] || why="$why; id class not in channel's set"
  [ "$(field "$log" match)" = "yes" ]    || why="$why; EV_CH_XFER payloads/ids != launched"
  [ "$(field "$log" channels_seen)" = "$X_TYPES" ] || why="$why; not all $X_TYPES channels traced"
  if [ -n "$why" ]; then
    bad "seed $seed: clean run" "${why#; }"
  else
    say "seed $seed: $(field "$log" sent) msgs, 0 violations" "PASS"
  fi
done
say "  (every slot used; sent == received; every credit home; XFER == launched, ids too)" ""

# -- atomic acceptance: clean when honoured, loud when broken --------------
log="$B/skel_force_atomic.log"
"$SKEL" --cycles 2000 --seed 1 --force-atomic --trace "$B/skel_fa.ccvtrace" \
  >"$log" 2>&1
if [ "$(field "$log" violations)" = "0" ] && [ "$(field "$log" mismatches)" = "0" ] &&
   [ "$(field "$log" idle_slots)" = "0" ] && [ "$(field "$log" match)" = "yes" ] &&
   [ "$(field "$log" credit_leaks)" = "0" ] && [ "$(field "$log" credits_home)" = "$X_SLOTS" ]; then
  say "--force-atomic: every group moves whole, clean" "PASS ($X_MULTI groups)"
else
  bad "--force-atomic clean run" "$(grep '^SKEL' "$log")"
fi

# -- negative controls: every checker instance, by name -------------------
slots=$X_SLOTS
# stall-all also breaks fixed latency's no-stall rule, on those slots only,
# and the no_stall promise (WA-40) on its slots; fixed-all must reach every
# fixed-latency slot and break nothing else. The properties sort by name.
stall_props=stall_honoured
[ "$X_FIXED" != 0 ] && stall_props=fixed_latency_no_stall+$stall_props
[ "$X_NOSTALL" != 0 ] && stall_props=$(echo "$stall_props+no_stall" | tr '+' '\n' | sort | tr '\n' '+' | sed 's/+$//')
# A level slot (TI-962 (b)) breaks its own no-credit and no-stall rules too.
phantom_props=no_phantom_credit
[ "$X_LEVEL" != 0 ] && phantom_props=level_no_credit+no_phantom_credit &&
  stall_props=$(echo "$stall_props+level_no_stall" | tr '+' '\n' | sort | tr '\n' '+' | sed 's/+$//')
for mode in phantom-all:$phantom_props stall-all:$stall_props \
            atomic-all:atomic_credit+atomic_valid \
            lockstep-all:lockstep_credit+lockstep_valid \
            fixed-all:fixed_latency_prompt; do
  m=${mode%%:*}; prop=${mode#*:}
  log="$B/skel_$m.log"
  "$SKEL" --cycles 40 --break "$m" >"$log" 2>&1
  # An instance is the hierarchy up to the checker: drop the property name
  # and, for mode-resolved contracts, the generate block that holds it.
  inst=$(grep -o "Assertion failed in [^:]*" "$log" \
         | sed 's/Assertion failed in //; s/\.[a-z_]*$//; s/\.g_[a-z_]*$//' \
         | sort -u | wc -l)
  props=$(grep -o "CCV [a-z_]* failed" "$log" | awk '{print $2}' | sort -u \
          | tr '\n' '+' | sed 's/+$//')
  want_n=$slots; [ "$m" = "atomic-all" ] && want_n=$X_MULTI
  [ "$m" = "lockstep-all" ] && want_n=$X_LOCKSTEP
  [ "$m" = "fixed-all" ] && want_n=$X_FIXED
  if [ "$inst" = "$want_n" ] && [ "$props" = "$prop" ]; then
    say "--break $m: all $want_n checkers fire" "PASS"
  else
    bad "--break $m" "$inst of $want_n instances fired {$props}, want {$prop}"
  fi
done

# -- credit conservation, as the SV checker sees it ------------------------
# The S0 exerciser leaked credits for months with every run clean: a keyed
# receiver taking one slot twice in a cycle returns ONE credit for two
# messages, and the orphan outlives the run. --break double-pop brings that
# receiver back. The C++ count must see it, and so must the checker bank on
# its own: quiesced_at_end, at the end of a drained run (+ccv_eot_quiesce).
log="$B/skel_double_pop.log"
"$SKEL" --cycles 2000 --break double-pop >"$log" 2>&1
if [ "$(field "$log" credit_leaks)" != "0" ] && grep -q "CCV quiesced_at_end failed" "$log"; then
  say "--break double-pop: leak counted, bank fires" "PASS ($(field "$log" credit_leaks) leaks; quiesced_at_end)"
else
  bad "--break double-pop" "credit_leaks=$(field "$log" credit_leaks); quiesced_at_end $(grep -c 'quiesced_at_end failed' "$log") times"
fi

# -- ordered channels: consuming out of order must be caught --------------
log="$B/skel_misorder.log"
"$SKEL" --cycles 400 --break misorder >"$log" 2>&1
hit=$(grep -o "MISMATCH [a-z_]*" "$log" | awk '{print $2}' | sort -u | tr '\n' ' ' | sed 's/ $//')
if [ "$(field "$log" mismatches)" != "0" ] && [ "$hit" = "$X_ORDERED" ]; then
  say "--break misorder: caught on the ordered channel" "PASS ($hit)"
else
  bad "--break misorder" "mismatches on {$hit}, want {$X_ORDERED}"
fi

# -- binding under lockstep: the same instruction in slot k on every lane ---
# Lane 7 carries slot k+1's instruction in slot k, or on a one-slot channel
# (the sectioned lane channels) its stream's next one: valids and credits
# still match, so only the trace id can see it -- and only lockstep_id may fire.
log="$B/skel_misbind.log"
"$SKEL" --cycles 400 --break misbind >"$log" 2>&1
props=$(grep -o "CCV [a-z_]* failed" "$log" | awk '{print $2}' | sort -u | tr '\n' '+' | sed 's/+$//')
inst=$(grep -o "Assertion failed in [^:]*" "$log" \
       | sed 's/Assertion failed in //; s/\.[a-z_]*$//; s/\.g_[a-z_]*$//' | sort -u | wc -l)
if [ "$props" = "lockstep_id" ] && [ "$inst" = "$X_LOCKSTEP" ]; then
  say "--break misbind: lane takes another instr" "PASS ($inst lockstep checkers)"
else
  bad "--break misbind" "$inst of $X_LOCKSTEP fired {$props}, want {lockstep_id}"
fi

# -- binding key: a message naming another group -------------------------
# Every fet->dec message names the NEXT tier-1 stream: valids, credits and
# ordering are all legal, so only the binding checker can see it -- and only
# binding_key may fire, on every keyed channel instance.
log="$B/skel_misgroup.log"
"$SKEL" --cycles 400 --break misgroup >"$log" 2>&1
props=$(grep -o "CCV [a-z_]* failed" "$log" | awk '{print $2}' | sort -u | tr '\n' '+' | sed 's/+$//')
inst=$(grep -o "Assertion failed in [^:]*" "$log" \
       | sed 's/Assertion failed in //; s/\.[a-z_]*$//' | sort -u | wc -l)
if [ "$props" = "binding_key" ] && [ "$inst" = "$X_BINDING" ]; then
  say "--break misgroup: slot carries another stream" "PASS ($inst binding checker)"
else
  bad "--break misgroup" "$inst of $X_BINDING fired {$props}, want {binding_key}"
fi

# -- id classes: a class a channel may not carry is caught on every one ----
log="$B/skel_wrongclass.log"
"$SKEL" --cycles 400 --break wrong-class >"$log" 2>&1
n=$(field "$log" class_violation_channels)
if [ "$n" = "$X_TYPES" ]; then
  say "--break wrong-class: every channel's set enforced" "PASS ($n channels)"
else
  bad "--break wrong-class" "$n of $X_TYPES channels reported"
fi

# -- the trace loads as Perfetto JSON, one track per channel -------------
if python3 tools/trace2perfetto.py "$B/skel_seed1.ccvtrace" \
     -o "$B/skel.json" >/dev/null 2>&1 &&
   tracks=$(python3 - "$B/skel.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))["traceEvents"]
print(len({(e["pid"], e["tid"]) for e in d if e.get("ph") == "i"}))
PY
   ) && [ "$tracks" = "$X_TYPES" ]; then
  say "trace -> Perfetto JSON, one track per channel" "PASS ($tracks)"
else
  bad "trace -> Perfetto JSON" "${tracks:-conversion failed} track(s)"
fi

# -- per-block port dumps (RA-34): one instance of every block type ---------
# Named and sized as rtl/top/ports names them (tools/check-port-dump.py,
# a separate rule from gen-top's), each slot balanced in a drained run; the
# checker's selftest refuses a dropped, renamed, resized or extra port and a
# credit short, and ccv-skel refuses an instance that does not exist.
pd="$B/portdump"; rm -rf "$pd"; mkdir -p "$pd"
insts=$(python3 - <<'PY'
import re
t = open("sim/generated/ccv_skel_wiring.h").read().split("kBlkInsts[] =")[1].split("};")[0]
seen, out = {}, []
for ty, ix in re.findall(r"Blk::(\w+), (\d+)", t):
    seen.setdefault(ty, []).append(ix)
for ty, ixs in seen.items():
    out.append(ty.lower() if len(ixs) == 1 else "%s_%02d" % (ty.lower(), int(ixs[-1])))
print(" ".join(out))
PY
)
pok=1
for i in $insts; do
  "$SKEL" --cycles 80 --port-dump "$i=$pd/$i.vcd" >"$pd/$i.log" 2>&1 || { pok=0; pmiss="$i: ccv-skel rc=$?"; }
done
if [ $pok = 1 ] && python3 tools/check-port-dump.py "$pd"/*.vcd >"$pd/check.log" 2>&1 &&
   python3 tools/check-port-dump.py --selftest "$pd/rcu.vcd" >"$pd/selftest.log" 2>&1 &&
   ! "$SKEL" --cycles 10 --port-dump "no_such=$pd/x.vcd" >/dev/null 2>&1; then
  say "port dumps == rtl/top/ports, every block" "PASS ($(echo $insts | wc -w) types; controls refused)"
else
  bad "port dumps == rtl/top/ports" "${pmiss:-$(grep -m2 -E 'FAIL|^  ' "$pd/check.log" "$pd/selftest.log" | tr '\n' ' ')}"
fi

exit $fail
