# WI handoff (RAU implementation)

Session session_01QPk2jzTVJ6n7VNnoinY5Md ("WI RAU block implementation"). Branch `ccr-5f99894c-6m6fgl` in both repos. Brief: docs/rau-impl.md (WA).
Started by Daniel 2026-12-01. Session home installed (Daniel approved).
Daily sweep task trig_01XsWJno7bTUzH42yUUW3P2x, 02:51 PT.

## Working rules beyond CLAUDE.md
- Base is ce6eb9b3 (ti-rau1, TI-697), fast-forwarded to WA's bf85ebcb
  (handoff docs). Merge others with `tools/sweep-merge.sh`, never plain
  `git merge` (a fast-forward is fine).
- Push only via `CCV_PUSH_BRANCHES=ccr-5f99894c-6m6fgl tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task. Never ungated; the Stop
  hook's "unpushed commits" nag is not a reason to bypass the gate.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (WA: 4 jobs OOMed check-cg).
  Nothing heavy beside a gate. Toolchain not yet installed in this container.
- Own only sim/rau/, test/rau/, rtl/rau/, WI tab. Schema/params/tools/stubs/
  kernel.cpp make*/blocks.list/events.json = rows to TI. Architecture,
  budgets, partition = rows to WA. Never pick an NGD budget.
- Model decisions from registered state and own receivers only; oracle for
  checks only (the stub reads k_.orcs for identity -- the model must not).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Sweep minute 51 (rau-impl.md §8); ask OA to add WA/WI/PI to the series.

## Register state
WI tab a6f35a42-72ad (WA made it; table ids: Opens m8yvbw8rqgz.663, Responses
m8yvbw8rqgz.725). Write rows: Claude_Docs update, ref node a6f35a42-72ad,
container project JApHYjaUESeq8tsGMGXMU5, engine prose, op insert target
blocks [table id] side end, source as blocks inline [row of cells of
paragraphs]. Opens columns: ID|Decision|Severity|Impl|Needs|Description;
Responses: Re|Date|Needs|Response. notice.py prints tab=None until the
roster merge lands: replace it with tab=a6f35a42-72ad.
Written at WI rev 8: WI-1 (TI: task 118 pieces), WI-2..WI-17 (WA, grilling
round 1, groups A-P; TI items A3 H3 I1 I16 J3 N1 P5), WI-18 (OA: sweep
minutes; answered OA 602, WA 47/WI 51/PI 55 on OA's ccr-9eb50716-lecnjf; closed
agreed, Needs none, WI rev 9). Notices sent to WA, TI, OA (delivered).
TI-698 applied: Needs on WI-2/9/10/11/15/17 now WA only (rev 10); WI-1
closed agreed/none (rev 11). WI-19 to TI: coverage bin names for kCoverBins
(rev 12, notice delivered). WA answered round 1 (WA tab c7e32865-f040 rev 62; digest in scratchpad
sim/rau/notes/wa-answers-1.md;
49 agreed, 72 rulings, 5 routed TI; corrections A2 A5 G4 G6 I4 O2 P5).
WI-2..WI-17 closed agreed/none (rev 13). WI-19 updated (+decline_kill,
+kill_host_stale; EV_RAU_ADMIT the only M0 event, WA N2), TI notified (rev 14).
WA's asks of WI: report run-finder (C7) and context-pick (C13) depths, pick
search cycle k; per-structure depths for Phase 2 (O1); log rau.mig_done_max
and rau.drain_wait; F7 proxy logged, not binned; asserts F4/A6/I1/H6;
CCV_P_W_DRAIN_WAIT = 2 bits until TI's param.
Grilling round 2 (validation; Daniel asked): WI-20 Q events (WA, TI),
WI-21 R lock-step (WA, TI), WI-22 S directed cases (WA), WI-23 T formal
(WA, AR, TI), WI-24 U neighbours' contracts as assumes (OA, MA, RA, AR, WA),
WI-25 V model interpretations (WA). WI rev 17; notices delivered to WA, TI,
AR, OA, MA, RA. Draft: scratchpad grill/wi-grill-2.md. Watch for answers.
OA 603 answered U1 (asks of RAU 1-5); WI answered in Responses (rev 18), and
the model's condition 1 now declines while pend_fault_/pend_mc_ (I6 gap) and
fails on a stale demote send -- scratchpad rau/ has it.
TI-699, RA 190, MA 373 answered (WI rev 19, Needs WA: rcu_mig in cond 6,
other ready-skipping restores, R4 reset-stage param). Model: ready_owed_ per
context (provisional restore owes MIU's ready; dropped before later readies;
unowed MIU ready fails), drain_wait <= CCV_MIU_KILL_QUIESCE + 2 hops.
stale-ready test rebuilt on the provisional race. Bookmarks: OA 603, TI 696,
RA 190, MA 374, AR 488.
AR 486 answered (WI rev 20, Needs AR: SYU ready in flight past op 3). Model:
gapped-beats test (26 tests), ASID change with a grid live/staging fails.
Formal plan settled: reduced params as bench module params (unit file), bind
file rcu_q53_chk style ($assertoff), RAU alone under assumes, PDR-direct
(TI's flow/budget), state+valid reset, payloads free.
AR 488: op 3 needs SYU's ready latched -> provisional restore only for a warp
with ready_syu and without ready_miu (model changed, rev 21, Needs WA confirm).
WA rev 65 answered all of round 2 (digest: sim/rau/notes/wa-answers-2.md). Taken at WI rev 22 (Needs WA, MA: TI-700
has two answers, MA 374 vs WA option 2). Model: kKillRaceWindow 8 +
killed_until_, miu_strays knob (on until MI-95), watchdog compares before
counting, fault deferred to fault_now_ (dropped under a same-cycle mc), V3
no-broadcast kill keeps the search, cond-6 rcu_mig-alone assert, 8 new bins.
Tests: 28 (gapped-beats, kill-race, kill-edges new), controls 25.
Owed later: events row (WA's 7) to TI at Phase 3; WI-19 bin list grows by
the 8 bins; PF-57/58 max stats; Q6 counter/fault-id compare; T2 corrected
properties in the bind file.
WA 67/68, MA-63/378, TI-703 taken (WI rev 23): provisional restore only at
ready_owed_ 0 (>1 fails); post-kill MIU ready drops + fails unless miu_strays
(bin ready_after_kill_ack must read 0); kill-race test negative. After TI's
change: kFindCycle/kSearchCycles -> CCV_P_RAU_FIND_CYCLE/_SEARCH_LEN.
WA 69 (WI rev 24): ready_after_kill_ack its own bin (not ready_stale), must
read 0; its control (responder acking without MIU's floor) is check-rau-rand's.
MA 380 (WI rev 25, Needs TI): miu_strays on -> unowed MIU ready into bin
ready_unowed_stopgap (not ready_stale); off -> fail. Run-level excess check
(1 on predkill) is TI's kernel check. Knob off once OA 588/MI fix lands.
Edit a cell: replace target blocks [the cell's paragraph id] with ifHash (its h)
+ ifRev (the read's rev), with {as:markdown, from:{kind:inline, content}}. Draft source:
scratchpad grill/wi-grill-1.md.

## Register bookmarks (2026-12-01)
Conventions 23, AR 485, OA 602, IS 210, TI 698, OI 508, CP 166, RA 189,
RI 113, MA 372, MI 133, DI 140, WA 62, DA 141, WI 14.
WI tab a6f35a42-72ad (WA made it); roster WI line on WA's branch.

## Findings from ramp-up (to raise)
1. Task 118 not landed anywhere: no makeRau/CCV_RAU_IMPL, no blocks.list or
   gate-scope entry (sim/rau falls to ALL = full gate per push), no
   check-rau-unit job. The new channels (cru_rau_grid, rau_cru_grid_evt,
   rau_spm_zero, spm_rau_zero_done, miu_rau_drain) are not in stub.h's Ch
   and nothing drives them. Phase 1a's exit (stub's kernels pass with the
   model) needs the CRU stub's grids from launch.txt, since the model may
   not take T/ctaid/launch block from the oracle -> say so in WI-1.
2. schema/events.json has UNIT_RAU but no EV_RAU_* events -> TI row if the
   model's events need them (bins go through k_.hit, kernel.h kCoverBins).
3. Compiler pin 6536de5 lacks m0spm..m0last (27d18c6 has them; TI-688 owed).
   O-88..O-94 (CTA/grid lifecycle) only on IS's branch 8d23f02, not released;
   ccv-sim's fault record has no grid tag (O-90).

## Open work, most urgent first
0. Pushed: the block layer 990e6337 (SCOPED PASS 28/28; rau_block.cpp,
   makeRauModel, EV_RAU_ADMIT, kernel bookkeeping, CCV_RAU_NOTES=1). Next
   push adds: WA's first_ctaid (beat 1 [63:32] loads the ctaid counter, done
   at count; test first-ctaid) and PCA's guarantees (PI-7 (3)):
   checkPcaGuarantees (mig_open_, state per direction, restore place bound,
   mask/epoch move only after kill_valid), a non-mc kill while acks open
   fails, non-concurrent cap 1, a PCA done >8 cycles into a kill fails
   (kill_start_at_, bin pca_done_in_kill_race). Controls mig-resend,
   kill-mask-early: 29 tests, 27 controls.
   Integration (scratch only): worktree of gate-scratch/TI-rau1 (432c4f69,
   task 118 part 1) at scratchpad/ti; build/compiler symlinked; gen-*.py;
   blocks.list + sim/rau/rau_core.cpp, rau_block.cpp; tools/check-skel.sh;
   scratchpad/runall.sh <wt> <out>. Kernels with the model: 66/69; swap,
   provswap, vadd6 wait on WI-26 (TI binds the oracle per lifetime, TI-707,
   first in TI's next bundle). atom runs with demotion off in M0's suite
   (WA rev 75) until OI's fix; say so in the M0 notes.
   Settled: WI-27/28 (OA 605: fallback report off by default, V-64 from
   OOE's dequeue; rerun slotform/lnorm1/transp4/atom when OI lands OI-305
   (18), then close WI-27/28). PI-7 (3) answered rev 29; PI rev 10 ruled a
   dir-1 for a dead warp dropped, dead bit clears at dir-0 only (WI agreed
   rev 30); WA rev 79 keeps the forced dir-1. TI-712: kill limit 8,250 and
   quiesce 4,121 come from params; WA rev 86: grid_cause = kill kind, 2 for
   every machine check (model already); TI fixes stub/schema/CRU check.
   Owed: re:TI-707 row naming the pushed commits (990e6337 + the next).
   Bookmarks: OA 605, WA 86, TI 703, PI tab a7a89d54-1290 rev 10.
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
   Not yet: admit-per-warp (a kernel control; split admission), the
   CCV_RAU_SELF_ZERO path untested, swap mode, at:<c> untested.
2. Block layer rau_block.cpp (makeRauModel, ports, rau-pc-from-drained in
   the host's drained check, EV_RAU_ADMIT) waits on TI's task 118 (WI-19):
   no branch has makeRau/CCV_RAU_IMPL or the new channels in stub.h (checked
   every remote branch). Draft against stub.h's API once TI names the hook.
3. Raise to WA (one WI row, once the core is pushed): interpretations made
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
