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
- Scratch worktree (remove with `git worktree remove --force` when done):
  /tmp/claude-0/s/964075557204/scratchpad/ti3 = TI's fb9ef7c34 (pin
  4612bc6, oracles built in its build/oracle) + EI's sim/dec, blocks.list,
  and wrongPathRefused moved out of kernel.cpp's anonymous namespace (TI's
  link bug, EI rev 15); build/skel-ei. Runs: scratchpad kr5/run.sh
  <oracle> <outdir> [break].
- At fb9ef7c34: 74/74 kernels pass under CCV_DEC_IMPL=model (kr5/
  summary.txt); rokill wp-past-fault clean (refused 23, decoded 26);
  dec_decode_test and dec_test pass, every control fails. No oracle ends in
  F-ILLEGAL yet; O-100's ranges not in ops.json yet.
- Not yet in: serial 8/9 (D12 (11); TI's 90a1a8ecd widens serial to 4 bits),
  MONITOR nsrc 2 (FA-29 (2), TI). D12 (14) O-100 checks: with pin 4612bc6
  (TI's 54e7828d7) as operand_ranges entries; F-ILLEGAL kernels arrive then.

## Register
- Open rows: EI-1..EI-6 answered by D11/D12; EI-7, EI-8 closed for EI;
  EI-9 (ranges draft; TI (1)(2), FA (3)-(5)); EI-10 (decoder needs: operand
  roles in kOpEnc, the two breaks, ranges/masks; FA FYI). EI tab rev 11:
  the response to D12 (13)-(15) and TI-861 (notices sent to FA and TI).
- TI-861: TI writes operand_ranges and emits kUnclaimedEnc.
- FA D12 (17)-(18): D12 (18)'s conversion is in the adapter (c92c5e7f1),
  calling TI's wrongPathRefused(tid, word) (TI-867, fb9ef7c34), plus the
  stub's wrong_path_* bins (750e38eb9). TI must move its definition out of
  the anonymous namespace (EI rev 15). D12 (17): causes held by
  checkAgainst + CRU; run F-ILLEGAL kernels and O-100 ranges when they land.
- TI-862/863: table 375d20ebc, roles 7d8ee1060, ranges a777c8dbe (all
  answered in EI rev 12; asked TI for dec-no-range in main.cpp).
- FA D12 (16) (DEC rev 56, FA rev 68): take->send stays 2, change nothing;
  unread fields to CP as FA-29 (1), MONITOR's two sources to TI as FA-29 (2).
- Bookmarks: EI 21, FA 80, TI 864, DEC tab 58.
- TI-868: wrongPathRow in stub.h (05cd1fc71, gate-scratch/TI-main).
- TI-869: wrongPathRefused exported outside kernel.cpp's anonymous namespace
  (1b6efda98, gate-scratch/TI-main; checked). ti3's local move drops on merge.

- TI-876: 849abef67 (ccr-183cc441-doowtf; 375d20ebc, FA-24's three) is the
  FA-24 commit: merge it (standing rule). Trial merge onto f05c7c049
  conflicts only in docs/walkthrough.md (generated: regenerate). ti-fa24
  (ce9338167: hooks, wrong path, operand_ranges, pin 40b24d4) is still gating;
  TI rows a further notice when it lands. TI-870..875 name no EI.

- FA's branch merged (329f9b7da, tools/sweep-merge.sh; it carries bb07035d9
  'register: FI and EI entries'); gate-push of it started 21:24
  (job-gate-push-20261217-212445-566.log). Standing merges now: newest SWEEP-n
  source and TI's branch only. docs/dec-impl.md now in the tree; it predates
  D11/D12 -> EI-11; FA refreshed it (c851d04b3, FA rev 80), EI-11 closed.
- Scratch ti4 (scratchpad/ti4, detached): ce9338167 (ti-fa24) + ei-dec-decoder
  (bafb0d80a; kernel.cpp's SYU hunk taken from TI). ti4-build.sh builds
  build/skel-ei and the pin-40b24d4 oracles (done). Results (kr6/): 73/74
  clean under the model, cycles equal to fb9ef7c34's run (kr5/summary.txt);
  rokill wp-past-fault clean (52/26/23); dec-no-sext and dec-swap-src fail;
  13 core + 3 decode tests pass, controls fail. kOpRanges still 12 entries (no
  O-100), no F-ILLEGAL oracle. wait: 2 check failures from TI's c7e6d3afd SYU
  wake + OI's eddfbe689 (clean with CCV_OOE_IMPL=stub) -> EI-12 to TI (OI FYI).
  The real ti-fa24 merge waits on TI's answer to EI-12.

- M0 kill bins added (9de9e589e on ei-dec-model; dec_kill_pair_half,
  dec_kill_mid_crack; test kill-mid, controls kill-keeps-flag and
  kill-spares-buffer; DECSTATS prints all counters). Merged into
  ccr-f0003c42-ae1cos; gate-push started 21:35
  (job-gate-push-20261217-213542-18532.log). Kernel coverage (scratchpad
  kr8/stats2.txt): five M0 bins only in dec_test -> EI-13 to FA (rule).
- SV-hosted under the model running in ti4 (build/svh-model.out; build/skel
  -> skel-ei, CCV_SVH_RCU_RTL=0).

## Open work, most urgent first
1. Pushed: f05c7c049 (ei-dec-model + SWEEP a1c70b70), then 383df4ef2 (+ TI's
   849abef67, TI-876; EI rev 16 answers it). The first f05c7c049 gate had
   check-cg OOM-killed (memcg, 2.3 GB python); the rerun passed. If it recurs:
   IN row (miu_rec_80 left heavy-units in 504854bac).
2. TI's push with 375d20ebc..1b6efda98 (gate-scratch/TI-main) lands (TI notifies) ->
   merge it (per the rules above) and ei-dec-decoder; run check-kernel and
   run-decode-test.sh with CCV_DEC_IMPL=model; gate-push.
3. Pin 4612bc6: run the F-ILLEGAL kernels under the model (dec-no-range must
   fail them, once TI adds it to main.cpp); then the stub follows (TI-863).
4. check-kernel's wp-past-fault under the model on the merged branch
   (linkage fixed in 1b6efda98, TI-869).
5. Serial 8/9 (D12 (11)) once OOE decodes serial 8; dec_unit bench cases
   for D12 (12)/(14) (IN: FA-25).
6. Merge FA's branch when the FI/EI register commit lands.
