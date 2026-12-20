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
- SI tab node 9785b528-4b5f, rev 52 (rows table m8yvbw8rqgz.697, responses
  m8yvbw8rqgz.759). Last minted SI-27.
- Waiting on SA: SI-26 (rev 52, rung "next"): S4's one-phase-a-cycle hold
  breaks ccv_ooe_syu_bar's response_within_n (CCV_P_TIMEOUT_N 32);
  syu_barcount1 under the model: 121 violations on u_ooe_syu_bar_s0
  (four 32-lane arrives at n=1; d_hold_peak 33). Options: (a) all of a
  report's phases in one M cycle (k = 1 + (p-need) div n; offered to measure
  in cnt), (b) a per-channel bound (AR/TI). Corrects re:SA-23 (rev 44),
  which missed 154 such failures. Blocks the M0 swap.
- Waiting on TI: SI-27 (rev 52, rung; OI informed): re:TI-940. syu_initover
  no longer hangs (stub 1365, model 1387, retired 30), but the model gives 2
  WI-26 CHECKs: Core::complete (mArrive) -> Kernel::barCompleted -> orcIdx on
  contexts 0 and 1 after RAU's free unbound them (stub.h bindOnAlloc). Ask:
  barCompleted resolves the ctaid from ctx_last_ when unbound. Then rerun
  the three kernels (item 1's recipe; last run's logs in scratchpad/dk4).
- Answered SA: re:SI-23 (P11) and re:SI-24 (P12), rev 51, with M0's numbers
  (below). No O0 stage; P12's d_hold_check delta 0.
- Nit for IN: gate-scope.py's sim/syu/ comment predates rtl/syu/.
- Bookmarks: AR 593, OA 735, IS 250, TI 924, SA 63, IN 125, OI 641, CP 191,
  RA 252, RI 179, MA 647, MI 256, DA 157, WA 233, WI 165, PI 99, SW 60,
  FA 147, SI 52, SYU 134, Conventions 24.
- IN's gate contract (IN tab rev 67): sim/syu/run-tests.sh prints a PASS
  line; test/syu/run-rtl.sh is the syu_rtl section (IN-133).

## Open work, most urgent first
0. Pushed: ccr-7261ed1e-8hpg29 at 934e41ce5 (syu_bar's unit, SI-25's
   copies and SA-attributed budgets, SWEEP 352776bd). Nothing unpushed.
   Run lint-rtl.py -q before every merge to main.
1. On SA's SI-26 ruling: (a) means a model change (M applies k phases at
   once), tests and controls, then cnt/pipe RTL and a depth measurement;
   (b) means nothing for SI but a rerun once TI applies the bound. On TI's
   SI-27 fix: merge it and rerun. Rerun recipe, in p3 (move it to main's
   tip first): CCV_ORACLE_DIR=$D/oracle tools/gen-oracle.sh
   scratchpad/dk/k/{syu_initover,syu_barcount1,syu_partexit}, then
   ccv-skel --kernel $D/oracle/<k>/oracle.jsonl under CCV_SYU_IMPL=stub and
   model; read KERNEL's check_failures and violations.
2. M0 with P7-P12 is done (934e41ce5; scratchpad/m0): S1 79/79 under all
   three, stub->model +0.641% (wait +81%, lnorm1 +0.67%, transp4 +0.50%);
   cm32/cm128 0.000%; P12 off byte-identical; op_wait_peak 1;
   kill_ack_max 3; flops 14308, area_rf_bits 59308. The swap waits on
   SI-26 and SI-27.
3. Next RTL step: the SYU top (ccv_syu with front, bar, ctx, ans) when SA's
   S-n says so.
4. Done: syu_bar_pipe, the kill at X, the syu_bar parent and bench, its
   timing unit (SI/bar-pipe.md); P11, P12 (SI/p11-p12.md).
5. Scratch (never merged or pushed): worktrees p2 (si-p6), p3 (main tip,
   for reruns), ti-main, ti-cru, ti-twake under
   /tmp/claude-0/s/112701974709/scratchpad.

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
- SI/p11-p12.md: SA's P11 and P12, what the model and RTL do.
