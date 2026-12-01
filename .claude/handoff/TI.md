# TI handoff (top-level implementation)

Updated 2026-11-30. Keep this current at every task's end; it is what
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

## Daily sweep (scheduled task trig_01A8r3ENUjnLyTaNUcc23ZbF, 02:11 PT)
Register section 4 from the bookmarks; then the repo half (daily-sweep.sh,
detached; wait with gate-wait). Exit 3 = a real conflict to resolve.
The sweep merges fewest bases first; a merge past 300 s falls back to
tools/sweep-merge.sh (AR 425: virtual base (RI-65), conflicts settled only by
exact-blob history, else exit 3 naming the files). /home/user/ti-ret is
gone: run the sweep from /home/user/ti-rp.

## Register bookmarks
/home/user/ti-register-bookmarks.json (outside the repo). See the file (nested "bookmarks" object; keep updates there). Last row TI-613 (rev 609; TI-603/604 never written). Row insert payload: ops insert, target {"kind":"blocks",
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
- Landed 7aea73b4 on both branches (SCOPED PASS 28/28): ti-safe = A3 credit
  exemption (AR 434/436), OI-263 tool fixes, safe -> no_hit payload rule +
  safe-on-refill, pa_fold 3 + tlb_tb straddle read, MI stub path A + stream
  SAFE line / discard-after-safe (MI-64), DI's dcu_bctl ow/er/av gate. TI-645
  rung to DI, MI, MA, AR, OI, OA.
- MI's miu_rec peaks 2126-2127 MiB in check-cg (MA-48, OA 542, RI-79; every
  sweep holding ccr-58815650 red). TI-642/643/644: listed in heavy-units in the
  sweep commit 0d6c356b. MI owes the peak's command (update the entry's reason).
- DI's ccr-5e4d6c70-n6402z conflicts with 7aea73b4 in dcu_bctl.sv (DI's
  e1l/owb rewrite of the same next state): skipped from the 11-29 sweep; DI
  merges the tip, ports under ow_en, drops dcu_btag's 2 "macro" ngd-ratchet
  entries (TI-645). Never resolve DI's RTL for it.
- OI may append control names + count to its OOE list itself until its push
  lands (TI-641); gate-scratch/TI-oi265 @ 9c110c03 (count 84).
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.
  Keep one live synth-cache; delete or move stale ones before a gate.
- register-reader: point it at a ti-* worktree's roster (custom-cuda-core
  checkout's roster lacks MA/MI/DI).

## In flight
- LANDED fd0e65c3 (ti-r75 bundle, SCOPED PASS 28/28; TI-680 rung MA MI DI):
  option B final + exact-cycle witness, lead_req_id step 1, records stay 8
  (TI-674: MI raises to 80 with miu_rec), release gzip, DI-90 notes, check-cg
  trims, miu_rec reason.
- ti-pf55 (/home/user/ti-pf55, gate-scratch/TI-pf55) on fd0e65c3: DA rev 139
  (PF-55 final; supersedes 137/138, P255 withdrawn, leave RI's 7ab8ff9d out,
  RA 182): ROB 36 (rob_tag 8), RS_MIU 32 (62), WARP_CAP 62, PCA places +3=31,
  CCV_P_RAU_MO_THRESH 3 + memops_out (2b) on ccv_ooe_rau_status; RAU stub:
  CCV_RAU_DEMOTE default occmo3 (=off none; =mlc + CCV_RAU_RULE=evict old),
  concurrent migrations CCV_RAU_MIG_MAX (=TIER1) (CCV_RAU_CONCURRENT=0 serial),
  CCV_RAU_SLOT_ORDER launch|restore|age (WA-5 b), Pca header (WA-5 d); read
  class bar 4.00 (OA 583); WA's CLAUDE.md line (AR 467); WA-7/WA-8 channels
  (ccv_cru_rau_grid, ccv_rau_cru_grid_evt, ccv_rau_spm_zero,
  ccv_spm_rau_zero_done, CCV_P_GRID_ENTRIES 8; no traffic yet); DI-93
  sweep-merge -m fix. Rows TI-675..679.
  GATES ONLY WITH OI's (a) memops_out drive in ooe_block.cpp and (b) OOE RTL
  at ROB 36 / RS 30+32 (OI to ring). Before gating: full check-kernel under
  the new defaults, pin moved lines (CCV_RAU_DEMOTE=off / CCV_RAU_CONCURRENT=0).
- Next after pf55: task 118 (WA-5 c): multi-warp CTA admission in the stub,
  CRU stub sends the grid descriptor, SPM zeroing, a contesting kernel for the
  slot-order line; sim/rau + sim/pca homes when WI/PI push.
- Waiting: MI reads lead_req_id -> step 2; ccv_common_err N 64 (task 111);
  DI-82 structural fix (task 108).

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
