# WA handoff (RAU and PCA architecture)

Session session_01QPk2jwgezMjVsZNHdwoLwG (roster entry WA, 2026-11-30).
Branch `ccr-564baaef-1wyjsz` in both repos. AR's seed is in git history
(b641c409); this file is WA's from its first task on.

## Who and what
- WA is the RAU and PCA architect (DA tab revs 139-140). WA owns the
  *CCV RAU Architecture* doc (https://claude.ai/artifact/57MUX4V4VTbaoo38dH434y,
  tab node 1df7a085-db52, rev 20), the RAU tab (body 090626bb-a50c, rev 96)
  and the PCA tab (body 94b3a0ea-7224, rev 32) of *Per-block specs*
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
- Rows: WA-1..19 all answered. RAU tab rev 96 and PCA tab rev 32 fold every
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
  684/686; PF-56 (free-slot order); IS-28 at DA.
- Drafts in the scratchpad, path-checked: rau-impl.md (WI), pca-impl.md
  (PI), this file, exports (RAU rev 96, PCA rev 32, arch rev 20) and
  land.sh. CP-88 waits on rau-impl.md naming the M0 kernels' owners. The WI
  and PI Conventions rows are AR's (reserved); WA adds their tabs and roster
  entries when Daniel starts them (MA's precedent).
- PCA open item 3 (a parked-bit ECC inject, like CCV_DCU_ECC_INJECT): WA
  raises it to TI when PI starts.

## Bookmarks (tab revs read, 2026-11-30)
DA 140, AR 481, OA 587, IS 203, TI 682, OI 505, CP 164, RA 184, RI 111,
MA 337 (334-336 unread), MI 117, DI 130, Conventions 23, WA 34.

## Open work, most urgent first
1. The push. The scoped gate on 99fc38a3 failed only by the memory
   cgroup's OOM kill (check-cg's Python at 6.4 GB beside check-ngd, 14 GB
   limit, CCV_JOBS = 4); no claim failed, nothing pushed. Rerun with the
   docs landed (item 4) as `CCV_JOBS=2 tools/gate-push.sh`, then
   tools/gate-wait.sh; CCV_JOBS=1 if it dies again, and then tell TI with
   build/verify/cg.log kept.
2. Answers owed (above): fold each as it lands; set demotion_threshold's
   reset from OI's run; write the kill-limit derive once the bounds exist.
3. Daily sweep trigger at minute 47 (create_trigger was refused by the
   permission check; needs Daniel's approval).
4. Land with the next commit: docs/rau-impl.md and docs/pca-impl.md from
   the scratchpad; snapshots rau-spec.md and pca-spec.md (re-exported after
   rev 96/32) and rau-arch.md via tools/snapshot-doc.py, README table; this
   handoff. Then tell CP (no row needed: CP-88 asked for the file) at the
   next sweep, and advise Daniel that WI and PI can start.
5. PF-56 sweep for the free-slot order default (CCV_RAU_SLOT_ORDER).
