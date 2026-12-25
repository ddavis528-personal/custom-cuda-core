#!/usr/bin/env bash
# OOE RTL in lockstep with the model, each harness's negative controls
# caught:
# - ooe_pick against ooe::pickResources (test/ooe/pick_tb.cpp), at both
#   RS classes' sizes: the lane-and-RCU class (CCV_P_RS_RCU entries, S0-S3
#   and R) and the MIU class (CCV_P_RS_MIU entries, P0-P3);
# - ooe_ready against the live model through its random unit tests
#   (test/ooe/ready_tb.cpp);
# - ccv_common_csa against arithmetic (test/common/csa_tb.cpp);
# - ooe_freelist against the model's own free lists, live, for the GPR rows,
#   the GPR rows with their sections and home candidates (OI-81, OI-82),
#   and the predicates, in its buffered form (test/ooe/freelist_tb.cpp);
# - ooe_age against the model's RS ages, live, for both RS classes
# - ooe_cmcap (C9's capture of ccv_miu_ooe_cmpl for the ROB) against the model's completions, live
#   (test/ooe/age_tb.cpp);
# - ooe_decq against the model's decode queue, live (test/ooe/decq_tb.cpp);
# - ooe_go, rename's go, against the model's go log, live (test/ooe/go_tb.cpp);
# - ooe_wake against the model's wake lines and L1 miss cancels, live
#   (test/ooe/wake_tb.cpp);
# - ooe_confirm against the model's cancel hops and confirmations, live
#   (test/ooe/confirm_tb.cpp);
# - ooe_rs against the model's RS allocations, frees and dependency cells,
#   live (test/ooe/rs_tb.cpp);
# - ooe_select against the model's sectioned select, live
#   (test/ooe/select_tb.cpp);
# - ooe_rs, ooe_wake and ooe_sched assembled (ooe_sched: ooe_ready, its
#   ready and request registers, ooe_select and its grant register)
#   against the model's registers and grants, live, under its composed
#   timing (test/ooe/trio_tb.cpp, test/ooe/ooe_trio.sv);
# - ooe_rendep (with ooe_prodmap) against the model's renames and
#   dependency cells, live (test/ooe/rendep_tb.cpp);
# - ooe_prodmap, ooe_rendep and ooe_rs assembled, against the model's RS
#   rows, with the surviving-bit assertion (test/ooe/rnrs_tb.cpp);
# - ooe_rencred against the model's rename credits, live (test/ooe/rencred_tb.cpp);
# - ooe_rat against the model's alias tables and checkpoints, live, through
#   its directed and random unit tests (test/ooe/rat_tb.cpp);
# - Rename 1 (ooe_headrd, ooe_ren1, its register, ooe_ren1n) against the
#   model's renames, live (test/ooe/ren1_tb.cpp);
# - ooe_rename (the go, Rename 1 and 2, the free lists) beside ooe_rat
#   against the model's takes, renames, names and RS rows, live
#   (test/ooe/rename_tb.cpp).
# Usage: test/ooe/run-rtl.sh [vectors] [seeds]
set -uo pipefail
cd "$(dirname "$0")/../.."
vectors="${1:-200000}"
seeds="${2:-25}"
n_rcu=$(sed -n 's/.*localparam int CCV_P_RS_RCU = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
n_miu=$(sed -n 's/.*localparam int CCV_P_RS_MIU = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
secs=$(sed -n 's/.*localparam int CCV_SECTIONS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
pipes=$(sed -n 's/.*localparam int CCV_MIU_PIPES = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
# The RCU class with the section fallback ooe_select gives it (FB 1, OA's
# response IS-9), and with the aligned-half pick too (FB 2, measured but
# over the stage), so both stay held to the model; the MIU pipes take none.
for cfg in "rcu $n_rcu $((secs + 1)) 1" "rcuh $n_rcu $((secs + 1)) 2" "miu $n_miu $pipes 0"; do
  set -- $cfg
  name=$1 n=$2 r=$3 fb=$4
  dir=build/ooe-rtl/pick_$name
  mkdir -p "$dir"
  if ! verilator --cc --exe --build -j 0 -O2 -Wall -Wno-UNUSEDSIGNAL \
        -GN="$n" -GR="$r" -GFB="$fb" --top-module ooe_pick --Mdir "$dir" -o pick_tb \
        -CFLAGS "-std=c++17 -O2 -DPICK_N=$n -DPICK_R=$r -DPICK_FB=$fb -I$PWD/sim/generated -I$PWD/sim/ooe" \
        "$PWD/rtl/ooe/ooe_pick.sv" "$PWD/test/ooe/pick_tb.cpp" "$PWD/sim/ooe/ooe_core.cpp" \
        >"$dir/build.log" 2>&1; then
    say "pick $name: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; fail=1; continue
  fi
  if out=$("$dir/pick_tb" "$vectors" 1 2>&1); then
    say "pick $name ($n entries, $r resources) == model" "PASS ($(echo "$out" | tail -1 | sed 's/.*vectors=//'))"
  else
    say "pick $name == model" "FAIL"; echo "$out" | tail -8; fail=1
  fi
  ctls="youngest-wins any-wins no-mask"
  [ "$fb" -ge 1 ] && ctls="$ctls no-fallback"
  [ "$fb" -ge 2 ] && ctls="$ctls no-half"
  for c in $ctls; do
    if PICK_CONTROL=$c "$dir/pick_tb" 20000 2 >/dev/null 2>&1; then
      say "  control $c ($name)" "MISSED"; fail=1
    else
      say "  control $c ($name)" "caught"
    fi
  done
done

# ooe_ready, driven from the core after every cycle of the unit tests.
n=$((n_rcu + n_miu))
dir=build/ooe-rtl/ready
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 -Wall -Wno-UNUSEDSIGNAL \
      -GN="$n" --top-module ooe_ready --Mdir "$dir" -o ready_tb \
      -CFLAGS "-std=c++17 -O2 -DREADY_N=$n -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ooe/ooe_ready.sv" "$PWD/test/ooe/ready_tb.cpp" "$PWD/sim/ooe/ooe_core.cpp" \
      "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "ready: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/ready_tb" "$seeds" 2>&1); then
  say "ready ($n entries) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "ready == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in code-shift no-late; do
  if READY_CONTROL=$c "$dir/ready_tb" 3 >/dev/null 2>&1; then
    say "  control $c (ready)" "MISSED"; fail=1
  else
    say "  control $c (ready)" "caught"
  fi
done

# ccv_common_csa (rtl/common/; test/common/csa_tb.cpp), the carry-save
# adder OOE's counters use, against arithmetic at the sizes they and the
# free lists use and the corners: one operand, two, a single level, 16
# groups and 18.
for nw in 1,8 2,8 3,5 4,9 5,9 6,8 16,8 18,9; do
  cn=${nw%,*} cw=${nw#*,}
  dir=build/ooe-rtl/csa_${cn}_$cw
  mkdir -p "$dir"
  if ! verilator --cc --exe --build -j 0 -O2 -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -GN="$cn" -GW="$cw" \
        --top-module ccv_common_csa --Mdir "$dir" -o csa_tb -CFLAGS "-std=c++17 -O2 -DCSA_N=$cn -DCSA_W=$cw" \
        "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/test/common/csa_tb.cpp" >"$dir/build.log" 2>&1; then
    say "csa $cn x $cw: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; fail=1; continue
  fi
  if out=$("$dir/csa_tb" 2>&1); then
    say "csa ($cn operands of $cw bits) == arithmetic" "PASS ($(echo "$out" | tail -1 | sed 's/.*tests=//'))"
  else
    say "csa $cn x $cw == arithmetic" "FAIL"; echo "$out" | tail -4; fail=1
  fi
  if CSA_CONTROL=drop-op "$dir/csa_tb" 1000 >/dev/null 2>&1; then
    say "  control drop-op (csa $cn x $cw)" "MISSED"; fail=1
  else
    say "  control drop-op (csa $cn x $cw)" "caught"
  fi
done

# ooe_freelist, driven from the model's own free lists after every cycle:
# the GPR rows, the GPR rows with their sections, and the predicates.
phys=$(sed -n 's/.*localparam int CCV_P_PHYS_REGS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
preds=$(sed -n 's/.*localparam int CCV_P_PRED_REGS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
width=$(sed -n 's/.*localparam int CCV_ISSUE_WIDTH = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
# The candidate buffer and refill banks: the model's defaults (OA's response
# OI-38), read from its Config so the two cannot drift.
fl_buf=$(sed -n 's/.*unsigned fl_buf = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
fl_banks=$(sed -n 's/.*unsigned fl_banks = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
fl_slots=$(sed -n 's/.*localparam int CCV_TIER1_WARPS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
# gsec: the GPR rows with their sections and candidates (NS 4, OI-81/82), a
# section per position (CCV_W_PHYS_POS bits).
ns=$((1 << $(sed -n 's/.*localparam int CCV_W_PHYS_POS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)))
for cfg in "gpr 0 $phys 0" "gsec 0 $phys $ns" "pred 1 $preds 0"; do
  set -- $cfg
  name=$1 pool=$2 n=$3 sec=$4
  dir=build/ooe-rtl/freelist_$name
  mkdir -p "$dir"
  if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
        --trace -DCCV_CHECK -GN="$n" -GA="$width" -GB="$fl_buf" -GK="$fl_banks" -GS="$fl_slots" -GFS="$fl_slots" -GNS="$sec" --top-module ooe_freelist --Mdir "$dir" -o freelist_tb \
        -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
        -CFLAGS "-std=c++17 -O2 -DFL_N=$n -DFL_A=$width -DFL_B=$fl_buf -DFL_K=$fl_banks -DFL_S=$fl_slots -DFL_FS=$fl_slots -DFL_POOL=$pool -DFL_NS=$sec -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
        "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" "$PWD/test/ooe/freelist_tb.cpp" \
        "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
    say "freelist $name: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; fail=1; continue
  fi
  if out=$("$dir/freelist_tb" "$seeds" 2>&1); then
    say "freelist $name ($n entries, $width ports) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
  else
    say "freelist $name == model, live" "FAIL"; echo "$out" | tail -8; fail=1
  fi
  ctl="drop-free extra-alloc no-lead wrong-owner one-step"
  [ "$sec" != 0 ] && ctl="drop-sec-free sa-early sa-late rt-late sal-late rtl-late no-lead one-step"
  for c in $ctl; do
    if FL_CONTROL=$c "$dir/freelist_tb" 3 >/dev/null 2>&1; then
      say "  control $c (freelist $name)" "MISSED"; fail=1
    else
      say "  control $c (freelist $name)" "caught"
    fi
  done
done

# OA 564: a pool the banks do not divide is padded, its top entries held
# (HOLD); the require refuses it unpadded. PHYS 255 at K 4 is the control.
for g in "pad 256 1 0" "pad-sec 256 1 $ns"; do
  set -- $g
  if verilator --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -GN="$2" -GK="$fl_banks" -GHOLD="$3" -GNS="$4" \
       --top-module ooe_freelist -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
       "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" >/dev/null 2>&1; then
    say "freelist $1: N $2 at K $fl_banks, top $3 held, elaborates" "PASS"
  else
    say "freelist $1: N $2 at K $fl_banks, top $3 held, elaborates" "FAIL"; fail=1
  fi
done
if verilator --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -GN=255 -GK=4 --top-module ooe_freelist \
     -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
     "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" >/dev/null 2>&1; then
  say "  control unpadded (freelist N 255, K 4)" "MISSED"; fail=1
else
  say "  control unpadded (freelist N 255, K 4)" "caught"
fi

# ooe_age, driven from the model's RS allocations before every cycle: each
# RS class, at the RS index of its first entry (OFF) as ccv_ooe places it.
for cfg in "rcu 0 $n_rcu 0" "miu 1 $n_miu $n_rcu"; do
  set -- $cfg
  name=$1 cls=$2 n=$3 off=$4
  wi=$(python3 -c "import math; print(math.ceil(math.log2($n_rcu + $n_miu)))")   # ooe_rs's entry index
  dir=build/ooe-rtl/age_$name
  mkdir -p "$dir"
  if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
        --trace -GN="$n" -GA="$width" -GOFF="$off" -GWI="$wi" --top-module ooe_age --Mdir "$dir" -o age_tb \
        -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
        -CFLAGS "-std=c++17 -O2 -DAGE_N=$n -DAGE_A=$width -DAGE_CLS=$cls -DAGE_OFF=$off -DAGE_WI=$wi -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
        "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_age.sv" "$PWD/test/ooe/age_tb.cpp" \
        "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
    say "age $name: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; fail=1; continue
  fi
  if out=$("$dir/age_tb" "$seeds" 2>&1); then
    say "age $name ($n entries, $width ports) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
  else
    say "age $name == model, live" "FAIL"; echo "$out" | tail -8; fail=1
  fi
  for c in no-valid port-reverse no-lead; do
    if AGE_CONTROL=$c "$dir/age_tb" 3 >/dev/null 2>&1; then
      say "  control $c (age $name)" "MISSED"; fail=1
    else
      say "  control $c (age $name)" "caught"
    fi
  done
done

# ooe_cmcap (C9: OA rev 372), driven with the model's completions as the ROB
# takes them: each output its input a cycle later.
nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
cm_slots=$(sed -n 's/.*localparam int CCV_TIER1_WARPS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
cm_pw=$(sed -n 's/.*kWRobTag = \([0-9]*\);.*/\1/p' sim/generated/ccv_params.h)
dir=build/ooe-rtl/cmcap
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GNC="$nc" -GPW="$cm_pw" -GR="$cm_slots" --top-module ooe_cmcap --Mdir "$dir" -o cmcap_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DCM_NC=$nc -DCM_PW=$cm_pw -DCM_R=$cm_slots -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_cmcap.sv" "$PWD/test/ooe/cmcap_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "cmcap: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; fail=1
else
  if out=$("$dir/cmcap_tb" "$seeds" 2>&1); then
    say "cmcap ($nc lanes, $cm_slots slices) == model, a cycle late" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
  else
    say "cmcap == model, a cycle late" "FAIL"; echo "$out" | tail -8; fail=1
  fi
  for c in no-lead late-pay no-fault-lead; do
    if CMCAP_CONTROL=$c "$dir/cmcap_tb" 3 >/dev/null 2>&1; then
      say "  control $c (cmcap)" "MISSED"; fail=1
    else
      say "  control $c (cmcap)" "caught"
    fi
  done
fi

# ooe_decq, driven from the model's decode queue before every cycle. A
# control may be caught by the RTL's own assertion before the comparison:
# either fails the run.
slots=$(sed -n 's/.*localparam int CCV_TIER1_WARPS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
decq=$(sed -n 's/.*localparam int CCV_P_DECQ = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
decq_warp=$(sed -n 's/.*localparam int CCV_P_DECQ_WARP_MAX = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
uops=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_dec_ooe_uop'))")
dir=build/ooe-rtl/decq
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GS="$slots" -GQ="$decq" -GD="$decq_warp" -GE="$uops" -GR="$width" -GP=220 -GPA=9 -GPX=17 -GPF=131 -GPK=16 -GFXB=117 -GSRB=120 --top-module ooe_decq_tb \
      --Mdir "$dir" -o decq_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DDQ_S=$slots -DDQ_Q=$decq -DDQ_D=$decq_warp -DDQ_E=$uops -DDQ_R=$width -DDQ_P=220 -DDQ_PA=9 -DDQ_PX=17 -DDQ_PF=131 -DDQ_PK=16 -DDQ_FXB=117 -DDQ_SRB=120 -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_decq.sv" "$PWD/rtl/ooe/ooe_decq_pay.sv" "$PWD/test/ooe/ooe_decq_tb.sv" \
      "$PWD/test/ooe/decq_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "decq: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/decq_tb" "$seeds" 2>&1); then
  say "decq ($decq entries, $slots slots, $uops in, $width out) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "decq == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in drop-flush enq-swap no-enq-lead no-take-enable no-free-lag keep-across-flush stale-credit-apart pc-high k-skew fill-late hw-late fx-raw; do
  if DECQ_CONTROL=$c "$dir/decq_tb" 3 >/dev/null 2>&1; then
    say "  control $c (decq)" "MISSED"; fail=1
  else
    say "  control $c (decq)" "caught"
  fi
done

# ooe_decrx (OA 428) and its arrival compare, ooe_decrx_keep, driven from
# the model's arrival log (Core::rxLog) before every cycle.
epbits=$(sed -n 's/.*localparam int CCV_P_W_FETCH_EPOCH = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
dir=build/ooe-rtl/decrx
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GS="$slots" -GE="$uops" -GNW=32 -GEP="$epbits" --top-module ooe_decrx_tb \
      --Mdir "$dir" -o decrx_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DRX_S=$slots -DRX_E=$uops -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_decrx.sv" "$PWD/rtl/ooe/ooe_decrx_keep.sv" \
      "$PWD/test/ooe/ooe_decrx_tb.sv" "$PWD/test/ooe/decrx_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "decrx: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/decrx_tb" "$seeds" 2>&1); then
  say "decrx ($slots slots, $uops in, $epbits-bit epochs) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "decrx == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in adv-late late-lead no-adv-bypass no-double no-double-adv keep-stale no-ev-lead no-rel no-walk; do
  if DECRX_CONTROL=$c "$dir/decrx_tb" 3 >/dev/null 2>&1; then
    say "  control $c (decrx)" "MISSED"; fail=1
  else
    say "  control $c (decrx)" "caught"
  fi
done
# row-early: an arrival read a cycle before its warp's allocation writes the
# row (OA 509 (3c), u_keep's tables): keep_row_settled (sv, sw) and
# keep_ep_settled (se, sn, s2, wq, wep; OA 515 (1)) must each fire, by name.
# Past the first failure (a sim stops at its first), so each is seen.
re_out=$(DECRX_CONTROL=row-early "$dir/decrx_tb" 3 +verilator+error+limit+1000000 2>&1)
for a in keep_row_settled keep_ep_settled; do
  if grep -q "CCV $a failed" <<<"$re_out"; then
    say "  control row-early (decrx, $a assertion)" "caught"
  else
    say "  control row-early (decrx, $a assertion)" "MISSED"; fail=1
  fi
done
# no-rel-bypass (OA 623): u_keep built without its release bypass (RB=0);
# the bench's arrival meeting a release is kept, and keep_no_stale must
# name it.
if verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GS="$slots" -GE="$uops" -GNW=32 -GEP="$epbits" -GRB=0 --top-module ooe_decrx_tb \
      --Mdir "$dir-norb" -o decrx_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DRX_S=$slots -DRX_E=$uops -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_decrx.sv" "$PWD/rtl/ooe/ooe_decrx_keep.sv" \
      "$PWD/test/ooe/ooe_decrx_tb.sv" "$PWD/test/ooe/decrx_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir-norb.log" 2>&1 &&
   grep -q "CCV keep_no_stale failed" <<<"$("$dir-norb/decrx_tb" 3 2>&1)"; then
  say "  control no-rel-bypass (decrx, keep_no_stale assertion)" "caught"
else
  say "  control no-rel-bypass (decrx, keep_no_stale assertion)" "MISSED"; fail=1
fi

# ooe_slot (OA 435 (1)): the tier-1 slots' residency, demotion and kill,
# driven from the model's control-step log (Core::slotLog) every cycle. Its
# allocation ports are per slot, as the model's launches are (ooe_decrx's
# too); demotes come one a cycle, ccv_rau_ooe_demote's rate.
dir=build/ooe-rtl/slot
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GS="$slots" -GA="$slots" -GD=1 --top-module ooe_slot_tb \
      --Mdir "$dir" -o slot_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/test/ooe -DSL_S=$slots -DSL_A=$slots -DSL_D=1 -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_slot.sv" "$PWD/test/ooe/ooe_slot_tb.sv" "$PWD/test/ooe/slot_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "slot: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/slot_tb" "$seeds" 2>&1); then
  say "slot ($slots slots) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "slot == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-ath no-xr no-held lnd-early no-kill-lead no-ev-lead no-free rsa-no-clear-restore held-walk-drop \
         ret-late xr-late mig-late; do
  if SLOT_CONTROL=$c "$dir/slot_tb" 3 >/dev/null 2>&1; then
    say "  control $c (slot)" "MISSED"; fail=1
  else
    say "  control $c (slot)" "caught"
  fi
done
# OA 715 (2): the map-wait hold's directed case; mpw-drop must trip its own check.
if out=$(SLOT_CONTROL=mpw-drop "$dir/slot_tb" 3 2>&1) || ! echo "$out" | grep -q "drained while its map waits"; then
  say "  control mpw-drop (slot)" "MISSED"; fail=1
else
  say "  control mpw-drop (slot)" "caught"
fi

# ooe_rcupl and ooe_mempl (OA 435 (2)(3)), the issue and memop formatters,
# driven from the model's grants and sends (scenario pl: the random tests,
# the atomics', memop credits run dry and the squashes' discards), every
# slot compared every cycle, leads in the grant's, the rest a cycle on.
dir=build/ooe-rtl/pl
mkdir -p "$dir"
if ! python3 test/ooe/pl-fields.py "$dir/pl_fields.h" >"$dir/build.log" 2>&1 ||
   ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GNS="$secs" --top-module ooe_pl_tb \
      --Mdir "$dir" -o pl_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/test/ooe -I$PWD/$dir -DPL_NS=$secs -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_rsread.sv" "$PWD/rtl/ooe/ooe_rcupl.sv" \
      "$PWD/rtl/ooe/ooe_mempl.sv" "$PWD/test/ooe/ooe_pl_tb.sv" "$PWD/test/ooe/pl_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >>"$dir/build.log" 2>&1; then
  say "pl: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/pl_tb" "$seeds" 2>&1); then
  say "rcupl, mempl ($secs sections) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rcupl, mempl == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-gnt-lead no-mem-lead no-dsc-lead freed-entry no-cok no-fp; do
  if PL_CONTROL=$c "$dir/pl_tb" 3 >/dev/null 2>&1; then
    say "  control $c (pl)" "MISSED"; fail=1
  else
    say "  control $c (pl)" "caught"
  fi
done

# ooe_go, rename's go, driven from the model's go log (Core::goLog) every
# cycle a model cycle behind (its leads are the next cycle's log), its takes
# and lanes compared exactly. Cores with other than its slots are skipped.
dir=build/ooe-rtl/go
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -DCCV_CHECK_GO -GS="$slots" -GR="$width" --top-module ooe_go \
      --Mdir "$dir" -o go_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/test/ooe -DGO_S=$slots -DGO_R=$width -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_go.sv" "$PWD/test/ooe/go_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "go: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/go_tb" "$seeds" 2>&1); then
  say "go ($slots slots, $width a cycle) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "go == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-hold no-rbusy no-squash no-dq-ev no-rob-en no-pool-en no-ret adm-shift no-write-bits no-room no-corr no-pair-bit pair-rounds; do
  if GO_CONTROL=$c "$dir/go_tb" 3 >/dev/null 2>&1; then
    say "  control $c (go)" "MISSED"; fail=1
  else
    say "  control $c (go)" "caught"
  fi
done
# Scarce names (144 rows, a ceiling of 24), where the names' pool binds and
# the floor term less the go's own take (OI-114) decides takes, a cycle late
# (OA's rev 369 (b)): the go reads the unmet on time, which holds the names
# its last take wrote. Its control takes the go's own take in the split
# cycle as well (the model's floor_take_lag 0); floor-held-off splits the
# floor term again under an allowance that holds one (TI 360).
if out=$(GO_NAMES=144,24 "$dir/go_tb" 5 2>&1); then
  say "go == model, live, scarce names" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "go == model, live, scarce names" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in floor-take-now floor-held-off; do
  if GO_NAMES=144,24 GO_CONTROL=$c "$dir/go_tb" 3 >/dev/null 2>&1; then
    say "  control $c (go, scarce)" "MISSED"; fail=1
  else
    say "  control $c (go, scarce)" "caught"
  fi
done

# ooe_rob, the ROB (slices 1, 2 and 3, OI-85), driven from the model's ROB log
# (Core::robLog) a model cycle behind, with retire_lag 1: its retirements,
# resolutions and squashes, their leads and frees, the discard, the store
# commits (slice 3, one a slot a cycle) and the room rename's go reads
# compared exactly. A core stops at the first thing the
# ROB does not build yet (a squash not a branch's, a fault, a retire port,
# an atomic).
dir=build/ooe-rtl/rob
mkdir -p "$dir"
rv() { sed -n "s/.*localparam int $1 = \([0-9]*\);.*/\1/p" rtl/generated/ccv_params_pkg.sv; }
rob_p="S=$slots D=$(rv CCV_P_ROB_DEPTH) RP=$(rv CCV_RETIRE_PER_ROB) A=$width ND=7 NM=4 NK=$(rv CCV_P_BR_CKPTS) PCW=$(rv CCV_ADDR_BITS)"
rob_p="$rob_p GW=$(( $(rv CCV_P_W_PHYS_REG) + $(rv CCV_W_PHYS_POS) )) GR=$(rv CCV_P_W_PHYS_REG) NG=$(rv CCV_P_PHYS_REGS)"
rob_p="$rob_p NS=$(( 1 << $(rv CCV_W_PHYS_POS) )) PW=$(rv CCV_P_W_PHYS_PRED) NP=$(rv CCV_P_PRED_REGS) CW=$(rv CCV_W_FAULT_CAUSE)"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace $(for kv in $rob_p; do printf -- '-G%s ' "$kv"; done) --top-module ooe_rob_tb \
      --Mdir "$dir" -o rob_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/test/ooe $(for kv in $rob_p; do printf -- '-DRB_%s ' "$kv"; done) -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_rob_w.sv" "$PWD/rtl/ooe/ooe_redir.sv" "$PWD/test/ooe/ooe_rob_tb.sv" "$PWD/test/ooe/rob_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rob: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rob_tb" "$seeds" 2>&1) && grep -q "mismatches=0 model_failures=0" <<<"$out"; then
  say "rob ($slots slots) == model, live" "PASS ($(grep '^rob_tb' <<<"$out" | sed 's/.*seeds=//'))"
else
  say "rob == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
# The random programs as drawn (slice 2): mispredicts, their squashes, held
# entries and killed fills.
if out=$(ROB_MISPREDICT=1 "$dir/rob_tb" "$seeds" 2>&1) && grep -q "mismatches=0 model_failures=0" <<<"$out"; then
  say "rob == model, mispredicting" "PASS ($(grep '^rob_tb' <<<"$out" | sed 's/.*seeds=//'))"
else
  say "rob == model, mispredicting" "FAIL"; echo "$out" | tail -8; fail=1
fi
# The controls run every seed the bench does: a control caught only by a
# trace the first few seeds happen to draw stops being caught when the
# traces move (no-copy, at CCV_P_DECQ 15: first caught at seed 6).
for c in drop-free no-copy no-lead fill-order nop-real two-in-a-cycle wrong-row flip-taken right-always branch-off-slot \
         no-branch-lead no-miu no-store drop-killed-fill late-fill shared-ports store-shift no-fault fault-cause fault-any-port fault-port0 no-fault-lead fault-addr no-alloc-lag no-free-lag \
         redir-warp redir-epoch redir-ntm rd-unled ckf-unled al-take al-late pcn-late sqm-off sqk-off alb-off sqr-early no-fx fx-raw rt-late hr-early xr-late rob-en-late no-wc; do
  if ROB_CONTROL=$c "$dir/rob_tb" "$seeds" >/dev/null 2>&1; then
    say "  control $c (rob)" "MISSED"; fail=1
  else
    say "  control $c (rob)" "caught"
  fi
done
# two-resolutions: two candidates in a cycle, forced; one_resolution itself
# must catch it (no other check sees it first).
if out=$(ROB_CONTROL=two-resolutions "$dir/rob_tb" 3 2>&1) || ! grep -q "one_resolution" <<<"$out"; then
  say "  control two-resolutions (rob)" "MISSED"; fail=1
else
  say "  control two-resolutions (rob)" "caught"
fi

# ooe_wake, driven from the model's wake log after every cycle. Its
# latencies, bypass points and penalties are the parameters'; the model's
# payload stages come from its Config. wake_tb skips a core configured
# otherwise. It replays and confirms on its own (OI-45), with ooe_confirm
# inside, from ooe_rs's matrix as the model's hop read it. Its bench and
# confirm's carry the clock-gating trace (cg_trace.h), so they link
# Verilator's VCD writer.
read -r wake_g wake_d < <(python3 test/ooe/wake-params.py)
dir=build/ooe-rtl/wake
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace ${wake_g//,/ } --top-module ooe_wake --Mdir "$dir" -o wake_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 ${wake_d//,/ } -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_wake.sv" "$PWD/rtl/ooe/ooe_confirm.sv" "$PWD/test/ooe/wake_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "wake: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
n=$((n_rcu + n_miu))
if out=$("$dir/wake_tb" "$seeds" 2>&1); then
  say "wake ($n timers, 4 lines) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "wake == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in late-grant drop-cmpl no-dep drop-squash-free no-cmpl-lead no-sq-lead no-hint; do
  if WAKE_CONTROL=$c "$dir/wake_tb" 3 >/dev/null 2>&1; then
    say "  control $c (wake)" "MISSED"; fail=1
  else
    say "  control $c (wake)" "caught"
  fi
done

# ooe_confirm, driven from the model's cancel hop and confirmation pass
# after every cycle.
dir=build/ooe-rtl/confirm
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      -GN="$n" --top-module ooe_confirm --Mdir "$dir" -o confirm_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DCONFIRM_N=$n -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_confirm.sv" "$PWD/test/ooe/confirm_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "confirm: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/confirm_tb" "$seeds" 2>&1); then
  say "confirm ($n entries) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "confirm == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-msd msd-pulse no-fin no-dep no-new; do
  if CONFIRM_CONTROL=$c "$dir/confirm_tb" 3 >/dev/null 2>&1; then
    say "  control $c (confirm)" "MISSED"; fail=1
  else
    say "  control $c (confirm)" "caught"
  fi
done

# ooe_prodmap, the RS entries' names rename compares a source with, driven
# from the model's renames after every cycle, two cycles behind.
dir=build/ooe-rtl/prodmap
mkdir -p "$dir"
ng=$(( $(sed -n 's/.*localparam int CCV_P_PHYS_REGS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv) * 4 ))
np=$(sed -n 's/.*localparam int CCV_P_PRED_REGS = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GN="$n" -GNR="$n_rcu" -GA="$width" -GNG="$ng" -GNP="$np" --top-module ooe_prodmap --Mdir "$dir" \
      -o prodmap_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DPM_N=$n -DPM_NR=$n_rcu -DPM_A=$width -DPM_NG=$ng -DPM_NP=$np -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/test/ooe/prodmap_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "prodmap: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/prodmap_tb" "$seeds" 2>&1); then
  say "prodmap ($n entries, $ng GPR names) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "prodmap == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-ename port-swap no-lead; do
  if PM_CONTROL=$c "$dir/prodmap_tb" 3 >/dev/null 2>&1; then
    say "  control $c (prodmap)" "MISSED"; fail=1
  else
    say "  control $c (prodmap)" "caught"
  fi
done

# ooe_rendep, rename's producer lookup and stage register into ooe_rs,
# beside the ooe_prodmap whose names it reads (test/ooe/ooe_rendep_tb.sv),
# driven from the model's renames after every cycle. Its bypass table's
# default is rendep-params.py's, from the parameters, and must stay so: the
# bench compares codes only on cores that run that table.
ct_gen=$(python3 test/ooe/rendep-params.py | tr ',' '\n' | sed -n "s/^-GCT=//p")
ct_rtl=$(sed -n "s/.*parameter logic \[2\*NU\*G\*G-1:0\] CT *= *\([0-9]*'h[0-9a-f]*\).*/\1/p" rtl/ooe/ooe_rendep.sv)
if [ -n "$ct_gen" ] && [ "$ct_gen" = "$ct_rtl" ]; then
  say "rendep: CT default == rendep-params.py" "PASS"
else
  say "rendep: CT default == rendep-params.py" "FAIL"; fail=1
fi
dir=build/ooe-rtl/rendep
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GN="$n" -GNR="$n_rcu" -GA="$width" -GNG="$ng" -GNP="$np" --top-module ooe_rendep_tb --Mdir "$dir" \
      -o rendep_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O1 -DRD_N=$n -DRD_NR=$n_rcu -DRD_A=$width -DRD_NG=$ng -DRD_NP=$np -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/rtl/ooe/ooe_rendep.sv" \
      "$PWD/test/ooe/ooe_rendep_tb.sv" "$PWD/test/ooe/rendep_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rendep: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rendep_tb" "$seeds" 2>&1); then
  say "rendep ($n entries, $width uops) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rendep == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-map late-code no-copy-src no-spec; do
  if RD_CONTROL=$c "$dir/rendep_tb" 3 >/dev/null 2>&1; then
    say "  control $c (rendep)" "MISSED"; fail=1
  else
    say "  control $c (rendep)" "caught"
  fi
done

# ooe_prodmap, ooe_rendep and ooe_rs assembled as rename and the RS wire
# them (test/ooe/ooe_rnrs.sv; OA's rev 168): rename's stage register is
# ooe_rs's rows and ooe_rs's registered grant is rename's. The model drives
# rename's fields and the RS's other inputs, and ooe_rs's rows are held to
# its own; the wrapper's assertion holds every row bit written to a name of
# its row's sources (surviving_named). Both controls must fire it.
dir=build/ooe-rtl/rnrs
mkdir -p "$dir"
nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -GN="$n" -GNR="$n_rcu" -GA="$width" -GNG="$ng" -GNP="$np" -GNC="$nc" --top-module ooe_rnrs --Mdir "$dir" \
      -o rnrs_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O1 -DRN_N=$n -DRN_NR=$n_rcu -DRN_A=$width -DRN_NG=$ng -DRN_NP=$np -DRN_NC=$nc -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/rtl/ooe/ooe_rendep.sv" \
      "$PWD/rtl/ooe/ooe_rs.sv" "$PWD/test/ooe/ooe_rnrs.sv" "$PWD/test/ooe/rnrs_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rnrs: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rnrs_tb" "$seeds" 2>&1); then
  say "rename lookup + ooe_rs assembled == model" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rename lookup + ooe_rs assembled == model" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in stale-live wrong-names; do
  out=$(RNRS_CONTROL=$c "$dir/rnrs_tb" 3 2>&1)
  if echo "$out" | grep -q "surviving_named failed"; then
    say "  control $c (rnrs)" "caught"
  else
    say "  control $c (rnrs)" "MISSED (the assertion did not fire)"; fail=1
  fi
done
# no-spec loses the speculative-wake bit: the kind compare must catch it.
if RNRS_CONTROL=no-spec "$dir/rnrs_tb" 3 >/dev/null 2>&1; then
  say "  control no-spec (rnrs)" "MISSED"; fail=1
else
  say "  control no-spec (rnrs)" "caught"
fi

# ooe_rencred, the next value of rename's credit counters, driven from the
# model's events after every cycle under the go they serve (fits_stale 6),
# through the random tests and the directed ones (a restore-allocate draws
# names). The bench holds the counters.
dir=build/ooe-rtl/rencred
mkdir -p "$dir"
rob=$(sed -n 's/.*localparam int CCV_P_ROB_DEPTH = \([0-9]*\);.*/\1/p' rtl/generated/ccv_params_pkg.sv)
fcap=$(sed -n 's/.*unsigned ren_free_cap = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
rc_ld=$(python3 -c "import math; print(math.ceil(math.log2($rob + 1)))")
rc_lg=$(python3 -c "import math; print(math.ceil(math.log2($phys + 1)))")
rc_lp=$(python3 -c "import math; print(math.ceil(math.log2($preds + 1)))")
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      -GS="$slots" -GA="$width" -GNR="$n_rcu" -GNM="$n_miu" -GNG="$phys" -GNP="$preds" -GRD="$rob" -GF="$fcap" \
      --top-module ooe_rencred --Mdir "$dir" -o rencred_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DRC_S=$slots -DRC_A=$width -DRC_F=$fcap -DRC_LD=$rc_ld -DRC_LG=$rc_lg -DRC_LP=$rc_lp -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ooe/ooe_rencred.sv" "$PWD/test/ooe/rencred_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rencred: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rencred_tb" "$seeds" 2>&1); then
  say "rencred (rename's credits) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*cycles=//'))"
else
  say "rencred == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in no-late no-draw no-rob-free; do
  if RENCRED_CONTROL=$c "$dir/rencred_tb" 3 >/dev/null 2>&1; then
    say "  control $c (rencred)" "MISSED"; fail=1
  else
    say "  control $c (rencred)" "caught"
  fi
done

# ooe_rs, driven from the model's RS allocations and frees after every
# cycle. A control may be caught by the RTL's own assertion before the
# comparison: either fails the run.
dir=build/ooe-rtl/rs
mkdir -p "$dir"
nc=$(python3 -c "import json; print(next(c['rate'] for c in json.load(open('schema/interfaces.json'))['channels'] if c['name'] == 'ccv_miu_ooe_cmpl'))")
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -DCCV_CHECK_RS -GN="$n" -GNR="$n_rcu" -GA="$width" -GNC="$nc" --top-module ooe_rs_tb --Mdir "$dir" -o rs_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -DRS_CHECK -DRS_N=$n -DRS_NR=$n_rcu -DRS_A=$width -DRS_NC=$nc -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_rs.sv" "$PWD/rtl/ooe/ooe_rspay.sv" "$PWD/test/ooe/ooe_rs_tb.sv" "$PWD/test/ooe/rs_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rs: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rs_tb" "$seeds" 2>&1); then
  say "rs ($n entries, $width ports a class) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rs == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
# The same with no squash decode: every squash free on sqf_cq01h, the
# path the top keeps for the others' frees (RS_NODEC; its two controls).
if out=$(RS_NODEC=1 "$dir/rs_tb" "$seeds" 2>&1); then
  say "rs == model, live, no decode" "PASS ($(echo "$out" | tail -1 | sed 's/.*decoded=/decoded=/'))"
else
  say "rs == model, live, no decode" "FAIL"; echo "$out" | tail -8; fail=1
fi
# no-msd runs at least 200 seeds: a replay in ooe_rs only clears its
# issued bit, and a replayed producer is not final until it reissues, so a
# lost miss shows only where a non-producer would confirm early (3 seeds
# miss it; at CCV_LAT_L1_WAKE 12 / CCV_LAT_L1_CMPL 14 the 31st seed was
# the first to catch it, TI rev 288; under C9h, cmpl_split 9 and rx_lag 16
# (OA 372), 105 seeds miss it and the free_led assertion catches it near
# the 114th, cycle 380,760, OI-122; a caught control stops at its first
# difference).
for c in no-msd drop-squash-free drop-group drop-prv stale-live stale-hcol no-req-lead no-sq-lead no-cmpl-lead no-fin no-kind sqm-off no-sqe-lead tg-off late-cap; do
  cs=3; [ "$c" = no-msd ] && cs=$(( seeds > 200 ? seeds : 200 ))
  nd=0; case $c in drop-squash-free|no-sq-lead) nd=1 ;; esac
  if RS_NODEC=$nd RS_CONTROL=$c "$dir/rs_tb" $cs >/dev/null 2>&1; then
    say "  control $c (rs)" "MISSED"; fail=1
  else
    say "  control $c (rs)" "caught"
  fi
done
# first-cycle-issue (OA-643 (A)): a grant of an entry allocated at the
# last edge, before its payload (pay_cq02h) and home land; the RTL's own
# pay_landed assertion must name it (slot_onehot fires beside it: the home
# lands at the same edge). The error limit lets both report.
fc_out=$(RS_CONTROL=first-cycle-issue "$dir/rs_tb" 3 +verilator+error+limit+20 2>&1)
if printf '%s\n' "$fc_out" | grep -q 'CCV pay_landed failed'; then
  say "  control first-cycle-issue (rs, pay_landed)" "caught"
else
  say "  control first-cycle-issue (rs, pay_landed)" "MISSED"; fail=1
fi
# sq-grant (OA 633 (A)): the model lets select grant an entry the
# registered squash decode frees a cycle later; the RTL's own
# squash_no_grant assertion must name it, not only the comparison.
sg_out=$(RS_CONTROL=sq-grant "$dir/rs_tb" 6 2>&1)
if grep -q 'CCV squash_no_grant failed' <<<"$sg_out"; then
  say "  control sq-grant (rs, squash_no_grant assertion)" "caught"
else
  say "  control sq-grant (rs, squash_no_grant assertion)" "MISSED"; fail=1
fi
# free1 (OA 650): allocation from this edge's valid bits, not the
# registered pick; its free2 assertion must fire, by name.
f1_out=$(RS_CONTROL=free1 "$dir/rs_tb" 3 +verilator+error+limit+20 2>&1)
if grep -q 'CCV free2 failed' <<<"$f1_out"; then
  say "  control free1 (rs, free2 assertion)" "caught"
else
  say "  control free1 (rs, free2 assertion)" "MISSED"; fail=1
fi
# rank (OA 657): the allocate cycle reads every class's last grant count
# as 0; the split pick's pick_split assertion must fire, by name.
rk_out=$(RS_CONTROL=rank "$dir/rs_tb" 3 +verilator+error+limit+20 2>&1)
if grep -q 'CCV pick_split failed' <<<"$rk_out"; then
  say "  control rank (rs, pick_split assertion)" "caught"
else
  say "  control rank (rs, pick_split assertion)" "MISSED"; fail=1
fi

# ooe_rat, driven from the model's RAT log after every cycle, through the
# directed tests (demotion, kill, restore-allocate) and the random ones. A
# GPR name is a row and a position; the zero GPR is the zero row at
# position 0.
read -r rat_g rat_d < <(python3 test/ooe/rat-params.py)
dir=build/ooe-rtl/rat
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -DCCV_CHECK_RAT ${rat_g//,/ } --top-module ooe_rat_read --Mdir "$dir" -o rat_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 ${rat_d//,/ } -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_rat.sv" "$PWD/test/ooe/ooe_ratread.sv" \
      "$PWD/test/ooe/ooe_rat_read.sv" "$PWD/test/ooe/rat_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "rat: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/rat_tb" "$seeds" 2>&1); then
  say "rat (4 slots, 4 ports) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rat == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in port-reverse drop-restore drop-retire drop-squash no-pending no-lead pend-over-event ret-late no-cw-retire cw-park-lost cw-release-kept; do
  if RAT_CONTROL=$c "$dir/rat_tb" 3 >/dev/null 2>&1; then
    say "  control $c (rat)" "MISSED"; fail=1
  else
    say "  control $c (rat)" "caught"
  fi
done
# OA 709 (B)(v): ret-late must fire rat_restore_after_retire itself (OA
# 629), the assertion CCV-L23's pw_rst read (piece (f)) is bound to.
a_out=$(RAT_CONTROL=ret-late "$dir/rat_tb" 3 +verilator+error+limit+1000000 2>&1)
if grep -q "CCV rat_restore_after_retire failed" <<<"$a_out"; then
  say "  control ret-late (rat, rat_restore_after_retire assertion)" "caught"
else
  say "  control ret-late (rat, rat_restore_after_retire assertion)" "MISSED"; fail=1
fi
# piece (f): rstl-drop (the restore lead alone) must fire rst_led, the
# assertion CCV-L23's u_rat.rstl_cq00h read in ccv_ooe is bound to.
a_out=$(RAT_CONTROL=rstl-drop "$dir/rat_tb" 3 +verilator+error+limit+1000000 2>&1)
if grep -q "CCV rst_led failed" <<<"$a_out"; then
  say "  control rstl-drop (rat, rst_led assertion)" "caught"
else
  say "  control rstl-drop (rat, rst_led assertion)" "MISSED"; fail=1
fi

# ooe_ratmap (OA 435 (8)): ccv_ooe_rcu_map and the parked layout, against
# the model's maps as the adapter queues them and its parked layout,
# through the scenario ratmap (demotes, restores, kills, sectioned).
read -r rmap_g rmap_d < <(python3 test/ooe/ratmap-params.py)
dir=build/ooe-rtl/ratmap
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace -DCCV_CHECK_RATMAP ${rmap_g//,/ } --top-module ooe_ratmap --Mdir "$dir" -o ratmap_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 ${rmap_d//,/ } -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_ratmap.sv" "$PWD/test/ooe/ratmap_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "ratmap: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/ratmap_tb" "$seeds" 2>&1); then
  say "ratmap (rcu_map, parked layout) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "ratmap == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in wrong-slot cw-shift no-read-lead no-rsl-lead restore-first read-at-write release-early kill-map-send; do
  if RATMAP_CONTROL=$c "$dir/ratmap_tb" 3 >/dev/null 2>&1; then
    say "  control $c (ratmap)" "MISSED"; fail=1
  else
    say "  control $c (ratmap)" "caught"
  fi
done
# OA 709 (B)(iv): read-at-write must fire read_not_written itself, the
# assertion CCV-L23's pk_cq05h read by rd_cq03h is bound to.
a_out=$(RATMAP_CONTROL=read-at-write "$dir/ratmap_tb" 3 +verilator+error+limit+1000000 2>&1)
if grep -q "CCV read_not_written failed" <<<"$a_out"; then
  say "  control read-at-write (ratmap, read_not_written assertion)" "caught"
else
  say "  control read-at-write (ratmap, read_not_written assertion)" "MISSED"; fail=1
fi
# piece (f): rq-not-restoring (a restore request to a slot not restoring)
# must fire rq_restoring, the assertion CCV-L23's u_ratmap.rq_cq02h read in
# ccv_ooe is bound to.
a_out=$(RATMAP_CONTROL=rq-not-restoring "$dir/ratmap_tb" 3 +verilator+error+limit+1000000 2>&1)
if grep -q "CCV rq_restoring failed" <<<"$a_out"; then
  say "  control rq-not-restoring (ratmap, rq_restoring assertion)" "caught"
else
  say "  control rq-not-restoring (ratmap, rq_restoring assertion)" "MISSED"; fail=1
fi

# Rename 1 (OI-67): ooe_headrd per slot, ooe_ren1, the Rename 1 register and
# ooe_ren1n beside ooe_rat (test/ooe/ooe_ren1_tb.sv), driven from the
# model's renames after every cycle, each lane in the register compared.
read -r ren1_g ren1_d < <(python3 test/ooe/ren1-params.py)
dir=build/ooe-rtl/ren1
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      --trace ${ren1_g//,/ } --top-module ooe_ren1_tb --Mdir "$dir" -o ren1_tb \
      -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 ${ren1_d//,/ } -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_rat.sv" "$PWD/rtl/ooe/ooe_headrd.sv" \
      "$PWD/rtl/ooe/ooe_ren1.sv" "$PWD/rtl/ooe/ooe_ren1n.sv" "$PWD/test/ooe/ooe_ren1_tb.sv" \
      "$PWD/test/ooe/ren1_tb.cpp" "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "ren1: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/ren1_tb" "$seeds" 2>&1); then
  say "Rename 1 (lanes, names, reads) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "Rename 1 == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
for c in lane-swap name-reverse drop-restore; do
  if REN1_CONTROL=$c "$dir/ren1_tb" 3 >/dev/null 2>&1; then
    say "  control $c (ren1)" "MISSED"; fail=1
  else
    say "  control $c (ren1)" "caught"
  fi
done

# ooe_rename (slice 7's first step, 7c and 7b: the go, Rename 1 and 2, the
# free lists, rename's counters) beside ooe_rat (test/ooe/ooe_rename_tb.sv),
# driven from the model's go log, its renames' fields, its frees a model
# cycle behind and ooe_rs's grant and frees; its takes, lanes, names, reads,
# RS request and rows, and its counters as the go reads them, compared.
# Nothing tells it what was taken. Four builds: the design's parameters;
# the ceiling test's floor and ceiling (its directed core alone); and
# scarce names, 144 rows and a ceiling of 24, where the names' pool binds
# (its correction's controls, OA's revs 208 and 219); and the design's
# sectioned rows (NS 4, slice 6: the narrow allocator), its random cores
# held to the decided form (its directed cores, timed for whole rows, are
# the first build's).
for cfg in "rename - 25 drop-free,no-lead,no-write-bits,no-hold,drop-restore,no-reads,no-grant,no-cw-write,no-spec,no-prv,pw-drop,pn-late,po-skip,pw-lost,fill-order,late-fill,drop-tgt-add,tg-rank,no-sq-l,restore-late,port-steer,slot-rot,drop-confirm,restore-slow,rbusy-late,no-pk-byp,rstl-drop,rq-late,front-two-hot,restore-late-start,no-wset,cw-hold-0" \
           "rename_ceil RENAME_FLOORS=4,8 0 -" \
           "rename_scarce RENAME_NAMES=144,24 25 no-take-q,no-take-q2,unmet-now,no-last-take,no-room-take,pool-en-short:8,no-tqa" \
           "rename_sec RENAME_SECTIONS=1 25 drop-free,no-lead,no-reads,no-merge,no-cw-write,pend-follows,fill-order,port-steer,park-lost,restore-kept,no-rsl-lead,no-pk-lead,no-pk-byp,restore-cand,restore-rt,rq-late,front-two-hot,restore-late-start"; do
  set -- $cfg
  name=$1 env=$2 nseeds=$3 ctls=$4
  [ "$nseeds" = 25 ] && nseeds=$seeds
  if [ "$env" = - ]; then
    read -r rename_g rename_d < <(python3 test/ooe/rename-params.py)
  else
    read -r rename_g rename_d < <(env "$env" python3 test/ooe/rename-params.py)
  fi
  dir=build/ooe-rtl/$name
  mkdir -p "$dir"
  # The RS payload's layout (ooe_ren2's entries), from the schema as pl_tb reads it.
  if ! python3 test/ooe/pl-fields.py "$dir/pl_fields.h" >"$dir/build.log" 2>&1 ||
     ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
        --trace -DCCV_CHECK_RENAME -DCCV_CHECK_RAT -DCCV_CHECK_GO ${rename_g//,/ } --top-module ooe_rename_tb --Mdir "$dir" -o rename_tb \
        -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
        -CFLAGS "-std=c++17 -O2 ${rename_d//,/ } -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe -I$PWD/test/ooe -I$PWD/$dir" \
        "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/ooe/ooe_rat.sv" "$PWD/rtl/ooe/ooe_go.sv" "$PWD/rtl/common/ccv_common_csa.sv" "$PWD/rtl/ooe/ooe_freelist.sv" \
        "$PWD/rtl/ooe/ooe_headrd.sv" "$PWD/rtl/ooe/ooe_ren1.sv" "$PWD/rtl/ooe/ooe_ren1n.sv" "$PWD/rtl/ooe/ooe_rendep.sv" \
        "$PWD/rtl/ooe/ooe_prodmap.sv" "$PWD/rtl/ooe/ooe_ren2.sv" "$PWD/rtl/ooe/ooe_rename.sv" "$PWD/test/ooe/ooe_rename_tb.sv" "$PWD/test/ooe/rename_tb.cpp" "$PWD/sim/ooe/ooe_core.cpp" \
        "$PWD/sim/ooe/ooe_test.cpp" >>"$dir/build.log" 2>&1; then
    say "$name: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
  fi
  if out=$("$dir/rename_tb" "$nseeds" 2>&1); then
    say "$name (go, Rename 1 and 2, free lists) == model, live" "PASS ($(echo "$out" | grep '^rename_tb control' | sed 's/.*seeds=//'))"
  else
    say "$name == model, live" "FAIL"; echo "$out" | tail -8; fail=1
  fi
  [ "$ctls" = - ] && continue
  # A control runs 3 seeds unless it names its own (<control>:<seeds>):
  # pool-en-short's stale fits need a free the other change terms miss,
  # first met at seed 5 (11 such cycles in 25 seeds).
  for cs in ${ctls//,/ }; do
    c=${cs%%:*} cn=3; [ "$c" != "$cs" ] && cn=${cs#*:}
    if RENAME_CONTROL=$c "$dir/rename_tb" "$cn" >/dev/null 2>&1; then
      say "  control $c ($name)" "MISSED"; fail=1
    else
      say "  control $c ($name)" "caught"
    fi
  done
  # pn-late must fire pn_bound itself (OA 514/515: the assertion the
  # pn_gname/pn_pname read-backs cite), not only a check downstream of it.
  case ",$ctls," in *,pn-late,*)
    # Captured whole: grep -q quits at the first match, and the bench's
    # SIGPIPE would fail the pipeline under pipefail.
    pn_out=$(RENAME_CONTROL=pn-late "$dir/rename_tb" 3 +verilator+error+limit+1000000 2>&1)
    if grep -q "CCV pn_bound failed" <<<"$pn_out"; then
      say "  control pn-late ($name, pn_bound assertion)" "caught"
    else
      say "  control pn-late ($name, pn_bound assertion)" "MISSED"; fail=1
    fi;;
  esac
  # OA 523's rename-to-rat loop: po-skip must fire po_seen (visibility) and
  # pw-lost pw_conserve (conservation), the assertions its declarations cite.
  # OA 636: restore-late must fire the bench's rename_after_restore (a take
  # of a squashed slot before its restore reaches ooe_rat). OI-427:
  # restore-slow must fire restore_bound (V-64's ceil(16/R)+1).
  # OA 709 (B): each read lint's CCV-L23 names in piece (f) is bound to an
  # assertion and a control that fires it: (i) rbusy-late, rbusy_no_take;
  # (ii) no-pk-byp, pks_not_read_written; (iii) restore-cand, restore_name,
  # and restore-rt, restore_no_rt; (v) rstl-drop, rstl_exact; no-pk-lead,
  # pk_led; no-rsl-lead, rsl_led; and rq-late, the bench's own check of
  # the map request (a bench line, not an assertion: "=" marks it); and
  # front-two-hot, front_one_hot (OA 717 (c): the one-hot select's control).
  # restore-late-start, restore_starts and the bench's idle-front check
  # (OA 720: the work-conserving start, assertion and bench both).
  for ca in po-skip:po_seen pw-lost:pw_conserve restore-late:rename_after_restore restore-slow:restore_bound \
            rbusy-late:rbusy_no_take no-pk-byp:pks_not_read_written restore-cand:restore_name \
            restore-rt:restore_no_rt rstl-drop:rstl_exact no-pk-lead:pk_led no-rsl-lead:rsl_led \
            "rq-late:=restore map request differs" front-two-hot:front_one_hot restore-late-start:restore_starts \
            "restore-late-start:=restore queue idle with its front ready"; do
    c=${ca%%:*} a=${ca#*:}
    case ",$ctls," in *,$c,*) ;; *) continue;; esac
    a_out=$(RENAME_CONTROL=$c "$dir/rename_tb" 3 +verilator+error+limit+1000000 2>&1)
    case $a in =*) a_pat=${a#=} a_lbl="bench check: ${a#=}";; *) a_pat="CCV $a failed" a_lbl="$a assertion";; esac
    if grep -q "$a_pat" <<<"$a_out"; then
      say "  control $c ($name, $a_lbl)" "caught"
    else
      say "  control $c ($name, $a_lbl)" "MISSED"; fail=1
    fi
  done
done

# ooe_select, with its two ooe_picks, driven from the model's sectioned
# select after every cycle it ran.
# Its section fallback is the model's (Config::pick_fallback), read from
# the model so the two cannot drift.
pick_fb=$(sed -n 's/.*unsigned pick_fallback = \([0-9]*\);.*/\1/p' sim/ooe/ooe_core.h)
dir=build/ooe-rtl/select
mkdir -p "$dir"
if ! verilator --cc --exe --build -j 0 -O2 --assert -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      -GN="$n" -GNR="$n_rcu" -GS="$slots" -GFB="$pick_fb" --top-module ooe_select --Mdir "$dir" -o select_tb \
      -CFLAGS "-std=c++17 -O2 -DSEL_N=$n -DSEL_NR=$n_rcu -DSEL_S=$slots -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ooe/ooe_pick.sv" "$PWD/rtl/ooe/ooe_select.sv" "$PWD/test/ooe/select_tb.cpp" \
      "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" >"$dir/build.log" 2>&1; then
  say "select: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/select_tb" "$seeds" 2>&1); then
  say "select ($n entries, 9 resources) == model, live" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "select == model, live" "FAIL"; echo "$out" | tail -8; fail=1
fi
# The controls run the bench's seeds: a bulk discard beside a candidate
# memop (no-busy) is rare, and 3 seeds stopped reaching one when rename's
# go changed (OA-21); a caught control stops at its first difference.
for c in no-order no-conf no-busy no-hold no-cok; do
  if SELECT_CONTROL=$c "$dir/select_tb" "$seeds" >/dev/null 2>&1; then
    say "  control $c (select)" "MISSED"; fail=1
  else
    say "  control $c (select)" "caught"
  fi
done

# ooe_rs, ooe_wake and ooe_sched assembled (test/ooe/ooe_trio.sv; OA's
# response OI-45): every link between them as the design wires it, the model
# only at their outer ports, each module at its own lag. ooe_sched's ready,
# request and grant registers, ooe_rs's valid bits and rows and ooe_wake's
# issued bits and lead lines are held to the model under its composed
# timing (Config::req_rows_late, miss_lead, ready_rep_late). This replaces
# sched_tb's comparison, which drove ooe_sched from model-emulated
# neighbours; trio_tb is ooe_sched's clock-gating bench too (cg_trace.h), so
# it links Verilator's VCD writer.
dir=build/ooe-rtl/trio
mkdir -p "$dir"
cdly=$(echo "$wake_d" | tr ',' '\n' | sed -n 's/-DWAKE_CMPL_DLY=//p')
lmiss=$(echo "$wake_d" | tr ',' '\n' | sed -n 's/-DWAKE_LAT_MISS=//p')
if ! verilator --cc --exe --build -j 0 -O2 --assert --public-flat-rw --trace -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME \
      -Wno-PINCONNECTEMPTY -DCCV_CHECK_SCHED ${wake_g//,/ } -GNR="$n_rcu" -GA="$width" -GS="$slots" -GFB="$pick_fb" \
      --top-module ooe_trio --Mdir "$dir" -o trio_tb -I"$PWD/rtl/include" -I"$PWD/rtl/generated" \
      -CFLAGS "-std=c++17 -O2 -I$PWD/test/ooe -DTR_N=$n -DTR_NR=$n_rcu -DTR_A=$width -DTR_S=$slots -DTR_NC=$nc -DTR_CMPL_DLY=$cdly -DTR_LAT_MISS=$lmiss -DOOE_TEST_AS_LIBRARY -I$PWD/sim/generated -I$PWD/sim/ooe" \
      "$PWD/rtl/ccv_assert_pkg.sv" "$PWD/rtl/generated/ccv_params_pkg.sv" "$PWD/rtl/ooe/ooe_confirm.sv" "$PWD/rtl/ooe/ooe_rs.sv" "$PWD/rtl/ooe/ooe_rspay.sv" "$PWD/rtl/ooe/ooe_rsread.sv" "$PWD/rtl/ooe/ooe_wake.sv" \
      "$PWD/rtl/ooe/ooe_ready.sv" "$PWD/rtl/ooe/ooe_pick.sv" "$PWD/rtl/ooe/ooe_select.sv" "$PWD/rtl/ooe/ooe_sched.sv" \
      "$PWD/test/ooe/ooe_trio.sv" "$PWD/test/ooe/trio_tb.cpp" "$PWD/sim/ooe/ooe_core.cpp" "$PWD/sim/ooe/ooe_test.cpp" \
      >"$dir/build.log" 2>&1; then
  say "trio: builds" "FAIL (see $dir/build.log)"; tail -5 "$dir/build.log"; exit 1
fi
if out=$("$dir/trio_tb" "$seeds" 2>&1); then
  say "rs + wake + sched assembled == model" "PASS ($(echo "$out" | tail -1 | sed 's/.*seeds=//'))"
else
  say "rs + wake + sched assembled == model" "FAIL"; echo "$out" | tail -8; fail=1
fi
# Every seed the bench runs, as rob's (no-rep-lead, at CCV_P_DECQ 15 and
# with the ret hold cancelling after the pick, OA's rev 320: not caught in
# the first 6). no-rep-lead runs at least 12: since the timed and monitored
# waits (TI-808) moved the random streams, its first catch is seed 8.
for c in no-msd no-miss-lead late-leads no-alloc-lead no-ret-hold no-rep-lead no-idle-r pay-port no-home pay-with-valid no-c9h no-reserve rsv-ungated rsv-low mig-late hq-other; do
  ns=$seeds; [ "$c" = no-rep-lead ] && [ "$ns" -lt 12 ] && ns=12
  if TRIO_CONTROL=$c "$dir/trio_tb" "$ns" >/dev/null 2>&1; then
    say "  control $c (trio)" "MISSED"; fail=1
  else
    say "  control $c (trio)" "caught"
  fi
done
# no-force: the force register cleared, the migration lead kept; ooe_sched's
# own idle_r assertion must fire, by name (RA-17).
nf_out=$(TRIO_CONTROL=no-force "$dir/trio_tb" 6 2>&1)
if grep -q 'CCV idle_r failed' <<<"$nf_out"; then
  say "  control no-force (trio, idle_r assertion)" "caught"
else
  say "  control no-force (trio, idle_r assertion)" "MISSED"; fail=1
fi
# regrant: select's mask of last cycle's grants removed (OA 509, u_select's
# grant loop); ooe_sched's no_regrant assertion must fire, by name.
rg_out=$(TRIO_CONTROL=regrant "$dir/trio_tb" 3 2>&1)
if grep -q 'CCV no_regrant failed' <<<"$rg_out"; then
  say "  control regrant (trio, no_regrant assertion)" "caught"
else
  say "  control regrant (trio, no_regrant assertion)" "MISSED"; fail=1
fi
# no-hold: select's ret hold removed (OA 510, u_select's hold loop);
# ooe_sched's ret_holds assertion must fire, by name.
nh_out=$(TRIO_CONTROL=no-hold "$dir/trio_tb" 6 2>&1)
if grep -q 'CCV ret_holds failed' <<<"$nh_out"; then
  say "  control no-hold (trio, ret_holds assertion)" "caught"
else
  say "  control no-hold (trio, ret_holds assertion)" "MISSED"; fail=1
fi
# copy-drift: select's request copy 1 cleared after every edge (OA-655's
# section copies); ooe_sched's select_copies assertion must fire, by name.
cd_out=$(TRIO_CONTROL=copy-drift "$dir/trio_tb" 3 2>&1)
if grep -q 'CCV select_copies failed' <<<"$cd_out"; then
  say "  control copy-drift (trio, select_copies assertion)" "caught"
else
  say "  control copy-drift (trio, select_copies assertion)" "MISSED"; fail=1
fi
# mgl-drop: ooe_mempl's memop lead without one MIU-class entry (OA 780
# (m)); ooe_sched's mgl_covers assertion must fire, by name.
md_out=$(TRIO_CONTROL=mgl-drop "$dir/trio_tb" 6 2>&1)
if grep -q 'CCV mgl_covers failed' <<<"$md_out"; then
  say "  control mgl-drop (trio, mgl_covers assertion)" "caught"
else
  say "  control mgl-drop (trio, mgl_covers assertion)" "MISSED"; fail=1
fi
# ccv_ooe's cross-module loops (OA 524): each declaration's ahead is its
# signed lag plus the reader's offset in ccv_ooe, read from ccv_ooe.sv. The
# control edits an offset, which must fail.
if python3 test/ooe/check-xloop-lag.py rtl/ooe/ccv_ooe.sv rtl/ooe/ccv_ooe.feedback.json >/dev/null; then
  say "ccv_ooe loops: ahead = lag + offset" "PASS"
else
  say "ccv_ooe loops: ahead = lag + offset" "FAIL"
  python3 test/ooe/check-xloop-lag.py rtl/ooe/ccv_ooe.sv rtl/ooe/ccv_ooe.feedback.json | tail -5; fail=1
fi
if python3 test/ooe/check-xloop-lag.py rtl/ooe/ccv_ooe.sv rtl/ooe/ccv_ooe.feedback.json --control >/dev/null; then
  say "  control offset-edit (ccv_ooe loops)" "MISSED"; fail=1
else
  say "  control offset-edit (ccv_ooe loops)" "caught"
fi
# OA 771 (a): P0's credit flag has its own CCV-L23 declaration
# (cok0_nx_cq02h, OA 772) because its loop holds cb_cq04h, which a declaration
# shared with P1 to P3 could not check (the lint's loop check reads a net
# whole). The control lints a copy of ooe_sched with cb_cq04h dropped from
# that loop, as if it stood in rtl/ooe; the lint must refuse it.
l23d=$(mktemp -d)
cp rtl/ooe/ooe_sched.sv "$l23d/"
python3 - "$l23d/ooe_sched.feedback.json" <<'EOF'
import json, sys
d = json.load(open("rtl/ooe/ooe_sched.feedback.json"))
d["reads"]["cok0_nx_cq02h"]["loop"].remove("cb_cq04h")
json.dump(d, open(sys.argv[1], "w"), indent=2)
EOF
l23o=$(python3 tools/lint-rtl.py --signer-path=rtl/ooe/ooe_sched.sv "$l23d/ooe_sched.sv" 2>&1)
if grep -q "cok0_nx_cq02h's declared loop .* does not hold: ca0_cq04h does not come from ccnt_cq04h" <<<"$l23o"; then
  say "  control drop-cb (ooe_sched cok0_nx loop, CCV-L23)" "caught"
else
  say "  control drop-cb (ooe_sched cok0_nx loop, CCV-L23)" "MISSED"; fail=1
fi
rm -rf -- "${l23d:?}"
# OA 781 (m): ooe_mempl's frame follows the grant: its stage 02 is the
# grant register's (sched grant_cq04h, the parent's 09), which it reads with
# ooe_rs's hq the same cycle (trio_tb's hq check, control hq-other), and
# ooe_sched's lead mgl (the parent's 08) is its stage 01, so its valid and
# payload are the parent's 10 and 11. No loop is declared (OA 781). The
# control lints a copy of ccv_ooe with mgl arriving a stage after the grant
# register (sched_mgl at 10): the lint must call it a back edge at u_mempl.
l23d=$(mktemp -d)
sed 's/\bsched_mgl_cq08h\b/sched_mgl_cq10h/g' rtl/ooe/ccv_ooe.sv >"$l23d/ccv_ooe.sv"
l23o=$(python3 tools/lint-rtl.py --signer-path=rtl/ooe/ccv_ooe.sv "$l23d/ccv_ooe.sv" 2>&1)
if grep -q "u_mempl (ooe_mempl): output mv_cq03h .* depends on input mgl_cq01h .* a back edge" <<<"$l23o"; then
  say "  control mgl-late (ccv_ooe u_mempl frame, CCV-L23)" "caught"
else
  say "  control mgl-late (ccv_ooe u_mempl frame, CCV-L23)" "MISSED"; fail=1
fi
rm -rf -- "${l23d:?}"
# Several writers of one input (OA-630): the check's own fixture passes and
# its three controls (a writer dropped, two swapped, one a stage off) fail.
if python3 test/ooe/check-xloop-lag.py --selftest >/dev/null; then
  say "  controls writer-drop, writer-swap, writer-lag (several-writer loops)" "caught"
else
  say "  controls writer-drop, writer-swap, writer-lag (several-writer loops)" "MISSED"
  python3 test/ooe/check-xloop-lag.py --selftest | tail -4; fail=1
fi
exit $fail
