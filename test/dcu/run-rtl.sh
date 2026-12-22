#!/usr/bin/env bash
# DI's DCU RTL benches under Verilator, assertions on (docs/dcu-impl.md; MA's
# Phase 2 slice 1, DCU tab rev 82): each module against its value model, at
# the sizes its units use. One PASS line each; any failure fails the run.
#   ccv_dcu: the interim block top (DI-270, OA 522 form): its generator
#            (test/dcu/gen-interim-top.py) writes rtl/dcu/ccv_dcu.sv and
#            ccv_dcu.tp.txt unchanged from test/dcu/interim_top_conn.py, it
#            lints whole under Verilator -Wall with every child, and its
#            control wide (one connection a bit too wide) is refused
#   dcu_wake: test/dcu/wake_tb.cpp, DCU's outbound wakes against the OR
#            of last cycle's terms and every valid woken CCV_WAKE_LAT ahead,
#            and its control nowb (the writeback buffer's term dropped, MA
#            rev 498 (2)), which must fail
#   dcu_mon: test/dcu/mon_tb.cpp, the MWAIT monitor (PF-64: arm, the
#            write ports' compare, find-first wake, clear; DI-233) against
#            its value model, and its control build noprb (the probe port's
#            compare dropped), which must fail
#   dcu_pf_tin: test/dcu/pf_tin_tb.cpp, the prefetcher's train intake (a
#            slot a bank, round robin; DI-204, DI-205), and its control
#            fixed (a fixed-priority pick), which must fail
#   dcu_pf_bq: test/dcu/pf_bq_tb.cpp, the prefetcher's bank queues (four
#            lines a bank in order, duplicate and full drops; DI-210), and
#            its control nodup (no duplicate check), which must fail
#   dcu_pf_st: test/dcu/pf_st_tb.cpp, the prefetcher's stream table (A's
#            match, B's pick, C's update, with the forwards from B and C;
#            DI-204 (2), MA rev 539; next' and the trigger, MA rev 543 (A)),
#            and its controls nofwd (the pick without the forwards) and
#            nolfwd (next' without its forwards), and its control build rfwd
#            (a refused trigger's end forwarded, MA rev 545) and fm1 (the
#            first trigger at one degree, not FIRST_MUL's two, MA rev 549),
#            which must fail
#   dcu_pf_seq: test/dcu/pf_seq_tb.cpp, the prefetcher's sequencer (one
#            trigger expanding, SEQ_TRIGS-1 waiting in FIFO order, at 4 and
#            at 8, sfull refusing a trigger in dcu_pf_st; the page bound; MA
#            revs 543, 544, 547), and its control
#            build noif (sfull without the triggers on their way), which must
#            trip pf_seq_no_overrun
#   dcu_pfcfg: test/dcu/pfcfg_tb.cpp, the prefetcher's registers on
#            ccv_cru_dcu_cfg (MA rev 520, 528; MA-72 (3)) against a model of
#            the DCU model's cfgAccess, and its control noclamp (the fields
#            unclamped), which must fail
#   dcu_cap: test/dcu/cap_tb.cpp, one request slot's capture and its channel
#            credit, and its controls early (the payload taken with its
#            valid) and dropcrd (CCV_CTL_CAP_DROP_NO_CREDIT), which must fail
#   dcu_cred: test/dcu/cred_tb.cpp, ccv_dcu_miu_cred's valid a cycle, and its payload two,
#            after the banks' entry and store-data returns (MA 636 (2)),
#            and its controls nodelay (the bits expected as they arrive) and samepay (the payload in its valid's cycle),
#            which must fail, and entonly (CCV_CTL_CRED_ENT_ONLY), which must
#            trip cred_valid_is_or
#   dcu_btag: test/dcu/btag_tb.cpp, one bank's tag RFs and compare, and its
#            controls highest (the highest slot picked), xbusy (a relook taken
#            beside a lead) and wbr (a same-edge
#            write seen by the read), which must fail
#   dcu_bctl: test/dcu/bctl_tb.cpp, one bank's controller (fold compare,
#            grants, wait queue, aging, fix, PLRU, entry returns), and its
#            controls flat (the model puts a new lookup ahead of the re-read),
#            order (a miss presented past its bank's waiter)
#            and nofree (a dropped access keeps its entry), which must fail;
#            with its data SRAMs (DI-87 (1)(a)) against a model of the arrays,
#            and its control wdsel (a fill writes the next buffer's line, DI-88)
#   dcu_bdat: test/dcu/bdat_tb.cpp, one bank's read side (the flop behind the
#            macro, the recomputed check bits, the CE/UE event; DI-85, DI-87),
#            and its controls noxor (the stored check bits left out of the
#            syndrome), cefirst (a CE named over a UE), ce2any (a UE asking
#            for a CE's second answer) and fixce (dcu_fix's read raising the
#            CE it rewrites again, MA rev 498 (1)(f)), which must fail
#   dcu_mshr: test/dcu/mshr_tb.cpp, one bank's miss buffers (merge, allocate,
#            wait, bank order, the MLC offers and their payload, a fill's
#            entry read, other banks' fills and frees), built at banks 0 and
#            5 (MA-34), and its controls nomerge (dcu-mshr-nomerge), order
#            (dcu-miss-reorder) and early (a miss offered at its own D2, not
#            a cycle on: DI-66), pfnores (a check that ignores RESERVE),
#            pfkeep (a merge leaving an entry a prefetch's) and pfnodemand (a
#            prefetch head before a demand one; DI-232), which must fail, and
#            twolook (two live lookups to the bank, MIU's pass-wins-bank),
#            which must fail mshr_one_lookup
#   dcu_rslot: test/dcu/rslot_tb.cpp, one rsp slot's 20:1 route (DCU tab
#            rev 216: the banks' flops behind the macro, the fill buffers
#            and, MA rev 498 (3)(v), the banks' dcu_bstm into the payload,
#            behind dcu_rarb's lead), and its controls nolead
#            (CCV_CTL_RSLOT_NO_LEAD) and bstmraw (CCV_CTL_RSLOT_BSTM_RAW),
#            which must fail
#   dcu_rarb: test/dcu/rarb_tb.cpp, the response slots at D3 and the
#            re-read's go at L-5 (DCU tab rev 216, MA-67; DI-142 to DI-148:
#            own-slot answers, then aged late answers, fill answers oldest
#            buffer first, the other late answers; a slot's credit checked
#            after the choice; the go's slot and its promise), and its
#            controls rbf (CCV_CTL_RARB_REREAD_BEFORE_FILL) and leaduncounted
#            (CCV_CTL_RARB_LEAD_UNCOUNTED, DI-169 (a)) and ackcollide
#            (CCV_CTL_RARB_ACK_COLLIDE, DI-189 (6): the store's ack lane, a
#            second request a bank, dropped beside its bank's answer), which
#            must fail
#   dcu_park: test/dcu/park_tb.cpp, one bank's parked answers (DCU tab rev
#            219, "Where the park, pin and level sit"; DI-153's write stages:
#            the entries, the merge, the re-read request and its go, the cap,
#            the old bit, the pins with their write-in rows), at the params'
#            k + i, and at k + i = 6 with the cap seen a cycle late (R = 7,
#            DI-153 (5)); its controls pinbypass (park-pin-bypass) and capce
#            (park-cap-ignores-ce), which must fail
#   dcu_fill_mpick: test/dcu/mpick_tb.cpp, dcu_fill's cross-bank picks
#            (g_mpick, folded in from dcu_mpick: DI-67) (the retry grant
#            and its D2 port, the MLC send, its credits and payload), and its
#            controls retry (the lowest offering bank granted), age (the
#            lowest bank's head sent), pass (last cycle's bank not passed
#            over), credit (last cycle's send not counted) and pfirst (a
#            prefetch's head ordered with the demands', MA-70), which must fail
#   dcu_fill: test/dcu/fill_tb.cpp, the fill buffers (capture, encode, the
#            write request, answers owed, the free's credit and entry), and its
#            controls nowait (freed with answers owed) and highest (the
#            highest free buffer taken), which must fail
#   dcu_fix: test/dcu/fix_tb.cpp, the CE rewrite (the CE's intake, one
#            rewrite held and one pending, the read and write requests, the
#            line corrected and re-encoded, the cancels), and its controls
#            nocancel (CCV_CTL_FIX_NOCANCEL) and three (CCV_CTL_FIX_THREE,
#            caught by fix_two), which must fail; dcu_bctl's control
#            fixnokill (CCV_CTL_BCTL_FIX_NOKILL) must fail too
#   dcu_bstd: test/dcu/bstd_tb.cpp, one bank's store-data entries (the
#            lead's pick, the RFs' write, the masks, the free list, reads,
#            frees and std_ret), and its controls highest
#            (CCV_CTL_BSTD_HIGHEST) and dropwrite (CCV_CTL_BSTD_DROPWRITE),
#            which must fail, and freeread (the bench frees an entry in its
#            read's grant cycle), caught by bstd_free_read
#   dcu_bord: test/dcu/bord_tb.cpp, one bank's store bookings (bk, bh, bw,
#            the write's {set, way}, the store-data read at G + 2 and the
#            free at the write) and dirty bits, at the gap and at 6, and its
#            controls nodirty (CCV_CTL_BORD_NODIRTY) and three
#            (CCV_CTL_BORD_THREE), which must fail, and busy (an access
#            before a booked write), caught by bord_write_busy
#   dcu_bstm: test/dcu/bstm_tb.cpp, one bank's store merge (each word
#            corrected, the store's bytes over it, encoded; the UE and CE),
#            and a CE re-read through it unmerged (MA rev 498 (3)(v)),
#            and its controls nofix (CCV_CTL_BSTM_NOFIX), whole
#            (CCV_CTL_BSTM_WHOLE) and crmerge (CCV_CTL_BSTM_CR_MERGE), which
#            must fail, and close (two reads a cycle apart), caught by
#            bstm_gap
#   dcu_wb: test/dcu/wb_tb.cpp, the writeback buffers (offers round robin
#            over the banks with a victim, the read, each word corrected,
#            the UE's free, sends and the wait bound), and its controls
#            nofix (CCV_CTL_WB_NOFIX), fixed (CCV_CTL_WB_FIXED), early
#            (CCV_CTL_WB_EARLY) and nowait (CCV_CTL_WB_NOWAIT), which must
#            fail, unoffered (a bank reads unoffered), caught by
#            wb_read_offered, held (btag pulses the bank the cycle after the
#            victim's), caught by wb_victim_held, and invalid (the victim's
#            pulse not valid), caught by wb_victim_valid
#   dcu_prb: test/dcu/prb_tb.cpp, the probe buffers (capture, the look
#            and its wait for a fill, the offer to the line's bank, the done,
#            the ack in finish order with its credits and data), and its
#            controls nodirty (CCV_CTL_PRB_NODIRTY), fixed (CCV_CTL_PRB_FIXED)
#            and nofw (CCV_CTL_PRB_NOFW), which must fail, and untaken (a bank
#            sends a done for a buffer it never took), caught by
#            prb_done_in_bank
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/dcu-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
bench() {   # name, build command..., then the run's argv after --
  local name=$1; shift
  local build=() run=()
  while [ "$1" != -- ]; do build+=("$1"); shift; done; shift; run=("$@")
  if ! "${build[@]}" >"$B/$name.build.log" 2>&1; then
    say "$name" "FAIL (build; $B/$name.build.log)"; fail=1; return
  fi
  if "${run[@]}" >"$B/$name.log" 2>&1 && grep -q ": PASS$" "$B/$name.log"; then
    say "$name" "PASS ($(grep -o '[0-9]* values checked' "$B/$name.log" | head -1))"
  else
    say "$name" "FAIL ($B/$name.log)"; tail -5 "$B/$name.log" | sed 's/^/    /'; fail=1
  fi
}
control() {   # unit, control, bench options...: the bench must fail with mismatches
  local u=$1 c=$2; shift 2
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" "$@" >"$B/$u.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
# A control build or option the bench must fail with an assertion's name.
asserts() {   # name, unit, assertion, bench options...
  local n=$1 u=$2 a=$3; shift 3
  if test/dcu/cg-build.sh "$u" "$B/$u" >"$B/$u.build.log" 2>&1 &&
     ! "$B/$u/tb" "$@" >"$B/$u.$n.log" 2>&1 &&
     grep -q "$a failed" "$B/$u.$n.log"; then
    say "$u control $n" "caught"
  else
    say "$u control $n" "NOT CAUGHT ($B/$u.$n.log)"; fail=1
  fi
}
bench dcu_cap test/dcu/cg-build.sh dcu_cap "$B/dcu_cap" -- "$B/dcu_cap/tb"
for seed in 1 2; do
  bench "dcu_pf_tin seed $seed" test/dcu/cg-build.sh dcu_pf_tin "$B/dcu_pf_tin" -- "$B/dcu_pf_tin/tb" --seed $seed
done
control dcu_pf_tin fixed
for seed in 1 2; do
  bench "dcu_pf_bq seed $seed" test/dcu/cg-build.sh dcu_pf_bq "$B/dcu_pf_bq" -- "$B/dcu_pf_bq/tb" --seed $seed
done
control dcu_pf_bq nodup
for seed in 1 2; do
  bench "dcu_pf_st seed $seed" test/dcu/cg-build.sh dcu_pf_st "$B/dcu_pf_st" -- "$B/dcu_pf_st/tb" --seed $seed
done
control dcu_pf_st nofwd
control dcu_pf_st nolfwd
test/dcu/cg-build.sh dcu_pf_st_rfwd "$B/dcu_pf_st_rfwd" >"$B/dcu_pf_st_rfwd.build.log" 2>&1
control dcu_pf_st_rfwd rfwd --seed 1
test/dcu/cg-build.sh dcu_pf_st_fm1 "$B/dcu_pf_st_fm1" >"$B/dcu_pf_st_fm1.build.log" 2>&1
control dcu_pf_st_fm1 fm1 --seed 1
asserts sfull_ignored dcu_pf_st_sfi pf_st_sfull_refused --seed 1   # CCV-L23 guard, u_pf_st.sfull (DI-273)
for seed in 1 2; do
  bench "dcu_pf_seq seed $seed" test/dcu/cg-build.sh dcu_pf_seq "$B/dcu_pf_seq" -- "$B/dcu_pf_seq/tb" --seed $seed
done
bench "dcu_pf_seq SEQ_TRIGS 8" test/dcu/cg-build.sh dcu_pf_seq8 "$B/dcu_pf_seq8" -- "$B/dcu_pf_seq8/tb" --seed 1
asserts noif dcu_pf_seq_noif pf_seq_no_overrun --seed 1
for seed in 1 2; do
  bench "dcu_pfcfg seed $seed" test/dcu/cg-build.sh dcu_pfcfg "$B/dcu_pfcfg" -- "$B/dcu_pfcfg/tb" --seed $seed
done
control dcu_pfcfg noclamp
control dcu_pfcfg credlate
for seed in 1 2; do
  bench "dcu_wake seed $seed" test/dcu/cg-build.sh dcu_wake "$B/dcu_wake" -- "$B/dcu_wake/tb" --seed $seed
done
test/dcu/cg-build.sh dcu_wake_nwb "$B/dcu_wake_nwb" >"$B/dcu_wake_nwb.build.log" 2>&1
control dcu_wake_nwb nowb
for seed in 1 2; do
  bench "dcu_mon seed $seed" test/dcu/cg-build.sh dcu_mon "$B/dcu_mon" -- "$B/dcu_mon/tb" --seed $seed
done
test/dcu/cg-build.sh dcu_mon_nprb "$B/dcu_mon_nprb" >"$B/dcu_mon_nprb.build.log" 2>&1
control dcu_mon_nprb noprb
control dcu_cap early
test/dcu/cg-build.sh dcu_cap_dcrd "$B/dcu_cap_dcrd" >"$B/dcu_cap_dcrd.build.log" 2>&1
control dcu_cap_dcrd dropcrd
bench dcu_cred test/dcu/cg-build.sh dcu_cred "$B/dcu_cred" -- "$B/dcu_cred/tb"
control dcu_cred nodelay
control dcu_cred samepay
asserts entonly dcu_cred_eo cred_valid_is_or   # the valid without the store returns
bench dcu_btag test/dcu/cg-build.sh dcu_btag "$B/dcu_btag" -- "$B/dcu_btag/tb"
control dcu_btag highest
control dcu_btag wbr
control dcu_btag xbusy
# Two same-set tag RMWs, the second read in the first's write cycle (DI-25,
# MA rev 234): the first's tag is lost. btag_rmw_rbw catches it first; with
# the assertions off the value model must.
control dcu_btag rmwrbw +ccv_assert_off=1
# The prefetch bits (DI-231): the model without the bypass (the bit the D0
# read saw) must differ; a lost clear made anyway (the model clears a
# held clear's bit) must too.
control dcu_btag pfnobyp
control dcu_btag pfheld
# Seeds 2, 5 and 7. Under the store read's pin check (MA rev 578 (4); a
# cycle's wait after ga loads) an idle bank with a prefetch head shown is
# rarer, so the bench's head now leaves without a pop 1 cycle in 20, not 48,
# to keep pf_head_left met in every run; every bin is still required.
# Seed 3 for 2 since the EvictR's lag 2 (MA rev 592), under which seed 2's
# meets no pf_head_left.
# The same seeds again with the victim's stimulus (--vf, MA rev 569): a
# no-lookup stretch whose prefetch head leans to a dirty victim's set, with
# pf_check_victim required. Only these runs and control novf carry it, so
# every other run and control keeps its stimulus and seeds.
for seed in 3 5 7; do
  bench "dcu_bctl seed $seed" test/dcu/cg-build.sh dcu_bctl "$B/dcu_bctl" -- "$B/dcu_bctl/tb" --seed $seed
  bench "dcu_bctl vf seed $seed" true -- "$B/dcu_bctl/tb" --seed $seed --vf
done
# Bank 5's run (MA 649: the strap bank_cr00h tied at 5, the same netlist): the
# bench drives bank 5's traffic and the other banks' noise around it, at the
# default run's seeds.
for seed in 3 7; do
  bench "dcu_bctl bank 5 seed $seed" test/dcu/cg-build.sh dcu_bctl_bk5 "$B/dcu_bctl_bk5" -- \
    "$B/dcu_bctl_bk5/tb" --seed $seed
done
# Flood seeds 1 and 3: under the store-read hold (MA rev 575) seed 2's
# stimulus no longer meets a margin re-read; every bin is still required.
for seed in 1 3; do
  bench "dcu_bctl flood seed $seed" true -- "$B/dcu_bctl/tb" --seed $seed --flood
done
# dcu_park's old bit (MA rev 569 (4c)) in runs of its own: it holds store
# reads on the bank, so the seeded controls keep the stimulus they were
# picked against. Seeds 2 and 3: under the early store hold (MA rev 578
# (3)) seed 1's stimulus never shows the prefetcher a head that leaves.
# Seed 6 for 2 since the EvictR's lag 2, under which seed 2's meets none.
for seed in 3 6; do
  bench "dcu_bctl old seed $seed" true -- "$B/dcu_bctl/tb" --seed $seed --old
done
# Seed 2: under the store-read hold, seed 1's meets no margin re-read.
bench "dcu_bctl old flood" true -- "$B/dcu_bctl/tb" --seed 2 --old --flood
# The park's re-read (MA revs 565-579): dcu_park's want, rarb's go, the bank
# held free for it and bkw and fhq withholding the go, in runs of their own
# (the park bins are required under --park). Seeds 2 and 3, and 3 under
# the flood: under the early store hold seed 1's meets no pf_head_left.
# Seeds 3 and 5, flood seed 4, since the EvictR's stimulus (DI-256: a dirty
# victim's read and dcu_wb's offer), under which seed 2's meets no bypass
# and flood seed 3's no pf_head_left. Flood seed 6 since the lag 2, under
# which seed 4's meets no pf_head_left.
for seed in 3 5; do
  bench "dcu_bctl park seed $seed" true -- "$B/dcu_bctl/tb" --seed $seed --park
done
bench "dcu_bctl park flood" true -- "$B/dcu_bctl/tb" --seed 6 --park --flood
# One set, two and four (MA rev 566, DI-243): every fill's victim pick
# contends for the same sets, where the bound 4(NFW-1)+2 = 14 from F+2 holds
# only if a payload yields its snapshot to an older same-set waiter (the
# bins fill_held_waiter and fill_held_handoff; bctl_snap_wait and the model's
# bound check both CHECK 14).
for st in 1 2 4; do
  for seed in 1 2 3 4; do
    bench "dcu_bctl sets $st seed $seed" true -- "$B/dcu_bctl/tb" --sets $st --seed $seed
  done
done
control dcu_bctl flat
control dcu_bctl nofree
control dcu_bctl order
control dcu_bctl unheld
control dcu_bctl nomargin
# Tag-stale marking off in the RTL and the model (DI-70): a lookup reads a
# way its line has left, which the bench's access check must catch.
# (The assertions off: once the bench has diverged, the outcomes it drives
# no longer fit the RTL, and bctl_outcome_d3 would stop the run before its
# count; the access check is the first mismatch either way.)
test/dcu/cg-build.sh dcu_bctl_nst "$B/dcu_bctl_nst" >"$B/dcu_bctl_nst.build.log" 2>&1
control dcu_bctl_nst nostale +ccv_assert_off=1
# The stale window W alone in the RTL and the model, where dcu_btag writes
# the tag at W+1 (DI-72): a lookup reads its old tag at W+1, and the access
# check must catch it (assertions on: no assertion stops the run first).
test/dcu/cg-build.sh dcu_bctl_nrw "$B/dcu_bctl_nrw" >"$B/dcu_bctl_nrw.build.log" 2>&1
control dcu_bctl_nrw narrow
# A loser whose set is in the no-park window at its own D2 queued fresh, in
# the RTL and the model (DI-232): granted at D2 + 1 it reads at the pick, past
# the reads the pick keeps out, and the model's victim check must catch the
# read the window should have stopped ("a read answered from a fill's victim
# inside the no-park window", the data hazard DI-241 (6) asked for). Since MA
# rev 575's store hold the random run never meets that loser with the FIFO
# empty (behind a queue the window's head check holds, the tag-stale marking
# at the fill's W catches it), so --nsd aims a fill's lead at the set of a D2
# hit that lost with the FIFO empty (MA rev 578 (6)); the unmutated RTL
# passes the same runs, with np_d2_loser_empty required (seeds 5 and 6:
# under the pin check's wait seeds 1 to 4 meet no bypass; 17 and 20 since
# the EvictR's stimulus, under which 1 to 16 meet none; 18 and 22 since its
# lag 2, under which 5, 11, 15, 18, 22 and 28 are the first of 1 to 30 to
# meet one: bypass under --nsd is a few in 80000 cycles).
for seed in 18 22; do
  bench "dcu_bctl nsd seed $seed" true -- "$B/dcu_bctl/tb" --seed $seed --nsd
done
test/dcu/cg-build.sh dcu_bctl_nsd "$B/dcu_bctl_nsd" >"$B/dcu_bctl_nsd.build.log" 2>&1
control dcu_bctl_nsd no_nsd --nsd --seed 2 +ccv_assert_off=1   # seed 1 before the pin check's stimulus change (MA rev 578 (4))
# A payload that snapshots past an older same-set waiter, in the RTL and
# the model (MA rev 566, DI-243): the waiter's checks go to newer slots, and
# on one set it waits past 14, which the model's bound and bctl_snap_wait
# must each catch. Seed 84 since the EvictR's lag 2 (MA rev 592): its ways
# stay reserved a cycle longer, and the skipped waiter mostly finds every
# way reserved first, a pin wait (MA rev 408) the bound excuses; 84 is the
# only one of seeds 1 to 200 on one set (and 1 to 12 on 2, 4 and 8) where
# it waits past 14 without one.
test/dcu/cg-build.sh dcu_bctl_pnh "$B/dcu_bctl_pnh" >"$B/dcu_bctl_pnh.build.log" 2>&1
control dcu_bctl_pnh pay_nohold --sets 1 --seed 84 +ccv_assert_off=1   # seed 6 before lag 2, 7 before MA rev 575's hold, 8 before rev 578 (3)'s, 18 before (4)'s
asserts pay_nohold dcu_bctl_pnh bctl_snap_wait --control pay_nohold --sets 1 --seed 84
# Stale marks on the offer, not the confirmed grant (DI-73, MA rev 240): a
# spare read marks its set, and the extra relooks must show against the model
# (under flood, where spare reads are many; the assertions off, as
# bctl_outcome_d3 names it first).
test/dcu/cg-build.sh dcu_bctl_mcm "$B/dcu_bctl_mcm" >"$B/dcu_bctl_mcm.build.log" 2>&1
control dcu_bctl_mcm mc_mark --seed 1 --flood +ccv_assert_off=1
# Reads on a fill's victim answer in the no-park window (DI-158, MA rev 465
# (b)): the RTL's window off and the model's too, so that only the bench's
# window check (no answer from a victim from its check to its write) must
# catch it.
test/dcu/cg-build.sh dcu_bctl_vhp "$B/dcu_bctl_vhp" >"$B/dcu_bctl_vhp.build.log" 2>&1
control dcu_bctl_vhp victim_hit_parks
# The rewrite's cancel (DCU tab, slice 2 part 3): a write landing on the
# fix's row after its read makes its granted write a read; ignored, the
# bench's model of dcu_bctl's fix payload must catch it.
test/dcu/cg-build.sh dcu_bctl_fnk "$B/dcu_bctl_fnk" >"$B/dcu_bctl_fnk.build.log" 2>&1
control dcu_bctl_fnk fixnokill
# The prefetch check's held bit (DI-245, MA rev 568): a check whose line is
# live in a writeback buffer is held (khd) and dropped; tied to 0, the
# bench's model of k2's compare must catch it.
test/dcu/cg-build.sh dcu_bctl_khd0 "$B/dcu_bctl_khd0" >"$B/dcu_bctl_khd0.build.log" 2>&1
control dcu_bctl_khd0 khd0
# CCV-L23 guards on the interim top's cross-module loops (MA 631/632; DI-273):
# each assertion is the reader's check that its loop is honoured, with a build
# that ignores the input it guards.
asserts khd_wb dcu_bctl_khd0 bctl_khd_wb --seed 1
asserts store_nobook dcu_bctl_snb bctl_store_booked --seed 1
asserts mue_ignored dcu_bctl_mui bctl_mue_withholds --seed 1
asserts nocap dcu_bctl_ncp bctl_cap_holds --seed 1
# The victim's hold (MA rev 569): a check of a dirty victim's set whose k2
# falls after the victim left the tags but before dcu_wb shows it live is
# held; with no hold, the bench's model of k2's compare must catch it.
test/dcu/cg-build.sh dcu_bctl_novf "$B/dcu_bctl_novf" >"$B/dcu_bctl_novf.build.log" 2>&1
control dcu_bctl_novf novf --vf
# Every victim taken as clean (DI-256): a dirty victim's fill writes with no
# EvictR read before it, which the model's grants and vr/evr must catch.
test/dcu/cg-build.sh dcu_bctl_clv "$B/dcu_bctl_clv" >"$B/dcu_bctl_clv.build.log" 2>&1
control dcu_bctl_clv clean_victim +ccv_assert_off=1   # (the assertions off: the stream diverges past the first fill)
test/dcu/cg-build.sh dcu_bctl_wcki "$B/dcu_bctl_wcki" >"$B/dcu_bctl_wcki.build.log" 2>&1
control dcu_bctl_wcki wckignored --seed 1 +ccv_assert_off=1   # assertions off: since MA rev 578 (4)'s stimulus bctl_wpin_store fires first
# The store-read hold (MA rev 575): a store read granted while a late
# answer is before its rarb decision. The assertion names it, and with the
# assertions off the bench's value model (which holds) catches it.
asserts store_nohold dcu_bctl_snh bctl_store_hold --seed 1
control dcu_bctl_snh store_nohold --seed 1 +ccv_assert_off=1
# The store read's pin check (MA rev 578 (4)): a store read granted while
# dcu_park pins its own line (spin ignored) meets the pin at its write, W.
# bctl_wpin_store names it, and with the assertions off the bench's model
# (which holds the read, store_pin_wait) catches it. The assertion on seed
# 2 since the EvictR's lag 2 (MA rev 592), under which seed 1's mutation
# trips bctl_fill_slot first; the model catches it on seeds 1 to 16.
asserts store_nopin dcu_bctl_snp bctl_wpin_store --control store_nopin --seed 2
control dcu_bctl_snp store_nopin --seed 1 +ccv_assert_off=1
# The park's want holding the bank free (MA revs 576-579): without it a
# grant meets the go at the bank. bctl_park_go_free names it, and with the
# assertions off the bench's model (which yields to the go) catches it.
asserts park_unheld_go dcu_bctl_pgu bctl_park_go_free --park --seed 1
control dcu_bctl_pgu park_unheld --park --seed 1 +ccv_assert_off=1
# The old-park store hold (MA rev 569 (4c), rev 467 (3)): dcu_park's old
# bit holds every new store read on the bank until the entry's go; ignored,
# the bench's model of the store waiter must catch the read that went.
test/dcu/cg-build.sh dcu_bctl_pos "$B/dcu_bctl_pos" >"$B/dcu_bctl_pos.build.log" 2>&1
control dcu_bctl_pos park_old_stores --old +ccv_assert_off=1
# The re-read held behind a booking (DI-188, DI-240 (a1)): granted beside bh
# or bw, a re-read meets the booked write at the bank; the bench's model
# (the assertions off) and bctl_book_free must each catch it.
test/dcu/cg-build.sh dcu_bctl_rbk "$B/dcu_bctl_rbk" >"$B/dcu_bctl_rbk.build.log" 2>&1
control dcu_bctl_rbk reread_book +ccv_assert_off=1
asserts reread_book dcu_bctl_rbk bctl_book_free --seed 1
# The held fill ahead of the re-read (MA rev 565: booked write, held fill,
# re-read, aged waiter): a re-read granted into a held fill's cycle; the
# bench's model must catch it.
test/dcu/cg-build.sh dcu_bctl_rhd "$B/dcu_bctl_rhd" >"$B/dcu_bctl_rhd.build.log" 2>&1
control dcu_bctl_rhd reread_held +ccv_assert_off=1
# The write's fields held across an other slot's payload (DI-242): held only
# while that payload leaves the slot's mwq bit (its set against the write's)
# as it was. The control keeps the group held, mwq stale: bctl_wf_held_mwq
# fires, and with the assertions off the stale margin shows against the model.
test/dcu/cg-build.sh dcu_bctl_wfo "$B/dcu_bctl_wfo" >"$B/dcu_bctl_wfo.build.log" 2>&1
control dcu_bctl_wfo wf_other --seed 1 +ccv_assert_off=1
asserts wf_other_mwq dcu_bctl_wfo bctl_wf_held_mwq --seed 1
# The re-read a booking or a held fill keeps waiting (DI-240, MA rev 565),
# out of the victim pick (DI-158): without it, a fill may pick the held
# re-read's way and the re-read answers from the victim inside the no-park
# window; the bench must catch it. Seed 2 met the window check before MA
# rev 566's payload hold (DI-243); with the hold no default seed 1-24 (or
# flood 1-12) meets the held re-read at a pick. On four sets (seed 6; eight
# sets, seed 3) the pick takes the held re-read's way, which the bench's
# victim pick keeps out: its fill write's {set, way} check catches it.
test/dcu/cg-build.sh dcu_bctl_exh "$B/dcu_bctl_exh" >"$B/dcu_bctl_exh.build.log" 2>&1
control dcu_bctl_exh exm_held --sets 4 --seed 11   # eight sets, seed 9, under MA rev 575's hold; four, 6, under rev 578 (3)'s; eight, 1, under (4)'s; four, 11, under the EvictR's lag 2 (the only one of sets 1, 2, 4, 8 by seeds 1-12)
# The lead's same-set order (DI-189 (1), MA rev 513 (iii)): the compare
# skips the hit FIFO (bord-lead-bypass), so a lead takes the bank past an
# older store of its set: the bench's model (the assertions off) and
# bctl_lead_order must each catch it.
test/dcu/cg-build.sh dcu_bctl_lb "$B/dcu_bctl_lb" >"$B/dcu_bctl_lb.build.log" 2>&1
control dcu_bctl_lb lead_bypass +ccv_assert_off=1
asserts lead_bypass dcu_bctl_lb bctl_lead_order --seed 1
# The flopped bookings' G + 2 term (DI-190 (C), MA rev 516 (ii)): dropped,
# a lead passes a booking in its first cycle; the bench's model (the
# assertions off) and bctl_book_seen must each catch it.
test/dcu/cg-build.sh dcu_bctl_ng2 "$B/dcu_bctl_ng2" >"$B/dcu_bctl_ng2.build.log" 2>&1
control dcu_bctl_ng2 no_g2 --seed 2 +ccv_assert_off=1   # seed 4 before the store hold (MA rev 575); seeds 1 and 8 before MA rev 565's order
asserts no_g2 dcu_bctl_ng2 bctl_book_seen --seed 1
# A store lead keeps its access but answers nothing (DI-189 (5), MA rev 515
# (i)): with the kind's suppression dropped it answers at D3 as a load
# would; the bench's model and bctl_store_no_answer must each catch it.
test/dcu/cg-build.sh dcu_bctl_san "$B/dcu_bctl_san" >"$B/dcu_bctl_san.build.log" 2>&1
control dcu_bctl_san store_answer +ccv_assert_off=1
asserts store_answer dcu_bctl_san bctl_store_no_answer --seed 1
# The reservation held through W (DI-43): released at the grant instead, two
# fills take one way.
asserts rel_at_grant dcu_bctl_rel bctl_one_fill_per_way --seed 1
# The fold table's port (DI-46): its head written over a fill's write; a held
# fill that yields every time (starved under a flood of port writes); a
# credit the queue has no entry for.
asserts port_nowait dcu_bctl_pnw bctl_ft_one_writer --seed 1
# (under the flood: without it the bench's model, which never yields twice,
# hands a slot back before the held bound, and another assertion fires
# first; seed 1 at gap 6, where seed 3 meets bctl_outcome_stray first;
# seed 3 under the early store hold, where seed 1 meets bctl_fill_slot first;
# seed 4 under the pin check (MA rev 578 (4)), where seeds 1-3 meet
# bctl_wpin_store first; unmutated, flood seeds 1-10 never fire it)
asserts always_yield dcu_bctl_ayl bctl_fill_held_wait --seed 4 --flood
asserts credit_plus dcu_bctl bctl_port_overflow --seed 1 --flood --control credit_plus
asserts rmw_rbw dcu_btag btag_rmw_rbw --control rmwrbw
# A fill's write takes the next buffer's line (DI-88): the arrays' model
# must catch the word read back.
test/dcu/cg-build.sh dcu_bctl_wds "$B/dcu_bctl_wds" >"$B/dcu_bctl_wds.build.log" 2>&1
control dcu_bctl_wds wdsel --seed 1
for seed in 1 2 3; do
  bench "dcu_bdat seed $seed" test/dcu/cg-build.sh dcu_bdat "$B/dcu_bdat" -- "$B/dcu_bdat/tb" --seed $seed
done
test/dcu/cg-build.sh dcu_bdat_nx "$B/dcu_bdat_nx" >"$B/dcu_bdat_nx.build.log" 2>&1
control dcu_bdat_nx noxor
test/dcu/cg-build.sh dcu_bdat_cf "$B/dcu_bdat_cf" >"$B/dcu_bdat_cf.build.log" 2>&1
control dcu_bdat_cf cefirst
test/dcu/cg-build.sh dcu_bdat_c2 "$B/dcu_bdat_c2" >"$B/dcu_bdat_c2.build.log" 2>&1
control dcu_bdat_c2 ce2any
test/dcu/cg-build.sh dcu_bdat_fc "$B/dcu_bdat_fc" >"$B/dcu_bdat_fc.build.log" 2>&1
control dcu_bdat_fc fixce
test/dcu/cg-build.sh dcu_bdat_er "$B/dcu_bdat_er" >"$B/dcu_bdat_er.build.log" 2>&1
control dcu_bdat_er evraise
for seed in 1 2 3; do
  bench "dcu_mshr seed $seed" test/dcu/cg-build.sh dcu_mshr "$B/dcu_mshr" -- "$B/dcu_mshr/tb" --seed $seed
done
for seed in 1 2; do
  bench "dcu_mshr bank 5 seed $seed" test/dcu/cg-build.sh dcu_mshr_bk5 "$B/dcu_mshr_bk5" -- \
    "$B/dcu_mshr_bk5/tb" --seed $seed
done
control dcu_mshr nomerge
control dcu_mshr order
control dcu_mshr early
control dcu_mshr pfnores
control dcu_mshr pfkeep
control dcu_mshr pfnodemand
asserts twolook dcu_mshr mshr_one_lookup --control twolook
for seed in 1 2 3; do
  bench "dcu_fill_mpick seed $seed" test/dcu/cg-build.sh dcu_fill_mpick "$B/dcu_fill_mpick" -- "$B/dcu_fill_mpick/tb" --seed $seed
done
control dcu_fill_mpick retry
control dcu_fill_mpick age
control dcu_fill_mpick pass
control dcu_fill_mpick credit
control dcu_fill_mpick pfirst
for seed in 1 2 3; do
  bench "dcu_fill seed $seed" test/dcu/cg-build.sh dcu_fill "$B/dcu_fill" -- "$B/dcu_fill/tb" --seed $seed
done
control dcu_fill nowait
control dcu_fill highest
for seed in 1 2 3; do
  bench "dcu_rslot seed $seed" test/dcu/cg-build.sh dcu_rslot "$B/dcu_rslot" -- "$B/dcu_rslot/tb" --seed $seed
done
# The slot's control build: its payload gated on last cycle's valid, not
# dcu_rarb's lead; the payload must differ.
test/dcu/cg-build.sh dcu_rslot_nl "$B/dcu_rslot_nl" >"$B/dcu_rslot_nl.build.log" 2>&1
control dcu_rslot_nl nolead
# A dcu_bstm source routed from its bank's raw read (MA rev 498 (3)(v)).
test/dcu/cg-build.sh dcu_rslot_bm "$B/dcu_rslot_bm" >"$B/dcu_rslot_bm.build.log" 2>&1
control dcu_rslot_bm bstmraw
for seed in 1 2 3; do
  bench "dcu_rarb seed $seed" test/dcu/cg-build.sh dcu_rarb "$B/dcu_rarb" -- "$B/dcu_rarb/tb" --seed $seed
done
# The arbiter's control build: a re-read's go while a fill answer is owed
# (the DCU model's dcu-reread-before-fill); the gos must differ.
test/dcu/cg-build.sh dcu_rarb_rbf "$B/dcu_rarb_rbf" >"$B/dcu_rarb_rbf.build.log" 2>&1
control dcu_rarb_rbf rbf
# A fill's lead counted from fcnt (MA on DI-169 (a)): left out, a go takes
# a slot the fill's answers need; the gos must differ.
test/dcu/cg-build.sh dcu_rarb_lu "$B/dcu_rarb_lu" >"$B/dcu_rarb_lu.build.log" 2>&1
control dcu_rarb_lu leaduncounted
# MA on DI-170: a fill holds every go at most CCV_DCU_FILL_HOLD cycles; held
# one more, rarb_fill_hold fails.
asserts hold_one_more dcu_rarb_h1 rarb_fill_hold --seed 1
# The store's ack lane (DI-189 (6), MA's ruling): the second lane dropped,
# an ack beside its bank's answer is lost; the slots must differ.
test/dcu/cg-build.sh dcu_rarb_ac "$B/dcu_rarb_ac" >"$B/dcu_rarb_ac.build.log" 2>&1
control dcu_rarb_ac ackcollide
# MA rev 571 (4a): the go wins its bank. Held by the bank's answer instead
# (the withdrawn free bit's order), the gos must differ.
test/dcu/cg-build.sh dcu_rarb_gb "$B/dcu_rarb_gb" >"$B/dcu_rarb_gb.build.log" 2>&1
control dcu_rarb_gb goblocked
# MA rev 576-579: dcu_bctl's bkw and fhq withhold the go. Granted over
# them, the gos must differ.
test/dcu/cg-build.sh dcu_rarb_gk "$B/dcu_rarb_gk" >"$B/dcu_rarb_gk.build.log" 2>&1
control dcu_rarb_gk gobooked
for seed in 1 2 3; do
  bench "dcu_park seed $seed" test/dcu/cg-build.sh dcu_park "$B/dcu_park" -- "$B/dcu_park/tb" --seed $seed
done
# k + i = 6 (R = 7, DI-153), the cap a cycle late as dcu_bctl takes it.
PARK_G=-GNI=4 PARK_D=-DPARK_NE=6 \
  bench "dcu_park k+i 6 cap lag" test/dcu/cg-build.sh dcu_park "$B/dcu_park6" -- "$B/dcu_park6/tb" --cap-lag 1
test/dcu/cg-build.sh dcu_park_pb "$B/dcu_park_pb" >"$B/dcu_park_pb.build.log" 2>&1
control dcu_park_pb pinbypass
test/dcu/cg-build.sh dcu_park_nc "$B/dcu_park_nc" >"$B/dcu_park_nc.build.log" 2>&1
control dcu_park_nc nocarry
test/dcu/cg-build.sh dcu_park_nl "$B/dcu_park_nl" >"$B/dcu_park_nl.build.log" 2>&1
control dcu_park_nl nolead
test/dcu/cg-build.sh dcu_park_cc "$B/dcu_park_cc" >"$B/dcu_park_cc.build.log" 2>&1
control dcu_park_cc capce
test/dcu/cg-build.sh dcu_park_rc "$B/dcu_park_rc" >"$B/dcu_park_rc.build.log" 2>&1
control dcu_park_rc rrce
# MA on DI-164 (1): one park entry a req_id, and a retiring CE entry drops
# its pin; each assertion caught by its control (a merge never taken, a CE
# entry kept past its second re-read).
asserts park_no_merge dcu_park_nm park_one_entry_per_rid --seed 1
asserts park_ce_keeps dcu_park_ck park_ce_retire_drops_pin --seed 1
for seed in 1 2 3; do
  bench "dcu_fix seed $seed" test/dcu/cg-build.sh dcu_fix "$B/dcu_fix" -- "$B/dcu_fix/tb" --seed $seed
done
# The rewrite's cancel off (a write to its row before its read, or before
# its write is asked): the requests must differ.
test/dcu/cg-build.sh dcu_fix_nc "$B/dcu_fix_nc" >"$B/dcu_fix_nc.build.log" 2>&1
control dcu_fix_nc nocancel
# A third rewrite taken over a held pair (the model's ce-rewrite-unbounded
# CHECK): fix_two must name it.
asserts three dcu_fix_3 fix_two --seed 1
for seed in 1 2 3; do
  bench "dcu_bstd seed $seed" test/dcu/cg-build.sh dcu_bstd "$B/dcu_bstd" -- "$B/dcu_bstd/tb" --seed $seed
done
# The store data's controls (the assertions off: bstd_credit or
# bstd_read_used would stop the run before its count): the highest free
# entry taken, and a dropped store taking an entry; the indexes must differ.
test/dcu/cg-build.sh dcu_bstd_hi "$B/dcu_bstd_hi" >"$B/dcu_bstd_hi.build.log" 2>&1
control dcu_bstd_hi highest +ccv_assert_off=1
test/dcu/cg-build.sh dcu_bstd_dw "$B/dcu_bstd_dw" >"$B/dcu_bstd_dw.build.log" 2>&1
control dcu_bstd_dw dropwrite +ccv_assert_off=1
# A free in its read's grant cycle (the bench's bctl breaks the rule): the
# assertion catches it.
asserts freeread dcu_bstd bstd_free_read --control freeread --seed 1
for seed in 1 2 3; do
  bench "dcu_bstm seed $seed" test/dcu/cg-build.sh dcu_bstm "$B/dcu_bstm" -- "$B/dcu_bstm/tb" --seed $seed
done
test/dcu/cg-build.sh dcu_bstm_nf "$B/dcu_bstm_nf" >"$B/dcu_bstm_nf.build.log" 2>&1
control dcu_bstm_nf nofix
test/dcu/cg-build.sh dcu_bstm_wh "$B/dcu_bstm_wh" >"$B/dcu_bstm_wh.build.log" 2>&1
control dcu_bstm_wh whole
test/dcu/cg-build.sh dcu_bstm_cm "$B/dcu_bstm_cm" >"$B/dcu_bstm_cm.build.log" 2>&1
control dcu_bstm_cm crmerge
# Two merge reads a cycle apart (the bench's bctl breaks the cadence): the
# assertion catches it.
asserts close dcu_bstm bstm_gap --control close --seed 1
for seed in 1 2 3; do
  bench "dcu_bord seed $seed" test/dcu/cg-build.sh dcu_bord "$B/dcu_bord" -- "$B/dcu_bord/tb" --seed $seed
  bench "dcu_bord gap 6 seed $seed" test/dcu/cg-build.sh dcu_bord_g6 "$B/dcu_bord_g6" -- "$B/dcu_bord_g6/tb" --seed $seed
done
# The bookings' controls: a store's write leaving its dirty bit clear, and
# bk ignoring the bookings live (at a gap of 6, where the cadence lets a
# third in; the assertions off, bord_book would stop it first).
test/dcu/cg-build.sh dcu_bord_nd "$B/dcu_bord_nd" >"$B/dcu_bord_nd.build.log" 2>&1
control dcu_bord_nd nodirty
test/dcu/cg-build.sh dcu_bord_3 "$B/dcu_bord_3" >"$B/dcu_bord_3.build.log" 2>&1
control dcu_bord_3 three +ccv_assert_off=1
# An access in the cycle before a booked write (the bench's bctl ignores
# bh): the assertion catches it.
asserts busy dcu_bord bord_write_busy --control busy --seed 1
for seed in 1 2 3; do
  bench "dcu_wb seed $seed" test/dcu/cg-build.sh dcu_wb "$B/dcu_wb" -- "$B/dcu_wb/tb" --seed $seed
done
test/dcu/cg-build.sh dcu_wb_nf "$B/dcu_wb_nf" >"$B/dcu_wb_nf.build.log" 2>&1
control dcu_wb_nf nofix
test/dcu/cg-build.sh dcu_wb_fx "$B/dcu_wb_fx" >"$B/dcu_wb_fx.build.log" 2>&1
control dcu_wb_fx fixed
test/dcu/cg-build.sh dcu_wb_ea "$B/dcu_wb_ea" >"$B/dcu_wb_ea.build.log" 2>&1
control dcu_wb_ea early
test/dcu/cg-build.sh dcu_wb_nw "$B/dcu_wb_nw" >"$B/dcu_wb_nw.build.log" 2>&1
control dcu_wb_nw nowait
# A bank reads a victim with no offer (the bench's bank breaks the
# contract): the assertion catches it.
asserts unoffered dcu_wb wb_read_offered --control unoffered --seed 1
# btag pulses the bank the cycle after the victim's, or the victim's not
# valid (the bench's btag breaks the contract): the assertions catch them.
asserts held dcu_wb wb_victim_held --control held --seed 1
asserts invalid dcu_wb wb_victim_valid --control invalid --seed 1
for seed in 1 2; do
  bench "dcu_prb seed $seed" test/dcu/cg-build.sh dcu_prb "$B/dcu_prb" -- "$B/dcu_prb/tb" --seed $seed
done
for c in nd:nodirty fx:fixed nf:nofw; do
  test/dcu/cg-build.sh "dcu_prb_${c%%:*}" "$B/dcu_prb_${c%%:*}" >"$B/dcu_prb_${c%%:*}.build.log" 2>&1
  control "dcu_prb_${c%%:*}" "${c#*:}"
done
# A bank sends a done for a buffer it never took (the bench's bank breaks
# the contract): the assertion catches it.
asserts untaken dcu_prb prb_done_in_bank --control untaken --seed 1
# The interim top: generated from its table, lint-clean with every child,
# and a connection of the wrong width refused by the generator.
if python3 test/dcu/gen-interim-top.py --check >"$B/ccv_dcu.gen.log" 2>&1; then
  say "ccv_dcu generated from its table" "PASS"
else
  say "ccv_dcu generated from its table" "FAIL ($B/ccv_dcu.gen.log)"; fail=1
fi
if verilator --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-DECLFILENAME -Wno-PINCONNECTEMPTY \
     --top-module ccv_dcu -Irtl/include -Irtl/generated -Irtl/top/ports \
     -y rtl/common -y rtl/macro -y rtl/ctech/sim -y rtl/clk -y rtl/dcu \
     rtl/generated/ccv_params_pkg.sv rtl/ccv_assert_pkg.sv rtl/dcu/ccv_dcu.sv \
     >"$B/ccv_dcu.lint.log" 2>&1 && ! grep -q "ccv_dcu.sv" "$B/ccv_dcu.lint.log"; then
  say "ccv_dcu lint" "PASS"
else
  say "ccv_dcu lint" "FAIL ($B/ccv_dcu.lint.log)"; fail=1
fi
# Control wide: bctl's req_id from a slice a bit too wide.
python3 - "$B/ccv_dcu.wide.py" <<'PY'
import sys
s = open("test/dcu/interim_top_conn.py").read()
s += '\nCONN["bctl.rid_cc02h"] = ("rarb.srid_cc06h[0 +: 33]", "")\n'
open(sys.argv[1], "w").write(s)
PY
if ! python3 test/dcu/gen-interim-top.py --conn "$B/ccv_dcu.wide.py" --check >"$B/ccv_dcu.wide.log" 2>&1 &&
   grep -q "width" "$B/ccv_dcu.wide.log"; then
  say "ccv_dcu control wide" "caught"
else
  say "ccv_dcu control wide" "NOT CAUGHT ($B/ccv_dcu.wide.log)"; fail=1
fi
exit $fail
