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

## Runs in flight, as of 2026-12-19 (superseded)
- FA-8 (Daniel's priority via PI-36), ti-mig = /home/user/ti-mig, scratch
  gate-scratch/TI-mig 8807cc8db. Holds: 37b60bcf7 cr_src pay_o NGD 0 (WI-94;
  its json and message cite TI-919 by mistake: fix to the WI row at landing,
  write that row), FA-8 params/schema/migbeats.h/stubs/adapters in
  fet_block.cpp (FI's terms) and pca_block.cpp (PI's consent), control
  --break mig-beat-order, FA-37 CCV_FET_PRED_BTFN, FI's 8dcade8c3+2eb6bddca
  merged, FI-25 atEnd hook (8807cc8db, TI-922, control --break at-end).
  All checks green but check-sv-hosted's PCA RTL section (8 demotion
  kernels: pca_eng.sv still single-beat). FI ran term (4) clean (FI rev 61).
  WAITS ON PI's pca_eng.sv beat port on a scratch branch: merge, rerun
  check-sv-hosted, then one gate-push of all of it; rows TI-917..922.
- ti-syu (SYU batch, gate-scratch/TI-syubar) parked: waits on OI landing the
  ooe_rename one-hot decl (OA re-sign, OI-446); then regen rcu_dec_pkg.sv
  (build/rcu-rtl/gen_dec, as 31abfd07e) and re-gate (TI-918).
- LANDED 98b99aee3 (TI-911; rung FA EI MI IN DI): FA-32 ccv_op_dec (TI-905's
  role-ordered type, D13 (3) rev 66) + EI-20 info facts + ccv_op_slots +
  --complete (off; FA-34); the makeMiu flip (MIU model default, DA via MA-75;
  told Daniel it rests on MA's relay): check-kernel pca-kill-keeps-late miu
  pin 12->2, refill-no-exec under the stub, gate-scope sim/miu -> rcu_ls.
  Before it d15d7d4d5 (TI-907, MI-221 wrong-path imm sign).
- LANDED 63c12cc39 (TI-913 at rev 900; rung FA EI FI IN): ti-bal, EI-22,
  FA-35 (1)-(3), IN-119; told IN of check-cg's OOM in the miu_* units.
- ti-dec (scratch 4d9b9663a): SWEEP 782156840 merge (a1b6ccbe0; check-kernel
  conflict took the SWEEP's AR 436 block, untested under MIU model), FA-36 at FA rev 118 (84a34f0cf: SETS 128 = 64 KiB on Daniel's
  ruling via FA, no-alias require, LINE_ACCESSES derived = 1; fet_core.h's
  32 is FI's to change). Merged 63c12cc39 (0224100fc); now: build, run
  check-kernel + sv-hosted, gate-push ti-dec, answer FA-36, ring FA.
- LANDED 48463ec75 (TI-916 at rev 903, corrects TI-914; rung WI): cr_src THR_OUT (default 0; thr_q 0.0 NGD at 1; unit cr_src_throut). kv_ca01h 24.8 on this tip: only 0.2 margin until WI lands WI-82. 7980b1d23 LANDED earlier (TI-915, FA-36).
- Next pushes, in order (TI-912, SI-8): after ti-bal and ti-dec, the SYU
  rows (BAR_INIT + wait-phase rows, MONITOR flip; TI-862 (9), TI-872) once OI
  decodes sched_attr bit 21 (DONE: OI-442, 4570baf19; spec in TI/syu-batch.md); then the pin
  to 7596190+ (CP-115, SA; AR-534 rides it). Then ti-ops (SFU batch; OI-431, waits RI's half), ti-rs (PI-32),
  gate-scratch/TI-wait 541f1f227 (code_bounds; waits WI rau_block, MI
  miu_block), pin 7596190+ (SA, CP-115) then AR-534 CCV_W_CODE_IMAGE isa.
- FA-34: rows for the 285 unclaimed records (kernel-reachable first), then
  gen-ops --complete default, before DEC/FET RTL sign-off.
- Queued (low): MI-228, MIU stub wedges on unbounded coremark128 with the DCU
  stub at cycle 306,508 (memop response_within_n every cycle, retired 101631;
  a memop credit never returned); triage with CCV_MIU_IMPL=stub
  CCV_DCU_IMPL=stub ccv-skel --cycles 310000, answer MI-228.
- Queued: TI-885 DEC stub fetch_fault crack + CRU/FET invalidate handle;
  TI-884 controls once OI reads final_exit on waits; TI-881 FET merges.
- Register: TI tab's last row is TI-916 at rev 903 (re:WI-91, THR_OUT landed, TI-914 corrected; rung WI). TI-915 rev 902 (FA-36). EI re:TI-913 (EI rev 54) needs nothing. SW route (TI-910) answered.

- FA-34 sizing (on 5cd82da25, pin b79c766): gen-ops --complete finds 283
  unclaimed records. 33 of them appear as mnemonics in the pin's 99 .s files
  (release/kernels + test), so they come first: FADD, FADD_F1, FADD_P, FMUL,
  FMUL_F1, FFMA_ACC_F1, SETP_EQ_F1_NP, SETP_EQ_F_NP, SETP_NE_F1, MIN_S, SHL,
  CVT_D0_S0_R0; SFU SIN/COS/EX2/LG2/RCP/SQRT_F32 (ride TI-845's SFU batch);
  C_BALLOT, C_VOTE_ALL, C_VOTE_ANY, C_CALL, C_FADD_F1, C_FMUL_F1,
  C_LD_SHARED, C_ST_SHARED, C_MAX_SI, C_MIN_SI, C_MOVI, C_SUBI;
  SZ_SHARED_LD_S16, SZ_SHARED_LD_U8, SZ_SHARED_ST_16. None is in a
  test/kernels kernel (they all run). Each row's cls (OOE class) and FET/DEC
  fields need OA/RA/FA input for the FP and vote ops; raise a TI row
  proposing the 33 with cls per op before writing them.
