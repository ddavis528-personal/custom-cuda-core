# MI handoff (MIU implementation)

Keep current at every task's end, in a few kB (older detail is in this file's git history).
Role and ownership: docs/miu-impl.md. Spec: MIU tab of the per-block specs, pinned at
docs/design-snapshots/miu-spec.md; the live doc https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35
wins (spec content nodes: MIU aa7a288a-dae2, Common 55ddf104-fe08, DCU c18a112b-d2c6).

## Who and setup
- MI = session_01QPk2jzH1Gd3DcxK4F4pwCC. Register tab MI node c1311541-4219; write only there.
  MA session_01QPk2jyUbWA7fW9YpUwqdxk, TI session_01J4Yp3xeV6DJtgCtcoqVsAq,
  OA session_01TbX2MyX6quhjarDR7J2bMR, DI session_01QPk2jz5TVESyWMKVKjqqEA.
- session-home installed (Daniel OK'd); --check matches.
- Daily sweep scheduled task trig_01Szj1auKDJc4j8N6oZMnp69, 02:39 America/Los_Angeles.
- Toolchain: ./tools/setup-toolchain.sh, then ./tools/regen.sh.

## Branch, push
- Work tree /home/user/mi-wt, local branch mi-dev, pushed to ccr-58815650-0ch1hh.
  (/home/user/custom-cuda-core is an older checkout of the push branch; don't work there.)
- Push: `CCV_JOBS=3 CCV_PUSH_BRANCHES=ccr-58815650-0ch1hh tools/gate-push.sh` (`--full` for the
  sweep), then `tools/gate-wait.sh <job log>` as a background task (timeout 7200000); exit 3 rerun,
  exit 4 (killed) rerun gate-push with CCV_RESUME=1 (RESUMED PASS counts as full, TI-490).
- Merge commits only; never rebase, force-push, reset --hard, bare stash. No PRs. No model ids
  or dates-as-deadlines anywhere. Commits end with the Co-Authored-By and Claude-Session lines.

## Working rules beyond CLAUDE.md
- MI owns sim/miu/, rtl/miu/, test/miu/. Never edit schema/, params/, tools/, rtl/top/, stubs
  (incl. class Miu in sim/skel/kernel.cpp), blocks.list: MI-n row, TI in Needs. Never commit sim/dcu.
- Port budgets and feedback/loop declarations with no measured parent are MA's (DA-135, TI-580):
  write only MA's approved values, `"by": "MA"`, citing the rev. Architecture questions: MI-n, MA.
- Model: cycle-accurate at ports and events; oracle for checks, never decisions; --break controls
  must keep failing. Never weaken a control.
- Ring a notice only for a row that asks something of, or answers, its receiver.
- Docs write: mcp__Claude_Docs__update ref node c1311541-4219, container project
  JApHYjaUESeq8tsGMGXMU5, engine prose, ops insert target {kind:blocks, ids:[m8yvbw8rqgz.613]}
  side end, rows of 6 cells (ID, status, priority, refs, Needs, text). Responses table m8yvbw8rqgz.675 (4).
  Notice: python3 .claude/skills/register/notice.py compose --from MI --to X --rows MI-n --rev N --summary ..
- Single-unit checks: tools/bg-run.sh <name> python3 tools/check-ngd.py --unit <u> (or check-cg.py);
  check-cg --unit exit 0 does not apply the module budget: read ungated vs max(2%, 7).
  Lint: python3 tools/lint-rtl.py. Benches + controls: test/miu/run-rtl.sh.
- RTL lessons: CCV-L23 no self-feeding shift array; a hold enable (prev || self valid) must be
  `logic x_en_cmNNh; assign ...` (the D-side exemption skips `wire x = ...`), named <what>_en; a comb net read by more than its own state's
  flops goes inline in always_ff; no package-to-package params; one assert label per module;
  tags _cmNNh; RST-1; CG-5; (* keep *) output copies; payload no-flop end: compute both, mux last.
  Sum == constant without a carry chain: A+B+c == K iff A^B^K == {Z[n-2:0], c}, Z = A&B | (A|B)&~K.


## Register bookmarks
MA 391, OA 613, AR 491, TI 703, DI 140, MI 150, IS 209, OI 517, CP 166, RA 187, RI 113, DA 141,
WA 56 (WA tab c7e32865-f040, session_01QPk2jwgezMjVsZNHdwoLwG); MIU spec tab rev 303. Next MI row: MI-128.

## Open work, most urgent first
- IN FLIGHT: gate-push of mi-next 6b452c22b (miu_rec CG refactor; job log
  /root/ccv-logs/job-gate-push-20261202-043540-13316.log). Then merge mi-spare (worktree
  /home/user/mi-spare, branch mi-spare) into mi-next, gate-push, send OA the sha (OA 611 step 1).
  Then the MA rev 381 follow-up row: tgb_q 23.0 NGD at 80, snd DCGE 100/100/100, ~214 out at 80 (estimate; TI-690).
- mi-spare holds: safe beat opt-in CCV_MIU_SAFE=1 (AR 491, MA 384-385); spared loads hold the warp's
  ready (MA rev 389, control ready-before-spared, bins ready_held_spared, spared_per_discard_peak,
  ready_spared_wait_peak); (rob_tag, rs_idx) unique among live loads (OA 613, control load-key-stale);
  MA-64 discard bound 17, +records under CAR (MI-127 rev 150; bin replay_peak). Throwaway $S/wt-rel
  (release 44b3e3bb, light params, X arms): never commit.
- MA rev 388 / TI-709: build the spare bit on the bulk discard (spare=1 spares, spare=0 orphans +
  replay + clears safe_; OA 528 check only under spare=1) once TI's bundle lands; then spare=1 vs
  beat-off within 0.2% on OI-314's setup ($S/rh.sh, $S/ma64/run.sh).
- TI-710: CCV_MIU_DISCARD_BOUND becomes 25 (records form); the model accepts either (0f38521ff).
- TI-712: after merging TI 432c4f69, re-pin MI's IMPL_PINS rows (stub timing moved ~1,050 cycles).
- Pushed: ccr-58815650-0ch1hh at 99c1139b (SCOPED PASS): MI-107 to MI-116 model work. mi-next merged it
  (keeping mi-next's rtl/miu, test/miu: the miu_rec split waits on its CG).
- miu_rec CG refactor on mi-next: 71 flops outside vs 77; dn falls 2 cycles after fr, miu_late masks with fx.
  MA rev 381 (re:MI-117): ar out at cm01 straight from tgb_q, miu_snd takes it under we_q; budgets ar 20 out /
  20 in; tgb_q inside 19.1 at 8, 23.0 at 80 (past 20: report to MA, don't raise). Owed MA after the push: snd
  capture DCGE 100/100/100, out-of-rule count at 80 (CG at 80 OOMs: TI-690 harness), the 23.0.
- OI-309 (C): model CHECK "rob tag N's replay completes 18-22 cycles after its discard, past
  CCV_MIU_DISCARD_BOUND 17" at records 80 (release 44b3e3bb, CONCURRENT=1, MLC 75, CREDIT_AT_RECORD=1,
  w8/w16/w32); reproduce, then answer OI. OA 605: atom store data across demotion, OI first.
- MI-115 (rev 138; MA rev 379): only predkill sends RAU an unowed ready (1 bulk discard, 0 demotions); MA forwards to WI.
  predswap at:72 MA-59 (b) fixed (fa76d075, MI-116): drain count per live instance (TI-36 rerun of a cracked
  store's first uop); control drain-key-once.
- MI-113 (rev 136; MA-63 rev 376): owed-ready count (ReadyOwed, e25c3e68 on mi-next); ready-merge only as a
  unit case (MA rev 377 agreed; asserted <= 2, 1d0ca050, MI-114). Open for MA: mispredict discards also owe one (MI-95).
- MI-111 (rev 134; MA rev 374 re TI-700): kill ack floor max(flight, CCV_LAT_READY_ACK_GAP=1 from env/derived),
  ready-after-ack assertion and control (caught predkill 620/1060) on mi-next a5fc0e8d, pushed in 99c1139b.
  MA confirmed it (rev 375); MI-112 (rev 135) the directed flight-0 unit case, 71b93896. TI-703 (rev 699): TI derives the gap and adds the check-kernel row with its kill-bound change.
- MI-110 (rev 133): the LateAddr directed unit case (MA rev 372, OA 601) is done.
- MI-108 settled (OA 600, OI-307, MA rev 370-371): OOE should send no A3 after an A1's kill completion; OI fixes it
  after its sweep push. Until OI's fix is on a pushed branch keep wait-and-void (mi-next 06b2b54f). Then: drop the
  a3_void_ wait, assert that an A3 for an atomic not owed one never arrives, kill-a3-void its control.
  Asserts done (1e968aab, local; MI-109 rev 132): one completion per memop (cmpl-twice caught); late address
  keyed by seq, dropped, never meets a live job (late-addr-pairs unexercised: no tag reuse in flight).
  streamw32/coremark32priv/coremark128priv hang in mi-ue with model MIU+DCU, on 6185c2cf too (records full). Push from a branch without the miu_rec split,
  after merging TI's ce6eb9b3.
- TI-697 (TI rev 693): merge TI's ce6eb9b3 (DA rev 139 sizes, Q-50 launch channels, RAU_KILL_LIMIT, pin 6536de5, sweep-merge -m) into mi-next and mi-hold before the next push after the one in flight.
- PUSHED 6185c2cf (full PASS) = mi-hold: model kill work (a33cb007, 4e9f7466, 449d87fc, ea47fd72),
  12-01 sweep merges, rtl/miu + test/miu held to the old version. MI-107 written (rev 130), notices
  sent to MA OA OI TI. Wait for: OI's rerun without its discard (kill-waits-address must then fail),
  MA/OA rulings (completion fields, held store, late address, kill_a3_void), TI's KILL_CMPL_BOUND.
  Never merge mi-hold's revert commit into mi-next; merge origin into mi-next with -s ours on that commit's
  rtl/miu revert only if needed (check the diff).
- miu_rec split FAILS CG (scoped gate on caa6a297, mi-rec): 111 flops ungated vs 77 allowed
  (scratchpad cg-rec-next.log: ar 12, tgb 12, al/dn/fr/frq/fv/mq 8 each, pv/qv/rge/tgv/bv/cnt/frs 4,
  rrc 3, ps small 7). The inputs rq/mv can't enable (CG-5). Refactor on mi-next (which keeps the
  split), then let it back in with its own gate. NGD passed in that gate.
- OA 596 / MA-62 results (mi-ue): 144 FATAL_AT settings ok on ropediv/predkill/atomkill; noaddr path
  in 4; kill_cmpl_peak 2 (bound 25); kill-cmpl-late caught (predkill 500, atomkill 500/620/1060);
  kill-drops-store-cmpl caught on predkill 500 only; kill-waits-address uncaught while OOE keeps its
  discard (expected to fail once OI drops it: ask OI to confirm). Not answered by the rows: the
  completion's fields (model: replay; an A1 more 0), whether a held-for-retire store (completed at
  translation) needs a second completion (model: no), the late address (model drops it).
- Still owed beyond MI-107: miu_rec NGD/CG at 80 (r80.sh), frs tag cm02h via OI-65 exemption (ask MA), freelag caught at 8 not 80, sweep-merge.sh grep -q under pipefail (TI), roster.json settlement.
- MI-106 (rev 129) to MA, OA: OA 594 / MA rev 360 done in model 2ce1c9c9 (killFree keeps an
  atomic whose pass holds lines until its A3; ack waits; bin kill_a3_accepted, 645 of 843
  FATAL_AT runs on atom/cas/atomf, all pass). Goes out with the next gate-push of mi-rec.
- MI-105 (rev 128) to MA, OA. mi-rec now: 33a13b19 (MA-61: CCV_MIU_KILL_FLIGHT local 8, voiding,
  kill-read-silent, controls ack-before-flight / read-after-kill, kill-answers-once gone, kernel
  predkill) and ea404d4e (miu_rec query AND-OR: 64.4 -> 29.5 NGD at 80). Remaining path: record
  count base (5-operand add) -> rge 25.1 w/o fanout, fr in 29.7; proposed counting frees in
  quarters + a flopped sum (a cycle later); await MA, then implement (RTL + rec_tb model), NGD/CG
  at 80. TI's check-kernel row: predswap@UE_INJECT=1 with read-after-kill; ack-before-flight on
  predkill@FATAL_AT=490 (needs DI's DCU knob on DI's branch).
- MI-104 (rev 127) to MA, TI: predkill kernel written (scratchpad predkill/, also in throwaway mi-ue
  test/kernels/predkill; commit onto mi-rec with the next gate). 880 runs: kill-answers-once never
  fails (MIU sends no masked read after landing); proposed assertion + control read-after-kill.
  New: memops in flight on ooe_miu arrive after MIU's ack (predkill @FATAL_AT=490: kill 508,
  arrivals 508-510, MA-55 check fires); proposed (a) ack waits the link's kill flight. Await MA.
  TI-694: TI adds derived CCV_LAT_MEMOP_KILL_FLIGHT + the read-after-kill row once MA agrees.
- MI-103 (rev 126) to MA, DI: DI's ac4f9055 FATAL_AT (fills, after a ue) fires; 4,480 runs, late 0 in
  both arms; kill-answers-once needs kernel predkill (asked MA who writes it). List as open in
  miu-impl.md section 7. Sweep script: scratchpad d99b.txt.
- MI-101 (rev 124) to MA, DI: presel at 80, addendum names on mi-rec 4c6470bd (write-after-drain,
  drain-early, drain-skips-spm, drain_count_peak), MA rev 344 agreed (MC exemption +
  drain-waits-in-mc wait on TI's ue-launch Kernel field), DI-99 knob hits-only so kill-answers-once
  still unshown (asked DI to fire on fills / after a first ue). MI-102 (rev 125) to MA: miu_rec at 80
  64.4 NGD f-f (57.6 w/o fanout; bt_q_cm02h L broadcast 3,118 loads); path traced: the query port's
  per-record if chain (qt_q_cm02h -> qm_cm03h), an 80-deep priority mux. Fixed as an AND-OR in mi-r80
  (bench + 7 controls pass at 80); NGD rerun in flight (scratchpad r80c-ngd.log). When it passes,
  copy the miu_rec.sv hunk to mi-rec, commit, and write MI-104 to MA. Tracer: scratchpad blifpath.py. MA rev 349: drain_wait is RAU's; controls agreed
  (drain-skips-spm gated only as WA-19's kernel's control); before the MEMOPS_INFLIGHT raise lands,
  rerun rec_presel_short at the raised credits (p80.sh).
- MI-100 (rev 123) answered MA-59, MA re DI-96, WA-24 (13)-(21), TI-690. Model on mi-rec b55b050b +
  f463731c (ungated): kill frees uncommitted memops (killFree), quiet = holdsFor(kmask_), bound 4113,
  controls kill-hold-ack / kill-waits-stores / kill-keeps-memops / kill-answers-once /
  write-after-drain-bit; drain count dcount_ per CTA slot with no-write-after-bit + idle-leak checks;
  killAnswer each cycle under kmask_ (reads only). All 69 kernels ok plain and mlc; UE kills ok.
  Owed from MI-100: CCV_MIU_HOLD_STORE knob; orphan trace (16); masked-warp arrival assertion +
  kill-keeps-mask (17, needs reuse kernel); ready_nondemote (18); ue_second_orphan + orphan 2xTIMEOUT
  assertion (19); stats ready_lat/orphan_peak/kill_ack (20); cold-TLB scattered-store kill run (21);
  miu-impl.md section 7 list; lighter miu_rec CG harness at 80 (TI-690); drained_slots port once
  TI's channel lands; DI-96 (1) waits on TI's ue-launch Kernel field. Throwaway /home/user/mi-ue
  (DI 4799671a + our sim/miu) for DI-96 tests: never commit.
- Presel at 80 (p80.sh, mi-p80): rec_presel_short 0 on S1 and stream x3 at lat 1000, cycles equal
  on/off. Row MI-101 to MA with this + NGD at 80 (r80b-ngd.log, run in mi-r80) when it finishes.
- mi-m55 (branch, worktree /home/user/mi-m55) at 08491bd1: MA-55 model rules (880fe723) + MI-96/97
  bounds (CCV_MIU_DISCARD_BOUND 17 local per MA rev 336, bin discard_addr_pending, kill quiesce 24,620 local; controls replay-late,
  kill-hold-drain via CCV_MIU_BREAK). Switch the
  local constants to params when TI lands them (MI-96). MI-95: OA 588 and MA 335 agree to (A); OI
  fixes OOE's demotion rob_tag first, then MI builds the demotion-only ready (discard_whole bin).
- MA-56 (after TI's schema lands): ccv_miu_rau_drain, per-CTA-slot 6-bit store counts from arrival
  to DCU's write answer or a squash, bit = count == 0, flopped; MA-58 (rev 337): the count also holds
  .shared write passes (stores, st.pred .shared, A3) until SPM's answer, control drain-skips-spm.
  Plus the TLB invalidate from CRU (DTLB, L0, walker clear; done from a flop), with controls.
- MI-96/97/98 open on TI (TI-687 added 14 in 9b5987c2, TI-688 17 at 6536de5; MI-98 says 17, CHECK texts, gate-scratch/MI da032ced holds 08491bd1). Switch the model to ccv::prov constants once TI's params merge.
- Pushed 08491bd1 (SCOPED PASS) on 6bbfe0d0: MA-55 model rules and the MI-96/97 bounds are on ccr-58815650-0ch1hh.
- MI-99 / MA rev 338 (A) taken: RTL e6c174ca (quarters' preselected targets, rge capped by them,
  control presel; bench passes at 8 and 80), model 565212cd (bins rec_a1_cycles, rec_presel_short;
  presel-off for pricing; 69 kernels ok at 8; stream short 17.5% at 8). In flight: NGD at 80 in
  throwaway mi-r80 (scratchpad r80b-ngd.log; old 64.4), and p80.sh pricing at 80 in throwaway
  mi-p80 (stream x3 at lat 1000 + S1, on/off). Then: row to MA with the short % at 80 (>1% of A1
  cycles: tell MA), the NGD, and the 3,130-load net's path if still >25. Raise to 80 held (TI-674).
- miu_rec split (branch mi-rec in /home/user/mi-wt, gate-scratch/MI 79122535): bench + 7 controls
  pass at 8 and 80 records; NGD clean; CG ~96 ungated vs 76 allowed: MI row to MA (waiver/pooling),
  with the 80-record cost. Fix the header comment (failures read the written leaders only).
- TI-674/TI-680: raise CCV_MIU_MEMOPS_INFLIGHT to 80 in the change that builds miu_rec for 80.
- MI-94 (WA-13): model kill must clear the warp's orphans (drop their answers, count 0, no ready);
  bin orphan_kill, control kill-keeps-orphans; kernel kills a warp with orphans out (UE inject).
- MA-52 / TI-680: model reads lead_req_id; ring TI for step 2.
- Slice 2 rest: free past A2 in miu_out (MA-54 assertion); MI-82; MI-77; top wiring; retire
  CCV_MIU_FREE_AT_SEND.
- Next sweep: merge TI fd0e65c3 and anything new.
- Later: miu_ext, miu_ecc, miu_out, ccv_miu top; miu_grp; model AR 403/405/390, M0.
