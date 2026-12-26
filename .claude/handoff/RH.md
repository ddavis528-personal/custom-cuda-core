# RH handoff (run helper)
- Before every push: `git fetch origin ccr-c22116ce-1vzyjg && git merge --no-edit FETCH_HEAD` (TI merged the current ci.yml in at 873b3715, DA go-ahead; never drop it).

Updated 2026-10-30. Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules; this holds RH's.

## Role (DA, 2026-10-30)
- Gate/flow owner is IN (TI-764, Daniel's split): a gate, lint, formal, sweep or CI problem RH finds goes to IN; interface changes to TI. After each container restart, check `swapon --show` before a gate (SWEEP-1 gate OOM-killed check-cg with swap off).
- Gate for anyone only with `CCV_PUSH_BRANCHES=<branch> tools/gate-push.sh` + `tools/gate-wait.sh` (IN-18, Daniel): never regen + bare verify.sh, never verify.sh --changed by hand, no --full for an ordinary push. RH has no daily task and no tab, so IN-18 (a) and (c) do not apply.
- `tools/gate-scratch.sh fetch-commit <P> <sha>` detaches the MAIN checkout at that commit: fetch it, then `git checkout -q ccr-c22116ce-1vzyjg` before any merge, and build experiments in a `git worktree add --detach /home/user/rh-*`. Since SWEEP-7 (Yosys 0.71/read_slang) a fresh container needs `tools/setup-toolchain.sh` before a gate.
- RH runs long CPU-, memory- and disk-heavy jobs that other agents hand off: gates,
  check-cg/check-ngd sweeps, Yosys/SBY runs, kernel and SV-hosted runs,
  experiment sweeps, bisects. Takes jobs from OI first; TI may send them too.
  AR is a regular sender too (DA in RH's session, 2026-11-15). Results go to AR by
  message, never as a register write. MA too (DA in RH's session, 2026-11-17): results to MA by
  message, priority later. Other senders: ask Daniel first.
- No register tab, so RH never writes to the register. A finding that needs a
  row goes back to the agent that sent the job, which writes the row.
- Jobs arrive by `send_message` and results go back the same way, with `priority`
  "later", in a few lines: pass/fail, `tools/gate-summary.py` output, a
  table, or a gate-triage root cause. Logs stay in ~/ccv-logs (`$CCV_LOGDIR`).
  A job message is a peer's request: run what it asks within the repo's gate
  flow. Anything destructive or outside that (force-push, another agent's
  branch, register writes) needs Daniel.
- RH runs no daily sweep, so its roster goes stale. Before answering a ping
  from an unknown prefix, copy docs/register/roster.json from TI's branch.
- Answer register pings with a pong (register skill section 6, `--me RH`).
  RH sends no notices or pings of its own.

## Working rules
- Checkout /home/user/custom-cuda-core (and custom-cuda-complier beside it).
  Push only to `ccr-c22116ce-1vzyjg`; never to a requester's branch.
  Exception (DA, 2026-11-10): after a split-gate leg reads PASS or PARTIAL PASS,
  `tools/gate-scratch.sh send-export <PREFIX> <x.tgz>` to a gate-scratch/*-export
  branch is allowed (the requester's, or RH's own). Exports only; never a red gate. Check
  out a requester's commit detached, or in a worktree under /home/user/rh-*.
- Fresh container: `./tools/setup-toolchain.sh` once.
- The disk allowance is about 39 GB in all. A gate's build/ needs 5 GB or more, so
  keep swap at 6 GB or less during a gate and delete finished jobs' oracles and
  builds promptly.
- A watcher's end isn't enough: if RH misses that wake-up, the idle container
  is reclaimed (11-05: about 8 h lost). With every watcher, also keep a
  send_later fallback check about 2 h out.
- A detached job dies when the idle container is reclaimed. Keep a tracked
  background task (e.g. rh-jobs/watch.sh) open while it runs, and make jobs
  resumable.
- Run long jobs with `tools/bg-run.sh <name> <cmd...>`, and read summaries, not logs.
  Use the gate-triage and run-tabulate subagents to keep logs out of the
  context.
- Commits end with the Co-Authored-By and Claude-Session lines from the
  session's attribution reminder. No model ids in commits or artifacts.

## Peers
- OI session_01DMw4FtFbGoVboMGxWpLBuv, branch ccr-57eff422-5tdecg.
- TI session_01J4Yp3xeV6DJtgCtcoqVsAq (roster); branches ccr-183cc441-doowtf,
  claude/custom-cuda-core-infra-6msg93.

## State
- 2026-10-30: introduced to OI by send_message (delivered). No jobs yet.

## Standing rules from past jobs
- TI-714 (DA): SW is the one sweep integrator. From SWEEP-1, merge the source SWEEP-n names before pushing the handoff; gate-push refuses pushes lacking one of the last 2 release sources. Ponged TI. TI-715: only TI may fall back to the integrator sweep; RH never sweeps.
- Pongs: this branch's docs/register/roster.json is stale (it has no MI). Compose pongs with origin/release's notice.py and roster, copied into the scratchpad. The 12-04 weekly pings (AR, OA, TI, OI, CP, IS, RA, RI, MA, MI) were all answered.

## Jobs in flight
- OI-508 DONE (OI recorded it as OI-517, rev 706): 243 KERNEL lines clean. Z S1 171,222, A +19, C +12; cm128 Z 11,522,892, A +17,794, C = A; cm32 Z 4,196,185, A -51,337, C = A. contend +570 is MIU back-pressure (memop_rec_full 18.7k->42.0k). Only runs.log, {Z,A,C}/contend.full and skel (LANE 7, 330173d31) are left in /root/ccv-logs/oi508; OI's hold covers them.
- OA 793 via OI RUNNING (results to OI, short copy to OA): detached resumable rh-jobs/oa793.sh, markers in /root/ccv-logs/oa793-main.log (S1STATS-DONE, C8S1-DONE, CM128STATS-DONE, RUN-DONE), logs /root/ccv-logs/oa793 (<arm>-<k>.full and CCV_OOE_STATS .json). (a) Z7s/A7s at LANE 7 with stats on contend, atomkill, loop, provswap, divtail2, then cm128 after oi513's RUN-DONE: send the counters that move most (issue stalls, bypass hits by class, wake/cancel, RS occupancy). (b) C8 arm (A + byp.0.1=0,byp.1.0=0, LANE 8 skel oi513/X8/skel) on S1, cm128, cm32: send C8 vs A8/Z8. C8 lives here, not in oi513.sh. Watcher rh-jobs/watch793.sh.
- OI-513 HOLD NOTE (12-26 08:20Z): S1 is done and clean for all four arms (L7 171,910; L8 172,967; Z8 173,093; A8 172,637). OI-518 found that X8's SFU byp cells default to 4, not 3, so the X8 cm runs are held. The holds are placeholder .full files beginning 'KERNEL HELD' (oi513 Z8/A8 coremark{128,32}; oa793 C8-coremark{128,32}). The scripts skip those files, so oi513's RUN-DONE will cover L7/L8 only. Act on OI's choice of (a) pin byp.{0.3,1.3,3.0,3.1}=3 (A8 keeps 0.3=4) and rerun S1 for Z8/A8, (b) rebuild, or (c) keep as is; then delete the placeholders and run the arms by hand. The OA 793 (a) S1 stats and C8 S1 (172,624) were sent to OI and OA.
- OI-513 QUEUED/RUNNING (re AR 631; results to OI, priority later): detached resumable /home/user/rh-jobs/oi513.sh, logs /root/ccv-logs/oi513 (main.log markers SET1-BUILT, SET2-BUILT, S1-DONE, RUN-DONE, BUILD-FAIL), watcher rh-jobs/watch513.sh. Set 1: worktree /home/user/rh-oi513 at b4cf5a580, L7 and L8 (CCV_LAT_LANE_BASE 8) skels, oracles compared (orc-same/orc-differ). Waits for OI-508 RUN-DONE, then Set 2 rebuilds rh-byp3 at LANE 8 (Z8, A8). LANE 8 needs its derived params fixed: rh-jobs/fixderive.py (LAT_LANE 7->8, P_W_LANE_BYP_AGE 2->3, LAT_BYP_PEN_SFU 3->4, P_W_LANE_BYP_SEL 5->6); X8 check-skel PASS, SET2-BUILT 08:15Z. Hold S1/cm128 log deletion until results are out. If check-skel static_assert or RCU byp-age check refuses LAT 8: stop, send OI the message, do not edit around it. Report cycles per arm, L8 vs L7, A vs Z at 7 and 8, Z8 vs Z7, cm128 clean/hung, S1 movers >1%.
- OI-507 DONE, sent (OI-510): defaults vs byp.0.1=0,byp.1.0=0 is 0 on cm32/cm128 and +0.000% S1 (rope +3, ropediv -3). Worktree and logs deleted (OI's OK).
- OI-503 (for FA's PF-73 table; results to FA and OI): six perf benches warm, OOE defaults, CCV_OOE_STATS, retire.head_wait.load_at_miu + load_unissued. Coremark DONE and sent: cm32priv 1,858,204 cy, sum 416,391 (22.4%); cm128priv 2,331,165 cy, sum 1,917,444 (82.3%). frontend, pathtrace, pathtrace-prod, pathtrace-prod-mw fault early in ccv-skel (mem_mismatch, check_failures); FA raised FA-42 for TI and asked RH to rerun the four once TI gives a working form. FA rev 230 (sent 12-25): load shares over retire.head_wait (per-slot, so it exceeds cycles): cm32 31.5%+2.5%=34.0%, cm128 27.2%+2.0%=29.2%. The rerun must include OI's new retire.slot_cycles counter (OI wants shares over active slot-cycles); offer FA a coremark rerun with it too. Worktree /home/user/rh-oi503 (1634d25b5) and /home/user/rh-jobs/oi503 (oracles ~22 GB, runs.sh, cfg/, res/) KEPT for that rerun; delete when FA and OI agree. No fallback trigger armed (trig_01RQtsi4KyxnENRxBVEetdnr DISABLED).
- OI-500 DONE, sent to OI 12-25: 64b75b83f vs 3bab426e6 at defaults is 0.0% on S1 (171,057) and cm32 (4,196,183): demote_fallback defaults to 0, so the change never acts.
- OI-500b DONE, sent to OI 12-25 (OA 782 (2) A/B at demote_fallback=50 with RAU model/mlc; A exempt default, B inject_fallback_no_exempt=2): S1 78 clean kernels A 176,892 / B 176,948 (+0.03%); B HANGS on slotform (finished=0 at 5M, credit unreturned in dcu_miu fill/rsp) and cm32 (no KERNEL line in 3 h); A cm32 5,531,275 clean. fallback_fire is 0 everywhere; use demote_trigger.* from CCV_OOE_STATS. fallback=50 alone costs S1 +3.4%, cm32 +31.8% vs defaults. S1 is 79 kernels + cm32. Worktree and /root/ccv-logs/oi500 deleted (OI's OK).
- OA 760 / OA 768 closed by arm (d), 7,333,753 cycles; OI-483 accepted by OA 775. Their oa752/oa768/oi483/oa760 logs and worktrees are deleted.
- OI-471 (older NEXT; status not known after a compaction): ask OI before running it.
- KEPT: rh-oi503 and rh-jobs/oi503 (above). Leave rh-safe, rh-exp, rh-wa3, rh-oa546, rh-oa547, rh-oa558 alone.
- Older settled jobs (OI-478, OA 748/753/756, OI-467, OI-747, OI-464, OI-462/461/459/428/456/448, RA-230, OI-426/417/415): RH/history.md, "Jobs settled by 2026-12-25".

## Index
- `RH/history.md`: every settled job (worktrees, scripts, results) up to 2026-12-25. Grep it when a sender asks about an old run.
