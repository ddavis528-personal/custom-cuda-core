# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y,
  tab node 1df7a085-db52, rev 20), the RAU tab (body 090626bb-a50c, rev 122)
  and the PCA tab (body 94b3a0ea-7224, rev 79) of *Per-block specs*
  (DJeg9Hh8rkPDecq4hrAz35). Both tabs carry WA's owner line.
- WA writes only its own register tab (node c7e32865-f040; opens table
  m8yvbw8rqgz.815), minting WA-n. Interface and parameter changes go in
  WA's tab as rows with TI in Needs.
- WI (RAU) and PI (PCA) are the implementation sessions. WA writes their
  handoffs (docs/rau-impl.md, docs/pca-impl.md), tabs and roster entries.
  Daniel starts them, on WA's advice.

## Working rules beyond CLAUDE.md
- Merge another branch with `tools/sweep-merge.sh <ref> <msg>`, never plain
  `git merge`: git's recursive merge ran for minutes here without finishing.
- The core's compiler pin is on custom-cuda-complier `release`. CP-86
  (release afd83f6) adds `.ccv_kinfo` v1 (shared bytes, barrier count),
  F-SHARED in ccv-sim (`-shared-bytes`), the faulting warp in `-cta`'s
  record and `shared`/`barriers` lines in launch.txt. TI owes the pin bump.
- Schema beats the spec tab. `ooe_alloc` carries ctaid, warp_in_cta,
  barrier_count and cta_slot; `fet_launch` only warp_id, tier1_id,
  start_pc, code_bounds, asid, cta_slot, live_mask (210 bits).
- Docs edits: replace a block with `{"as":"markdown","from":{"kind":"inline",
  "content":...}}` guarded by ifHash; find blocks with a `search` payload.
- Never write the working tree while a gate runs; draft in the scratchpad.
- Gate with `CCV_JOBS=2` on this 15 GB, 4-core container: at 4 jobs check-cg's
  Python grew to 6.4 GB beside check-ngd and the memory cgroup killed both.

## State at 2026-11-30
The history is in the register (WA tab, revs 1-34) and the tabs' own text;
this is only what is live.
- Session-home installed. Daily sweep trigger (minute 47,
  `CRON_TZ=America/Los_Angeles 47 2 * * *`) not created: create_trigger
  was refused by the permission check, needs Daniel's approval.
- Rows: WA-1..19 all answered. RAU tab rev 122 and PCA tab rev 79 fold every
  answer (status line, open items, bins and controls, deadlock table, M0
  kernels list with CP-88's tools). WA-19 (drain counts SPM writes) settled
  by MA-58 and AR-478 (SPM answers a write pass only once in its bank, a
  partial-word RMW a cycle later; TI adds the doc and stub change).
- Applied by TI on its branch, not yet on main: WA-17 whole (TI-683:
  ccv_pca_cru_err, ue on pca_rau_mig_done, grid_cause, drain channel with
  CCV_LAT_DRAIN_SLACK 1), WA-18 (1)-(3) (TI-684), the kill-limit derive
  49,248 and CCV_PCA_KILL_ACK_BOUND 72 (TI-686). WA-18 (4)'s stub items go
  with WA-5 (c), TI task 118, after the DA rev 139 gate.
- Still owed to WA: OI's OOE _FIXED terms (OA 587's OOE kill and drain
  bounds); OI's fallback run at 50 and 2,048 (sets demotion_threshold's
  reset); TI's pin bump to 6536de5 (CP-88) and landing of TI-675/679/683/
  684/686; PF-56 (free-slot order); IS-28 agreed 12-01; O-n from IS owed.
