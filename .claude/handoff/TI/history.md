# TI history (append only; moved word for word from TI.md, 2026-12-15)

Dropped 2026-12-15 (IN-38: SW's register route runs since SWEEP-8; the
daily task trig_01A8r3ENUjnLyTaNUcc23ZbF is disabled):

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

## State (settled)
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
- LANDED 76bf7689/20782582 (TI-786: OA 463 credit wait, MI-11, pc_kept launch
  lines), b3bf478f (TI-787: compiler pin release 5979d07, gen-oracle
  -barriers; oracles unchanged), d7ad4d91 (TI-788: DI's 47dcc519c merged,
  DI-195 dcu-pf-late-keeps-count on gather, CRU writes DCU PF settings +
  CCV_CRU_CFG_PROBE / cru-cfg-no-write).

Dropped as done: task 55 (76bf7689), task 66 launch half (76bf7689),
task 69 (ue_second_answer, ue-close-first in check-kernel), dcu-drop-*
controls, MI-11 line, AR 370 ccv_common_err, task 28 RAS wrapper (macros
carry spare/BIST, array_scan), MI-12 order. Bare task numbers 142, 48,
46, 72, 152-154, 43, 101, 111-124, 13, 19 had no description anywhere
(an earlier session's task list): dropped.
