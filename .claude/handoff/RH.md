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
- NEXT (OI-471): when OI says the fix is on ccr-57eff422-5tdecg, run at the tip cm128 with MIU model (expect about 9.58M), the same with CCV_OOE_CONFIG=discard_reserve=0 (control: must hang), and the price on S1 and cm32 against the commit before it. Then delete rh-bis464 and /root/ccv-logs/oi747/{sq,sq753,sqm}; keep both until then.
- OI-478 / OA 752 discard reserve (OI): DONE at 7958572d4, sent to OI with a copy to OA. Default (R1) against discard_reserve=0 (R0): S1 sum is +0.011% with the stub MIU and +0.385% with the model MIU, over OA 757's 0.2% bar; almost all from contend (+627 cycles, +9.3%). cm32 is flat. cm128 R1 is clean with both MIUs (stub 4,574,265, model 9,502,061). cm128 stub R0 no longer hangs: 4,560,249 cycles, with the discard_wait check firing once. Logs in /root/ccv-logs/oa752 are kept until OI answers; delete them then. The rh-oa752 and rh-bis464 worktrees are removed.
- OA 748 (OI): DONE, sent to OI with a copy to OA. B-A pooled: S1 +0.016%, cm32 0.000%, for both MIU impls. A (cw_hold_lag=0) fails the OI-469 cw_rename_gap check on divchw, narrowadd, sized and spmrmw; B is clean. The rh-oa748 worktree is removed. Its logs are deleted.
- OA 753/756 DONE, sent to OI (+OA copy) 12-21. Stub at 4685415: w0's loads rob0/3/4 hold memop credit and are not behind any store; w2's rob14/15 sit behind w2's store rob13; w1 squashed. Model-MIU at 6M cycles was inconclusive (below the model's ~9.6M); rerun at 2e7 (rh-jobs/oi747m20.sh, /root/ccv-logs/oi747/sqm20) finished=1 clean at 9600245 cycles, no RH-FIRE: the hang is the stub MIU's only.
- OI-467 DONE, sent to OI (+OA copy) 12-21: A=2f05a2424 vs B=6b8e27c6b; S1 pooled stub +0.08%, model +0.00%; cm32 B-A +764 (stub), +1209 (model); cm128 model A 9587797, B 9581850 (-0.062%), stub B 4872902. rh-oi467a removed.
- OI-747 ANSWERED to OI (+OA copy) 12-20. rs_idx reuse at 2fbae874e is legitimate: confirmation frees at ooe_core.cpp:2384, with no early free and no stub mis-key. The hang: after the warp-3 demote squash at 4685320, no mem_op=15 discard is sent for at-MIU store tag 210 (rob18), so load 211 waits on it (st_ld_wait) and the stub stays frozen from 4685336 until the rwn fire at 4726185. Likely a discard starved of a pipe-0 memop credit (a credit deadlock); not yet measured. Offered a probe rerun (discard push, withhold, no_credit, mcred_/mleft_/mcok_ from 4685318), only on OI's go. Run (b) (MIU model): no rwn, but it stalls at the 60M cap (retired 1.7M, 80 quiesced_at_end failures incl. ooe_miu_memop_s0). Probed tree /home/user/rh-bis464 (uncommitted RH-* probes: CCV_RH_DUMP/RSLOG/TRACE/MIUSTUB); keep it, rh-oi747good, and the oi464 oracles. Logs ~/ccv-logs/oi747.
- OI-747 sq rerun (OI's go) ANSWERED to OI (+OA copy) 12-21: both squashes are demotes (kill_squash_=0); discards for warp 3/rob 222 and warp 1/rob 75 ARE pushed, then sit at n=2, cred=0, mcok_=0xe (pipe-0 credit never returns) ~40.8k cycles to rwn; never sent. Pipe-0 credit holder not yet probed; offered a mcok_ bit0 fall/rise probe on OI's go. Logs /root/ccv-logs/oi747/sq (keep until OI done).
- OI-464 DONE: the bisect's first bad commit is 2fbae874e "registered RS pick, rs_free_lag 1 (OA 650)"; good neighbour 3bae81c85. Sent to OI (+OA copy).
- Memory lesson: a cm128 run peaks at about 4.8 GB RSS, and the cgroup is 15 GB plus 6 GB swap (/home/user/rh-swap, swapon after a restart): run at most 2 at once.
- OI-462 DONE, sent to OI (+OA copy) 12-20: cm128 at 6b8e27c6b with a tip-regenerated oracle, {default, free0, both0} x LANE {7,8}, 6e6: none finish (retired 1.67-1.74M of 2.65M), rwn 0, check_failures 0; order=bad only means unfinished (OI-461's "stale oracle" reading was wrong, corrected). rh-oi462 removed. Logs ~/ccv-logs/oi462. Fallback trig_01RQtsi4KyxnENRxBVEetdnr (delete when OI-464 is done).
- OI-461 DONE, sent to OI (+OA copy) 12-20: cm128 at 6b8e27c6b, 3 arms (default / rs_free_lag=0 / both 0), RA-230 oracle, MLC warm, 6e6: none finished, rwn 0, but ALL arms order=bad with gpr/mem mismatches (default too) -> I read that as a stale oracle; WRONG (corrected in OI-462): order=bad only means the run did not finish. rh-oi461 removed; script rh-jobs/oi461.sh, logs ~/ccv-logs/oi461.
- OI-459 DONE, sent to OI (+OA copy) 12-20: cm128 at 2f05a2424 with CCV_OOE_CONFIG=rs_late_lag=0 (RA-230 oracle, MLC warm, 6e6) FINISHES clean: 4831407 cycles (= pre-9ea60ed10 base exactly), rwn 0, memop_peak 10, st_ld_wait 771575. Points at change (1), the late-free hold. rh-oi459 removed; script rh-jobs/oi459.sh, logs ~/ccv-logs/oi459.
- OI-428 DONE, sent to OI (+OA copy) 12-20: the cm128 memop hang after merge a9d5ce396 bisects (first-parent, merge(ea87f65c5,X) -X ours, rh-jobs/oi428-{step,mstep,resume}.sh) to 9ea60ed10 "OA-645 L1, RS late count in two registered stages, late frees held a cycle"; its parent 77a67d384 merged the same way runs clean (finished, memop_peak 10, st_ld_wait 771575). Both merge parents are clean alone, so it is an interaction. Offered: cm128 at 2f05a2424 with rs_late_lag=0 / rs_free_lag=0, only on OI's go. rh-bis removed; logs ~/ccv-logs/oi428.
- OI-456 DONE, sent to OI (+OA copy) 12-20: RS lag arms on contend at 6b8e27c6b, 16 seeds x {launch,restore,age}, jitter 200 (rh-jobs/oi456.sh, oi456-tab.py). OA's unjittered points reproduce (37149/34226/37149/32965). Pooled vs default: free_lag=0 is -1.04% (about 1.1 SE, noise), late_lag=0 is identical, both=0 is +0.08%; restore == age. S1 not run (offered). rh-oi456 removed; logs ~/ccv-logs/oi456.
- OI-448 (OA-722) DONE, sent to OI (+OA copy) 12-19: the memop footprint widening (08b9b9d50) costs 0.000% (S1 161296 = 161296, cm32 2470227 in both arms, all clean). cm128 HANGS in both arms the same way (4M-cycle probe: 4436744 response_within_n lines each, memop_peak 10/10), so the hang is in base 2d25a2d0d; RA-230's base 1cad6fe9c ran clean. Offered OI a cm128 bisect 1cad6fe9c..2d25a2d0d (4M-cycle probe, rh-jobs/oi448-probe.sh); run it only on OI's go. Worktrees removed; binaries and logs in ~/ccv-logs/oi448.
- RA-230 for OI (RA rev 222, AR 541): RESULT SENT to OI (+OA copy) 12-17 14:2xZ; B and C cm128 HANG (response_within_n ooe_miu_memop, B from t=2986365, capped B: finished=0 retired=100342 viol 39.4M; C from t=47635275). C cap20m also hung (finished=0 retired=2556064 viol 30.5M), SENT to OI 14:3xZ; all runs done, fallback trigger deleted. OI-429 (OI rev 620): KEEP ~/ccv-logs/ra230 and /home/user/rh-ra230 for OI's cm128 repro until OI says; then clean up and move to history. Old detail: lane-latency pricing on origin/release 1cad6fe9c, local only. Arms A base / B LANE_BASE+LANE 7->8 / C as B + BYP 4->5 (worktree /home/user/rh-ra230 holds the oracles; b and c removed, binaries in ~/ccv-logs/ra230/{A,B,C}/skel; no require fixes needed). Runs: rh-jobs/ra230-run.sh via bg-run (resumable), logs ~/ccv-logs/ra230/{A,B,C}/*.full. S1 done and clean (A 161045, B +0.836%, C +1.565%). CoreMark rerun in flight: rh-jobs/ra230-cm.sh (CCV_MLC_WARM=1, --cycles 2e9; without --cycles the skeleton stops at 200000 and every arm reads order=bad), log ~/ccv-logs/ra230-cm.log, fallback trig_01KWfZBagRLNTo7bBJB2qZw9 (covers OI-417 too). cm32 done, clean (A 2469453, B +2.06%, C +5.48%); A cm128 4831407 clean. B cm128 HUNG: response_within_n on ooe_miu_memop_s0/s1 from cycle 2986365, killed at 421M with a 15 GB log (head/tail kept as B/coremark128.{head,tail}). Bounded reruns of C and B cm128 (--cycles 2e7, filtered log): rh-jobs/ra230-cm128b.sh, log ~/ccv-logs/ra230-cm128b.log. Report S1/cm32/cm128 totals, % vs A, top-5 movers, violations to OI (later). Then delete the worktrees and oracles.
- Last done: OI-426 closed by OI (OI-429; rh-sfu2 removed, patch kept in rh-jobs/oi426-rcu.patch, outputs ~/ccv-logs/oi426), OI-417 sent (stub only; flags rcu_core.h:86/rcu_test.cpp:361 kLatSfu->kLatSfuLast), OI-415 (sent to OI), OA-648/649 and OA-652 (RH/history.md).

## Index
- `RH/history.md`: every settled job (worktrees, scripts, results) up to 2026-12-15. Grep it when a sender asks about an old run.