- Drafts in the scratchpad, path-checked: rau-impl.md (WI), pca-impl.md
  (PI), this file, exports (RAU rev 122, PCA rev 79, arch rev 20) and
  land.sh. CP-88 waits on rau-impl.md naming the M0 kernels' owners. The WI
  and PI Conventions rows are AR's (reserved); WA adds their tabs and roster
  entries when Daniel starts them (MA's precedent).
- PCA open item 3 (a parked-bit ECC inject, like CCV_DCU_ECC_INJECT): WA
  raises it to TI when PI starts.

## Bookmarks (tab revs read, sweep of 2026-12-01)
DA 141, AR 485, OA 593, IS 209, TI 693, OI 505, CP 164, RA 187, RI 113,
MA 349, MI 123, DI 131, Conventions 23, WA 62, WI 8, TI 694. No PI tab yet.
Sweep 12-01: TI-688 pin 6536de5 and TI-689 (MA-58/AR-478 doc, SPM stub RMW
a cycle later) on gate-scratch/TI-pf55, in the DA rev 139 gate, not on
main. OA 588: a demotion's rob_tag = the youngest entry (branch == tail).
MI-96: CCV_MIU_DISCARD_BOUND 17. Nothing asked of WA.

## Open work, most urgent first
00. WI round 1 (WI-2..17, ~126 questions) answered 12-01 in WA tab rev 59-62
   (rows re:WI-2..17, re:TI-698 with asks (a)-(f) to TI); WI and TI rung.
   Folded 12-01: RAU tab rev 137 (two agents; logs wi-r1/fold-agent*.log),
   rau-impl.md status names it. TI's asks (a)-(f) wait (Open items 15).
0. WI started 12-01 (session_01QPk2jzTVJ6n7VNnoinY5Md); WA made its register tab
   (tab c74a4a78-5606, body a6f35a42-72ad, order a61) and roster line (5183a325).
   PI: same when Daniel starts it (order a62, sweep minute per pca-impl.md).
1. Gate procedure: `CCV_JOBS=2 tools/gate-push.sh`, then tools/gate-wait.sh
   as a background task (exit 3: run it again; exit 4 = killed by a
   restart: rerun with CCV_RESUME=1). At 4 jobs check-cg OOMed; CCV_JOBS=1
   if 2 dies, then tell TI. A scoped gate of cg+ngd takes about 100 min.
2. Round 2 (WA tab revs 36-48). WA-20..26 raised; answers 12-01 digested
   in scratchpad grill2/answers/ (AR.md, OA-OI-RA-IS-CP.md, MA-DI-TI.md).
   DA 141 (via AR 485): WA-20 (7)-(9) agreed as proposed; warm reset keeps
   memory via MLC recall (MA's (c)); WA-31 (fault-identity CSR) to TI, rev 56,
   notice sent; folded: RAU tab rev 122, rau-impl.md 47.5 kB (fold/*.pre-da141).
   Still open: IS-28 all six agreed by Daniel 12-01 (WA rev 58, IS rung); wait for IS's O-88+ numbers, then fold them and drop "provisional"; OA on AR 481 (FET's wait,
   (a)/(b)) and WA-26 (15) (agreed OA 589 (9), TI applies); MI-100 owed parts of WA-24
   (13)-(21); RI-85 answered WA-23 (13)-(20) (loop 8, not 7; WA-30: PCA kill-ack 28, RA 187 confirmed, TI applies). WA-9..18 closed (rev 45). Response to
   DI-95 (take lines invalid at rst_n, ue table full core-fatal) rev 46.
   WA-27 (TI interface batch) and WA-28 (done as a release: host read path;
   MA, DI, AR) raised rev 48, notices sent. PCA done: self-fixes + answer fold, PCA tab
   rev 78, scratchpad pca-impl.md updated (pre-r2 and pre-fold copies kept).
   AR 484 (12-01): WA-28 closed (MLC probe: done at drain bits, no CRU
   hold); OA 591 -> (d), WA-29 raised to TI (CCV_FET_MIG_WAIT_BOUND),
   notice sent, WA rev 51; CCV_RAU_DONE_LAT offered (rev 52) then
   withdrawn (rev 53): MA-60 derives CCV_CRU_DONE_HOLD (~80 + hops) without it; WA-24 (9) no RAU idle level; WA-24 (11) warm-
   reset memory at DA; MC drain rule AR-agreed. Digest in grill2/answers/AR.md.
   RAU self-fixes (tab rev 105) and the answer fold (tab rev 113) done;
   rau-impl.md 43.7 kB (pre-r2 and fold/rau-impl.md.pre-r2fold kept). MI-100 answered
   (MI's (16), (17) assertion and (18)-(21) owed); MA 344's MC drain rule
   confirmed in WA rev 49. Then re-export snapshots and land the impl docs
   after the push. Key folds:
   PCA ue = machine check (IS); kill limit ~8.2k (MA-59 quiesce 4,113);
   PCA kill-ack 27; loop 7 COMB; idle-R window map send to done (OA 590);
   WI/PI base = ce6eb9b3 (ti-rau1 landed, TI-697; merged at 001acdda, pushed as bf85ebcb, SCOPED PASS); SRAMs = rtl/macro ccv_common_sram_*.
3. Answers owed (above): fold each as it lands; set demotion_threshold's
   reset from OI's run; write the kill-limit derive once the bounds exist.
4. Daily sweep trigger created 12-01 on Daniel's approval:
   trig_0148BRWsAU2FSh9ZW2Rfx3Ks, `CRON_TZ=America/Los_Angeles 47 2 * * *`,
   fires into this session.
5. Pushed: da80f1fe (first-pass handoffs) and 70485cf1 (round-2 answers;
   RAU tab rev 113, PCA tab rev 78 snapshots), both SCOPED PASS. CP told
   (WA rev 50). RI-85 fold: RAU tab rev 114, PCA tab rev 79 (fold/*.pre-ri85
   kept); landing as the next commit. TI-697: ti-rau1 landed as ce6eb9b3 (PCA bound 28, kill limit
   8,234, pin 6536de5); WA-30 closed (rev 57); WA-29 waits on OI's fixed
   terms, WA-31 on task 118. WI and PI can start now on ce6eb9b3; WA then
   adds their tabs and roster entries when Daniel starts them.
6. PF-56 sweep for the free-slot order default (CCV_RAU_SLOT_ORDER).
