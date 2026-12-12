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

- cgbudget.py does NOT run check-cg's form rules (if/else enables, unnamed
  enables): also run tools/check-cg.py's form_findings on changed RTL
  (import the module; anything but 'written every cycle, under no enable'
  fails the gate outright). dcu_wb failed the 699584f27 gate on it.
## Open work, most urgent first
A0. All on main (backup gate-scratch/DI-main), UNGATED, 10+ commits since
   the 0d3e86f87 scoped gate: bord bkl/bks, ST_READY, bctl store increment 1
   (cc05h G+1 flops renamed cc04h for L23), store_answer control+assertion,
   three-store test, store lead access (model), ORDER_LATE knob, heldFor self.
   Bench seeds/floods pass; controls lead_bypass, store_answer caught both
   ways; lint clean; cg = baseline (79 F, 119 flops). check-ngd dcu_bctl
   FAILS: 31.0 flop-to-flop (lsi->set mux->16-entry compare->lblk->lvc->
   decision->qha), bord inputs bk 29.5 bkl 34.3 bks 36.6, six NGD-7 copies.
   DI-190 (.360819, rev 235) to MA: options (A) flop compare = ORDER_LATE
   (priced -0.036% S1), (B) coarse bank block, (C) bkl/bks flopped + G+2 term,
   bk a cycle ahead in bord; my pick A+C. ST_READY=2 within the bar (default
   with RTL). AWAIT MA; then implement, ngd <=25, flip defaults (ST_READY 2,
   ORDER_FIFO 1, ORDER_LATE 1), full run-rtl.sh, one scoped gate.
   Owed: ack-lane-collide control with rarb's side; DI-189 (7) wording fix.
   Per-slot compare tried (31.3, worse): $S/perslot.patch.
   MA RULED DI-190 (rev 516): A+C, B not needed. (i) a held lead cancelled
   at D1 answers nothing (like a store lead's kept access), goes to the FIFO
   as loser; cancel/pointers/fill yield from bctl's own flops (CG-5);
   bctl_store_no_answer covers both (or a twin); bctl_lead_order on what
   answers; lead_bypass must still fail. (ii) bkl/bks flopped in bctl, bord
   terms widened G+2, bk a cycle ahead in bord from bord's flops; assertion
   flopped view never under-blocks (granted store write inside the widened
   window) + control dropping G+2 must fail. (iii) check-ngd <=25 fanout
   counted for bctl AND bord incl. the 24 groups over (qha, qt, qn, aged,
   hnw, PLRU, victim) before building on it; else back to MA. (iv) model
   defaults ORDER_FIFO 1, ORDER_SET 1, ORDER_LATE 1, ORDER_STALE 0,
   ST_READY 2 (0 forms stay knobs). (v) DI-189 (7) 'cancel'->'kept access'.
   Push row names the worst S1 kernel (+0.35%). DI-191 (rev 236, .364719)
   answered MA-70: MA hosts dcu_pf.cpp, DI reviews the hook.
   DONE (A) 01b244d78, (C)+defaults 72b2c5834, bench d413658d0, NGD 5480023b0:
   check-ngd dcu_bctl clean (qne/qn1 flopped, wfo one-hot, mc's own cone
   from vtm/hvm/gfam copies, vtd/hvd for ch, fl2p for the reservations),
   dcu_bord 9.3; cg bctl 103/104.9. run-rtl: narrow now caught by mismatches
   with assertions on (snap_wait never first on seeds 1-4), asserts entry
   dropped. Next: scoped gate, then the DI row to MA (conditions i-v met,
   worst S1 +0.35%, DI-189 (7) wording).
   MA rev 521: MA-70 hook patch (docs/ma-70/dcu-pf-hook.patch, dcu_pf.h,
   MA dc591a4f8, in MA's gate) to review/apply; MA-71 gemv-128 lat 1000 pf
   on: 8 MIU fwd-progress CHECKs (rob 220/0, lines 0x40780/0x42680, ~cyc
   23243): say whether DCU's answers are allowed. MA notices when it lands.
A0b. dcu_prb (3d) COMMITTED d8fe87570 (in the same ungated bundle): bench
   (seeds), controls nodirty/fixed/nofw fail, untaken caught by
   prb_done_in_bank; cg 17/27.2 F taken, ngd 20.2/10.8 clean, lint clean.
   Assumed contracts, not yet built on the other sides: mshr's look answer
   (mm/mev/mwt a cycle after lv), the fill write fwd, bctl's take/done lead
   (dl at X, qdv/qdid at X+1), dcu_wb's wpo/wpi/wd at the ack. run-rtl.sh's
   fixnokill control now runs +ccv_assert_off=1 (bctl_outcome_d3 stops it
   first since the store increment) plus an asserts entry for that catch.
A. dcu_bord common part COMMITTED 48f43ffda (bookings, RF read, frees, dirty
   bits; dr at lead+3, set flopped one-hot to keep rs within 12 NGD; cg 7/7
   taken, ngd clean, controls nodirty/three/busy). DI-188 (.353463, rev 232)
   ACCEPTED by MA rev 513: FIFO form. Conditions: (i) flip ORDER_FIFO and
   ORDER_STALE to 1 with the order-term RTL (keep 0 as knobs, hol bins);
   (ii) the next head's store terms ready the cycle after a pop (precompute
   head and head+1, or a bubble priced on S1+cm128 first), say how in the
   push row; (iii) the lead-bypass compare (16+2 vs last cycle's FIFO and
   bstm's two bookings) gets an assertion (a lead never passes an older
   same-set store entry or same-line entry) and a control (bord-lead-bypass);
   (iv) STORE_READ_BOUND term = head-only FIFO wait + the stale cycle, in the
   push row (MA raises TI's row); (v) DI-76 victim compare stays.
   LESSON: cgbudget.py exit 0 is not a pass: every F line must be taken.
   A budget file citing MA's rule was refused to me: restructure instead.
Plan (docs/dcu-impl.md section 5): the modules MA has specified, in order.
Blocked: dcu_err (DI-75: ccv_common_err N=64 waits on MA/AR and TI) and the
ccv_dcu assembly (2d).
0. Pushed 977829bd0 (dcu_wake; unit test park-ce-unmerged-drop with
   controls dcu-park-ce-unmerged-kept and ce-drop-keeps-pin). NEXT: merge
   sweep source 13c2c8b74 (merged copy: gate-scratch/DI-merged) once TI-779
   lands (cm128 CE kernel row drops the unmerged bin, cites dcu_test.cpp;
   the A1 default 986672bb7 makes the row fail without it). An hourly
   send_later check watches for it. Repro: scratchpad/cm7.sh (bg-run).
1. DONE except the RTL items below: MA rev 498 (on DI-178), in order: (1)(b) price CCV_DCU_GAP=6 in
   the model (S1, cm128, store-heaviest kernel), recompute RSP_STAGE_BOUND
   (gap+2, FILL_AGE+gap+1) and STORE_READ_BOUND; if within 0.2% S1/0.5%
   elsewhere MA takes 6 (params row to TI), else syndrome to D3 in bdat.
   (1)(e) model: fix entry frees a cycle after the write's grant. (1)(f)
   bctl flags the fix's read, bdat masks its CE event (ce2, evl), control.
   (2) dcu_wake at 2d with a control dropping one busy term. (3)(i) dcu_wb
   offers free buffers round robin over banks with an EvictR waiter (state
   the wait bound); (3)(v) dcu_rslot gains a dcu_bstm source (CE re-read
   passes bstm's correct stage, no merge/write).
1a. MA rev 498 (3)(v) BUILT: dcu_rslot 20:1 with a dcu_bstm source a bank
   (970f98b12, control bstmraw) and dcu_bstm's cr re-read (7ec8e734a, rue/rce,
   control crmerge); hookup in bctl/rarb/assembly later. Gated with dcu_wb
   and the model UE change in one scoped gate (HEAD carries 7c186691, so no
   sweep merge was needed; merge 13c2c8b74 + TI-779 when it lands).
   DI-186 (.349641, rev 230) to MA: bctl store path does not fit (CG 101/101.4,
   24.6 NGD); proposed sibling dcu_bord with a cycle-old eligible mask.
   MA rev 510 ruled DI-186: dcu_bord a bank; cycle-old mask only
   over-blocks (block last cycle's entries by default), assert order,
   control bord-stale-underblock (in dcu_bord's bench: the model cannot
   under-block, it queues a store 2+ cycles before a younger decision),
   price before the bound row; upgrade stays in bctl, no waivers. Model knob
   CCV_DCU_ORDER_STALE (09a09c796): S1 +0.0025% total, worst rope +0.19%,
   no CHECKs; coremark128 45k: retired 15607 off / 15712 on (noise), no
   CHECKs. Answered in DI-187 (.351549, rev 231) to MA, with DI-185 (c) and
   rslot/bstm status. Pushed f8b64aec4 (scoped pass).
   MA rev 512 accepted DI-187: flip CCV_DCU_ORDER_STALE default to 1 when
   dcu_bord's RTL lands; put the STORE_READ_BOUND term in that push's DI row.
   Pricing CCV_DCU_ORDER_FIFO (374a5c6b6; bctl's head-only FIFO with stores)
   for DI-188 to MA: how bctl's queue holds stores before dcu_bord RTL.
   Script scratchpad/fifo-price.sh, logs /root/ccv-logs/fifo.
   IN-26: 0.71/read_slang switch on IN's ccr-3b6f25a5-rzr9cy (0157adbd1);
   DCU NGD flow caps; dcu_rarb CCV-L30 fixed (96d70f211); remove the dcu_*
   entries of tools/declare-ratchet-baseline.json once that branch is
   merged (bctl/btag entries already stale vs our files), then answer IN-26.
   Next: dcu_bord design; dcu_prb (3d) built (A0b).
1b. dcu_wb COMMITTED fa084fb5d (unit clean: 23.4 NGD, cg in allowance,
   controls caught), ungated: bundle into the next scoped gate with the
   TI-779 + sweep merge. DI-185 (.346764, rev 229) to MA (full at G+6, UE
   holds the buffer, one offer outstanding; open: 2:1 select's home, F+2 vs
   F+3 pick, fill W after a victim UE) and IN (Yosys reads ~NBK'(1) unlike
   Verilator: write {{(N-1){1'b1}},1'b0}).
   MA rev 509 took DI-185: (a) select in mpick, (b) pick at F+3, (c) a victim
   UE withholds the fill's write too: model done (ue-evict-read, control
   wb-ue-writes-fill; CCV_DCU_UE_EVICT_INJECT). RTL side waits for bctl's
   hookup of dcu_wb (wue to bctl's fill write). Bookmark MA 509.
2. Phase 3c BUILT: dcu_bstd (spare row 12 when full, read flopped: rdata
   grant+2, bstd_free_read), dcu_bstm (dcu_fix's stages, gap 6, mue/mce
   pulses at G+5, bstm_gap). DI-179 asks MA to confirm (coh/drop arrival 0).
   Next: dcu_bctl's store path (booked writes, RF read grant at G+2, frees,
   dirty bits), then 3b dcu_wb, then 3d dcu_prb (scratchpad/spec/*.md).
3. Low, older: TI-590 IMPL_PINS re-measure; DI-38 (1)/(5); gaps vs spec
   (probes, CE injection on the DCU side, MA-25 vectors); price
   VICTIM_AT=2 and wb_ack_delay.
Merges: tools/sweep-merge.sh <theirs> <msg>. Push only via gate-push
(IN-18; see the daily task's prompt).

## Register bookmarks
Sweep 12-12 (read since): MI 215, MA 529, AR 513, OA 648, TI 775, OI 559, DA 144, RA 213, RI 138,
WA 161, IS 217, CP 169, WI 111, PI 40, SW 25 (SWEEP-7 src 4d27eadc, merged 49edc0212), IN 25
(node a6dde2ca-33a6), Conventions 24, DI 247.
DI tab last row DI-199 (.378338, rev 247); DI-198 .377334 (rev 246, to MA); DI-197 (.376079, rev 245: IN-26, TI-783, MI-190). DI-196 .374387 (rev 244, cfg map,
MA 528 confirmed), DI-195 .373392 (hook landed, control to TI: TI-782), DI-194 .372466 (MA-70 price).
In flight: bundle (DI-190 commits, bctl cg fix 3cdb2ec46 + pk/pks/pkt lead waivers, MA hook 9422ce66e,
cfg receiver e82e04d9e, SWEEP-7, Yosys 0.71) gated as fda015636: FAIL on lint (fixed ab1df9c41),
dcu_prb CG-2 + stale waivers + met ratchet (fixed c519487ca, local cg/ngd/rtl clean), and NGD-7
dcu_bctl tsl_q->mc_cc04h 20.2 vs 20 (bg-run check-detach flake is IN's, IN-30/31). Copies don't
converge under 0.71 (patch $S/bctl-ngd7-attempt.patch); DI-198 asks MA for mc 20 -> 20.5. BLOCKED on
MA. On MA's budget: merge nx (gate-scratch/DI-pf, c519487ca) into main, gate-push. On push: name the
tip to MI/TI/MA, close DI-195/196/197/198, DI-190 completion row to MA. DI-199 answered RI (cm128
control left check-kernel at TI-779). gemv-128 lat-1000 run superseded: MA re-prices on MI's fix.
Pending context: DA 144 adopts PF-62 with EN=1 at reset once MA-71 closes; AR 510 conditions
(writes clear table not counters; sixth counter = stream-table replacements); IS 217 O-96.
Pings 12-04 sent; next ping round on a Friday.
Sweep task trig_012HeCB5PRdC5uQzvjzTtU7g, 02:43 Pacific.
