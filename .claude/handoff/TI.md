# TI handoff (top-level implementation)

Updated 2026-12-05. Keep this current at every task's end; it is what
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
- LANDED 38fa6e3b on both branches (SCOPED PASS 29/29): AR-505 release
  arrive (50b03265), guarded-arrive refusal (1e655e49), RI's rcu_decode fence
  (RI-96), check-sweep/make-release fail closed. TI-733 (rev 723) noticed AR
  MA OA RI SW. ti-bar holds 2a759026 (stray rtl/top/g removed) UNPUSHED,
  backed up on gate-scratch/TI-bar: goes out with the next gated push.
- 12-04 incident: a failed fixture clone ran check-sweep inside ti-bar,
  emptied verify.sh, made a local release commit and pushed origin `main`
  (now 71e141a8, an ancestor of both branches). A session cannot delete it;
  Daniel asked (TI-726). Fixed in 38fa6e3b.
- Friday pings 12-04: all 15 sent and ponged; every agent's ping ponged.
- SW live (session in roster). TI sweeps only as fallback (rules below).
- ti-pf55 (/home/user/ti-pf55) at 714ecba5: only OOE sizes remain (OI-318).
- notice.py from /home/user/ti-133b. Rulings/drafts: /home/user/ti-rau2-notes.txt.
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.

## In flight / next (in this order)
0000. After the cache gate (no skeleton runs beside it): settle the
   check-kernel.sh conflict MI flagged between the CE flip (fcd438528 on
   ccr-58815650-0ch1hh: hit/transp4/spinwait ce_second_answer=4/68/>0) and
   OI's pf55 a7004f28 (same lines as l1_ecc_fix=4/62/>0): keep
   ce_second_answer, re-measure transp4's pin under pf55's OOE sizes. Use
   sweep-merge.sh (git merge hangs on the 3 bases). TI-ceon bundle LANDED
   via MI (fcd438528): rebase TI-next to drop e3ad85a3 and below.
