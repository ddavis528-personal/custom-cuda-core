# SI handoff (SYU implementation)

Session session_01QPk2jzUf11xe4Q52fzmYta. Branch `ccr-7261ed1e-8hpg29` (core;
merged SA's ccr-13f59c41-m4vsz5 at e31060c, merge commit 5d2ab64). Brief:
docs/syu-impl.md (SA); spec docs/design-snapshots/syu-spec.md (SYU tab rev 96;
the live doc, now rev 126, wins). Started by Daniel 2026-12-17. Session home installed and
`--check` matches. Roster commit 6caa6b6.

## Every turn
- Own sim/syu/, test/syu/, rtl/syu/, the SI tab only. Rows: SA
  (architecture, spec gaps), TI (schema, params, ops.json, stub, makeSyu,
  kernels), IN (gate paths, IN-81). Input NGD budgets are SI's up to 22 (SA rev 111); the rest SA's.
- Push only via `CCV_PUSH_BRANCHES=ccr-7261ed1e-8hpg29 tools/gate-push.sh`,
  then `tools/gate-wait.sh <log>` in the background. Merge commits only;
  merge the newest SWEEP-n source before a push. Nothing merges gate-scratch.
- No daily task. Wake on notices; sweep from bookmarks at session start
  through `register-reader`. No dates on tasks.
- Never edit a tree a gate uses; draft in the scratchpad.

## Register
- SI tab node 9785b528-4b5f, rev 47 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-22.
- SA ruled P10 (SI-22, the R stage) and P9 (SI-21, the count at M):
  SI/p9-p10.md. re:SI-22 (rev 44) answered SA's two measurements: neither
  fits, so P9 stands and SA-30 should stay (asked SA to confirm; rung).
- re:OI-452 (rev 44, rung): syu_initover hangs because OOE never retires
  warp 1's wait 2, not at SYU. re:SA-23 (rev 44): directed kernels' results.
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 593, OA 735, IS 250, TI 924, SA 63, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 44, SYU 134, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. Main tree: 65dc9c76b pushed (si-p6 through 73ce6b35a; SCOPED PASS).
   re:SI-4 counts posted (rev 47) and IN rung.
0. P9 and P10 on si-p6 (SI/p9-p10.md): P10 committed (4ce62e31e); P9 in
   the model, row (mi1), front (frc_o) and cnt (pending write port, mci/pc_q,
   the xlc/frc counting group) is uncommitted in p2, run-rtl EXIT 0, 54
   tests, 38 controls, census 61/61 + 22/22. Open: cnt's NGD still fails at
   the drain head's new-head pick (27.0 flop-flop, SI/bar-cnt.md);
   SI-24 asks SA (rung "next") whether M's new check bits may join the
   drain a cycle later. Commit P9 with cg-units.json stashed, then gate
   once cnt passes NGD. Then M0: S1, cm32, cm128 (cm128 ~7 GB, never
   beside check-cg), and the kill_ack peak (<= 8) to SA.
1. syu_bar_pipe: experimental, untracked in p2 (SI/bar-pipe.md); rebuild
   on P10 and P9 (R data flop with W forwarded; raddr from qhw, the landed
   warp or frw; pv/pe/pn; M's flags). Its cg-units entry is
   scratchpad/pipe-cgunits.patch, kept in `git stash` (stash@{0}) in p2:
   pop it to measure pipe, stash it to commit or measure cnt.
2. cnt's C1 CG-3 waiver citing re:SI-20 (approved; measures 65-66% against
   its floor of 64); OA 733's assertion.
3. Then the syu_bar parent and a bench asserting complete's copies agree.
4. Await SA on SI-23, SI-24 and SA-30; OI on the initover hang (re:OI-452).
5. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (4ce62e31e,
   comparisons only), dk2 (OI's 5464609c1 + si-p6, SIDBG prints), ti-main,
   ti-cru, ti-twake under /tmp/claude-0/s/112701974709/scratchpad. Remove
   p3 and dk2 when done.

## Index
- SI/model.md: the model's cycle semantics, choices, gaps (read before
  changing sim/syu/).
- SI/ans.md: syu_ans's structure, numbers and tools (S16, SI-14).
- SI/bar-brief.md: syu_bar's spec and model, condensed (for SI-18).
- SI/bar-row.md: syu_bar_row's structure, ports, leads, numbers (S18).
- SI/front.md: syu_front's structure, numbers and tools (S17, SI-17);
  SI/s17.md, S17 condensed.
- SI/rtl-checklist.md: the RTL rules as SI applies them.
- SI/bar-cnt.md: syu_bar_cnt's structure, ports, leads, bench (S18).
- SI/bar-pipe.md: syu_bar_pipe's first cut, measurements, SI-22, integration notes.
- SI/p9-p10.md: SA's P9 and P10, the measurements, cnt's depth margin.
