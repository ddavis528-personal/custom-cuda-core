#!/usr/bin/env bash
# MI's MIU RTL benches under Verilator, assertions on (docs/miu-impl.md; MA's
# Phase 2, MIU tab rev 147): each module against its value model, at the
# sizes its units use. One PASS line each; any failure fails the run.
#   miu_cap: test/miu/cap_tb.cpp, one address slot's capture, and its
#            control early (the payload taken with its valid), which must fail
#   miu_pair: test/miu/pair_tb.cpp, each address paired with its memop by
#            arrival cycle and lead pipe, and its controls arrival (paired on
#            the arrival slot), lag (a cycle late) and addr-lead (each address
#            on its arrival slot: the addr_lead assertion, MA 642), penlate
#            (miu_form's pen a cycle late) and peslot (slot k's pe as slot
#            k + 1's; MA 706), each of which must fail
#   miu_mq: test/miu/mq_tb.cpp, the memop queue and its lane map, controls slot, discard,
#     ilv (an interleaved lane's word as its sum's), local (a local lane's byte as its sum's)
#     held (blind to A2's dropped pass a cycle on: MA-54's early free, MA rev 588)
#     portfree (a port free kept beside the early free: mq_free_held, MA rev 589)
#     freens (blind to candidate registers past the first NS: MA 704 (c)) and, blind to
#     each other stage's hold (ccv_miu.feedback.json's stale reads), heldpick, heldq,
#     heldmiss, heldmiss1, heldlaunch and heldfail; and, the RTL's own check on
#     those reads, each port group driven a cycle late (pklate, qlate, cvlate,
#     txlate, tvlate, lvlate, dplate, dvlate, rflate: mq_hold_live) and dnport (a
#     done unheld entry sent to a port too: mq_free_once)
#   miu_agu8: test/miu/agu8_tb.cpp, one lane octet's A1 sums and F-ALIGN,
#            O-83's decision (MI-25 (D)), controls xfer (O-80's size ignored),
#            sext (disp unsigned), lane0 (lane d taken as 0), noshift (b
#            from the sum without rbase << 16) and wnoc (the window compare
#            without the carry into bit 16 + k) and amcopy (miu_snd's copy
#            of the active lanes at A2 taken as the neighbour lane's, MA 704
#            (b)); miu_agu8_lc the same at LC = 1,
#            lane 0's line copied for miu_grp (MA rev 209), control lcl1 (lane
#            1's line taken)
#   miu_rcap: test/miu/rcap_tb.cpp, one ccv_dcu_miu_rsp slot's capture,
#   miu_ext: test/miu/ext_tb.cpp, one data slot's lane octet of load_data
#     (word select, byte align, O-80's sized fill, chwidth's mask: the model's
#     dataMsg lane rule); controls early (taken with the lead), nofill,
#     nomask and line (every lane's line from rsp slot 0),
#   miu_out: test/miu/out_tb.cpp, R2 and ccv_miu_ooe_cmpl's one driver (a
#     first pass's hit or a record's late completion per slot, the syndrome's
#     withhold through miu_ecc, the per-slot credit count and cr); controls
#     collide (a late one on a hit's slot), stall (a valid at count 0),
#     noflag (the syndrome ignored) and late (miu_late's payload a cycle late),
#   miu_rsp: test/miu/rsp_tb.cpp, R1 of a first pass's hit (data valid when
#     every active group hit, the echo and lane-map reads, line selects),
#     and a hitting pass's data on its memop's slot (merged per memop, the
#     other memop yielding); controls partial (valid on any hit), nogroup
#     (every lane on the lead slot), nomerge (a memop's second pass yields),
#     passslot (a pass's data on its lookup slot) and mq-read-after-free (a
#     pass's echo, A1 bits and lane map from its MQ entry, reused under it,
#     not its record's copy; MI-187) and overlap (a merged pass's mask takes
#     a lane another pass of its record holds: merge_disjoint, MA 620),
#     rrpass (rr, a standing hit's reservation back, set for a pass's
#     data too; MA 708),
#   miu_late: test/miu/late_tb.cpp, a record's completion (per slot the
#     lowest done record, after a first pass's completion and with 2
#     credits; mlc_miss over its passes, the echo by entry); controls
#     nobusy (no hold for a first pass), nomlc (mlc_miss dropped) and
#     nocredit (cr ignored) and early (dn a cycle early: the floor check) and
#     btlate (a back's tag a cycle late; back_open fires too),
#   miu_hitq: test/miu/hitq_tb.cpp, the hit delay line (lookup slot to MQ
#     entry and address slot, or a pass's entry and {pass, tag}, H+1 to R1);
#     controls nodrop (A2's drop ignored), early (R1 a cycle early) and
#     notag (a pass's tag lost),
#   miu_pass: test/miu/pass_tb.cpp, the passes' pick, TLB lookup and
#     candidates (MI-52); controls young (the youngest picked), order
#     (fills before a fired drain), owned (taken on a slot a first pass
#     owns), nogate (taken past the bank's credit gate), noroom (a pick
#     with no register to come back to), norm (rf never follows itself:
#     MA rev 272's rm ignored), bbva (a back-to-back pick reads va),
#     xorder (a re-ask below rf; MI-85) and xmask (last cycle's re-ask
#     quarter not masked), and the stale reads, the RTL driven a cycle late:
#     xvlate (xpick_stands), rflate (pick_once), gelate and usedlate
#     (take_credit),
#   miu_rec: test/miu/rec_tb.cpp, the records of loads off the hit path
#     (slice 2) with the MQ entries' send state (miu_snd; MA-53, MI-85),
#     wired by test/miu/rec_top.sv: reservations, allocation, requests,
#     passes, frees; controls share-skip (a pick marks only its own lane
#     sent), lowest (the next request from the highest unsent lane), nofail
#     (a failure leaves its lanes sent), nxline (S1's line hash blind to the
#     line waiting in nx, so two requests of a line stand: MA rev 272),
#     markcount (a failure counting the mark on its way to the leaders),
#     nofree (record 0 never freed: the liveness check fires) and ldkeep
#     (the free leaves the leaders: a pick's L may not lead itself), presel
#     and freelag (a free in the count a cycle on, not two: MI-105) and
#     dnfe (an entry's done blind to a failure in hand: MA-54), btstale and
#     qtstale (a back's or query's tag read stale) and qvearly (a query's
#     valid a cycle early), and the RTL's checks of the same reads, the RTL
#     driven stale: ftkeep (fail_live), btkeep (back_live), qtkeep
#     (query_live) and frkeep (fr_al, free_live); and
#     miu_rec_r8, the same bench at 8 records, where every reservation can
#     be out (at CCV_MIU_MEMOPS_INFLIGHT over the MQ's 40 entries it cannot
#     while a record holds its entry), and miu_rec_80, the same bench
#     at the design point, 80 records (MA on MI-194; the controls at 8
#     records stand for both sizes),
#   miu_lead: test/miu/lead_tb.cpp, A1 leaders, set index and the every-bank
#     gate (MI-27 (b)); controls used (a gate blind to last cycle's
#     launches), scale (no index scale), lowest (the lowest active lane,
#     not the fixed leader) and passused (a pass's launch left out of used:
#     MA rev 224's take of miu_pass's candidates); --credit holds every
#     bank's count at 0 or above with passes taken by miu_pass's gate
#     (MI-91 (5)), control passrule (rev 235's pass gate), and gelate
#     (ge1/ge2 a cycle late: cred_left),
#   miu_a2: test/miu/a2_tb.cpp, A2's lookup, PA and drop, controls carry,
#     bank, addr, line, split, fone, win (an ordinary lane in the run's
#     windows), iblk (an interleaved lane off W's block), align and
#     passbank (a pass ranked by slot alone, winning a bank over a first
#     pass: MA rev 224 has every pass lose to every first pass), ridsel
#     (req_id the preselected id on a re-ask too, MA 704 (a)); at 64
#     sets (miu_a2_s64, MA-33 (3)) control lofold (pa_fold without the
#     page offset's tag bits),
#   miu_tlb: test/miu/tlb_tb.cpp, each slot's L0 and the 32-entry TLB's
#     refill (MA revs 199, 206-208), controls early (the L0 written a cycle
#     early), norr (the grant to the lowest pending slot), tight (the
#     refill bound one cycle short), l0dup (no second-miss filter), wvkeep
#     (an invalidate leaves the last-write copy), pl0 (a pass writes the
#     L0; MI-52's pass port) and ivkeep (it leaves the
#     refills in flight),
#   miu_ids: test/miu/ids_tb.cpp, the DCU req_ids: quarter picks, releases
#     and the id-to-entry table with its slice-2 pass bit and tag, control
#     notag (an id keeps its previous pass bit, tag and lanes), nomask (its
#     lanes alone), noline (its line alone; MA rev 312), noent (an offer's entry; MA rev 497), and the
#     re-asks (MI-85, MA rev 314): lose (a pending id read and released;
#     rl_pend), starve (quarter 0's offer never picked; x_prog) and norr
#     (the pick modelled as the lowest pending id, not round robin), qidlate
#     (a read's req_id a cycle late: rl_live), lvlate (the A1 lead on
#     the H-1 port, a cycle late; MA 710); and
#     miu_ids_norr, the RTL built to pick the lowest (CCV_CTL_IDS_NORR), with
#     quarter 0's reads all kept: x_wait (each id launched within QN x 256
#     cycles of its keep; MA, re:MI-87) must fire,
#   miu_cred: test/miu/cred_tb.cpp, DCU bank credits and the A1 gate,
#            controls early (a return counted as it lands) and norefund
#   miu_form: test/miu/form_tb.cpp, the slot, local and private forms'
#            state and H flops (MI-21, MI-23 (b)), controls lane0 (lane d
#            taken as 0), nohi1 (R(ctx)'s hi + 1 not kept), noctx and cflat
#            (O-69's C with b not rearranged)
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/miu-rtl; mkdir -p "$B"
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
control() {   # unit, control: the bench must fail with mismatches
  local u=$1 c=$2
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches: FAIL$" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
assert_control() {   # unit, control, assertion label: the module's assertion must fire
  local u=$1 c=$2 a=$3
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -q "Assertion failed in TOP.$u.$a" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
assert_at() {   # unit, control, the assertion's instance path below TOP (a bench with a wrapper top)
  local u=$1 c=$2 a=$3
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -aqF "Assertion failed in TOP.$a:" "$B/$u.$c.log"; then
    say "$u control $c ($a)" "caught"
  else
    say "$u control $c ($a)" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
bench miu_cap test/miu/cg-build.sh miu_cap "$B/miu_cap" -- "$B/miu_cap/tb"
control miu_cap early
bench miu_pair test/miu/cg-build.sh miu_pair "$B/miu_pair" -- "$B/miu_pair/tb"
control miu_pair arrival
control miu_pair lag
control miu_pair penlate
control miu_pair peslot
assert_control miu_pair addr-lead addr_lead
bench miu_mq test/miu/cg-build.sh miu_mq "$B/miu_mq" -- "$B/miu_mq/tb"
control miu_mq slot
control miu_mq discard
control miu_mq ilv
control miu_mq local
control miu_mq held
control miu_mq freens
control miu_mq heldpick
control miu_mq heldq
control miu_mq heldmiss
control miu_mq heldmiss1
control miu_mq heldlaunch
control miu_mq heldfail
# The stale reads of ccv_miu.feedback.json at miu_mq's hold ports (MI, on
# CCV-L23): each port group driven a cycle late, the model on time; a stage
# then holds an entry freed since, and mq_hold_live must fire.
for c in pklate qlate cvlate txlate tvlate lvlate dplate dvlate rflate; do
  assert_control miu_mq "$c" mq_hold_live
done
# dnport: a done entry no stage holds sent to a port free too; mq_free_once.
assert_control miu_mq dnport mq_free_once
# portfree (MI-212, MA rev 589): a port free kept beside the early free; the
# module's mq_free_held assertion must fire (the bench stops there).
if [ -x "$B/miu_mq/tb" ] && ! "$B/miu_mq/tb" --control portfree >"$B/miu_mq.portfree.log" 2>&1 &&
   grep -q "Assertion failed in TOP.miu_mq.mq_free_held" "$B/miu_mq.portfree.log"; then
  say "miu_mq control portfree" "caught"
else
  say "miu_mq control portfree" "NOT CAUGHT ($B/miu_mq.portfree.log)"; fail=1
fi
bench miu_agu8 test/miu/cg-build.sh miu_agu8 "$B/miu_agu8" -- "$B/miu_agu8/tb"
control miu_agu8 xfer
control miu_agu8 sext
control miu_agu8 lane0
control miu_agu8 noshift
control miu_agu8 wnoc
control miu_agu8 amcopy
bench miu_agu8_lc test/miu/cg-build.sh miu_agu8_lc "$B/miu_agu8_lc" -- "$B/miu_agu8_lc/tb"
control miu_agu8_lc lcl1
bench miu_cred test/miu/cg-build.sh miu_cred "$B/miu_cred" -- "$B/miu_cred/tb"
control miu_cred early
control miu_cred norefund
bench miu_form test/miu/cg-build.sh miu_form "$B/miu_form" -- "$B/miu_form/tb"
control miu_form lane0
control miu_form nohi1
control miu_form noctx
control miu_form cflat
bench miu_ids test/miu/cg-build.sh miu_ids "$B/miu_ids" -- "$B/miu_ids/tb"
control miu_ids noskip
control miu_ids relnow
control miu_ids nodrop
control miu_ids notag
control miu_ids nomask
control miu_ids noline
control miu_ids noent
control miu_ids lose
control miu_ids starve
control miu_ids norr
control miu_ids lvlate
# qidlate: a read's req_id a cycle late; the stale id releases one already
# free, and rl_live must fire.
assert_control miu_ids qidlate rl_live
# x_wait's control (MA, re:MI-87): the RTL built to pick the lowest pending id
# (CCV_CTL_IDS_NORR), the bench keeping quarter 0's reads; it must fail.
if test/miu/cg-build.sh miu_ids_norr "$B/miu_ids_norr" >"$B/miu_ids_norr.build.log" 2>&1 &&
   ! "$B/miu_ids_norr/tb" >"$B/miu_ids_norr.log" 2>&1 && grep -q "TOP.miu_ids.x_wait" "$B/miu_ids_norr.log"; then
  say "miu_ids_norr control x_wait" "caught"
else
  say "miu_ids_norr control x_wait" "NOT CAUGHT ($B/miu_ids_norr.log)"; fail=1
fi
bench miu_rcap test/miu/cg-build.sh miu_rcap "$B/miu_rcap" -- "$B/miu_rcap/tb"
control miu_rcap early
bench miu_ext test/miu/cg-build.sh miu_ext "$B/miu_ext" -- "$B/miu_ext/tb"
control miu_ext early
control miu_ext nofill
control miu_ext nomask
control miu_ext line
bench miu_hitq test/miu/cg-build.sh miu_hitq "$B/miu_hitq" -- "$B/miu_hitq/tb"
control miu_hitq nodrop
control miu_hitq early
control miu_hitq notag
bench miu_rsp test/miu/cg-build.sh miu_rsp "$B/miu_rsp" -- "$B/miu_rsp/tb"
control miu_rsp partial
control miu_rsp nogroup
control miu_rsp nomerge
control miu_rsp passslot
control miu_rsp mq-read-after-free
control miu_rsp rrpass
assert_control miu_rsp overlap merge_disjoint
bench miu_late test/miu/cg-build.sh miu_late "$B/miu_late" -- "$B/miu_late/tb"
control miu_late nobusy
control miu_late nomlc
control miu_late nocredit
control miu_late early
control miu_late btlate
# back_open (ccv_miu.feedback.json, u_late.bt): btlate's stale tag names a
# done record.
assert_control miu_late btlate back_open
bench miu_out test/miu/cg-build.sh miu_out "$B/miu_out" -- "$B/miu_out/tb"
control miu_out collide
control miu_out stall
control miu_out noflag
control miu_out late
bench miu_pass test/miu/cg-build.sh miu_pass "$B/miu_pass" -- "$B/miu_pass/tb"
control miu_pass young
control miu_pass order
control miu_pass owned
control miu_pass nogate
control miu_pass noroom
control miu_pass norm
control miu_pass bbva
control miu_pass xorder
control miu_pass xmask
control miu_pass overpass
control miu_pass overfirst
control miu_pass pairgate
control miu_pass pairroom
control miu_pass pairmiss
control miu_pass pairdrop
control miu_pass slotfree
control miu_pass qroom
control miu_pass rrfixed
control miu_pass csmap
# The stale reads of ccv_miu.feedback.json at miu_pass's ports (MI, on
# CCV-L23), the RTL driven a cycle late, the model on time: xvlate (the
# re-ask offers: xpick_stands), rflate (the requester's ports: pick_once),
# gelate and usedlate (the credit gate: take_credit).
assert_control miu_pass xvlate xpick_stands
assert_control miu_pass rflate pick_once
assert_control miu_pass gelate take_credit
assert_control miu_pass usedlate take_credit
# pass-over-pass (MA rev 497): the RTL built with the A1 gate among the
# candidates off (CCV_CTL_PASS_OVER_PASS), the bench modelling the same; the
# module's a1_fp assertion must fire.
if test/miu/cg-build.sh miu_pass_pop "$B/miu_pass_pop" >"$B/miu_pass_pop.build.log" 2>&1 &&
   ! "$B/miu_pass_pop/tb" >"$B/miu_pass_pop.log" 2>&1 && grep -q "TOP.miu_pass.a1_fp" "$B/miu_pass_pop.log"; then
  say "miu_pass_pop control pass-over-pass" "caught"
else
  say "miu_pass_pop control pass-over-pass" "NOT CAUGHT ($B/miu_pass_pop.log)"; fail=1
fi
bench miu_lead test/miu/cg-build.sh miu_lead "$B/miu_lead" -- "$B/miu_lead/tb"
control miu_lead used
control miu_lead scale
control miu_lead lowest
control miu_lead passused
control miu_lead slotsel
control miu_lead copyslot
# gelate (credit mode): ge1/ge2 a cycle late; cred_left must fire
# (ccv_miu.feedback.json, u_lead.ge1/ge2).
assert_control miu_lead gelate cred_left
# The credit count (MI-91 (5), MA rev 324): with ge1/ge2 from an exact count
# and passes taken by miu_pass's gate, no bank's count goes below 0; rev 235's
# pass gate (control passrule) must take one below.
if "$B/miu_lead/tb" --credit >"$B/miu_lead.credit.log" 2>&1; then
  say "miu_lead credit" "PASS"
else
  say "miu_lead credit" "FAIL ($B/miu_lead.credit.log)"; fail=1
fi
if ! "$B/miu_lead/tb" --credit --control passrule >"$B/miu_lead.passrule.log" 2>&1 &&
   grep -q "credit count -" "$B/miu_lead.passrule.log"; then
  say "miu_lead credit control passrule" "caught"
else
  say "miu_lead credit control passrule" "NOT CAUGHT ($B/miu_lead.passrule.log)"; fail=1
fi
bench miu_tlb test/miu/cg-build.sh miu_tlb "$B/miu_tlb" -- "$B/miu_tlb/tb"
control miu_tlb early
control miu_tlb norr
control miu_tlb tight
control miu_tlb l0dup
control miu_tlb wvkeep
control miu_tlb ivkeep
bench miu_rec test/miu/cg-build.sh miu_rec "$B/miu_rec" -- "$B/miu_rec/tb"
control miu_rec share-skip
control miu_rec lowest
control miu_rec nofail
control miu_rec nxline
control miu_rec markcount
control miu_rec nofree
control miu_rec ldkeep
control miu_rec presel
control miu_rec freelag
control miu_rec dnfe
control miu_rec nopage
control miu_rec nobypass
control miu_rec btstale
control miu_rec qtstale
control miu_rec qvearly
# The RTL's own checks on the stale reads of ccv_miu.feedback.json (MI, on
# CCV-L23), the RTL driven stale, the model on time: ftkeep (a failure's tag
# of a record freed since: fail_live in miu_rec and miu_rec_rg), btkeep
# (back_live), qtkeep (query_live), frkeep (a free held two cycles past its
# own: fr_al and free_live). Each runs to its end.
assert_at miu_rec ftkeep rec_top.u_rec.fail_live
assert_at miu_rec ftkeep "rec_top.g_rg[0].u_rg.fail_live"
assert_at miu_rec btkeep "rec_top.g_rg[0].u_rg.back_live"
assert_at miu_rec qtkeep "rec_top.g_rg[0].u_rg.query_live"
assert_at miu_rec frkeep rec_top.u_rec.fr_al
assert_at miu_rec frkeep "rec_top.g_rg[0].u_rg.free_live"
bench miu_rec_r8 test/miu/cg-build.sh miu_rec_r8 "$B/miu_rec_r8" -- "$B/miu_rec_r8/tb"
bench miu_rec_80 test/miu/cg-build.sh miu_rec_80 "$B/miu_rec_80" -- "$B/miu_rec_80/tb"
control miu_tlb pl0
bench miu_a2 test/miu/cg-build.sh miu_a2 "$B/miu_a2" -- "$B/miu_a2/tb"
control miu_a2 carry
control miu_a2 bank
control miu_a2 addr
control miu_a2 line
control miu_a2 split
control miu_a2 fone
control miu_a2 win
control miu_a2 iblk
bench miu_a2_s64 test/miu/cg-build.sh miu_a2_s64 "$B/miu_a2_s64" -- "$B/miu_a2_s64/tb"
control miu_a2_s64 lofold
control miu_a2 align
control miu_a2 passbank
control miu_a2 ridsel
exit $fail
