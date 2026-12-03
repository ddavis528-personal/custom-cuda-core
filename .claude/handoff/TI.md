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
- LANDED b67fecc1 on both branches (scoped gate, RESUMED after a restart):
  merge WI 1aff39cc; orc-by-hw check-kernel line (keys on order=bad and
  gpr_mismatch>0: check_failures stays 0 under the break); ccv_pca_rcu_mig
  hold text (AR 502); DI-109 break names. Before it, a63a7b4e (task 132,
  the SW integrator, RI sweep; TI-716) and e172a5bd (release 594301c2).
- Register: last row TI-717 (rev 708), noticed WI, DI, AR. Bookmarks file
  current. Rulings and drafts: /home/user/ti-rau2-notes.txt.
- SW integrator ready (docs/sweep-integrator.md, .claude/handoff/SW.md);
  Daniel launches it. TI runs no routine sweep once SW has a session; TI is
  the only fallback (two missed SW sweeps with TI active between; claim row
  first; never right after a shared outage).
- ti-pf55 (/home/user/ti-pf55) at 714ecba5: only OOE sizes remain. RI no
  longer holds them (RI-94: d9e88f4d + d367fd7e on ccr-888218a3-20cauz);
  OI-318 still waits on MI (bench, miu_rsp NGD 25.6). Rebase first.
- Run notice.py from ti-rau1 (main checkout's roster stale).
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.

## In flight / next (in this order)
1. Task 133 (MA-67 late-answer set; AR 499-501 agreed): read MA-67's final
   text, AR 499-501 and DI-123/124/125 verbatim first. Level channel DCU->MIU
   (1 bit, DCU flop, no credit; name it, e.g. ccv_dcu_miu_slot_guar),
   CCV_DCU_PARK_W 8, _W_FILL 4, _BANK 2, _INFLIGHT derive 2, CCV_DCU_PARK =
   BANKS x (k+i) = 32 with require k+i < WAYS, LOAD_QUEUE_BOUND 186,
   CCV_LAT_MLC_WBACK 55, probe/ack on TIMEOUT_MEM with its require, drop
   ccv_dcu_mlc_req's pending-backpressure text, fill require awaits DI-124,
   MI's receive check as a generated assertion + control miu-ignores-level
   (also dcu-no-yield break name).
2. RA 203: measure miu_snd; heavy-units.json if heavy. MI-131 (4)
   coremark128 model-form scenario. Stub MIU spare=1 with OI-317.
3. Task 118 rest, 126 rest, 131 SECDED proof, 129 PI items (PI-12), PI-10
   RST-2 top assertion, 127 RAU formal. TI-690 CG at 80 for MA.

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
