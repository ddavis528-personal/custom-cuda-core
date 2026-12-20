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
- SI tab node 9785b528-4b5f, rev 43 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-22.
- Open with SA:
  - SI-20: fxp, the 32-lane popcount, does not fit; front's fxp is off.
  - SI-21: the default rule's newly arrived lanes, pop(lanes & ~seg_old),
    cannot be counted in X. Proposed (b): count at M, cnt adds it a cycle
    later.
  - SI-22: pipe cannot use the RF's rdata in X. Asks: an R stage, and an X
    hold behind a count-rule write to its row (SI/bar-pipe.md).
  - SI-21 and SI-22 rung with priority "next".
- SI-12 (OI; TI/SA FYI): SA-23's directed kernels stop at the first
  BAR_INIT in the OOE model and need OI-424's kind 7 sender. Repro:
  scratchpad/dk.
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 589, OA 709, IS 248, TI 918, SA 56, IN 117, OI 639, CP 191,
  RA 240, RI 166, MA 595, MI 236, DA 155, WA 210, WI 146, PI 83, SW 50,
  FA 79, SI 43, SYU 126, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
-1. Main tree: gate on 3df436b48 (full scope), job log
   /root/ccv-logs/job-gate-push-20261220-004315-776.log, waiter in the
   background.
   - On PASS: post the re:SI-4 counts to IN and ring it (50 tests,
     35 controls, census 58/58 + 22/22; units syu_ctx, syu_ans, syu_front,
     syu_bar_row).
   - Then merge si-p6 (5aae0ebcc: cnt, front's fxoh, fxp removed, the M
     write rule) into the
     main tree, run notice.py fresh, and gate-push. Add cnt to the counts.
0. syu_bar (S18): row and cnt done on si-p6 (SI/bar-row.md,
   SI/bar-cnt.md). Pipe is blocked on SI-22 and SI-21 (SI/bar-pipe.md).
   - Done on si-p6 (5aae0ebcc, re:SI-22 rev 43): cnt's mrem_o and par_o;
     row writes from xhold, with a phase's segment flags from mrem. Pipe
     ranks the top mrem lanes, so it needs no thr or mrz.
   - Still open: cnt's fxp input has no source (SI-20). With SI-22 (1), R
     computes it.
   - Then the syu_bar parent, and a bench asserting complete's three
     copies agree.
1. cm32/cm128 under the model (cm128 ~7 GB, never beside check-cg); report
   to SA if either moves >0.2%.
2. Directed kernels (SA-23): wait on OI (SI-12). When rung, merge OI's tip,
   rerun the 3 kernels (scratchpad/dk/run.sh), and report to SA and TI with
   P5's waits (SYUSTATS p5_wait_*).
3. M0 still needs the directed kernels and area (flops= and area_rf_bits=
   on the SYU summary line). S1 under the model is +0.672% over the stub
   (wait's sleep).
4. Scratch (never merged or pushed): worktrees p2 (si-p6), ti-main, ti-cru
   and ti-twake under /tmp/claude-0/s/112701974709/scratchpad.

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
