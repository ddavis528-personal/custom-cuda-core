# TI handoff (top-level implementation)

Updated 2026-12-06. Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules; this holds TI's.

## Working rules
- Push only to `ccr-183cc441-doowtf` and
  `claude/custom-cuda-core-infra-6msg93`, only through
  `CCV_PUSH_BRANCHES=ccr-183cc441-doowtf,claude/custom-cuda-core-infra-6msg93
  tools/gate-push.sh` or `tools/daily-sweep.sh` with the same env (ALWAYS set
  it for the sweep). No PRs, no force-push of a working branch, never ungated.
  Ungated backup: `git push -qf origin HEAD:refs/heads/gate-scratch/TI`.
- Never bare `git stash`. Never edit a worktree while a gate, check or sweep
  runs in it (`ps aux | grep -E 'check-|gate-|verify|daily'`). One heavy job
  at a time (15 GB container).
- Never merge another agent's gate-scratch branch wholesale (OI's ungated RTL
  broke ti-mi9, 11-20): take only the commits or paths needed.
- Deleting other agents' /tmp/tmp.* was denied by the auto-mode classifier:
  don't work around it; ask Daniel if space is needed. Scratchpad priv/ is
  unknown: leave it.
- Commits end with the Co-Authored-By and Claude-Session lines from the
  session's attribution reminder. No model ids in commits or artifacts.
- Edits to OI's files (sim/ooe/*) follow OI-18: edit, then notify OI.
- Record a DA decision only on Daniel's word or a DA-tab entry.
- Register: write only the TI tab (node e8b1d9d9-df9b; responses table
  m8yvbw8rqgz.217). Writes need container {"kind":"project","id":
  "JApHYjaUESeq8tsGMGXMU5"}. Notices via `.claude/skills/register/notice.py
  compose`, `send_message` priority "later". Pongs: `notice.py pong --me TI`.
- Notices' rows: `register-reader` subagent; gate red: `gate-triage`.

## Daily task (scheduled task trig_01A8r3ENUjnLyTaNUcc23ZbF, 02:11 PT)
Register section 4 from the bookmarks. NO repository sweep once SW is live
(Daniel, 2026-12-02; docs/sweep-integrator.md): after SW's SWEEP-n notice,
merge the source commit it names into the working worktree, settle a TI
branch SWEEP-n dropped, and push with gate-push (its release_check refuses
a push without one of the last two release sources). TI runs no sweep,
routine or fallback: SW sweeps, IN is the fallback.
The gate, lint, formal, sweep and CI tooling and the fallback sweep moved to
IN (Daniel, 2026-12-06; CLAUDE.md "Sessions working side by side",
.claude/handoff/IN.md for the file list). TI keeps the interface: schema,
params, rtl/top|common|clk|macro, stubs, generators, interface/top/skel/kernel
checks. A change TI needs in IN's files rides with TI's change, naming IN in
the row; anything else is a row to IN.

## Register bookmarks
/home/user/ti-register-bookmarks.json (outside the repo). See the file (nested "bookmarks" object; keep updates there).  Row insert payload: ops insert, target {"kind":"blocks",
"ids":["m8yvbw8rqgz.217"]}, side end, source {"as":"blocks","from":{"kind":
"inline","content":[tableRow of 4 tableCells, each a paragraph of text]}}.

## Long runs
Every long tool detaches and exits 5. Wait with `tools/gate-wait.sh <log>` as
a background task, timeout 7200000 (exit 3: rerun the wait; 4: rerun the job
with CCV_RESUME=1; RESUMED PASS counts as the full gate, Daniel 11-20).
Never run skeleton measurements beside a gate: on 11-23 a coremark run
(2.7 GB) beside check-cg (5.4 GB) OOM-killed the cg job and lost a 7 h gate.
bg-run dies with its 30-min wrapper; a measurement runs `setsid nohup` with a
background `while pgrep` wait.

## State
- LANDED d3f3a12c6 on both branches (SCOPED PASS 31/31): DI-165's
  coremark128 CE-on-parked-line check-kernel line (TI-766 rev 756), with
  DI's 7fdfeb283 merged; before it 7c2c63b4 (SWEEP-3 source aee89824),
  142109ed/576511e9 (IN handover), 52e67939 (SW-7/SW-8).
