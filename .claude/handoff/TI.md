# TI handoff (top-level implementation)

Updated 2026-12-01. Keep this current at every task's end; it is what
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
gone: run the sweep from /home/user/ti-rau1.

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
- LANDED bf2a7776 on both branches via the 12-01 daily sweep (full release
  gate PASS, release 44b3e3bb; snapshot tag refused by the remote, local
  only). It holds ce6eb9b3 (ti-rau1: DA rev 139 less OOE sizes, Q-50 launch
  channels, kill bounds, TI-697) and the sweep-merge has_blob fix (OA 595,
  TI-701). Worktree /home/user/ti-rau1 is on bf2a7776, clean.
- ti-pf55 (/home/user/ti-pf55, gate-scratch/TI-pf55) at 714ecba5: only the
  OOE sizes (ROB 36, RS_MIU 32, WARP_CAP 62, transp4 ECC pin 62) remain;
  gates ONLY with OI's RTL at those sizes (OI to ring). Rebase onto bf2a7776
  first.
- Register: last row TI-701 (rev 697). Bookmarks file updated to 12-01.
- New agents: WI (RAU impl, session_01QPk2jzTVJ6n7VNnoinY5Md, tab
  a6f35a42-72ad; not in roster: compose its notice with --to WA and edit the
  header to WI). WA = session_01QPk2jwgezMjVsZNHdwoLwG, tab c7e32865-f040.
- Disk: scratchpad priv/ and ~/.cache/ccache untouched: ask Daniel first.
- register-reader: point it at a ti-* worktree's roster.

## In flight / next (in this order)
1. Task 118 (WI-1, TI-698/699, WI-19, WA rev 62, AR 486): the full item list
   is in the scratchpad's wi19-bins.txt; if lost, re-read TI-698, WI-1,
   WI-19, WA rev 62 re TI-698 and AR 486. Items 1-3 (CRU grid stub,
   makeRau/CCV_RAU_IMPL + check-rau-unit + gate-scope, new Ch drivers +
   miu_rau_drain level) gate WI's Phase 1a. Also: EV_RAU_ADMIT only; 37
   bins; knobs; CTA/warp caps; CCV_P_W_DRAIN_WAIT; CCV_LAT_FET_SLOT_SLACK;
   credit_on_receipt schema contracts on 8 RAU ends (links.json later);
   trace sideband arch_state_ready + FET dir-0 wait; CRU cfg
   progress_threshold from CCV_RAU_P; compiler pin (27d18c6 or IS-confirmed
   8d23f02 for O-90, whichever is newer and carries both).
2. Task 126 (+120 when OI sends terms): CCV_MIU_KILL_CMPL_BOUND (25) into
   OOE_KILL_ACK_BOUND and MIU_KILL_QUIESCE; CCV_RAU_KILL_LIMIT gains
   CCV_LAT_RCU_KILL_DRAIN (OA 598 (c), WA (b)); CCV_LAT_READY_ACK_GAP
   (MA rev 374) and MIU ack floor max(KILL_FLIGHT, GAP); MI-107's check-kernel
   rows on MI's 6185c2cf; A3_STOP third term when OA/OI give it. Answer
   MI-107, OA 597/598, MA-62/366-374.
3. Task 127: RAU formal flow + check-rau-rand when WI pushes its bench.
4. Waiting: MI reads lead_req_id -> step 2; ccv_common_err N 64 (task 111);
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