000b. PI-12 (TI-749 rev 739, task 129): makePca batch NEXT, bundled with the
   cache cap gate: merge ccr-d7928e6a-vw8cq0@2319c899; makePca/CCV_PCA_IMPL ->
   makePcaModel(int inst, Kernel &k); blocks.list pca_core/pca_block + -Isim/pca;
   gate-scope sim/pca,test/pca (+rtl/pca to formal); check-pca-unit ('pca-test:
   all passed', 37 tests); check-pca-formal (test/pca/run-formal.sh);
   CCV_PCA_EVLOG; K9 line transp4 RAU_CONCURRENT=1 DEMOTE=at:760 PCA_IMPL=model,
   bank_stall + max_write_wait=6. No lockstep/evmon copies. Ring PI on landing.
000c. DI-153: READ_TO_SLOT 7 + derives (964ce518), TI-750 rev 740, MA+DI notified.
000d. DI-156: brk park-reread-ce-retires (029c8a70), TI-751 rev 741.
000a. MI-158 (4) DONE: cr_cnt_miu_out unit + bench LATE_COUNT, 3863c11d on
   ti-ceon (gate-scratch/TI-next), answered TI-747 (rev 736), MI notified.
   MI-159: thr_q required 0 in cr_cnt.ngd.json (ed583bea), TI-748 rev 738.
   Ships with TI-next's rebase/push.
000. CACHE (Daniel 12-05: "build it", heavy untouched units are the
   bottleneck). /home/user/ti-cache (branch ti-cache, backup
   gate-scratch/TI-cache): 59ae834e (.verilator + synth-cache kept) +
   3d340dda (root-relative synth_key; tools/cache-fetch.py in gate-push
   before a scoped gate; tools/cache-publish.sh from CI on release push,
   job permission contents: write; CLAUDE.md) + 04f32607 release merge.
   Sessions CANNOT create/edit releases (platform 403), so CI publishes.
   Gate job /root/ccv-logs/job-gate-push-20261205-021116-3129.log. After
   it lands: row to every agent (TI-747) + notices; confirm CI's next
   release run publishes synth-cache-<sha>.tgz, then a scoped gate's
   "cache-fetch: merged" line and the hit rate. Same commits also sit on
   ti-ceon (TI-next) -- drop them there when rebasing TI-next.
   NEXT: cherry-pick 322c7f71 (LRU cap, --prune, 6 GB) onto the landed
   cache tip and gate it with the pf55 x CE-flip check-kernel fix.
00. OI-321 (b) / OI-322 (OA rev 619, OA-618): both TI halves on scratch for
   OI to merge with oi-oa618 and gate together. gate-scratch/TI-heldpc
   848ff856 (checkParked: no held_wait +1; TI-744 rev 733) and
   gate-scratch/TI-killfree 5ff956b5 (stub MIU onKill -> killFree: stores
   dropped, unstarted memops replayed, late address dropped, atomics kept;
   break kill-keeps-memops + check-kernel line; TI-745 rev 734, rung OI).
   Worktree /home/user/ti-heldpc on OI's 4c217fd5. Nothing for TI until OI
   reports.
0. Task 137 (ti-kh, /home/user/ti-kh, ff5ab7e9 on gate-scratch/TI-kh, built):
   FET waits only on live warps at a machine-check kill, PCA drops late rows
   of killed warps (WI re:MI-149); breaks fet-kill-waits-exited and
   pca-kill-keeps-late; bins fet_kill_exited, pca_kill_drop. Reruns in
   scratchpad kh/run.sh (summary.txt). Then check-kernel lines + controls,
   gate, row re MI-149/150 to MI, WI, WA. MI's MIU-model controls
   (replay-late, kill-hold-ack, orphan-lost) once MI's 6763f318a/4dbb7adc4 land.
1. Task 138, the CE_SECOND flip (TI-728..732; MA revs 443, 445): one merge.
   TI's commit on gate-scratch/TI-ceon from the landed tip: CCV_DCU_LOAD_QUEUE_BOUND
   3*(QDEPTH-1) (185->215, probe 271->301) + require 2*(LQB+RSP)+2 <
   CCV_P_TIMEOUT_MEM; stub MIU second answer after a CE; retire breaks
   ecc-no-fix, ecc-cmpl-on-time; register ce-close-first (MIU model) and
   ce-second-drop (DCU model); ce_second_answer lines. Merge DI's 9259cbac3
   (gate-scratch/DI-ce-on) over it; check against MI's 12dc67648 (asked MI
   for gate-scratch/MI-ceon, TI-732); ring MI, who merges, gates, pushes.
   State: TI side done and checked with the models (ti-ceon-x, never pushed).
   gate-scratch/TI-ceon tip e3ad85a3 = SWEEP-1 merge + PI-14 selftest +
   RAU_FIND_CYCLE require + DI-143 (READ_TO_SLOT 5: PARK 40, RSP 33, LQ 219;
   TI-740 rev 729, rung MI, DI, MA). Waiting on MI to gate it with MI's
   9606d8b3 and DI's 9259cbac3. MI's gate failed only dcu_unit (DI's
   dcu_test expects LQB 215/park 16/32): DI to move it, MI regates; hold
   further commits off TI-ceon (MI). gate-scratch/TI-next 7df38290 = ok()
   fix (DI-145 (3)) + CCV_DCU_STORE_READ_BOUND 186 (MA rev 454) + a53d2d0b
   synth-cache kept across gate-push (DI-152, TI-746): push after
   TI-ceon lands, with tasks 140 (WI-31), 141 (WI-32), 143 (WI-40, + 118);
   merge OI's pf55 a7004f28 first for the OOE sizes.
   Bookmarks in /home/user/ti-register-bookmarks.json.
2. Task 139: barrier-no-release control (transp4 CCV_MIU_HOLD_STORE=300,
   CCV_BAR_RELEASE=0 fails) + DI's store-answer-before-merge line, after
   OI's barNop() reads rs_miu.
3. ti-pf55 sizes with OI-318.
4. RA 202 (3)/204 (task 94); RA 203 rss; PI-12 (task 129).
5. MI-131 (4); tasks 118, 126, 131, PI-10, 127; TI-690 CG for MA.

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