- IN live (session_01QPk2jw3NtEVZmPabxMgFrF, tab a6dde2ca-33a6). TI-764
  (rev 754) recorded Daniel's split and was noticed to every agent. TI runs
  no sweep, routine or fallback (daily task prompt updated); gate machinery
  faults are rows for IN.
- SW sweeps; SWEEP-3 is the newest (merged, TI-762). Merge each new
  SWEEP-n source at the daily read.
- Disk: the session allowance filled during a gate (12-06). Clear build/ of
  done worktrees first; scratchpad priv/ and ~/.cache/ccache untouched: ask
  Daniel first. Leave ti-ecc/build/synth-cache (3.4 GB) for scoped gates.
- Worktrees: ti-ecc (landed tip d3f3a12c6, free); ti-fh (bb448776f,
  DI-169 params, taken by DI); ti-pf55 (714ecba5, OOE sizes, OI-318).
- notice.py from /home/user/ti-133b. Rulings/drafts: /home/user/ti-rau2-notes.txt.

## In flight / next (in this order)
1. Task 152, DI-169 (MA rev 476, supersedes DI-167's 68): params on
   gate-scratch/TI-fillhold bb448776f (CCV_DCU_FILL_HOLD 1; RSP_STAGE drain at
   the fill turnaround's rate, 216; STORE_READ 396; LOAD_QUEUE 404). DI merged
   it with rsBound() 216 (ac928eedb, DI-170) and lands it with DI's scoped
   gate. TI: confirm it landed, merge DI's tip, close TI-765.
2. Task 139: the barrier half is done by OI-329 (81627f18: release arrive
   fences at MIU; inject_bar_nop_release and CCV_BAR_RELEASE=0 controls on
   transp4). Left: DI's store-answer-before-merge line.
3. Task 137 (ti-kh, ff5ab7e9 on gate-scratch/TI-kh): FET waits only on live
   warps at a machine-check kill, PCA drops late rows of killed warps; breaks
   fet-kill-waits-exited, pca-kill-keeps-late; then check-kernel lines, gate,
   row re MI-149/150 to MI, WI, WA.
4. OI-321 (b)/OI-322 halves on gate-scratch/TI-heldpc and TI-killfree: for
   OI to merge and gate (nothing for TI until OI reports).
5. ti-pf55 sizes with OI-318.
6. RA 202 (3)/204 (task 94); MI-131 (4); tasks 118, 126, 140-143, 124, 120,
   111, 112, 122, 123, 13, 19, 43, 46, 48, 51, 55, 66, 68, 69, 73, 78, 80,
   101, 114 (the task list holds each one's detail).

## Open work (priority order)
0. MI-12 order (Daniel via MI): all done (TI-506, 508, 509).
1. Task 55: OI-193/195's fix and decq_credit_lag knob (oi-sw 0fc3dc5a)
   land with OI's sweep merge. Then: lag 512 --cycles 200000 pass
   (mig_credit_wait>0) and mig-before-credits CHECK; due-epoch-lost; and check-kernel line for MI-11 (lnorm1 CCV_MIU_IMPL=model
   CCV_RAU_DEMOTE=mlc clean, parks>0, FET wait on). OA 462: binding dropped;
   once OI shows the released-slot CHECK catches it, --break
   mig-before-credits becomes the full-credit wait's control line.
2. Task 66 rest: once OI sets pc_kept in the OOE model, check-kernel
   at:11 lines for transp4 and narrowadd (pc_kept_launch>0),
   rau-pc-from-drained and OI's pc-kept-lost caught, a pc_kept_restore kernel.
   Task 69 rest: once DI sends the UE first answer and MI's 012519d8 is in,
   ue_second_answer>0 on ldpar CCV_DCU_UE_INJECT=1 for both MIUs and
   ue-close-first caught. Task 68: DI-33 (c) MLC stub probe injection per
   AR 409 (read it in full first). Then dcu-drop-credit / dcu-drop-answers
   controls once MI's drop sender lands.
3. Task 51 rest: MI-7 page-boundary kernel; MI-5 bins/slow regions.
4. AR 370 ccv_common_err RTL; task 28 RAS wrapper (BIST override, spare
   row/column, broadcast groups); AR 371 SPM banks; AR 392 PT base CSR
   with Q-50; AR 393; OI-187.
5. Low: RA re:RI-46 (3) SFU kill variant; RA 148 (post-sign-off).
