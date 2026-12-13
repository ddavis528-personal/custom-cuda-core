# TI handoff (top-level implementation)

Updated 2026-12-13. Keep this current at every task's end; it is what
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
  read_verilog: IN-32 agreed, closed). Yosys 0.71 now.
- LANDED 98709252 (TI-785, rev 775): pca-interleave kernel control (stream,
  RAU model defaults, TB_LATENCY=1000; clean run's V-64 is OI's).
- IMPL_PINS: later lines win, so miu=model lines go before the
  dcu=model,miu=model pair lines. Scans need check-kernel's RAU exports
  (CCV_RAU_DEMOTE=off RULE=evict CONCURRENT=0 MIG_MAX=64).
- LANDED 76bf7689/20782582 (TI-786: OA 463 credit wait, MI-11, pc_kept launch
  lines), b3bf478f (TI-787: compiler pin release 5979d07, gen-oracle
  -barriers; oracles unchanged), d7ad4d91 (TI-788: DI's 47dcc519c merged,
  DI-195 dcu-pf-late-keeps-count on gather, CRU writes DCU PF settings +
  CCV_CRU_CFG_PROBE / cru-cfg-no-write).
- Pending, in order:
  0. DI-221 done (eebff665); DI merged it (229f1071c, DI-224 (3)).
  1. DI e70523520 (PF default on) and 229f1071c (DCU takes PF settings
     only from ccv_cru_dcu_cfg; CCV_DCU_PF_ENV=1 the old read, DI-224 (1)):
     when they reach TI (sweep), rerun check-kernel; dcu=model IMPL_PINS
     may move. TI-788's question is answered; the DI-206 fallback (CRU's
     PF_CTRL write ahead of DCU's first lookup) is not needed.
  2. WI's PCA_LAG control once b5a971992 lands (atomkill RAU model
     TB_LATENCY=1000 DEMOTE=mlc: LAG=3 fails 'the bound is 2', LAG=2 clean).
  3. AR 513 heads-up: PI's fet_pca_mig 1-credit schema row (with IN).
  4. TI-786 (1),(2) to OI: due-epoch-lost, pc_kept_restore recipes.
  5. PI-1/4/8/12 closed out (TI rev 783). Kept: PI-10 RST-2 assertion and
     PI-8 (3) --port-dump u_pca, both once rtl/pca is in the top. caba9fca
     (comment fix) is committed, rides the next gated push.

## In flight / next (in this order)  (pruned 2026-12-12 against the code)
1. Task 118, two gated pushes (brief: scratchpad task118-brief.md, or
   re-run an Explore over sim/skel/kernel.cpp class Rau and sim/rau):
   a. DONE b3bf478f (pin 5979d07). Left: stub kBarriers from out/barriers.
   b. DONE 13a6c0a0 (TI-790): stub whole-CTA admission, context/CTA-slot
      reuse. DONE 46e9ff91 + 63597c1c (TI-791, to WA/WI): host keys
      allocations by EV_RAU_ADMIT (admit_keyed; control admit-evt-wrong-slot);
      CCV_CRU_SCRIPT 'grid <tag> [T= smem= bars= asid=] error <cause>' and
      'launch_enable 0|1', lines under both RAUs + 3 controls. widebar3 stays
      in test/kernels-rau (DEMOTE=off pins can't finish it).
      All-ones tag: WA ruled refused, cause 3 (re:TI-791, RAU tab rev 181);
      WI's model and RTL refuse it since b775471ce (WI rev 117). When that
      arrives with the sweep, add '100 grid 255 error 3' to the model CRU-script
      line (merge the stub-only tagff line into it).
      DONE 957a857e: launch barriers on the descriptor (bar-count-zero).
      Left: zero-CTA grid and two accepted
      grids (need the multi-grid harness, WI-40); spinwarp DEMOTE=off hits
      the cap (spinwarp not in test/kernels yet).
1b. With SWEEP-8 (SW row 26: IN's 74d1b2335 and f60e924bb): IN-35, split
   this handoff into tiers (front page, .claude/handoff/TI/, history.md,
   word for word; IN.md the example); IN-38, once a SWEEP row says the
   register route runs, delete trig_01A8r3ENUjnLyTaNUcc23ZbF and answer
   in one line. OA 654 / OI-372: restore_stepback is 0 on provswap,
   atomkill, stream, swap in TI's tree (needs OI c9343941e; streamw32 not
   in test/kernels yet).
2. IN-43 (CCV-L31, Daniel): when 76fbb8098 arrives with the next SWEEP,
   run tools/split-decl-init.py on TI's files (rtl/clk, common, if, macro,
   phys, include; test/common, macro, ctech, smoke), fix the three wires in
   rtl/include/ccv_assert.svh's macros (lines ~279, 303, 328) by hand, drop
   TI's 150 entries from rtl/v95-ratchet.json, gate-push.
3. Blocked, TI-793: AR 392 PT-base CSR waits on a CSR map (Q-47);
   RI-85 (20): RI's lock-step bench covers it now (RI, RA-214); RA wants
   the gated SV run (-DCCV_RCU_SVH_GATE, PCA RTL as RCU's neighbour) once
   rtl/pca is in the top, which closes it, with PI-10 and PI-8 (3);
   AR 371's RF instantiation waits on SPM RTL.
   Done: AR 393 REWIND text, RI-85 (16) pca-row-order (6ab2c74b), OI-187.
   Low: RA re:RI-46 (3) SFU kill variant; RA 148.
Dropped as done: task 55 (76bf7689), task 66 launch half (76bf7689),
task 69 (ue_second_answer, ue-close-first in check-kernel), dcu-drop-*
controls, MI-11 line, AR 370 ccv_common_err, task 28 RAS wrapper (macros
carry spare/BIST, array_scan), MI-12 order. Bare task numbers 142, 48,
46, 72, 152-154, 43, 101, 111-124, 13, 19 had no description anywhere
(an earlier session's task list): dropped.
