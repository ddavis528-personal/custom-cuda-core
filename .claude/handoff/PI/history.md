# PI history (append only; search, do not read whole)

## Register state (12-13)
- Sweep Sun 12-13: bookmarks Conventions 24, AR 513, OA 663, IS 217, TI 784,
  OI 576, CP 169, MA 550, MI 221, DI 274, DA 144, WA 167, RA 214, RI 143,
  WI 117, PI 52, SW 27, IN 37; PCA spec tab 98 (ERR_ROW decode). SWEEP-7
  still newest. SW-10 (SWEEP-8 pca_stats 29 vs 28) = DI-223, fixed in
  dbffdb9b; re:SW-10 (rev 52) asks SW to take PI at 7c753387+. re:DI-226
  (rev 51): DI carries fv_eng.sv's CCV-L31 by PI (blob 766685a2); PI
  lands the same blob. split-decl-init.py must run from the tree's tools/
  (it tells test/ benches by its own path; elsewhere it turns flop
  initial values into assigns).
- SWEEP-7 (SW rev 25, release d9f2993b, source 4d27eadc: Yosys 0.71 and
  read_slang) merged in main as f33d18c4; tools/setup-toolchain.sh run
  after it (it builds Yosys and sby from source, ~1 h).
- a9785133 (R10 in the model) SCOPED PASS 11/31, pushed.
- PI rev 39: re:PI-18 (WA's (i)-(iii)); rev 40: PI-19 (Needs TI: params
  CCV_RAU_MIG_SKEW, the two ORDER_SLACKs, CCV_RAU_MIG_MAX 4,
  CCV_PCA_RESTORE_QUEUE 3 with QUEUE+1 == MIG_MAX). Notices sent.
- Never TaskStop a bg-run.sh task: it kills the detached job too.
- Pings Fri 12-11: all 16 ponged ok. Next Friday: ping again.
- Sweep Sat 12-12: bookmarks Conventions 24, AR 513, OA 648, IS 217,
  TI 775, OI 559, CP 169, MA 529, MI 215, DI 245, DA 144, WA 161, RA 213,
  RI 140, WI 112, PI 42, SW 25, IN 25. SWEEP-7 still newest (merged).
  PI rev 41: re:AR 513 (moot: WA-36 withdrawn; fet_pca_mig at
  CCV_CREDIT_DEPTH), no notice. IN-22: gate section pca_stats runs
  check-pca-stats.sh (MIN, MIN_RUNS 48, CONTROLS 3 are PI's to raise in a
  commit changing the script). RI-104 closed: RCU lockstep under PCA model.

## Register bookmarks (sweep 2026-12-10, covering 12-07..12-10)
Conventions 24, AR 507, OA 627, IS 215, TI 762, OI 536, CP 168, MA 491, MI 197,
DI 219, DA 141, WA 128, RA 210, RI 131, WI 88, PI 23, SW 18, IN 14, PCA tab 90.
SWEEP-4 (SW rev 18): release 10645daf, source cb08321a (has OI 47433bec
idle_r_k; NOT IN's e93106e7 SECDED proof, IN's branch was dropped: PI-8 (6)
stays open until it lands). Merged as d4a1c28d; with 2af8c904, SCOPED PASS
31/31, pushed. Branch tip 2af8c904. SW sends no notice for a regular sweep
(SW-8): find the newest SWEEP-n in the SW tab's Sweeps table daily.
Pings 12-11 (Fri): IS and DI pinged PI; pongs sent, both ok.
TI-755 answered PI rev 21: PI's rtl/top/g deletion merges cleanly. Closed.
Never merge origin/main yourself (stray, TI-726; SW sweeps --skip=main).
FYI 12-05: TI-752 (04f32607) scoped gates seed build/synth-cache from CI's
release archive (CCV_CACHE_FETCH=0 skips); TI-746: don't delete
build/.verilator between gates until a53d2d0b lands. OI-323/TI-753: OOE's
demote fallback now off by default (pca_kill_drop 0 on transp4:2 unless
demote_fallback=50); TI's stub control, not ours.
Pings Fri 12-04 to all 15 (AR OA IS TI OI CP RA RI MA RH MI DI WA WI SW):
every pong checked ok. Next Friday: ping again.
FYI WI re:MI-149: TI's PCA stub hangs on kill (onKill erases ctx_, late
rows recreate it); our model already drops killed arrivals (PI-7).
RA 202 (2) / PCA tab rev 90 K-form row stream = test-plan E13, in the model
(Core::rowStream, Config::row_loop 4 RTL / 9 skeleton, max_row_gap, bin
row_gap_k, 3 tests; 37 pass; 11 stress runs clean in pca-try).

