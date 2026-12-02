# DI handoff (DCU implementation)

Session `session_01QPk2jz5TVESyWMKVKjqqEA`, branch `ccr-5e4d6c70-n6402z`
(core and compiler). Start: `docs/dcu-impl.md` (MA's handoff), then
`docs/miu-impl.md` sections 1, 2, 4, 5, 8, 9 read as DI/DCU.

## Working rules beyond CLAUDE.md
- DI writes only the DI tab (node `1ea5d5b3-6e9c`) and mints DI-n.
- Never edit TI's files (schema, params, tools, sim/skel stubs, kernel.cpp's
  makeDcu, blocks.list, rtl/top). Ask with a DI row, TI in Needs.
- `sim/dcu/dcu_p1.cpp` is MA's resource model: read, never edit.
- Model layout (RCU pattern): `sim/dcu/dcu_core.{h,cpp}` (no skeleton
  deps, unit-tested by `sim/dcu/dcu_test.cpp`, `sim/dcu/run-tests.sh`),
  `sim/dcu/dcu_block.cpp` (ports only).
- DI-1 landed (TI-497, cb8ca9be, merged here): CCV_DCU_IMPL=model and
  check-dcu-unit are real; the local hook patch is retired.
- No dates on tasks; no model identifiers in anything pushed.
- Merge a blocker the moment it lands on a working branch, never waiting
  for the daily sweep (Daniel). Ask its owner to move it up (a DI row and a
  notice), and set an hourly check while it is pending.

## Timing frame (DCU-local; checked against the MIU tab's L1-hit budget)
- L = lead (valid) at DCU = H+2; P = payload lands (Stub::has) = H+3.
- Response valid launches at P + (CCV_LAT_L1_HIT - 5): P+2 at 7, P+3 at 8 (C),
  P+4 at 9 (B). A mispredict (C) re-reads as a bank-conflict loser: due + 2
  at the earliest (DI-2).
- A lookup's data-bank access starts at D (P under A and C, P+1 under B) and
  each bank is arbitrated in work(D) from what DCU holds then; the response
  launches at D+2 (A) or D+3 (B, C).

- Memory: 15 GB, 4 cores. Never run a coremark ccv-skel (up to 5 GB each)
  beside a gate: it OOM-killed check-cg once. Gates take ~3.5 h (ngd, cg).
- check-cg --unit never applies the module budget (max(2% flops, 7)); use
  scratchpad/cgbudget.py <unit> (execs check-cg with the budget printed).
- Scratch worktrees (never push from them): scratchpad/m0w (old port work),
  scratchpad/ma33 (MA-33 debug instrumentation: g_dbg_site, DBG prints).

## Open work, most urgent first
00000. WA-24 answered (DI-95: agree 22,23,26; 24 lines invalid at rst_n; 25 a
   full ue track is core-fatal). DI-96: merge-read ue injection WIP on branch
   di-ue-merge / gate-scratch/DI-uemerge (CCV_DCU_UE_MERGE_INJECT); ue leads
   the store ack by 3; later loads of the line read pre-store data, and
   withholding them hangs the MC kill. Waits on MA (a)/(b), MI. WA's roster
   entry missing here: WA session_01QPk2jwgezMjVsZNHdwoLwG, tab c7e32865-f040
   (bookmark 43). DI tab last DI-96 (.172949, rev 133).
0000. Merged TI fd0e65c3 (lead step 1, cg trims; ungated, DI-94 answered TI-680). PUSHED 8f3fe399 (SPLIT SCOPED PASS 25/28): the 11-30 sweep. Waiting
   on TI ((lead step 1 landed);
   sweep-merge -m fix TI-672; check-cg trims d61d617b; ccv_common_err
   N=64) and OI (02ac5c15 on ccr-57eff422, DI-81). RA's 726a15b5 restores
   OI's ngd-ratchet fanout removals lost in sweep merges: take at next sweep.
000. PUSHED 9e25ef6e (SPLIT SCOPED PASS 23/28): data SRAMs in dcu_bctl,
   dcu_bdat, rdata budget 20.3 (launch 20.27; 20.2 failed NGD-8 once). Now
   gating the 11-30 sweep (TI 8664d46a, 80102643, MI 58815650, IS 3868632d,
   888218a3, OA 9eb50716, RH c22116ce, MA): split, cg half first. MI's merge
   needed a scratch sweep-merge (scratchpad/sweep-merge-m.sh): HEAD's
   miu_pass.sv blob was a merge result in MI's history, which blobs_of
   (git log --raw, no merges) misses; told TI (DI-93). OI's ccr-57eff422
   still held (DI-81, 02ac5c15 not on it). DI-92 answered OI-291 (TI
   merged DI first in 8664d46a, settled). Bookmarks: MI 112, MA 317, AR
   458, OA 565, TI 666, OI 492, DA 138, RA 177, RI 108; DI tab last DI-96 (.172949, rev 133).
