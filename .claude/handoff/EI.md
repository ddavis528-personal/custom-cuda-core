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
  blocks.list adds dec_decode.cpp; bc6dca1a9 ports it to kOpEnc's operand
  roles (stopgap deleted), enforces opRangeBad and kOpUnclaimed, and adds
  dec_decode_test.cpp + run-decode-test.sh (roles, ranges, unclaimed; every
  control fails). Needs TI's 375d20ebc, 7d8ee1060, a777c8dbe (TI's push
  after the one gating at 13:30). Merge into the push branch once that lands.

## Decoder state
- Scratch worktrees (remove with `git worktree remove --force` when done):
  /tmp/claude-0/s/964075557204/scratchpad/ti2 = TI's a777c8dbe + EI's
  sim/dec, blocks.list, main.cpp patched for dec-no-range; build/skel-ei.
  ti-wt (48b2e0d93) is superseded. Runs: scratchpad kr4/run.sh <oracle>
  <outdir> [break]; oracles in main checkout build/oracle/<k>/oracle.jsonl.
- At a777c8dbe: 74/74 kernels pass under CCV_DEC_IMPL=model, 0 decfail,
  0 cf (kr4/summary.txt); dec-no-sext, dec-swap-src controls fail.
- Not yet in: serial 8/9 (D12 (11); TI's 90a1a8ecd widens serial to 4 bits),
  MONITOR nsrc 2 (FA-29 (2), TI). D12 (14) O-100 checks: with pin 4612bc6
  (TI's 54e7828d7) as operand_ranges entries; F-ILLEGAL kernels arrive then.

## Register
- Open rows: EI-1..EI-6 answered by D11/D12; EI-7, EI-8 closed for EI;
  EI-9 (ranges draft; TI (1)(2), FA (3)-(5)); EI-10 (decoder needs: operand
  roles in kOpEnc, the two breaks, ranges/masks; FA FYI). EI tab rev 11:
  the response to D12 (13)-(15) and TI-861 (notices sent to FA and TI).
- TI-861: TI writes operand_ranges and emits kUnclaimedEnc.
- FA D12 (17) (DEC rev 57): at pin 4612bc6 the ranges/O-100 checks run on
  kernels, causes from ccv-sim (CRU stub holds them). D12 (18) (rev 58):
  a wrong-path word whose row wrongPathRow refuses -> one F-ILLEGAL uop,
  done in the host wrapper, not dec_core. EI rev 13 proposed TI's hook
  `bool wrongPathRefused(tid, word)` (stub.h decl, kernel.cpp def); the
  adapter's decode() calls it before decodeWord, bin wrong_path_refused.
  Waiting on TI. TI's 02334a711 drops instead (F15 (16), withdrawn).
- TI-862/863: table 375d20ebc, roles 7d8ee1060, ranges a777c8dbe (all
  answered in EI rev 12; asked TI for dec-no-range in main.cpp).
- FA D12 (16) (DEC rev 56, FA rev 68): take->send stays 2, change nothing;
  unread fields to CP as FA-29 (1), MONITOR's two sources to TI as FA-29 (2).
- Bookmarks: EI 13, FA 78, TI 854, DEC tab 58.

## Open work, most urgent first
1. Gate result -> merge ei-dec-model -> gate-push (CCV_PUSH_BRANCHES=ccr-f0003c42-ae1cos).
2. TI's push with 375d20ebc/7d8ee1060/a777c8dbe lands (TI notifies) ->
   merge it (per the rules above) and ei-dec-decoder; run check-kernel and
   run-decode-test.sh with CCV_DEC_IMPL=model; gate-push.
3. Pin 4612bc6: run the F-ILLEGAL kernels under the model (dec-no-range must
   fail them, once TI adds it to main.cpp); then the stub follows (TI-863).
4. TI's wrongPathRefused hook lands -> call it in dec_block.cpp decode()
   (D12 (18)); rerun check-kernel's wp-past-stop under the model.
5. Serial 8/9 (D12 (11)) once OOE decodes serial 8; dec_unit bench cases
   for D12 (12)/(14) (IN: FA-25).
6. Merge FA's branch when the FI/EI register commit lands.
