# TI handoff (top-level implementation)

Updated 2026-12-11. Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules; this holds TI's.

## Working rules
- Push only to `ccr-183cc441-doowtf` and
  `claude/custom-cuda-core-infra-6msg93`, only through
  `CCV_PUSH_BRANCHES=ccr-183cc441-doowtf,claude/custom-cuda-core-infra-6msg93
  tools/gate-push.sh`, then `tools/gate-wait.sh <job log>` as a background
  task (timeout 7200000; exit 3 wait again, 4 rerun with CCV_RESUME=1). Never
  tools/regen.sh and a bare tools/verify.sh to push, nor `--changed` or
  `--full` by hand (IN-18; Daniel, 2026-12-11). TI runs no sweep. No PRs, no
  force-push of a working branch, never ungated.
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
- LANDED d2c45fa65 on both branches (SCOPED PASS 31/31; TI-769 rev 759,
  noticed WI, OI, IN, MI): WI-40 part: gen-oracle CTAS x WARPS (context
  c*WARPS+k), test/kernels-rau/widebar3 (RAU model only; demotion must be on),
  --break admit-per-warp controls (evict, swap). Before it 2d1072a9c (WI-32
  kill half, TI-768).
- LANDED 05d623ec3 (SCOPED PASS; TI-770 rev 760, noticed MI, MA): MI's
  80b8cae15 merged; stream '1940 kill 0' both models clean line +
  CCV_MIU_BREAK=kill-cmpl-across-slots / kill-cmpl-late controls. Closes
  TI-768 (6). IN asked (TI-769) to map test/kernels-rau/ in gate-scope; OI
  told of V-64 6>5 on widebar3 under concurrent migration.
- IN owns the gate and flow (session_01QPk2jw3NtEVZmPabxMgFrF, tab
  a6dde2ca-33a6); SW sweeps. TI runs no sweep. Merge each new SWEEP-n source
  at the daily read.
- Disk: clear build/ of done worktrees first; scratchpad priv/ and
  ~/.cache/ccache untouched (ask Daniel). Keep ti-ecc/build/synth-cache.
- 2026-12-10: new container; old worktrees (ti-ecc, ti-rau1, ti-fh,
  ti-pf55), ~/ccv-logs and the bookmarks file were lost; bookmarks rebuilt
  from a full register read. Work now in the main checkout
  /home/user/custom-cuda-core, branch ti-sw4: SWEEP-4 (cb08321a) merged
  (conflicts in main.cpp --break list and check-kernel appended blocks: both
  kept), DI's ccr-5e4d6c70-n6402z (DI-174 keys) merged, MI-170 pins on DI's
  keys (278195b3). To gate-push once the toolchain is built.
- LANDED 9a2b3f94 (SCOPED PASS 31/31; TI-775 rev 765, noticed MI, MA, OI,
  DI, IN): SWEEP-4, MI-170 pins, TI-772 DISCARD_BOUND 45 + MI's e7819884f,
  DI-174 keys, stub MIU rope host-kill fix (kill_free_store_late,
  miu-killed-load held check).
- LANDED 7e7f3da5 (TI-777: PI-13 controls, MI-182, WA params), 5ade4d82
  (TI-780: SWEEP-5, COMB Sender, PCA model the default), 0691569a (TI-781,
  rev 771: DI-184 (b), MA-69 GAP 6, SWEEP-6 13c2c8b7, PI-15 pca_rcu_mig@pca
  COMB + creditLanding, MI-185/186 pins, IN-24 (4), DI's and RI's merges),
  6659ebfd (TI-782, rev 772: MA-72 / PF-62 params and ccv_cru_dcu_cfg /
  ccv_dcu_cru_cfg_rsp pair; DCU stub answers from a 64-entry array; CRU
  sends nothing until AR's side; DI asked to take it in DcuModel/dcu_p1),
  00efec2a (TI-784, rev 774: SWEEP-7 4d27eadc, PI-19 params as amended by
  WA re:PI-19 (MIG_MAX derive TIER1_WARPS, RESTORE_QUEUE+1 >= MIG_MAX; stub
  RAU defaults to kRauMigMax), IN-24 (3) read_slang in check-top view,
  check-top-wiring, check-skel ports, check-if smokes; check-top-pure stays
  read_verilog pending IN's answer in TI-784). Yosys 0.71 now.
- IMPL_PINS: later lines win, so miu=model lines go before the
  dcu=model,miu=model pair lines. Scans need check-kernel's RAU exports
  (CCV_RAU_DEMOTE=off RULE=evict CONCURRENT=0 MIG_MAX=64).
- Pending, in order:
  1. DI-195: once DI's 4d6254188 (MA-70 hook) is on ccr-5e4d6c70-n6402z,
     merge; --break dcu-pf-late-keeps-count in sim/skel/main.cpp; control
     gather CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_PF=1, caught on
     '^CHECK dcu: bank [0-9]* counts [0-9]* prefetches in flight, [0-9]*
     live \(MA-70\)' (DI: gather 3096; clean prints none).
  1b. AR-512 / TI-783: once DI's DcuModel and dcu_p1 take
     ccv_cru_dcu_cfg, the CRU stub writes the CCV_DCU_PF_* env settings
     (PF_CTRL, SHAPE, LIMITS, THROTTLE; MA's map in the DCU tab) one at a
     time after reset, nothing when none set; add a write-then-read control.
     DI-196: DI's e82e04d9e (with 4d6254188, next DI gate) takes it in
     DcuModel: 0x00 PF_CTRL, 0x01 PF_SHAPE, 0x02 PF_LIMITS, 0x03 PF_THROTTLE
     (read back as held), 0x10-0x15 counters; dcu_p1 is MA's and must also
     take it before CRU sends.
  2. IN-24 (3): only check-top-pure left; await IN's answer to TI-784.
  3. pca-interleave control (stream TB_LATENCY=1000 RAU model, grep
     'CHECK rcu: restore of warp .*before its predicate row') once PI's
     push carries it; WI's PCA_LAG control once b5a971992 lands (atomkill
     RAU model TB_LATENCY=1000 DEMOTE=mlc: LAG=3 fails 'the bound is 2',
     LAG=2 clean); answer PI-1, 4, 8, 10, 12 (PI-5 done).

## In flight / next (in this order)
1. Task 118: stub RAU multi-warp CTA admission
   (WA-2) with a contesting kernel (CCV_RAU_SLOT_ORDER line); WA-26 (4)
   multi-CTA check keys; WI-32's launch half and WA-26 (6) runs. Likely the pin bump to
   27d18c6 (CP-90), ccv-grid.py/grids.json, gen-oracle -barriers/-shared-bytes.
2. Task 66 (at:11 lines, rau-pc-from-drained, pc-kept-lost); 139 (DI's
   store-answer-before-merge line); 123 (RI-85 (16)); 68; 73.
   CP-90 (pin 27d18c6) and CP-91 (grid tag, 125a7d5; CP-92 a12cf22 has
   O-95) ask TI for the pin bump: do it with task 118's barrier counts.
3. Small: 142, 48, 46, 72. Blocked: 152, 153, 43, 55,
   101, 111, 112, 114, 120, 124. 13 low; 19 deferred.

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
