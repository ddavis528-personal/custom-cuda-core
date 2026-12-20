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
- gamma COMMITTED ba43dc7b3 on ei-dec-emit (scratch, not pushed; on
  f8bcbe706). EI-37 to FA (EI rev 70, notified): misses 25. dec_slot
  26.0 (loop and pt under 25; worst = candidate-map next state psc ->
  rows -> dec_map -> cmi, ABC-sensitive, 24.9 earlier), inputs 25.4;
  dec_emit 25.4 (picks' k1/k2 composition after the select, em fo60;
  <=16 needs ~800 flops of em select copies), inputs 26.0. Flops
  dec_slot 6060 (+19), dec_emit 7088 (+128). CG passes both (dec_slot
  via t>0 copy, 97 outside of ~121). run-rtl PASS, all controls. Lint:
  the 3 known L23. Waiting on FA: residual to AR, or a next step.
  Measure with scratchpad/run1N.sh, one heavy job at a time.
  Bookmarks FA 158, AR 594, EI 70.
- Tip f8bcbe706: 2210ae4f7 (DEC rev 80 (3) fanout fixes: smn as 16 flop
  copies, none per sixteenth, pop/flag apart, 4-bit groups, fv from
  flops; the model's beta arm CCV_DEC_WALK=beta) + the dec_slot CG fix
  (smn copies ungated from the allowance; one gate ct_en =
  sl_en|sle|ebz|copy not at none for tables, maps, flag copies and
  receivers' copies; bzr gone). dec_slot CG passes (84%/91%, 78 outside
  of 120); full run-rtl PASS, every control caught.
- Loop: dec_emit 27.2 (23.5), dec_slot 27.2 (23.6): not 25. alpha 0 NGD
  as defined; beta S1 0.0%, 74 +0.591%, single +0.354%, multi +2.978%,
  RTL 24.4/24.6. EI-35 to FA (rev 69): FA takes it to AR (FA-38). Until
  AR rules no budget, waiver or moved cycle goes in the RTL.
- Landing blockers: AR's signature on dec_emit.feedback.json (lint L23,
  3 findings); IN's check-cg replay fix (EI-36: cycle-0 compare leaves
  dec_slot unmeasured; measure locally with a t > 0 copy, deleted after).
- Bookmarks: EI 69, FA 151, DEC 80, SW 60, AR 593, TI 924, IN 124, FI 66.

## Open work, most urgent first
0. Commit the CG work after run-rtl; wait for AR's ruling via FA (EI-35)
   and IN's EI-36; then land ei-dec-emit (merge) and gate-push.
1. dec_ctl (step 4), ccv_dec (step 5) with ccp_cd01h's feedback entry by
   FA (ccv_dec.feedback.json; move dec_sel_copy and dec_rx_copy into
   ccv_dec), remTwo as a skeleton microtest for check-sv-hosted (EI-28/
   EI-32: the c1_rem2 bin is required in the RTL bench and the model's
   unit test; the skeleton bin comes with it, open at DEC M0).
2. Land ei-dec-emit into ccr-f0003c42-ae1cos once gate-ready (merge, not
   rebase; never write the main checkout while its gate runs).
