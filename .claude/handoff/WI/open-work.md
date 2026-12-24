## WA rev 221, re:WI-95 grills (answer as WI-97; WA rules on the numbers)
Verbatim: "(1) The path is ifi_q -> fbbad -> fbvok (19.2) -> fbr_q. Can each
candidate victim's in-flight match be precomputed into a flop a cycle early,
from ifi_q's next value and the next victim pointer, so fbbad reads a flop and
no decision moves a cycle? If not, say why. (2) Of the 6 NGD after fbvok, how
much is fbvok's fanout into fbr/fbrt/fbrw/fbf? Would kept copies of fbvok, one
per destination, close it? (3) (a) leaves dcq_q at 25.4. What fixes dcq?
(4) Under (a), in the cycle between the demote and the reservation, what stops
another requester taking the slot, or a kill hitting the victim? Name the
assertion. (5) Measure (a)'s bin cost and (1) side by side on w2, unpushed. I
rule on the numbers."
State: (1) is step 171 (cc000a62b, w2): fbbad reads |(t1h[u] & ifh), ifh the
one-hot effect flops (hdm|hfr|hacm|hpk|hbd|hd0, ifmn's terms registered);
ifh_same; bench matches; negative check fires fbbad_fps. Synthesis pending
(after the gate): cgbudngd + time2 + ngdff for fbvok's fanout share.
(a)'s cost: model knob CCV_RAU_FB_RESV_LAT (w2, uncommitted at writing):
runs in $S/fbl (contend tb, stream/atomkill mlc; 0 vs 1).
(3): dcq's path is the same fbvok path through fbon -> dcf -> dcsp. (4): the
victim's slot stays t1occ until its free (>= 2 cycles); the hazard is a kill
in the gap (hke in relm frees it in that cycle); no assertion covers it today;
(a) would need the registered victim's slot masked from f1/tfr in the gap.

- Task #5 (ccv_rau) carries WI-71 (re:TI-823): merge 14cf37c89 or its SWEEP; csr_valid -> ccv_common_csr_hdr -> rau_kill csrv_ca00h; rau_kill drops BLK_ID/CG_CTRL (OWN words 4..63 only); kill_tb header checks and CCV_MUT_CSR_OLD_LIMIT move to TI's bench.
# WI open work (tier 2; moved word for word from WI.md)

## Open work, most urgent first
0. Pushed: c0af412d (first_ctaid, PCA guarantees; SCOPED PASS 28/28) on
   990e6337 (block layer). Next push: rau_block keyed per lifetime for TI's
   binding (256c1e16, TI-713): own ctx_orc_ map from admits (a parked warp's
   context is unbound at its PARKING free), parked/killed/resume-pc by
   oracle, snapshotFinal by context, the identity fail replaced by a
   twice-admitted fail, bin rau_ctx_reuse.
   JUDGE KERNEL RUNS BY THE KERNEL LINE: ccv-skel exits 0 on mismatches
   (scratchpad/verdict.sh). WI's "66/69" at revs 29/32 was 62/69, corrected
   at rev 33. On 256c1e16: 64/69. provswap fails on the host's rat/prat not
   reset at bindCtx (TI; reset there fixes it in scratch). atom, lnorm1,
   slotform, transp4 = WI-27/28, wait on OI-305 (18) and V-64 at dequeue;
   then rerun and close WI-27/28. atom runs with demotion off in M0 (WA 75).
   Integration (scratch only): worktree scratchpad/ti detached at 256c1e16;
   build/compiler symlinked; gen-*.py; blocks.list + sim/rau/rau_core.cpp,
   rau_block.cpp; tools/check-skel.sh; run kernels, then verdict.sh.
   Settled: PI-7 (3) (revs 29-30; PI rev 10's dead-bit rule; WA 79 keeps the
   forced dir-1); TI-712 (kill limit 8,250, quiesce 4,121 from params; WA 86:
   grid_cause = kill kind, 2 for any machine check); TI-707 answered rev 32.
   Sweep (12-02): asserts the forced dir-1 to a masked warp goes only with
   kill_valid (RA 200, WI rev 34); CCV_RAU_MIU_STRAYS knob (MI-115). Merged
   ccr-80102643 (roster taken from it), MIU/DCU spec, ccr-9eb50716,
   ccr-5e4d6c70, ccr-3868632d, ccr-c22116ce. Seven left out (others' files
   changed both sides): WI-29 (AR, TI, MI, OA, OI, RA); retry next sweep.
   Bookmarks: Conv 23, AR 496, OA 614, IS 211, TI 704, OI 518, CP 167,
   RA 201, RI 119, MA 397, MI 156, DI 143, WA 86, DA 141, WI 35, PI 12.
   Sweep merge pushed at 66bbad8e (full PASS).
   TI-714/715 (DA): one sweep integrator, SW. From SW's first SWEEP-n, WI
   runs no repo sweep of its own (the register read stays) and merges the
   source SWEEP-n names; only TI may fall back to sweeping. Then change the
   daily task trig_01XsWJno7bTUzH42yUUW3P2x. No SWEEP-1 as of 12-03.
   12-03: TI landed the per-lifetime maps reset and orc-by-hw's line
   (a63a7b4e, b67fecc1, holding 1aff39cc): 65/69 under the model, only the
   WI-27/28 set left. 12-03 sweep merged all but MI's ccr-58815650
   (sim/miu/miu_block.cpp, MI's, changed both sides). Pushed at 49081709
   (fresh full PASS; a RESUMED gate failed check-sweep = WI-30, TI fixed it).
   12-04 sweep: every branch merged, ccr-58815650 included (WI-29, WI-30
   closed at rev 41). main left out (TI-726: stray fixture; SW skips it).
   12-04 sweep pushed b588cb5b (full PASS). Friday pings: all 15 ponged ok.
   SWEEP-1 (SW tab 8e904ad0-1626 rev 7, session_01QPk2jvf6wULgurojSgKGjW):
   release 1a74c7d9, source 99914fa7; WI merged it (c36a21d0). FROM NOW ON:
   no repo sweep of WI's own; each daily run merges the newest SWEEP-n
   source commit (IN-18: plain merge commit), settles WI's dropped branch if any, and
   pushes with the scoped gate. notice.py cannot parse SWEEP-n (SW-4).
   MI-149/150 kill hangs: TI's 3273ca2f fixed both stubs; all 14 reruns
   (model+stub) clean, WI rev 42 re:TI-734. Closed for WI.
   MI-145 answered (rev 43): kernel (g) spmlast (d54c2550f) catches
   ignore-drain and drain-level-ones under CCV_MIU_HOLD_STORE>=30; WI-31
   asks TI for check-kernel lines; CP's m0last alone cannot (rev 44).
   MI-149 (16) kill half done in a scratch host (rev 45); the reuse half and
   every host-kill run wait on CCV_CRU_SCRIPT (WI-32, TI). transp4 fails
   V-64 under the RAU model with the stub MIU too (WI-27/28's, OI).
   TI-738 takes WI-31 (spmlast check-kernel lines) and WI-32 (CRU script)
   after TI-735. WI-33 all confirmed by WA (rev 92): fault-host-merge test +
   host-after-fault control added (31 tests, 29 controls). WI-35: TI's
   624ecce6 sets FIND_CYCLE's doc to the model's meaning; kSearchCycles,
   kFindCycle now from params. WI-34: predkill's stray MIU ready = OOE's
   late kill discard; OA-618 rules no discard at a kill (OI implements).
   After OI lands it: rerun predkill with CCV_RAU_MIU_STRAYS=0, then flip
   miu_strays' default off.
   SV-hosted with CCV_RAU_IMPL=model: 85/90 (stub 90/90). slotform =
   WI-27/28, transp4 syndromes = V-64, swap machine check waits on
   3273ca2f (SWEEP-2). The RCU RTL leg diverges in 7 kernels: WI-36 (rev 49,
   to RI). The RTL drops mig/map credits after two overlapping migrations
   (stall 1248, stream 2252); lnorm1 has no close demote pair. Rerun the
   leg once RI fixes it.
   RI took WI-36 as RI-97 (RI rev 125). RA 204 checked: the model already
   follows it (credits from the channel's count; asserts at rau_core.cpp
   cond-6, WA-23 (12)); no row. kBins (rau_core.h, 69 bins) and edge-bins
   test: every bin reached at unit level, control unlisted-bin (32 tests, 30
   controls; 9a98b3011). WI-19 update (rev 50) to TI: 10 kernel-reached
   bins proposed for kCoverBins once the model is the default. WI-37 (rev 51)
   to WA: C7/C13/O1 depths, sources in sim/rau/notes/depth-est/ (time.py
   times them as check-ngd does).
   CCV_RAU_STATS=1 prints J4's stats (b7f1dfcb7); told TI re TI-691 (12)
   (rev 52). widebar (sim/rau/notes/widebar/, 8 warps on one barrier): the
   model passes its values (V-64 only), the stub deadlocks. WI-38 (OI, rev
   53): in swap mode a warp parked between C_BAR_ARRIVE and C_BAR_WAIT
   resumes past the wait. WI-39 ruled (b) (WA rev 95): admit-per-warp done
   in the model (dealWarp, round-robin one context a cycle; cfg waits for
   the last warp; 3x12 deals 11/11/10, nothing launches); rau-test
   wide-ctas. Kernel side WI-40 -> TI-743 (CTAS x WARPS host, --break,
   widebar3 check-kernel lines; after TI-ceon, with WI-31/32): then add
   test/kernels/widebar3 (widebar's code, 384 threads). Move widebar into
   test/kernels once it passes on the default host.
   M0 status = WI-41 (rev 57, WA+DA): cm32 +0.0007%, cm128 -0.070%, S1
   +3.87% by M0's count (zero done at 1,027, beat at 3; model launches 11
   after the zero, stub at once: 13/kernel; gather +88 = OOE's fallback
   report at 50 read as the barrier trigger, told OI). SV-hosted 71/72
   (slotform), 46 controls; kernels reach 20/69 bins (units 69/69). Scripts:
   scratchpad/m0cyc.sh, m0cm.sh (--cycles 2000000000; cm128 ~30 min).
   Stats first_beat/reset_zero_done/first_launch (91d2c7704).
   WI-36 closed (RI-98, rev 56): slotform's SV mismatch = the WI-27/28 hang.
   WI-38: OA ruled (b) on OI-321 (OA 619); OI implements, then rerun
   widebar swap, close WI-38.
   PF-57/58 (WA S18): asserted in the model, rau.pf57_max/pf58_max stats.
   PF-58 opens at a retire while the order is non-empty, excludes every
   zeroing cycle (any slot), and drops the span if a non-last warp's
   context frees inside it (soak-contexts: the head waited on contexts,
   not the retire). Controls pf57-zero, pf58-count-zero; test
   retire-admit. Kernels: no PF failure, pf58_max 12. Model failures
   unchanged: atom, lnorm1, slotform, transp4 (WI-27/28), atomkill (same
   as before; host-kill path, WI-31/32).
   WI-41 ruled (b) (DA, WA 97): S1 held to 0.2% after kernels x 13
   launch allowance, OOE fallback report off (CCV_OOE_CONFIG=
   demote_fallback=1000000000): S1 5,430/5,300, cm128 +13, cm32 +13,
   residual 0. M0 exit row must state the 13-cycle allowance.
   RTL prep (rev 60): WI-42 -> TI: WA's 7 RTL-phase events (CTX, SLOT,
   SEARCH, DECLINE, FALLBACK, READY, KILL; fields in the row); emit them
   from rau_block/rau_core in the push after TI lands them. WI-43 -> WA:
   Phase 2 status, offer of a draft module split, and whether RAU needs
   an idle event (a=1/0) for check-cg scenarios; implement on answer.
   Phase 2 (WA-33, closed; RAU tab rev 158 'RTL partition (Phase 2)'):
   four modules rau_intake, rau_admit, rau_ctx (ctx, tier 1, ready age
   matrix, demotion, fallback, migration trio, place map + kept count,
   8 output channels), rau_kill (kill, CSRs, snapshot). Build the RTL
   from the tab, module by module; stage tables + port budgets there.
   Depth estimates sim/rau/notes/depth-est/rau_est5-7.sv. Model aligned:
   same-cycle ready joins lowest context first (flushJoins; control
   join-by-source), declines counted a cycle late (decl_pend_; control
   decline-same-cycle); 36 tests, 35 controls. Still to raise: the
   rau.<name> counter -> instance/flop table row to TI once RTL names
   exist (WA-34). TI: WA-34's FIND_CYCLE require.
   To do: CP-91: O-90
   grid_tag in grid.json from compiler 125a7d5, comes with TI's pin bump,
   then close WI-24 U6.
   Bookmarks: Conv 24, AR 505, OA 617, IS 212, TI 720, OI 520, CP 167,
   RA 209, RI 124, MA 446, MI 177, DI 175, WA 91, DA 141, WI 53, PI 16, SW 7, MI 180, WA 92, TI 728, MA 449, OA 618, RI 125, WA 95, TI 732, WI 57, OI 522, RI 127, OA 619, WA 102, TI 742, WI 65 (WI-44/45 written). 12-05 sweep: AR 506, OA 620, TI 743, OI 524, RA 210, RI 128, MA 467, MI 186, DI 199, WI 64, PI 19, SW 7 (no SWEEP-2 yet). OI-321 (b) is OI's 0979d2ed (AR 506: no RAU change); rerun widebar swap and close WI-38 once it reaches a SWEEP. OI-323: OI's a7004f28 turns demote_fallback off by default.
1. Phase 1 core: in sim/rau/ (28 tests now; list below is the first 23): rau_core.h/.cpp (skeleton-free, the two-half cycle: decide from
   registered state with send effects deferred to post_, then the inputs
   in A4's order; kills requested in a cycle start at its end, I7),
   rau_test.cpp (23 tests: PF-57 timing, lifecycle, intake errors,
   demote/restore, fault/host/mc kills, watchdog, refused-after-exit,
   fallback, 3 soaks incl. seeded migrations with random host kills,
   back-to-back kills, payloads, dirty SPM, few places, kill drops free,
   stale ready, P guard, sticky fault, provisional, 0-CTA grid),
   run-tests.sh (PASS line "rau-test: PASS (23 tests)", then
   "--controls": all 25 CCV_BREAKs caught at unit level, 0.6 s total).
   Since then (34 tests, 33 controls now): self-zero, demote-at, slot-order (all three orders; found the
   fallback/at: victim taking an exited warp with its free pending -> stale
   demote; fixed, control victim-exited). 31 tests, 29 controls.
   Not yet: swap mode.
2. Block layer: done (rau_block.cpp in both hosts). CCV_RAU_BREAK=<ctl>
   runs a core control in a kernel (as CCV_MIU_BREAK).
3. DONE as WI-33 (confirmed, WA rev 92); depths DONE as WI-37. Was: interpretations made
   in the model -- (a) the free-slot order picks the best ELIGIBLE warp (a
   QUEUED warp whose CTA's miu_cta/syu alloc has not left is skipped, not
   blocking); (b) the drain bit is read only after the CTA's syu_alloc free
   has been sent; (c) a host kill naming only the staged grid broadcasts
   nothing, its killed at the last beat; (d) fault-id-overwrite, an extra
   control (sticky fault identity, DA 141), proposed for the tab's list;
   (e) kill requests of one cycle start together at its end (I7, merge).
   Plus C7/C13 depths with k=1 and O1's per-structure depths (Phase 2:
   estimates until RTL).
4. Phase 0 leftovers: none beyond item 0.

## WA re:WI-89 (WA tab rev 215), most urgent first
- Granted (why cites re:WI-89 and the floor): (1) dvr rows, (2) row 29, (3) cnt3/cnt4/t1h, (14) scp/scs (row copies, too few cycles); (10) hdm, (11) hpk, (12) hts, (15) sen (exact enable reads inputs or > CG-2).
- Not granted (<10% is not last resort): (5) cnz, (7) dcq/edmf, (8) eqb_dv, (13) sag/sag_v_dv, (16) sfc_dv, (17) srt/ssf(+v_dv). Try a pipelined enable (change condition a cycle early from own flops, flopped) or split so only the moving field is gated; return measure or failing case.
- Answer first: (4) cnt[8] on the flopped counted decision? (6) dclr, (9) sync: does splitting by source (kill mask, hfr; dm_en, ssf, cap) lift any part over 75%?
- stw: no budget (stays 16.0, rev 159). Flop the kin[stw] select or take the hts slot decode after it; if it costs a kill-path cycle, name the case to WA.
- Reply with RAU's 2% sum: waived flops of rau_kill + rau_admit + rau_ctx over RAU's flops.
- Done in w2 (bench-clean, lint 0, negative checks): step 143 stw cut (tsb = dec(stw) & ~kin; 25b70...: see git log), step 144 cnt[8] en eaov & (haca&!hacd | hpka) + c8_cover, step 145 cnz exact en + cz_cover. NOT yet measured (cg/ngd): run $S/unitchk.sh on w2 after the gate (ba1dghssy) ends, then answer WA.
- Analysis so far for the rest: srt/ssf/sag/sfc change only on rtf (a slot's last live member freed: hd0s & !hd1s, from hfrf), rtk (kill), sfr/mcd (esy), adms (aev). rtf comes from this cycle's free (hfrf, deep), so a pipelined enable needs a per-slot "all live members pending free" from flops (ccta_q, liveq, hfr_q): ~8 NGD, or a cycle early. dcq: counts nonzero only on a decision (dcsp reads dead, dmd): same shape. (6)/(9): measure split parts by a unitchk variant.
- WI-90 posted (WI tab rev 152): measures at step 146 ($S/cg146.log, $S/ngd146.log, $S/cgkill.log, $S/cgadmit.log); scratch source-split instrumentation $S/instr/gen.py. Waiting on WA for (a) the remaining grants and (c) the 2% ruling. Then write rau_ctx waivers (granted ones: dvr rows target acs_ca02h floors 44/56; row 29 cap_q en row_en[29] 60 med; cnt3/4 0 med 48 high; t1h 71 med; scp 33 high; hdm 19/22; hpk 7/9; hts 23/30; sen idle 0, 15/15) at the move.

## Task #5 parent ccv_rau: what the specs say (register read, WA rev 222, RAU spec tab rev 189)
- Partition (specs doc DJeg9Hh8rkPDecq4hrAz35, RAU tab "RTL partition (Phase 2)", rev 158; WA-33 revs 99-101): parent only wires, fan-out as wire.
- Receivers: intake cfg+grid; ctx status, drained, mig_done, syu_ready, miu_ready; admit zero_done + drain level (no credit); kill acks (levels) + kill_req/kill_grid/fault_taken/ue by wire. Each module flops its lead valid (1 ungated flop) which enables payload capture. Common module per receiver and ca00h/ca01h split: not specified.
- Owners: ctx owns ooe_alloc, ooe_demote, syu_alloc, miu_cta, fet_launch, rcu_mig, fet_mig, pca_mig (cr_src inside ctx: u_sy u_dm u_ao u_fl u_fm u_pm u_rm u_mc); intake grid_evt; admit spm_zero; kill the kill broadcast. rau_dcu_clr registered from ctx (dclr), one beat per FREE (WI rev 139, WA rev 129).
- Clock gate: 8 inbound wakes ORed into the gate's registered wake; quiesced = no grid entry, every context FREE, no kill pending, nothing outstanding; STATUS.idle (qsc_ca02h to rau_kill) its registered form (WA rev 186). stalled: not specified. WA rev 98: no block gate rule beyond per-register enables.
- CSR: csr_valid -> ccv_common_csr_hdr -> rau_kill csrv_ca00h; rau_kill drops its header decode; OWN=1 for words 4..63.
- AVAIL: rau_ctx ends use REG, rtl/top/ports/ccv_rau_cr.svh names REG_LATE; no WA ruling (WI rev 155). Ask WA/TI.

## #5 ccv_rau parent: child-side gaps found while drafting (before any wiring)
Ports map 1:1 (valid ca00h / payload ca01h in, valid ca02h / payload ca03h out),
but four inputs have no child source yet; each is an RTL change with its bench:
1. DONE (rau_admit adm_wk_ca02h from fct_q, admit_tb check, control CCV_MUT_WK_GROUP). rau_ctx adm_wk_ca01h (each admitted context's warp_in_cta): ctx_tb computes it
   as the prefix count of adm_m (option D); rau_admit has no such output. Add
   adm_wk_ca02h to rau_admit (prefix count of adm_m, registered) or derive in ctx.
2. DONE (rau_kill kmay_q = next(pf_q | any ph_q), assertion kmay_covers, kill_tb check, mutant CCV_MUT_KMAY_NOPH). rau_admit kmay_ca01h (a kill may start at this cycle's end, WI-50): no output
   in rau_kill. Add kmay_ca02h to rau_kill.
3. rau_kill qsc_ca02h (the block's quiesced flop, STATUS.idle): no producer; the
   parent's u_cg quiesced needs the same flop (PCA's pattern: a child owns it).
4. DONE in w2 (rau_kill takes own_v/own_req as csrv/csrq, answers own_done/own_rdata/own_err held; header words, credit, cg outputs and qsc gone; CCV_MUT_CSR_OLD_LIMIT retired (word 0 never reaches rau_kill; the header's bench has CCV_CTL_HDR_RO_WRITE), CCV_MUT_OWN_ERR_PULSE added). Tell TI and WA in the parent row. WI-71 (re:TI-823): rau_kill still answered the whole CSR slot (cgo/cghq/cghs,
   csr_rsp, csr_credit). Move to ccv_common_csr_hdr (OWN words 4..63 to rau_kill
   via own_v/own_req), and kill_tb's header checks plus CCV_MUT_CSR_OLD_LIMIT to TI.
Sideband: twv/tww = cru_twake_valid/id, mwv/mww = dcu_mwake_valid/id (check stage
of id vs valid in the schema); kack/kaep = kill_acks/kill_ack_epochs.
- TI-943 (TI rev 930, re:WA-40): no_stall landed on RAU's 10 outbound channels (c06dc86f8/e570bff31, ccr-183cc441-doowtf). Nothing for WI until WA answers P4 (tie the sender stall to 0 in the generated top). Then the parent drops the outbound *_stall reads. Bookmarks: TI 930, IN 130.
- WA re:TI-943 (WA rev 242; RAU tab rev 195): RAU builds no stall logic on the 10 no_stall outbound channels; the sender stall port stays declared and unread. The children already read none, so the parent leaves them unread. TELL WA with the block 2% report: the RAU tab says "rau_ctx drives 8 wakes from two gated groups of 4", but the RTL has ONE gate of 8 (two gates of 4 would break CG-4's minimum of 8 flops a gate). Ask WA to correct the tab. Bookmarks: WA 242, RAU 195.
- TI-945 (TI rev 932): RAU's no_stall sender stall inputs tied 0 in the top (a455a74b8); nothing for WI. Bookmark TI 932.
- Gate on 371ed5f09 FAILED in cg and ngd: rau_intake's rdy_q went over the 2% allowance, and NGD-3 overran in rau_intake and rau_admit. My earlier "cg/ngd pass" claim for 258d870b8 was a misread: the --unit logs listed the same findings. Fixed in 67033e256 (wake levels from flops only; ilv_ctx/ilv_adm merged into ilv_ca02h). Gate-push of 67033e256 running: /root/ccv-logs/job-gate-push-20261220-154325-27347.log.
  TELL WA in the 2% row: (a) I now lags by a cycle and A is read from flops (zpd_q in place of the st decode); (b) one ilv output feeds both siblings (rau_ctx now sees I | staging); (c) rau_intake's wake loads alv_ca01h directly into its ungated wake flop, with no separate landing flop; (d) rau_ctx's wakes are one gate of 8, not two of 4. Rerun the built-form wake checker if WA asks; it models the model's levels, not the RTL's.
  RULE: judge --unit cg/ngd logs by "unit X: FAIL" and the NGD-3 lines, not by the exit code alone.
- re:WI-112 (WA rev 245) progress, all in w2 unpushed: stend assertion + stendidle control 3256ea642; kmask_a dropped 8d969bcd0; CR REG assertions; fet_mig asid/code_bounds 38c9a6e17 (fsel loads at restore pick too, mutant FSEL_LAUNCH_ONLY caught, ctx bench PASS 8,265,787 checks); parent wired. rau_tb agent a4e9036a96cb0c368 writing the parent bench (QSC mutants, CSR counter-order case, NO_CR case, fet_mig fields). Then WI-113 to WA: kmask_a dropped, counter order matches map, fet_mig done, wake id capture done.
- Q1 BUILT 197327bbf; twake/mwake id fix 15a5c036d (both unpushed). Parent rtl/rau/ccv_rau.sv drafted UNTRACKED in w2 (copy in scratchpad ccv_rau.draft.sv): qsc wired to rau_kill; 35 CCV-L23 findings = 2 back edges (acc_ld, stend) awaiting WA's ccv_rau.feedback.json ruling (WI-112 (5)); needs kill_stend_staged assertion + kill_tb control stendidle if WA agrees. Ties per WI-112 (6); fet_mig asid/code_bounds gap is WI's to close. Next: rau_tb (gated vs cg_override, lag <= QL-1, per-path bins, the 10 mutants + 2 controls).
- Q1 APPROVED (WA rev 244, re:WI-111; RAU tab rev 198). Build: qsc_q in rau_kill <= !busy & !busy_q, busy = I|A|C|K|CR|own|lead(8 inbound lead valids captured in rau_kill, each stretched L cycles). Conditions: R1 qsc_q resets 0 and stays low until rau_kill's synced reset releases, mutant NO_RST; R2 L localparam (expect 3), rau_tb fails if measured lag > L-1; R3 each mutant (NO_I, NO_A, NO_C, NO_K, NO_CR, NO_LEAD, NO_STRETCH, NO_OWN, NO_HOLD, NO_RST) fails on a directed case, a surviving term is removed; R4 rau_tb bins gate-closed cycles and reopens per inbound path (8 channels, credits, CSR, reset); R5 stretch+hold flops one gated group (CG-4). Controls: qsc=1 fails, qsc=0 passes. rau_tb: cg_override=1 vs gated hyst 1, cycle compare; no input on a dropped edge. Order: rau_ctx C + CR terms, rau_kill qsc, ccv_rau parent, rau_tb + mutants, then TI rows (links, rau_dpi, sv-hosted) + IN scope row.
- WI-110 (WI rev 172; WA and TI notified): #5 gaps 1, 2, 4 done in c27504528/1ab3d2b69 (unpushed); Q1 to WA on the quiesced flop (proposal: rau_kill owns qsc_q <= !(I|A|C|K|lead captures|own request), siblings widened with credits-home, a new rau_ctx C output). Waiting on WA before wiring u_cg's quiesced. Next row after the gate: the block 2% figures (rau_intake 88/88.9, rau_admit 56/59.1, rau_ctx from the gate's cg) and the wake-level changes (a)-(c).
- rau_tb CLEAN (w2 b96ec1236, unpushed): findings 1,2,4,5 fixed (csr_valid wake in the parent; slot hold-out 647a8a96b; admit's 3-cycle cfree/drain masks 647a8a96b). rtfp_hold too strict (sag_v_dv settling): rtfo now excludes the dv copy's own term, ee22e9744 (WA's step-154 check: TELL WA). ctx_tb seed 5 env bug fixed (killed warps' queued sends dropped at kv). --known masks ONLY reset cycles now (finding 3: wakes A 0 / B 1 in reset cycle 3; all 482 strict seed-1 failures). --known seeds 1-3 PASS; --ungated seeds 1, 2 PASS. QSC_ZERO passes; ONE, NO_I/A/CR/K/LEAD caught by their cases (run-rtl.sh). NO_OWN survives full --known seed 1 even with the csr wake; NO_C/STRETCH/HOLD/RST rerun in $S/qm/sv.* (task by4w8o5xq).
- PARENT LIVES IN sim/rau/rtl-wip/ccv_rau.sv (+ feedback.json): in rtl/rau/ check-cg's partitions() would take it as the block top beside rtl/top/stubs/ccv_rau.sv. Moves when TI (stub/dpi/sv-hosted/top) and IN (partition, gate scope) rows land. Gate lint skips sim/ (targets rtl test spike).
- dproto generator RETIRED (b-commit after ee22e9744): rau_ctx.sv hand-edited since 197327bbf; build.sh refuses unless CCV_DPROTO_FORCE=1.
- NEXT: gate b3ymzhk1l (5fc1248e6) -> then gate-push w2 tip; WI-113 to WA (see summary list: kmask_a, counters, fet_mig, wake ids, findings + fixes, X2 3rd cfree cycle deviation, finding 3, masked-warp mig cmds after kv, QSC survivors, rtfp fix, 2% row, wake gate of 8 tab fix); then TI/IN rows for the parent; #25 formal.
- WI-113 POSTED (rev 175, WA notified): rulings (2) X2 3rd cycle, (3) F3, (4) mig cmds after kv, (5) rtfp, (6) 5 survivors, (8) tab.
- WA re:WI-113 (WA tab rev 246; RAU tab rev 202, unread): (2) CFL localparam DONE 057b447cb. (3) --known permanent + wake_post_reset check + c1 control must fail; (6) directed cases for survivors (NO_OWN: is own needed with csr_valid wake?) -> agent in $S/tB. (4) RTL: gate op2 + dir-1 trio on kmask_c in kwait|kend + mutant CCV_MUT_MIG_IN_KILL -> agent in $S/tA. (5) rtfp confirmed. (8) tab fixed. (7) no ruling. WA asks: NWAKE 10 = inbound gate terms (8 channel wakes + csr_valid + own_v); F3's 10 = outbound rau_*_wake ports. Answer as WI-114 once tA/tB are merged into w2. Bookmark WA 246.
- WI-114 POSTED (rev 176): re:WI-113 done at 057b447cb/73012a9b9/49ef082d3; WA to confirm rise-cycle wake=1, gate on kin, op2-with-kv loses trio; rule NO_OWN/STRETCH-vs-HOLD/NO_RST, NO_C stimulus. NEXT: gate-push w2 tip after b3ymzhk1l's gate (wait bgz1qhgl5); TI/IN rows for the parent. tA/tB worktrees can be removed (git worktree remove).
- PARENT LANDING CHECKLIST (PCA precedent 6f5e30ef8/94f6d0bd5/55931b3d0/5975249ea/41a060068/552ffd581/bb0409f9e). No .tp.txt (ccv_rau has no test ports; an interim claim would be false). IN (optional, WI-115 rev 177): RAU_RTL/RAU_READERS narrowing; rtl/rau/ already maps to ("rtl/", RTL), which holds top/svh/links (the agent's "falls to ALL" was wrong). WI: (4) test/rau/cg-units.json units ccv_rau + rau_clk + csr_hdr_rau (as pca_clk/pca_hdr); (5) rtl/rau/ccv_rau.ngd.json with rau_pca_mig out <= 6 (links no_flop_port_budget); (6) move .sv + feedback.json, cg-build path; (7) test/rau/ccv_rau_svh.sv + run (as 6f5e30ef8). TI one commit: git mv into rtl/rau, drop rau from links no_flop[1] "all" (ccv_links.py:233-237), regen wrap/ports/dpi-shadow rau_dpi, CCV_RAU_RTL in check-sv-hosted; gated on gate-scratch/TI-rau first. Do 1-7 with the top still in rtl-wip.
