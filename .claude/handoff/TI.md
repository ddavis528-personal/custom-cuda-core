# TI handoff (top-level implementation)

Updated 2026-12-04. Keep this current at every task's end; it is what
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
- LANDED eb2dbab0 on both branches (task 133 part A, RESUMED SCOPED PASS):
  MA-67 bounds as params (lambda 2: stage 31, LQB 185, probe 271), probe on
  TIMEOUT_MEM, gen-interfaces held-channel timeout rule, break names
  dcu-no-yield / miu-ignores-level. TI-718 (rev 709), noticed MA AR DI MI.
  Before it b67fecc1 (TI-717).
- Usage outage 12-03 ~02:35-22:00 UTC: no sweep on reset. Daniel launching
  SW now (12-03 22:10); no SW tab/SWEEP-n yet. TI runs no routine sweep
  once SW has a session; TI is the only fallback (two missed SW sweeps with
  TI active between; claim row first; never right after a shared outage).
- ti-pf55 (/home/user/ti-pf55) at 714ecba5: only OOE sizes remain. RI-94
  done; MI-138 (1): MIU ready for rob_tag 8 / ROB 36 (2bd7f9fcb on
  ccr-58815650-0ch1hh). RA 205: RCU carries rob_tag only (answer hold vs
  carry). Rebase first; with OI-318.
- Run notice.py from ti-rau1. Rulings/drafts: /home/user/ti-rau2-notes.txt.
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.

## In flight / next (in this order)
0. Task 136 (ti-bar, backup gate-scratch/TI-bar): AR-505 release arrive
   (ops.json release, gen-ops, DEC/RCU stubs, guarded-arrive refusal +
   control, RI's f1434fbc merged) on top of ebd230ee; regen then gate-push.
   After OI's barNop() reads rs_miu: barrier-no-release control (transp4
   CCV_MIU_HOLD_STORE=300, CCV_BAR_RELEASE=0 fails) + DI's
   store-answer-before-merge line. Landing row to AR, MA, OA, RI.
1. Landed: 8945abb4 (task 133 B, TI-721), ebd230ee (task 135: MI-140
   atomkill control via CCV_MIU_BREAK, MI-146 cm128 stress on stub MIU;
   TI-725). TI-723/724 answered OI-319/PI-13 (check-sweep RESUME, fixed).
2. ti-pf55 sizes with OI-318 (MI-138 (1) clears MI's hold).
3. RA 202 (3)/204: links.json rcu_pca_mig RCU end COMB (task 94); check
   pca_rcu_mig hold text. RA 203: rss-run.py miu_snd + ooe_rename,
   heavy-units; check-cg python3 6.5 GB. PI-12 (task 129): blocks.list,
   -Isim/pca, makePcaModel, gate-scope rtl/pca test/pca -> pca formal,
   transp4 at:760 CCV_PCA_IMPL=model line (bank_stall, max_write_wait 6).
5. MI-131 (4); stub MIU spare=1 with OI-317; tasks 118, 126, 131, PI-10,
   127; TI-690 CG for MA.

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
