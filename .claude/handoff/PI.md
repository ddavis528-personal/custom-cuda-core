# PI handoff (PCA implementation)

Session session_01QPk2jwn2SMZaq2ZEqkeg8m. Branch `ccr-d7928e6a-vw8cq0` in
both repos (the compiler checkout's branch is an old CP commit, cc69326; PI
owns nothing there). Brief: docs/pca-impl.md (WA); spec: PCA tab of the
per-block specs (live rev 83; snapshot docs/design-snapshots/pca-spec.md).
Started by Daniel 2026-12-02. Session home installed (Daniel approved).
Daily sweep task trig_01MmZit7vdodk53aSzPFTW9G, 02:55 PT.

## Working rules beyond CLAUDE.md
- Base: main at bf2a7776 (ce6eb9b3, ti-rau1, is in it), merged with WA's
  56253097 (PI tab, roster line, pca-impl.md at tab rev 83). Merge others
  with `tools/sweep-merge.sh`; on "unsettled", a hand merge of only the
  named files, with git merge --no-commit under a timeout.
- Push only via `CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0 tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task. Never ungated.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (4 jobs OOMed check-cg for WA).
  Toolchain installed in this container (Verilator 5.052, 2026-12-02).
- Own only sim/pca/, test/pca/, rtl/pca/ (once WA's Phase 2 lands), the PI
  tab, and `<module>.ngd.json` files (numbers are WA's). Schema, params,
  tools, stubs, kernel.cpp make*, blocks.list, events.json, check-kernel.sh
  = rows to TI. Architecture, budgets, partition, exit criteria = rows to WA.
- Model follows the PCA tab, not the stub (WA-23 (a)): keep a killed warp's
  places for RAU, ack only once every credit is home. Decisions from own
  receivers and registered state only; oracle for checks only.
- Refusals become RTL assertions in a bind file too (WA re WI-24 (2), tab
  rev 83). Row credit on ccv_rcu_pca_mig leaves PCA from a flop at 0 NGD
  (AR 487; never FLOPPED 1 PULSE 0).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Read the ISA from the pinned snapshot (tools/compiler.lock 6536de5 = v1.8
  era); v1.9 (O-88..O-94, IS-28) is on IS's compiler branch 8d23f02.

## Register bookmarks (session-start read, 2026-12-02)
Conventions 23, AR 489, OA 604, IS 211, TI 701 (TI-705), OI 509, CP 167,
MA 380, MI 139, DI 140,
DA 141, WA 73 (re:PI-2), RA 194, RI 116 (RI-88), PI 6 (PI-5; PI-1; re:TI-704: bit2 = UE in one slice, PI pushes sim/pca on
its branch; PI-2 to PI-4, grilling round 1, rev 5). Nothing with PI in Needs. OA, IS, OI, CP, MA, MI, DI
were not read row by row at start (revs only).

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

## Model rules settled in round 1 (beyond tab rev 83; WA rev 73 re PI-2,
## RA 193/194, RI-87/88, AR 489, TI-705). Full digest: PI-2 rows in WA tab.
- Loop: COMB 8 cycles in model and RTL (A1). Skeleton can't yet (PI-5 (1));
  run its 9-cycle loop meanwhile, name it, report both, tag figures by mode.
- K = 4 is OOE's idle-R (R busy 3 of every 4), not MIG_MAX (A2). No 72
  assert (A3): log cmd->done and first-valid->last-credit, median/worst.
- Read row k when c + 2 > p + q (B1). Credits go oldest-first; to the skid
  head, else the oldest unreserved pipe row, which sends at its s+2 (B2;
  a credit landing that cycle counts under COMB). Row 0 + div RF read only
  with a fet_mig credit (B3). Tail clears at last credit home; done pends
  per warp; assert on the tail (B6). Refuse > MIG_MAX at PCA, cmd landing
  to done send, demotions too (B7). Bank turn on back-to-back = stat
  restore_bank_turn, not a bin (B8).
- Demotion: receive FIFO depth 4, head-only writes; same-cycle cmd+row
  writes (C2); refuse a demotion row/div state for a restoring warp, after
  the dead-mask check (C4); staging register by directed test (C5).
  Row before its command: accept, reach row_before_cmd by unit test (RA 192).
- Banks: read wins a tie; write waits <= 6 from writable, steady state too;
  report a 7, don't loosen (D2). bank_stall counts cycles (D3).
- Kill: in kill_valid's cycle no read, no fet send, no done decided; rows
  already read still go (E1). At mask: drop shadow for every warp in it,
  queued restores, pipe/skid rows, rx rows, staged state; dead |= mask,
  bit clears at that warp's next command (E2, E3). Credits return in landing
  order (RA 193): count killed-warp rows sent through the mask cycle, ack
  when that many are home (E5). New epoch: union, old never acked (E6).
  Assert 28 from kill_valid's cycle to ack high (E8).
- ECC: per-slice flip set, no Hamming (F1); ce counted at check s+2 for
  every read (F2); ue row goes out as read (F3; RCU round-trip check fires
  until RI's exemption, say so in notes); after a ue's s+2 read/send
  nothing, drop pipe/skid incl. the next restore's (F4). ce_alert via
  cru_err send ue 0 warp 0, a cycle after the count (F5). ue done waits for
  both done and cru_err credits; a demotion done may pass it (G1).
- Enable also on while a cru_err message waits (H1); assert no state change
  with enable off but input landings. Wakes: flops written every cycle (H2).
- Events: PCA_READ, _WRITE, _SKID, _DONE, _KILL_DROP, _ECC, _IDLE, _DIV.
  Unit-harness bins count for M0 once check-pca-unit gates them (I1).
  pca-kill-early-ack pending TI's kill-quiet check (I2, PI-5 (2)). No cycle
  bar; >0.2% slowdown on S1/cm32/cm128 goes to WA (I4).
- RCU side: demotion row gap <= 1 while dm_cred > 0 and PCA not stalling
  (RA 194, RI asserts). RI-87 (1): name the ue-exemption hook for RI.

## Open work, most urgent first
0. Round 1 closed but PI-2 (WA answered all, rev 73; folded above) and
   PI-4/PI-5 (TI). PI-5 raised at PI rev 6, notice delivered: COMB sender
   mode, kill-quiet skeleton check, PI-4 (2)-(5) settled by WA. Close PI-2
   once the model holds the rules; WA folds tab edits (A3, B1, B7, C4, G1,
   H1, I2) in its next rev: re-snapshot pca-spec.md then.
1. Phase 0: done: WA merge a416577a, roster 0bc6d11d, session home, sweep
   task, this file; PI-1 (task 118 and findings 1-3, 5) raised to TI at PI
   tab rev 2, notice delivered. Toolchain in; first gated push 06f2afa9
   (SCOPED PASS 4/28). Ask OA to add PI (minute 55) to the
   register skill's sweep series (rau-impl.md section 8) if WI has not.
2. Phase 1 (M0): sim/pca/ committed (pca_core.{h,cpp} skeleton-free,
   pca_block.cpp = makePcaModel, pca_test.cpp + run-tests.sh, "pca-test: all
   passed (27 tests)"). Not built by either host until TI lands task 118
   (kernel.cpp case Blk::PCA on CCV_PCA_IMPL=model, blocks.list, gate-scope
   map for sim/pca, check-pca-unit). Tell TI makePcaModel exists (PI-1).
   Trial: throwaway worktree /home/user/pca-try (kernel.cpp + blocks.list +
   build-skel.sh patched, never commit from it); build/try/sweep.sh (69
   kernels stub vs model) and build/try/stress.sh (11 forced-migration runs).
   Results: all clean (rc 0, 0 check_failures, 0 violations). Default
   runs: only swap +0.31% (648->650, one migration) and provswap +0.05%.
   Stress: t4_at760 +0.68% (4 restores, bank_stall 36, max_write_wait 6 =
   D2 limit), v6_pl3_mlc +0.22%, v6_tb1000 12 saves/restores +0.11%.
   Skeleton cmd->done 43, valid->credit 40 (REG_LATE 9, R idle, lone).
   No kill reaches PCA in any kernel: kill bins by unit test only.
   Still to do: pca-interleave control (per WA), RI's ue-exemption hook name.
3. Report depths early to WA (Phase 2): 1,024-bit SECDED row path, row
   address place*16+place+row, divergence RF read onto ccv_pca_fet_mig.
4. Bench table (pca-test --table; median/worst over 3 restores, 2 back to
   back): REG_LATE R idle 48/84 cmd->done, 45/45 valid->credit; REG_LATE
   K=4 76/143, 73/80; COMB R idle 43/75, 40/40; COMB K=4 75/142, 72/80.
   Kill ack worst: lone REG_LATE 10, COMB 9; behind live rows R idle 10/9,
   K=4 14/14; bound 28. Report to WA in a PI row (A3, I4 swap/t4 findings).
   Was: measure the 3 x 2 restore table (first valid to last credit; command to
   done; R idle and K = 4) for WA and TI-703's restore-done bound.
