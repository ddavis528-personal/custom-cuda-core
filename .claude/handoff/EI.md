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

## Branches (all local, nothing pushed yet)
- main checkout `ccr-f0003c42-ae1cos`: 843150d54 (SWEEP-11 merged, roster EI
  line, handoff). Gated push started 11:33 (job
  /root/ccv-logs/job-gate-push-20261217-113321-21851.log; gate-wait task).
  On pass: merge `ei-dec-model`, then `notice.py fresh`, gate-push again.
- worktree /home/user/ei-dec, `ei-dec-model`: the core (D10, D11 (4)-(13),
  D12 (5)-(8), (13) empty masks, (15) borrow bound and the one-instruction
  assertion, CCV_DEC_STATS=1 stderr line), 13 unit tests (sim/dec/run-tests.sh, every
  control fails), the adapter (dec_block.cpp, fault uops only), blocks.list
  with dec_core and dec_block, the decoder files (dec_decode.*,
  opnd-stopgap.py; not in blocks.list). Pushable: needs no TI change.
- `ei-dec-decoder` (on ei-dec-model): the adapter decodes with the decoder,
  blocks.list adds dec_decode.cpp. Needs TI's kOpEnc (gate-scratch/TI-sfu2
  48b2e0d93, not yet pushed by TI) and dec_opnd.h. Merge into the push
  branch only after TI's push lands, and after EI-10 (1) says who generates
  dec_opnd.h.

## Decoder state (task: "start the decoder against TI's table")
- Tested in a scratch worktree of 48b2e0d93
  (/tmp/claude-0/s/964075557204/scratchpad/ti-wt: gen-* run, dec_opnd.h in
  sim/generated, main.cpp patched with the two dec-* breaks, built at
  build/skel-ei). Oracles: main checkout build/oracle (same pin).
  Remove with `git worktree remove --force` when done.
- Result: 74/74 kernels finish under CCV_DEC_IMPL=model, 0 mismatches,
  check failures = the stub's; controls dec-no-sext and dec-swap-src fail.
- dec_opnd.h: `python3 sim/dec/opnd-stopgap.py <CCV.json> <ccv_ops.h> <out>`.
- Not yet in: ranges/ccv_op_legal (D12 (3)), unclaimed-record assertion
  (D12 (10), kUnclaimedEnc per TI-861), serial 8/9 (D12 (11), FA-27). All
  wait on gen-ops/TI. D12 (14) (O-100 spare/unread fields F-ILLEGAL): bench
  only until the pin carries O-100; today 82 executed words in 14 kernels
  have unread fields = copies of read sources (scratchpad unread/).
- Kernel runs with DECSTATS: scratchpad kr3/ (summary.txt). Model is ~2
  cycles slower per redirect (take->send 2 vs stub 0; atomkill +769).

## Register
- Open rows: EI-1..EI-6 answered by D11/D12; EI-7, EI-8 closed for EI;
  EI-9 (ranges draft; TI (1)(2), FA (3)-(5)); EI-10 (decoder needs: operand
  roles in kOpEnc, the two breaks, ranges/masks; FA FYI). EI tab rev 11:
  the response to D12 (13)-(15) and TI-861 (notices sent to FA and TI).
- TI-861: TI writes operand_ranges and emits kUnclaimedEnc.
- TI-862 (TI rev 851): the table is 375d20ebc (in TI's push gating now,
  with FA-24's 102757d08, 454f2a368); operand roles 7d8ee1060 and unclaimed
  19b928e18 ride TI's next push. None is on origin yet (checked
  gate-scratch/TI-sfu2). TI notifies when each lands. Role data's shape
  unseen: read the commit, then retire opnd-stopgap.py.
  Waiting on TI: EI-10 (1) roles/dec_opnd.h, (2) the --break names
  (dec-no-sext, dec-swap-src, weak-borrow), the table's commit.
- FA D12 (16) (DEC rev 56, FA rev 68): take->send stays 2, change nothing;
  unread fields to CP as FA-29 (1), MONITOR's two sources to TI as FA-29 (2).
- Bookmarks: EI 11, FA 68, TI 851, DEC tab 56.

## Open work, most urgent first
1. Gate result -> merge ei-dec-model -> gate-push (CCV_PUSH_BRANCHES=ccr-f0003c42-ae1cos).
2. TI's push with kOpEnc lands -> merge it (per the rules above) and
   ei-dec-decoder; settle dec_opnd.h per EI-10 (1); run check-kernel with
   CCV_DEC_IMPL=model.
3. Ranges and the unclaimed assertion once gen-ops emits them; dec_unit
   bench cases for D12 (12) (IN: FA-25).
4. Merge FA's branch when the FI/EI register commit lands.