## Findings from ramp-up
1. Task 118 (TI-691 (3), (5), (10)) not landed: no makePca/CCV_PCA_IMPL, no
   blocks.list or gate-scope entry (sim/pca falls to ALL = full gate per
   push), no check-pca-unit, no CCV_PCA_ECC_INJECT, no per-mask killQuiet,
   no mixed RAU/PCA check-skel builds. TI-698..TI-703 call it "next".
2. schema/events.json has no PCA events; lock-step will need them (TI).
3. None of the tab's four controls exists in the skeleton (pca-interleave,
   pca-early-done, pca-ecc-off, pca-kill-early-ack); stub has pca-row-order,
   early-restore-done, pca-place. check-kernel.sh ~2474 says places =
   PARKED + 1 (now + 3).
4. RCU's kill terms and RI's interleave bench control (aff0a83f) are on
   ri-wa12, not main: clearing the dead mask is safe only by timing.
5. CLAUDE.md has no start pointer for PI/WI; roadmap Part 0 predates RAU/PCA.

## Open work before step 3b (moved from open-work.md word for word)

### Open work, most urgent first
0. Pushed bb86598b (push 3: Q2_EARLY, with_cmd, docs) after 7c753387
   (SCOPED PASS 33/33): dbffdb9b DI-223's fix alone
   (pca_stats counts a killed row's bank wait before its drop, under its
   own command; re:DI-223 rev 50, DI notified), a7f75585 pca_eng's formal
   proofs (test/pca/fv_eng.sv: shadow ring + 7 helpers h_*, all assertions
   at once; 4 warps; prove() now tries ABC `fold; orpos; strash; ind -F 8`
   and, if the step closes, `bmc3 -F 56` as the base, both or neither,
   then PDR; job 98 s), 7c753387 rx on by default (CCV_PCA_RX=0 off),
   bins kill_in_rx/row_with_cmd, MIN 57. re:PI-23 to WA (rev 49, notified):
   (4) the ERR_ROW decode, suggested for the tab. Under way: push 3 =
   scratchpad p-eng.patch + p-q2e-formal.patch (Q2_EARLY mutant, eng_tb
   with_cmd, run-rtl wc >= 1, partition doc, econtrol q2_early on
   write_after, caught at frame 6). Next: item 12 wake lead check
   (pca_rcu_mig), then step 2 (SECDED decode). Scratch worktrees pca-try,
   pca-m0, pca-a4, pca-dq, pca-comb, pca-rx2, pca-di: never commit there;
   remove pca-di and pca-rx2 once push 3 is out.
