# EI handoff (DEC implementation)

EI builds DEC's cycle-accurate model (sim/dec/), later rtl/dec/, against
FA's spec. Session session_01QPk2jxdcwgxmjTki7d4e5s; push branch
`ccr-f0003c42-ae1cos` (custom-cuda-core). Spec: DEC tab D12 (rev 55; (13)-(15) added) wins
over D11, D10, D9; docs/dec-impl.md, docs/fet-impl.md (FA's branch).
Register tab EI, node 91c71b6a-6a49; EI writes only there and mints EI-n.
History and older register notes: .claude/handoff/EI/history.md.

## Working rules beyond CLAUDE.md (Daniel, 2026-12-17)
- Merge FA's `ccr-6ab7d45c-wdow9c` once it carries `register: FI and EI
  entries` (tools/sweep-merge.sh). After that only the newest SWEEP-n source,
  plus TI's branch once TI names the FA-24 commit (ops.json slots/fet_kind).
  Merge commits only, never a rebase.
- EI raises register rows without asking (standing permission).
- Never `git fetch origin` (all) then read FETCH_HEAD: fetch by name.
- Never write the main checkout while its gate runs: work in the worktree
  /home/user/ei-dec.
- notice.py has no FA prefix on this branch: FA is
  session_01QPk2jxMKvAaEL9GZtTCYRW (hand-format FA's notice as TI's);
  TI is session_01J4Yp3xeV6DJtgCtcoqVsAq.


## Now (DEC RTL, worktree /home/user/ei-rtl, branch ei-dec-emit, scratch, not pushed)
- Tip c4cf0d15c (merge of d27aebebf: SWEEP-15's source 64be2e6ad and the
  Pidx/BAR_INIT fix) + uncommitted DEC rev 77 (i) (EI-33). Since 69a789f58:
  1c1d6492c, 94437b416, f93f60838, b4c5bb696, 8c86787fc (dec_slot depth);
  81296c10d (port budgets); ce7c78683 (dec_emit.feedback.json signed by
  FA, EI-29); 8023c0782 (merge TI's af608e8da, TI-937); ab91376e2 (model
  CCV_DEC_WALK=b2|b1 arms, walk-reach test); 6fc375691 (dec_emit PX imm,
  pay_d within 16; ptp from ptr, NGD-7); 80f235e9f (bench: EI-28 directed
  run, L = 1..5, controls no-hold, c1-rem1).
- DEC rev 77 (i), in build (FA rev 148; EI-33): each dec_slot sends its
  four candidate maps (cmp flops, sm_cd02h 4x126), smn (none: ptp|kal4) and
  bz (its busy term with its leads lvp). Each receiver (dec_slot g_rs,
  dec_emit g_rx) selects with its own one-hot copies {pop2, pop1, pop0&flag,
  pop0&!flag}, NRG=8 groups, from its own selection. dec_slot gates the
  copies per sender (bzr | copy not at none); dec_emit under its sl_en.
  dec_slot's tables (ctq) now load under cm_en | ebz (any slot's bz a cycle
  before): an idle receiver's stale tables made its copies wrong (found by
  dec_rx_copy on the first run). Bench top: dec_rx_copy (each copy ==
  {pso, dec_emit fl}, each selected map == the sender's smi), bins rxc[0..3]
  (required), control copyx (build CCV_CTL_DEC_COPYX; cg-build.sh takes
  DEC_VL_DEFINES). Port budgets: sm/sl_sm 0, smn/sl_smn 2.
  Seed 1 PASS, bins 93462/18942/43258/36740. Next: the full run-rtl,
  check-ngd both units (not beside the main gate), check-cg (gates and
  ungated: bzr x3, ebz, lvp x2), then commit, row FA with the numbers.
- b2 (EI-30) withdrawn by FA (rev 148); the full walk stays. ei-b2-rtl
  176f44291 kept for reference only.
- Main checkout: d27aebebf pushed (SCOPED PASS; carries SWEEP-15's source
  64be2e6ad and TI-862 (9)'s Pidx and BAR_INIT imm in DEC).
- Bookmarks: EI 66, FA 149, AR 593, SW 60, TI 924, IN 124, FI 66, DEC 79.

## Open work, most urgent first
0. Finish (i): bench, NGD, CG, commit; EI row to FA with the loop's depth.
   If (i) misses 25, add (ii) (adjacent pairs precomposed a cycle early),
   no b2; if both miss, bring FA the number. Cycles must not move.
1. dec_ctl (step 4), ccv_dec (step 5) with ccp_cd01h's feedback entry by
   FA (ccv_dec.feedback.json; move dec_sel_copy and dec_rx_copy into
   ccv_dec), remTwo as a skeleton microtest for check-sv-hosted (EI-28/
   EI-32: the c1_rem2 bin is required in the RTL bench and the model's
   unit test; the skeleton bin comes with it, open at DEC M0).
2. Land ei-dec-emit into ccr-f0003c42-ae1cos once gate-ready (merge, not
   rebase; never write the main checkout while its gate runs).