00. GATING (split, cg half first): HEAD 054ead64 = cc072e9f (dcu_btag array
   cg, ungated) + sweep of 6 branches (all but OI's ccr-57eff422; OI's fix
   02ac5c15 and TI's ti-r75 d61d617b still only on gate-scratch). cg half:
   job log ~/ccv-logs/job-verify-20261130-053341-7329.log (gate-wait; exit 3
   rerun, 4 rerun with CCV_RESUME=1). Then: tools/gate-export.sh <f>;
   CCV_PUSH_BRANCHES=ccr-5e4d6c70-n6402z tools/gate-push.sh --import=<f>.
   Then merge branch di-bdat (worktree scratchpad/bdat, 29cda3a0 + this
   handoff; backed up gate-scratch/DI-bdat) for the NEXT gate: data SRAMs in
   dcu_bctl (array cg u_dcg opens on ce and the edge after, acp_q; keep
   copies wei/gfi/gxi/wfbi for NGD-7; rdata out budget 20.2) and new
   dcu_bdat (read side, CE/UE event; unit + bdat_tb, controls noxor,
   cefirst; bctl control wdsel). Checked: lint 0, check-ngd bctl/bdat clean,
   check-cg bctl 87/97.9 nothing open (bench data scaled per scenario),
   bdat clean, run-rtl.sh all PASS/caught.
   DI-88 confirmed by MA rev 304. DI-89 (rev 127): price for MA-52
   lead_req_id: (A) with the rsp valid, no new cycle (recommended), (B) a
   cycle earlier costs credit throughput. MA ruled (A) (MA rev 311); TI
   adds lead_req_id, drops payload req_id, retires CCV_DCU_NOTICE (MA-52
   (3)) in two steps (TI-659): step 1 adds lead_req_id beside the payload
   req_id (checked equal); step 2 drops them once DI and MI read only the
   lead, so ring TI when DI's model/RTL do. DI: merge TI's step 1, move the model's req_id to the lead, and
   build (A) in dcu_rarb/dcu_rslot (slice 2b).
   DONE for the model: gate-scratch/DI-lead d5651d04 (worktree scratchpad/lead,
   branch di-lead = gated HEAD + TI f4bfca92 + the model's lead_req_id);
   TI took it (TI-661: cherry-picked as 906e9965 into TI's bundle with
   step 1, check-kernel 423/0): merge TI's bundle when it lands; drop di-lead. DI-90 to TI: SRAM view under an array gate.
   Phase 2b: DI-85 ANSWERED by MA rev 299 (DCU tab rev 158): 64 arrays
   {bank, instance} (6 bits), one event per bank per read (UE over CE; the
   lowest failing code word names instance and syndrome), INJECT per
   instance, track entry instance 3 bits (256 flops); dcu_err waits on TI
   widening ccv_common_err to N=64, then adopts dcu_bdat's events.
   DI-86 (rev 124) FYI to TI: lint CCV-L23 vs an untagged test_en port.
0. PUSHED 72c239ad (SPLIT SCOPED PASS 28/28; cg run alone and imported):
   TI-637 gate (32448de7), 11-29 sweep LESS OI's ccr-57eff422, TI-645 ti-safe
   (29a2954a; rtl/ngd-ratchet.json macro empty, DI-77/78/80 closed by DI-84),
   miu_pass bench kFW fix (baa7c2cd, MI-69 ok), and a dcu_bctl qp gate:
   qh/qhs/qha/qn under qp_en (pq_q | x4m | qn!=0 & bf & !hs_q & (aged_q |
   !fp_q & !lv)), DCGE 82/83, budget 83/97.6 (4878 flops since TI-645's
   common modules). Open:
   - DI-81: merge OI's ccr-57eff422 once OI's decrx fix (OI-278, 02ac5c15)
     is on it (at MLC 75 decrx had doubles=0). Earlier merge with it:
     gate-scratch/DI-withoi.
   - DI-82: check-cg's own process OOM (5.5 GB) in a full gate since TI-645.
     TI-649 owns it (trims on ti-r75 d61d617b; merge when it lands). Until
     then gate split: verify.sh --only cg; gate-export.sh <f>; gate-push.sh
     --import=<f> (regen first so both halves share a commit).
0. PUSHED ef04cbfb (SCOPED PASS 24/28): increment B (DI-70), DI-25 fill
   tag RMW split take (mc = bctl wf_en, mw = gfd_q; budgets mc 20 by MA rev
   241; hp rotates at W, wf hold-skip for CG-3), DI-76 model fix (control
   dcu-st-rsv-noorder). MA closed DI-73/74, MA-36, MA-38. Next: TI-614/615
   adopt ccv_common_array_cg in dcu_btag once TI lands it; rarb/rslot
   growth; bdat wdata select (with the DI-76 ordering rule and an assertion);
   CE/UE RTL path (DI-75 contract), which builds dcu_err on TI-624's
   ccv_common_err (rtl/common, steps in its header: N=16, ROW_W=9, SYN_W=9,
   CSR star, ce_alert to ccv_dcu_cru_err, inj_go/inj_two into each array's
   write path; unit test/cg/cg-units.json err). Merged TI-624 (f7faa801) as
   f29ce36d (cg-waivers settled by hand: ours plus TI's cr_cnt entry);
   ungated, backed up on gate-scratch/DI-m34. TI-624 also added macro
   BIST/repair ports (dcu_btag unchanged at defaults; style doc 'Array test
   and repair'). TI-614/615 (array_cg) not landed as of TI rev 620.
   MA-46 (MA rev 261, FYI): CCV_DCU_WAYPRED_BITS 4 -> 3 once TI lands it;
   every DCU RTL/model/bench reads the param (checked), so it needs only the
   gate's CG/NGD rerun. Merge TI's landing at once.
1. MA-34 RTL GATED AND PUSHED (69659b33, SCOPED PASS 24/28): per-bank
   dcu_mshr, g_mpick in dcu_fill (DI-67), H+6 (DI-66), budgets. DI-68 (DI
   rev 107) told MA. Merged MA's branch (27e67d25): DI-63 p1 fix 669cfdde
   and MA-35 two-field fold (f4952819; its sim/dcu edits reviewed: correct,
   one fold function at the run's sets). DI-63 verified (needs
   CCV_MIU_IMPL=model: vadd4 75 drops / rope 210, 0 CHECKs; control 150) and
   answered with MA-35 in DI-69 (rev 108, notice sent); merge pushed
   05185259. 11-28 sweep merged 8 branches (sweep-merge.sh), gating;
   that answers OA 508.
   Next gate (bundle): increment B, DI-25 btag fill write, rarb/rslot
   growth, bdat wdata select, TI-537 if landed. Later: lone-bank backlog
   report (dcu_mpick_pass, wait cycles, gtw and cm128) with the dcu_fill gtw
   recheck (MA rev 226 (1)).
2. TI-590 (TI rev 592), low: re-measure dcu=model IMPL_PINS rows on ti-rp's
   params (held-wait demote dcu=model 862, pair 876; UE rows); the vadd4-swap
   rows are gone. Answer in the DI tab.
3. DI-38 (1) fill-unheld kernel line; DI-38 (5) coremark128 pair watchdog
   (MI first, TI-547).
4. RTL slice 2 increment B: tag-stale marking in dcu_bctl; a relook that
   misses joins the miss-wait FIFO, retries on port 0 (DCU tab rev 127),
   (dcu-late-miss-port retired by MA rev 222). Then btag's fill tag RF
   write (DI-25), rarb/rslot growth, dcu_bdat wdata select.
5. TI-537: one common credit module (TI); dcu_mshr's cr_q_cc05h moves to it.
6. Later: price VICTIM_AT=2, wb_ack_delay, re-measure DI-23; watch DA rev
   134's TB read class (1000 cycles, 1 line per 8) for MA's fill sizing.
7. Gaps vs spec: probes (no MLC probe traffic), CE injection on DCU side,
   MA-25 vectors unwired.
8. Merges: use tools/sweep-merge.sh <theirs> <msg> (TI-605). Older:
   criss-cross history; ort can hang (timeout 60), resolve refuses
   >8 bases: then read-tree -m -u <newest base> HEAD <theirs>, merge-index,
   commit-tree with both parents. Session home installed; --check in sweep.

## Status
- Pushed 393d8275 (SCOPED PASS 11/28). DI-63 (p1 ignores MA-27 drop, OI-225):
  MA built the fix (588 -> 0), lands after MA's gate. DI-64 confirmed by MA
  rev 225 (DCU tab rev 150). Forced-model kernel diffs (transp4, vadd ue,
  privwin, no-resource-cap) come from TI's params (f1ef8080), told TI (DI-64).
- Pongs 11-27: OI and RH sender=stale; tell Daniel if still stale next Friday.

## Register bookmarks
Conventions 20, DI 118, MI 90, MA 276, AR 447, OA 536, TI 632, OI 467, DA 136,
RA 168, RI 105, IS 201, CP 160 (sweep 11-29). DI tab last row DI-91 (row id .166204; DI-90 .165452, DI-89 .163066, DI-88 .161689). MA 311, AR 456, MI 104 read for MA-52.
Sweep task trig_012HeCB5PRdC5uQzvjzTtU7g, 02:43 Pacific.