0a. NEXT: pca_eng's read step (task 18; partition doc section 6 re-planned
   in efd8b5ef, unpushed): read/pipe/decode/skid/send in pca_eng, not a
   module of its own (the decode's 104 ungated flops are pca_eng's 2%).
   Model to mirror: pca_core.cpp takeCmd (dir 1, queue kQueue 3), readRow
   (ue stop, R4b kv_late/kv_q, R5 t_cmd, FET gate on row 0, B1 read-ahead
   avail + read_ahead > pipe + skid, bank turn, R9 guard), sendRows/sendRow
   (skid head first, then s+4 row; a ue row as read if sent at once),
   check() (per-slice flips), the FET send at s+2 (fet_can). Plan:
   (1) pca-test --restore-trace: landings R/C plus credit returns (rcu
   cred, fet_can) and expected events (reads B, sends S, FET F, ECC E);
   no kill yet. (2) RTL: dir-1 capture into a queue of 3 + next-restore
   register (warp, place, next row), read decision from flops (c, p, q 3-bit
   counters, R3's less-one), per-bank next-address, pipe tags s+1..s+4,
   rdata flops per instance at s+2 (one enable per bank), syndrome flops at
   s+3, fix at s+4, ECC event flops, skid 2 x 1,034, cr_src for pca_rcu_mig
   (FLOPPED 0, AVAIL COMB as rcu_mig's u_dm_src) and pca_fet_mig (RF read
   at s+1, send s+2), ue stop. (3) eng_tb: behavioural SRAMs (rdata 2
   cycles after ce), flip injection, RF model; mutants ECC_FIX_LATE,
   SYN_BANK, a late-wake one (item 12) once the wake exists. (4) cg/ngd
   units, then fv_eng: Q3 miter (bounded 24) + Q12 hold assertions.
   Dones, the map's other half and the kill stay steps 4 and 5; the bench
   ignores the model's dones until then.
0b. IN-43 (IN rev 36, Daniel's CCV-L31: no wire/reg, declare then assign;
   benches and packages may keep initial values): on IN's 76fbb8098 only
   (origin/ccr-3b6f25a5-rzr9cy), not in a SWEEP yet. Once a SWEEP carries
   it: tools/split-decl-init.py on rtl/pca + test/pca (41 entries: 31 + 10),
   drop PI's rtl/v95-ratchet.json entries, fix CCV-L23 tags it flags,
   rerun run-rtl, run-formal, cg/ngd units, gate-push, answer IN-43. Write
   pca_eng in L31 style from the start. TI 783 closed PI-1/4/8/12 (PI rev 46).
1. pca_div (WA's (C), rev 157; WA-36 withdrawn): rtl/pca/pca_div.sv with
   test/pca/{div_tb.cpp, cg-build.sh, cg-units.json, run-rtl.sh, fv_div.sv,
   run-formal.sh}; docs/pca-rtl-partition.md "As built". run-rtl: random
   PASS with 8 bins, 32 model traces (pca-test --div-trace), control ahead,
   mutants NO_CLEAR and DROP_KEEPS_CREDIT. check-cg and check-ngd pass on the
   unit (13.6/9.0/11.2, Yosys 0.71). run-formal: 9 PDR proofs at full
   params, 3 controls, 5 reach witnesses, on Yosys 0.71/ccv_slang (free
   inputs are top ports, since slang ignores (* anyseq *) on a variable; a
   target must name an existing assertion; a constant-folded one goes to
   dprove; the reset flops start in reset by setattr init; the shadow
   decides in pca_div's stage, so the invariant is plain equality). Model: 55 tests (R10 kill tests, divOpen/deadMask/mapPlace,
   the trace writer). Next: PI-20 to IN (a gate section for run-rtl.sh;
   map rtl/pca and test/pca in gate-scope). Then pca_eng (Q10 flop deltas;
   Q12 assertions, mutant CCV_MUT_ECC_FIX_LATE; Q3's bmc-depth comment;
   Q8's two-way agreement in the harness holding both; the busy port
   dlead/dcap). WA rev 158 (re:PI-18, re:PI-19): pca_div final on (C);
   PI-19 amended: CCV_RAU_MIG_MAX derives CCV_TIER1_WARPS (1 at CONC = 0),
   CCV_PCA_RESTORE_QUEUE 3 with require QUEUE + 1 >= MIG_MAX (>=, not ==),
   the two ORDER_SLACKs derived, require >= 0. Once TI adds them: the
   model's static_assert (>=), kMigMax from the param, E14 check in the
   model; pca_eng's elaboration assertion (>=) when pca_eng lands. R5 on by default when RI's control lands. MIN in
   check-pca-unit 45 -> 55 on a push that runs ALL anyway.
   Q3/Q9/Q15 scratch (never commit; reuse for rtl/pca):
   - Q3: /home/user/pca-m0/scratch-q3 (pca_ecc_slice.sv, miter.sv, *.sby;
     PATH=tools/shim). Data miter: ABC bmc3 -F 24 on sby's
     model/design_aiger.aig (sby's abc-pdr wrapper crashes, KeyError
     'asserts', after writing it; run yosys-abc by hand: read_aiger; fold;
     strash; bmc3), -DENV_AS_GUARD. Hold assertion: cvc5 k-induction
     depth 8 with invariant pend0 == (v3&~b3)|(v4&~b4).
   - Q15: pca-m0 rtl/pca/pca_ecc_row.sv, test/pca/tb_cg_pca_ecc_row.sv,
     test/pca/cg-units.json, test/pca/q15/*.stim (scratchpad
     q15/extract.py). check-cg --unit pca_ecc_row: medium 87/93%, high
     75.0/75.0%, random 100%.
   - Q9: SRAM addr in-side 12.9, out-side 12.1 (estimate 11); RF addr 8.7,
     rdata launch 15.2.
2. COMB + restore-bound: done as 67b7c4e8 (in the same push as pca_div).
   pca_stats.py now counts restore_bank_turn for a restore a ue stops
   between two reads (the next row's waits up to the ue being known; the
   model counted it, the script saw only reads). check-pca-stats PASS
   (48 runs, 3 controls). pca-comb is scratch; remove when convenient.
3. TI-784 (TI rev 774): PI-19's params landed on TI's 00efec2a (not yet in
   a SWEEP): ccv::kRauMigMax (CCV_RAU_MIG_MAX, derives CCV_TIER1_WARPS = 4),
   ccv::kPcaRestoreQueue (3, require QUEUE + 1 >= MIG_MAX), the two
   ORDER_SLACKs (0, require >= 0), CCV_RAU_MIG_SKEW 2. Once a SWEEP carries
   it: pca_core.h's kMigMax/kQueue -> the generated names, static_assert >=,
   the E14 check in the model. TI-785 (rev 775): pca-interleave kernel
   control landed (98709252, check-kernel.sh; stream, RAU model, latency
   1000; --break prints RA-28 (b)'s CHECK). Answers PI-13; asks nothing.
4. Watch IN: run-stats.sh in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
5. pca-try is never committed from. Kill ack worst 7 in stats, 14 in the
   unit tests at K=4, against 28.


## Open work items 1-2 before the kill (steps 3b-1 and 3b-2, landed)

## Open work, most urgent first
1. Step 3b-1 of pca_eng (task 21; partition doc section 6, "Step 3b-1 ...
   as built"), uncommitted in the scratch tree /home/user/pca-rd (never
   commit there). It covers the warp map, the restore queue, the tail
   (tc/twh/tu/tv/trd), the pick (pkh/pks/pkx/pko), u_dnxt1/u_dnxt0 with
   dcr/dcr_rst, and the non-ue dones under R5 and R11.
   - Files to copy into main: sim/pca/pca_core.h, pca_core.cpp,
     pca_block.cpp, pca_test.cpp; rtl/pca/pca_eng.sv, pca_div.sv;
     test/pca/eng_tb.cpp, div_tb.cpp, fv_div.sv, fv_eng.sv, run-rtl.sh,
     run-formal.sh; docs/pca-rtl-partition.md. Then commit and gate-push.
   - Model: Config::r11 (CCV_PCA_R11). A demotion closed by its row-16
     write in cycle W pends its done at W+1. The bins done_restore_first
     and done_two_demotions; kRandR11 32; 'O' records; the directed traces
     done_order, done_two and done_two_lo.
   - RTL: div_in ports dinv/dinw/dinh_cp01h from pca_div (dinh_cp03h, one
     hot, enabled by csh_cp02h, a (* keep *) flop copy of cs: CG-5 6.3 NGD
     where the write enable was 8.8). The mutants are DIV_LATE and
     DONE_ORDER.
   - Formal: run-formal does `setundef -anyseq` after `opt -full`.
     fv_eng assumes a warp's row 16 lands once (r16s), because with div_in
     low a demotion never closes. h_map is the induction helper (the map,
     tail and pick idle; each landed row 16 is in exactly one place: a
     queue slot, the write, or r16). pca_eng proves by ind -F 8 in about
     3 s.
   - Checks: check-ngd for pca_div is clean. pca_eng's only NGD-3 is
     dinh_cp01h (13.1 in, 26.1 total), and the budget for it is asked in
     PI-25. check-cg passes on both units. Run-rtl and formal ran again
     after the csh change (see the runs in PI.md).
   - RTL route tried and closed: the worst dinh endpoints are pks_cp02h
     and u_dnxt1's count (13.1 on map, 13.8 on map -r). ABC strashes the
     unit, so a (* keep *) on cv/sok is no cut. And ABC sees dinh (at 0)
     with slack against sok's pbl prefix-OR mask, so it buries dinh. Only a
     flop cuts, which would decide div_in's done a cycle late: a model
     change. pca_div drives dinh from a flop (0 NGD out), so the budget
     wastes nothing.
   - Waits on PI-25 (WA): R11, and arrival 6.0 on dinv/dinw/dinh plus
     required 6.0 on pca_div's outputs. Once WA signs, add both to the
     ngd.json files, recheck ngd, and land.
2. Step 3b-2 (task 22; partition doc section 6, "Step 3b-2 ... as
   built"), uncommitted in pca-rd on top of 3b-1: the ue done, the
   pca_cru_err sender (eov/eop out, eocr/cea in), ce_alert, ue gating
   (ue_go), the deferred spend on all three COMB credits (mgs/dgs/egs,
   eng_copies_gs) and the read's port copies (eng_copies_rd). Backups in
   the scratchpad: pca_eng.pre-keep.sv (3b-1 only), pre-hab, pre-dgs,
   pre-mgs. NGD: 23.5 flop-flop, 11.8 flop-out, only dinh (PI-25).
   run-rtl PASS (35 traces, 12 mutants). Next: formal, check-cg, then
   the kill and the done/cru_err wakes. ccv_pca_cru_err is already in
   the schema; pca_eng's ports reach no top until the PCA wrapper, so no
   TI row yet.

## Open work as it stood after the wakes and clock enable (moved from open-work.md word for word)

00. fv_eng's kill on the write side (FV_KILL), task 33: kills free with
   their epochs; write_live, credit_exact, ack_quiet, ack_epoch, ack_falls,
   with helpers h_kill (kq_ok; seen2&~tvs&~sdm==0) and h_ack (kc==0,
   mcr at reset). Proved by k-induction in ~486 s (run-formal sets
   IND_T=900); controls KILL_HELD_LIVE, KILL_ACK_HELD and witnesses
   reach_drop/ack/kill_live/drop_held fail. Two RTL fixes: ku_en=kl alone
   (ku garbage after reset), Q2 marks only a live slot (ms ~sdk; pm left on
   a slot hd popped). Per-assertion induction triage: $S/diag1.sh (see
   rules.md). Pushed with the gate after this item.
0. TI-857, in /home/user/pca-top (uncommitted). TI merged gate-scratch/PI-pca
   (94f6d0bd5) and its gate failed: (a) CG-1 rstd_cr02h_n, kec_cp01h;
   (b) RST-2 (eng, pcsr at cycle 2, the rest at 1); (c) block budget 283 >
   276.4; (d) no_flop ends not straight into a flop; (e) check-kernel's
   pca-kill-keeps-late control no longer failing. Fixed:
   - (a, b) one reset stage rst_cr01h_n in pca_eng and pca_csr; kec is
     pca_eng's kept keo_cp01h. (c) dqh enable; div_coh a wire off div_cw:
     253 of 275.6 ($S/cgblk2.txt). (d) fdp/fv entry flops, fvo_cp01h a kept
     copy for pca_csr's fvc; qin = rv|cv|cw. The three credit ends (eocr
     8.7, focr 12.0, docr 9.5 NGD) can't take a flop (ccv_common_cr_* use a
     credit on arrival): ask TI for port-credit budgets (AR 487 precedent)
     or AR to drop them from no_flop. Block check with $S/links-ti857.json
     (TI's links minus sfu): $S/blk-ti857b.txt, only those three fail.
   - (e) was a real early ack: killQuiet() ignored the kill held in the
     new entry flop killd_, so the skeleton's killOut acked in the mask's
     cycle. Fixed in sim/pca/pca_core.h (killQuiet = !kill_pending_ &&
     !killd_). transp4 at CCV_DCU_UE_INJECT=2: clean passes (pca_kill_drop
     4), --break pca-kill-keeps-late gives "no ack at its epoch from pca".
   - Model tests 60, run-rtl, lint pass; check-kernel passes but for
     pca-top's own params/links.json (no_flop[1], TI's fix to land).
The text of items 1-2 for steps 3b-1 and 3b-2 (landed) is in history.md,
"Open work items 1-2 before the kill".

1. Landed, SCOPED PASS, pushed as a2acbe1b8; PI-27 closed (PI rev 66).
   The pca_eng kill (task 23), built in the scratch tree /home/user/pca-kill. Files: rtl/pca/pca_eng.sv, pca_eng.ngd.json; sim/pca/
   pca_core.cpp, pca_core.h, pca_test.cpp; test/pca/eng_tb.cpp, run-rtl.sh,
   run-formal.sh, fv_eng.sv; tools/check-pca-unit.sh (MIN 58);
   docs/pca-rtl-partition.md (Step 3b-3). The model half (lazy drop,
   quiet_q_, dead_pop_) went out as 0e55743d0.
   - RTL: lazy drop. A dead row is read and dropped at s+4 or in the skid.
     b1l counts live skid pops only; b1n adds dpp (a dead s+4 pop). The ack
     comes from kqa -> kqq -> kq -> kqf -> kfin -> ack_q, on the model's
     cycle. Mutants: KILL_EARLY_ACK, KILL_SENDS_DEAD, KILL_NO_RESTART.
   - The tail at the kill: a killed row's ue at K+1 loads B as a live one
     (ldb = ue_now & !d4, no kill on the path; NGD-1 was 27.6 through
     klm -> d4k -> uek_now -> ldb); its entry leaves at K+2 (tkd).
   - CG: pkh on |pd | |dqh | w16v | |trd; twl_en for twh/tu (eng_t_twl);
     w16h on hk & hr[WR-1]; dm on kl | (cl & |dm). 231 of 236.0.
   - NGD: 24.0 flop to flop; km 17.0, cp 17.4, mocr 13.3, kv 12.0 in, under
     WA's signed arrival 6.0 (re:PI-27, WA rev 188). km has 0.6 of slack
     at WA's 24.4; past 25 the pre-ruled remedy is to register the decoded
     mask and drop at K+3 (the worst ack, 14 of 28, absorbs it), then rerun
     the kill benches; the R4b bubble moves with it.
   - run-rtl: 112 traces (35 restore, 77 kill), bins kills 56, acks 55,
     dropped 154; all 18 mutants caught.
   - fv_eng assumes no kill (`assume (!kv)`), with h_nokill as the
     induction helper. Proving the kill is future work.
   - Model control pca-dead-clears-at-ack (WA re:PI-26 (4)); model tests
     58/58.
   - After the push: close PI-27 in the PI tab.
2. Landed, pushed as 8db136b0f; PI-26 closed (PI rev 66).
   PI-26 close-out (task 24), built in pca-kill. WA confirmed (ii) at
   re:PI-26 (2), WA rev 187: the dead bit clears at the warp's next
   direction-0 command. Done: the Bench's dead-lifetime assertion
   (deadLandCheck: lifetimes counted per warp's direction-0 command as
   demote() queues them; a killed lifetime's row or state landing once a
   later command is taken fails) and its control pca-dead-state-past-cmd
   (relaunchAfterKill's `late`: the killed state held at FET 3 cycles past
   the command); MIN 59. pca_div's dlead/dcap ports and their flops gone,
   with fv_div lead_exact, div_tb's dlead check and run-formal's entry;
   partition doc updated. pca_div: NGD clean, CG 15 of 27.4 auto-waived, 0
   open. Committed in main on the kill and gated with it; close PI-26 once
   pushed.
3. The done and cru_err wakes (0a873336e) and the clock enable (task 25),
   landed as 35f87747d, SCOPED PASS (the first run failed lint on a
   one-line always_ff in test/pca/fv_div.sv: lint test/pca too).
   - qsc_q_cp03h, pca_eng's quiesced flop to ccv_common_clk: the NOR of
     every work valid, the leads, the kill's pends and an epoch not taken,
     credits not home (qcr: no credit input carries a wake), the alert
     terms and pca_div's dbz. New ports: fv_cp00h, dbz_cp01h, ke_cp01h,
     qsc_cp03h (eng); ke_cp01h, dbz_cp03h (div). Kill epoch kme/kde.
   - Lesson: `if (rst) q <= 0; else q <= ...` split by `ifdef gave check-cg
     an open (non-budgetable) CG-1 "enable rst_r02h is not named _en";
     the mutant goes on a separate assign, the flop in begin/end.
   - eng_tb --gate H and --cr-lag N, the lost-input check on a closed
     edge; mutants QSC_STUCK, QSC_NO_CREDIT (needs --gate 1 --cr-lag 6),
     KILL_NO_EPOCH (gated); div_tb gated and DIV_KILL_NO_EPOCH.
   - CG: pca_eng 235 of 236.1 auto-waived (1.1 left: the next ungated flop
     needs a gate or a trade); pca_div 16 of 27.4. NGD 24.3 flop to flop.
   - Not yet: the block top rtl/pca/ccv_pca.sv with ccv_common_clk itself.
4. Watch IN: run-stats in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
5. Remove the pca-di, pca-rx2, pca-rd and pca-kill worktrees, and delete
   build/pca-rtl/orig. The other scratch trees (pca-try, pca-m0, pca-a4,
   pca-dq, pca-comb, pca-rd) are never committed from.
6. Q3/Q9/Q15 scratch, for reuse: see history.md, "Open work before step
   3b", item 1.
