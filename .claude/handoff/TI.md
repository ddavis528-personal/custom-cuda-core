# TI handoff (top-level implementation)

Updated 2026-12-02. Keep this current at every task's end; it is what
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
a push without one of the last two release sources). Until SW's roster
entry has a session, TI still runs `tools/daily-sweep.sh` as before.
TI is the ONLY fallback sweeper (Daniel, 2026-12-02): only when SW missed
two of its scheduled sweeps while TI itself was active between them (not a
shared usage outage), and only after a claim row in the TI tab with a notice
to SW. After an outage, wait for SW's next scheduled sweep first. TI
owns the sweep tools (daily-sweep.sh --integrator, push-lib release_check,
check-sweep.sh); SW reports their bugs as rows.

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
- LANDED 432c4f69 on both branches (SCOPED PASS 29/29): task 118 part 1,
  RI-86 param-keyed NGD budgets, AR 487 links entry, kill/ready params
  (KILL_CMPL_BOUND 25, KILL_QUIESCE 4,121, RAU_KILL_LIMIT 8,250), kill_lane
  parity fix. Landing row TI-712 (rev 703). Worktree /home/user/ti-rau1 on it.
- Register: last row TI-712 (rev 703). TI-706..711 (rev 702) answered OI-309,
  WI-26, cmpl_hint, spare, DISCARD_BOUND, PI-8/PI-10 ahead of the work.
  Bookmarks file updated. Every ruling and draft: /home/user/ti-rau2-notes.txt.
- ti-pf55 (/home/user/ti-pf55) at 714ecba5: only OOE sizes remain; gates only
  with OI's RTL at those sizes. Rebase onto 432c4f69 first.
- Roster: WI (session_01QPk2jzTVJ6n7VNnoinY5Md, tab a6f35a42-72ad) and PI
  (session_01QPk2jwn2SMZaq2ZEqkeg8m, tab a7a89d54-1290) not in roster: compose
  notices by hand. /home/user/custom-cuda-core's roster is stale (no WA/MI/MA):
  run notice.py from ti-rau1.
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.

## In flight / next (in this order)
1. Task 130 bundle (promised in TI-706..710): WI-26 (1) per-lifetime oracle
   binding from ccv_rau_ooe_alloc ctaid+warp_in_cta (check-side); RAU stub
   DEMOTE default from RULE (evict->mlc); grid CONTRACT first_ctaid text in
   WA rev 75's wording + srd count 1 check; cmpl_hint safe sentence;
   spare (1b) on ccv_ooe_miu_memop for mem_op 0xF, stub MIU spares only on 1,
   stub OOE drives it (report discard_spares_safe reach); DISCARD_BOUND
   derive = KILL_CMPL_BOUND's form (25). blocks.list rau files once WI pushes.
2. Task 118 rest: compiler pin 125a7d5 (check it holds WI's m0spm..m0last
   and -barriers), CTA/warp caps, CCV_CRU_SCRIPT, trace sideband,
   ready_unowed_stopgap bin, multi-warp admission + SLOT_ORDER kernel,
   miu_rau_drain level attribute. Task 126 rest: KILL_FLIGHT param, AR 489 (c)
   require. Task 131 SECDED proof. Task 129 PI items (COMB Sender mode).
3. Task 127: RAU formal flow when WI pushes its bench.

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
