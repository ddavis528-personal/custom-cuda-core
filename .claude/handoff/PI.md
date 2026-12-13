# PI handoff (PCA implementation)

Session session_01QPk2jwn2SMZaq2ZEqkeg8m. Branch `ccr-d7928e6a-vw8cq0` in
both repos (the compiler checkout's branch is an old CP commit, cc69326; PI
owns nothing there). Brief: docs/pca-impl.md (WA); spec: PCA tab of the
per-block specs (live rev 83; snapshot docs/design-snapshots/pca-spec.md).
Started by Daniel 2026-12-02. Session home installed (Daniel approved).
Daily sweep task trig_01MmZit7vdodk53aSzPFTW9G, 02:55 PT.

## Working rules beyond CLAUDE.md
- Base: main at bf2a7776 (ce6eb9b3, ti-rau1, is in it), merged with WA's
  56253097 (PI tab, roster line, pca-impl.md at tab rev 83). Merge others
  with `tools/sweep-merge.sh`; on "unsettled", a hand merge of only the
  named files, with git merge --no-commit under a timeout.
- Push only via `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0
  tools/gate-push.sh` (SCOPED: it fetches CI's synth-cache, so cg/ngd
  resynthesise only touched units), then `tools/gate-wait.sh` as a
  background task. Never ungated, never regen + bare verify.sh, and NEVER
  --full, after a SWEEP-n merge too (IN-18, Daniel 12-11): --full clears
  the cache, ~6.5 h (cg and ngd now run apart) vs ~2 h scoped. Only SW's
  sweep and releases take the full gate. The daily task's prompt says so.
- 4 cores / 15 GB: gate with `CCV_JOBS=2` (4 jobs OOMed check-cg for WA).
  Toolchain installed in this container (Verilator 5.052, 2026-12-02).
- Own only sim/pca/, test/pca/, rtl/pca/ (once WA's Phase 2 lands), the PI
  tab, and `<module>.ngd.json` files (numbers are WA's). Schema, params,
  stubs, generators, kernel.cpp make*, blocks.list, events.json,
  check-kernel/check-skel/check-sv-hosted = rows to TI. Gate, verify.sh
  sections, gate-scope, lint, formal flow (pca_formal, SECDED proof), sweep,
  CI, notice.py, hooks/agents = rows to IN (TI-764, Daniel's split; IN tab,
  .claude/handoff/IN.md). Architecture, budgets, partition, exit criteria =
  rows to WA.
- Model follows the PCA tab, not the stub (WA-23 (a)): keep a killed warp's
  places for RAU, ack only once every credit is home. Decisions from own
  receivers and registered state only; oracle for checks only.
- Refusals become RTL assertions in a bind file too (WA re WI-24 (2), tab
  rev 83). Row credit on ccv_rcu_pca_mig leaves PCA from a flop at 0 NGD
  (AR 487; never FLOPPED 1 PULSE 0).
- Read register rows via `register-reader`; red gates via `gate-triage`.
- Read the ISA from the pinned snapshot (tools/compiler.lock 6536de5 = v1.8
  era); v1.9 (O-88..O-94, IS-28) is on IS's compiler branch 8d23f02.

- Sweep integrator ACTIVE since SWEEP-1 (TI-714; docs/sweep-integrator.md):
  SW merges every branch; PI never merges other agents' branches. After each
  SWEEP-n (SW tab), merge the source commit it names (never release) with
  sweep-merge, gate, push. gate-push refuses a branch lacking both of the
  last 2 releases' sources. A conflict SWEEP-n names in our files: merge the
  source, settle, gate, push. Daily task (trig_01MmZit7vdodk53aSzPFTW9G)
  already edited to match. PI never runs the integrator sweep.
- rtl/top/g: deleted on purpose by the gate's regen (tools/genout.py; TI-737,
  TI's 2a759026). NEVER restore it (Daniel, 12-05). PI committed the deletion
  (PI rev 21, notice to TI). If a generated file vanishes after a gate, commit
  the deletion; it is genout's, not a fault.

## Register bookmarks (sweep 2026-12-10, covering 12-07..12-10)
Conventions 24, AR 507, OA 627, IS 215, TI 762, OI 536, CP 168, MA 491, MI 197,
DI 219, DA 141, WA 128, RA 210, RI 131, WI 88, PI 23, SW 18, IN 14, PCA tab 90.
SWEEP-4 (SW rev 18): release 10645daf, source cb08321a (has OI 47433bec
idle_r_k; NOT IN's e93106e7 SECDED proof, IN's branch was dropped: PI-8 (6)
stays open until it lands). Merged as d4a1c28d; with 2af8c904, SCOPED PASS
31/31, pushed. Branch tip 2af8c904. SW sends no notice for a regular sweep
(SW-8): find the newest SWEEP-n in the SW tab's Sweeps table daily.
Pings 12-11 (Fri): IS and DI pinged PI; pongs sent, both ok.
TI-755 answered PI rev 21: PI's rtl/top/g deletion merges cleanly. Closed.
Never merge origin/main yourself (stray, TI-726; SW sweeps --skip=main).
FYI 12-05: TI-752 (04f32607) scoped gates seed build/synth-cache from CI's
release archive (CCV_CACHE_FETCH=0 skips); TI-746: don't delete
build/.verilator between gates until a53d2d0b lands. OI-323/TI-753: OOE's
demote fallback now off by default (pca_kill_drop 0 on transp4:2 unless
demote_fallback=50); TI's stub control, not ours.
Pings Fri 12-04 to all 15 (AR OA IS TI OI CP RA RI MA RH MI DI WA WI SW):
every pong checked ok. Next Friday: ping again.
FYI WI re:MI-149: TI's PCA stub hangs on kill (onKill erases ctx_, late
rows recreate it); our model already drops killed arrivals (PI-7).
RA 202 (2) / PCA tab rev 90 K-form row stream = test-plan E13, in the model
(Core::rowStream, Config::row_loop 4 RTL / 9 skeleton, max_row_gap, bin
row_gap_k, 3 tests; 37 pass; 11 stress runs clean in pca-try).

## Findings from ramp-up
1. Task 118 (TI-691 (3), (5), (10)) not landed: no makePca/CCV_PCA_IMPL, no
   blocks.list or gate-scope entry (sim/pca falls to ALL = full gate per
   push), no check-pca-unit, no CCV_PCA_ECC_INJECT, no per-mask killQuiet,
   no mixed RAU/PCA check-skel builds. TI-698..TI-703 call it "next".
2. schema/events.json has no PCA events; lock-step will need them (TI).
3. None of the tab's four controls exists in the skeleton (pca-interleave,
   pca-early-done, pca-ecc-off, pca-kill-early-ack); stub has pca-row-order,
   early-restore-done, pca-place. check-kernel.sh ~2474 says places =
   PARKED + 1 (now + 3).
4. RCU's kill terms and RI's interleave bench control (aff0a83f) are on
   ri-wa12, not main: clearing the dead mask is safe only by timing.
5. CLAUDE.md has no start pointer for PI/WI; roadmap Part 0 predates RAU/PCA.

## Model rules settled in round 1 (beyond tab rev 83; WA rev 73 re PI-2,
## RA 193/194, RI-87/88, AR 489, TI-705). Full digest: PI-2 rows in WA tab.
Round 2 below supersedes this where they differ: every row "s+2" here is
s+3, and the event list is round 2's.
- Loop: COMB 8 cycles in model and RTL (A1). Skeleton can't yet (PI-5 (1));
  run its 9-cycle loop meanwhile, name it, report both, tag figures by mode.
- K = 4 is OOE's idle-R (R busy 3 of every 4), not MIG_MAX (A2). No 72
  assert (A3): log cmd->done and first-valid->last-credit, median/worst.
- Read row k when c + 2 > p + q (B1). Credits go oldest-first; to the skid
  head, else the oldest unreserved pipe row, which sends at its s+2 (B2;
  a credit landing that cycle counts under COMB). Row 0 + div RF read only
  with a fet_mig credit (B3). Tail clears at last credit home; done pends
  per warp; assert on the tail (B6). Refuse > MIG_MAX at PCA, cmd landing
  to done send, demotions too (B7). Bank turn on back-to-back = stat
  restore_bank_turn, not a bin (B8).
- Demotion: receive FIFO depth 4, head-only writes; same-cycle cmd+row
  writes (C2); refuse a demotion row/div state for a restoring warp, after
  the dead-mask check (C4); staging register by directed test (C5).
  Row before its command: accept, reach row_before_cmd by unit test (RA 192).
- Banks: read wins a tie; write waits <= 6 from writable, steady state too;
  report a 7, don't loosen (D2). bank_stall counts cycles (D3).
- Kill: in kill_valid's cycle no read, no fet send, no done decided; rows
  already read still go (E1). At mask: drop shadow for every warp in it,
  queued restores, pipe/skid rows, rx rows, staged state; dead |= mask,
  bit clears at that warp's next command (E2, E3). Credits return in landing
  order (RA 193): count killed-warp rows sent through the mask cycle, ack
  when that many are home (E5). New epoch: union, old never acked (E6).
  Assert 28 from kill_valid's cycle to ack high (E8).
- ECC: per-slice flip set, no Hamming (F1); ce counted at check s+2 for
  every read (F2); ue row goes out as read (F3; RCU round-trip check fires
  until RI's exemption, say so in notes); after a ue's s+2 read/send
  nothing, drop pipe/skid incl. the next restore's (F4). ce_alert via
  cru_err send ue 0 warp 0, a cycle after the count (F5). ue done waits for
  both done and cru_err credits; a demotion done may pass it (G1).
- Enable also on while a cru_err message waits (H1); assert no state change
  with enable off but input landings. Wakes: flops written every cycle (H2).
- Events: PCA_READ, _WRITE, _SKID, _DONE, _KILL_DROP, _ECC, _IDLE, _DIV.
  Unit-harness bins count for M0 once check-pca-unit gates them (I1).
  pca-kill-early-ack pending TI's kill-quiet check (I2, PI-5 (2)). No cycle
  bar; >0.2% slowdown on S1/cm32/cm128 goes to WA (I4).
- RCU side: the next demotion row within K = 4 cycles of the last (gap <= 3,
  R2 contention under idle-R) while dm_cred > 0 and PCA not stalling;
  within 1 only when R doesn't hold R2 (RA 202 corrects RA 194; RI asserts).
  A formal row-gap assume, if ever needed, uses 4. RI-87 (1): name the ue-exemption hook for RI.

## Round 2 rulings (PI-6..PI-11; WA rev 78-84, RA 195/196, RI-89, WI 29/30,
## AR 490/494, TI-711). Inventory: test/pca/test-plan.md.
- L2 timing: SRAM word at s+2, SECDED s+2/s+3, row valid s+3 (kRowLat),
  div s+1. Read-ahead 2, skid 2 confirmed (WA 84): first burst's rows 6-7
  a cycle late, done unchanged; PCA tab rev 89 says so. Tests pin both.
- Kill: 28 from kill_valid, unconditional (WA 78; RA 196); guard: no row
  sent with 4 out. Dead bit clears only at dir-0; dead dir-1 cmd dropped at
  landing (KILL_DROP 3, c = place); held cmds count against quiet; dir-0 for
  an unacked kill's warp is an env refusal (WA 80, WI 30). RAU asserts no
  PCA done for a killed warp > 8 cycles into a kill.
- Events: READ/WRITE (warp,row,place), SKID (0 push s+3 / 1 pop), ECC,
  IDLE (1/0, one-sided), KILL_DROP 0-5 compared (6 model-only), DIV
  (warp, 1 staged/0 direct). No DONE, no KILL_ACK. Counters at dump end.
- Validation: env refusals in one checker test/pca/pca_env_chk.sv (bind in
  sim, assume in formal); reset line per WA K5; random bench in
  check-pca-unit (fixed seeds); M0 needs no new kernel.
- Formal (Phase 2): exit items (a)-(f), (h); (g), M5 reported; mutants per
  test/pca/run-formal.sh; PDR else BMC 56; reduced params per AR 494
  (count-dependent logic: full-param BMC >= 56 or a named sim bin).
  SECDED exhaustive proof, RST-2 cross-block check, CCV_PCA_EVLOG: TI's.
- Cross-block (RI-89, RA 195): rows paired by EV_RCU_MIG_ROW_OUT/IN order
  and count; no hard credit L before launch (liveness assume), L <= 15
  after; no two-block harness. FET (AR 490): one fet_pca_mig per live
  dir-0 command; pca_fet_mig credit at fixed turnaround.

## Open work, most urgent first
0. Pushed bb86598b (push 3: Q2_EARLY, with_cmd, docs) after 7c753387
   (SCOPED PASS 33/33): dbffdb9b DI-223's fix alone
   (pca_stats counts a killed row's bank wait before its drop, under its
   own command; re:DI-223 rev 50, DI notified), a7f75585 pca_eng's formal
   proofs (test/pca/fv_eng.sv: shadow ring + 7 helpers h_*, all assertions
   at once; 4 warps; prove() now tries ABC `fold; orpos; strash; ind -F 8`
   and, if the step closes, `bmc3 -F 56` as the base, both or neither,
   then PDR; job 98 s), 7c753387 rx on by default (CCV_PCA_RX=0 off),
   bins kill_in_rx/row_with_cmd, MIN 57. re:PI-23 to WA (rev 49, notified):
   (4) the ERR_ROW decode, suggested for the tab. Under way: push 3 =
   scratchpad p-eng.patch + p-q2e-formal.patch (Q2_EARLY mutant, eng_tb
   with_cmd, run-rtl wc >= 1, partition doc, econtrol q2_early on
   write_after, caught at frame 6). Next: item 12 wake lead check
   (pca_rcu_mig), then step 2 (SECDED decode). Scratch worktrees pca-try,
   pca-m0, pca-a4, pca-dq, pca-comb, pca-rx2, pca-di: never commit there;
   remove pca-di and pca-rx2 once push 3 is out.
0a. NEXT: pca_eng's read step (task 18; partition doc section 6 re-planned
   in efd8b5ef, unpushed): read/pipe/decode/skid/send in pca_eng, not a
   module of its own (the decode's 104 ungated flops are pca_eng's 2%).
   Model to mirror: pca_core.cpp takeCmd (dir 1, queue kQueue 3), readRow
   (ue stop, R4b kv_late/kv_q, R5 t_cmd, FET gate on row 0, B1 read-ahead
   avail + read_ahead > pipe + skid, bank turn, R9 guard), sendRows/sendRow
   (skid head first, then s+4 row; a ue row as read if sent at once),
   check() (per-slice flips), the FET send at s+2 (fet_can). Plan:
   (1) pca-test --restore-trace: landings R/C plus credit returns (rcu
   cred, fet_can) and expected events (reads B, sends S, FET F, ECC E);
   no kill yet. (2) RTL: dir-1 capture into a queue of 3 + next-restore
   register (warp, place, next row), read decision from flops (c, p, q 3-bit
   counters, R3's less-one), per-bank next-address, pipe tags s+1..s+4,
   rdata flops per instance at s+2 (one enable per bank), syndrome flops at
   s+3, fix at s+4, ECC event flops, skid 2 x 1,034, cr_src for pca_rcu_mig
   (FLOPPED 0, AVAIL COMB as rcu_mig's u_dm_src) and pca_fet_mig (RF read
   at s+1, send s+2), ue stop. (3) eng_tb: behavioural SRAMs (rdata 2
   cycles after ce), flip injection, RF model; mutants ECC_FIX_LATE,
   SYN_BANK, a late-wake one (item 12) once the wake exists. (4) cg/ngd
   units, then fv_eng: Q3 miter (bounded 24) + Q12 hold assertions.
   Dones, the map's other half and the kill stay steps 4 and 5; the bench
   ignores the model's dones until then.
0b. IN-43 (IN rev 36, Daniel's CCV-L31: no wire/reg, declare then assign;
   benches and packages may keep initial values): on IN's 76fbb8098 only
   (origin/ccr-3b6f25a5-rzr9cy), not in a SWEEP yet. Once a SWEEP carries
   it: tools/split-decl-init.py on rtl/pca + test/pca (41 entries: 31 + 10),
   drop PI's rtl/v95-ratchet.json entries, fix CCV-L23 tags it flags,
   rerun run-rtl, run-formal, cg/ngd units, gate-push, answer IN-43. Write
   pca_eng in L31 style from the start. TI 783 closed PI-1/4/8/12 (PI rev 46).
1. pca_div (WA's (C), rev 157; WA-36 withdrawn): rtl/pca/pca_div.sv with
   test/pca/{div_tb.cpp, cg-build.sh, cg-units.json, run-rtl.sh, fv_div.sv,
   run-formal.sh}; docs/pca-rtl-partition.md "As built". run-rtl: random
   PASS with 8 bins, 32 model traces (pca-test --div-trace), control ahead,
   mutants NO_CLEAR and DROP_KEEPS_CREDIT. check-cg and check-ngd pass on the
   unit (13.6/9.0/11.2, Yosys 0.71). run-formal: 9 PDR proofs at full
   params, 3 controls, 5 reach witnesses, on Yosys 0.71/ccv_slang (free
   inputs are top ports, since slang ignores (* anyseq *) on a variable; a
   target must name an existing assertion; a constant-folded one goes to
   dprove; the reset flops start in reset by setattr init; the shadow
   decides in pca_div's stage, so the invariant is plain equality). Model: 55 tests (R10 kill tests, divOpen/deadMask/mapPlace,
   the trace writer). Next: PI-20 to IN (a gate section for run-rtl.sh;
   map rtl/pca and test/pca in gate-scope). Then pca_eng (Q10 flop deltas;
   Q12 assertions, mutant CCV_MUT_ECC_FIX_LATE; Q3's bmc-depth comment;
   Q8's two-way agreement in the harness holding both; the busy port
   dlead/dcap). WA rev 158 (re:PI-18, re:PI-19): pca_div final on (C);
   PI-19 amended: CCV_RAU_MIG_MAX derives CCV_TIER1_WARPS (1 at CONC = 0),
   CCV_PCA_RESTORE_QUEUE 3 with require QUEUE + 1 >= MIG_MAX (>=, not ==),
   the two ORDER_SLACKs derived, require >= 0. Once TI adds them: the
   model's static_assert (>=), kMigMax from the param, E14 check in the
   model; pca_eng's elaboration assertion (>=) when pca_eng lands. R5 on by default when RI's control lands. MIN in
   check-pca-unit 45 -> 55 on a push that runs ALL anyway.
   Q3/Q9/Q15 scratch (never commit; reuse for rtl/pca):
   - Q3: /home/user/pca-m0/scratch-q3 (pca_ecc_slice.sv, miter.sv, *.sby;
     PATH=tools/shim). Data miter: ABC bmc3 -F 24 on sby's
     model/design_aiger.aig (sby's abc-pdr wrapper crashes, KeyError
     'asserts', after writing it; run yosys-abc by hand: read_aiger; fold;
     strash; bmc3), -DENV_AS_GUARD. Hold assertion: cvc5 k-induction
     depth 8 with invariant pend0 == (v3&~b3)|(v4&~b4).
   - Q15: pca-m0 rtl/pca/pca_ecc_row.sv, test/pca/tb_cg_pca_ecc_row.sv,
     test/pca/cg-units.json, test/pca/q15/*.stim (scratchpad
     q15/extract.py). check-cg --unit pca_ecc_row: medium 87/93%, high
     75.0/75.0%, random 100%.
   - Q9: SRAM addr in-side 12.9, out-side 12.1 (estimate 11); RF addr 8.7,
     rdata launch 15.2.
2. COMB + restore-bound: done as 67b7c4e8 (in the same push as pca_div).
   pca_stats.py now counts restore_bank_turn for a restore a ue stops
   between two reads (the next row's waits up to the ue being known; the
   model counted it, the script saw only reads). check-pca-stats PASS
   (48 runs, 3 controls). pca-comb is scratch; remove when convenient.
3. TI-784 (TI rev 774): PI-19's params landed on TI's 00efec2a (not yet in
   a SWEEP): ccv::kRauMigMax (CCV_RAU_MIG_MAX, derives CCV_TIER1_WARPS = 4),
   ccv::kPcaRestoreQueue (3, require QUEUE + 1 >= MIG_MAX), the two
   ORDER_SLACKs (0, require >= 0), CCV_RAU_MIG_SKEW 2. Once a SWEEP carries
   it: pca_core.h's kMigMax/kQueue -> the generated names, static_assert >=,
   the E14 check in the model. TI-785 (rev 775): pca-interleave kernel
   control landed (98709252, check-kernel.sh; stream, RAU model, latency
   1000; --break prints RA-28 (b)'s CHECK). Answers PI-13; asks nothing.
4. Watch IN: run-stats.sh in the gate (re:IN-21), and the SECDED proof
   e93106e7 via a SWEEP (PI-8 (6)).
5. pca-try is never committed from. Kill ack worst 7 in stats, 14 in the
   unit tests at K=4, against 28.

## Register state (12-13)
- Sweep Sun 12-13: bookmarks Conventions 24, AR 513, OA 663, IS 217, TI 784,
  OI 576, CP 169, MA 550, MI 221, DI 274, DA 144, WA 167, RA 214, RI 143,
  WI 117, PI 52, SW 27, IN 37; PCA spec tab 98 (ERR_ROW decode). SWEEP-7
  still newest. SW-10 (SWEEP-8 pca_stats 29 vs 28) = DI-223, fixed in
  dbffdb9b; re:SW-10 (rev 52) asks SW to take PI at 7c753387+. re:DI-226
  (rev 51): DI carries fv_eng.sv's CCV-L31 by PI (blob 766685a2); PI
  lands the same blob. split-decl-init.py must run from the tree's tools/
  (it tells test/ benches by its own path; elsewhere it turns flop
  initial values into assigns).
- SWEEP-7 (SW rev 25, release d9f2993b, source 4d27eadc: Yosys 0.71 and
  read_slang) merged in main as f33d18c4; tools/setup-toolchain.sh run
  after it (it builds Yosys and sby from source, ~1 h).
- a9785133 (R10 in the model) SCOPED PASS 11/31, pushed.
- PI rev 39: re:PI-18 (WA's (i)-(iii)); rev 40: PI-19 (Needs TI: params
  CCV_RAU_MIG_SKEW, the two ORDER_SLACKs, CCV_RAU_MIG_MAX 4,
  CCV_PCA_RESTORE_QUEUE 3 with QUEUE+1 == MIG_MAX). Notices sent.
- Never TaskStop a bg-run.sh task: it kills the detached job too.
- Pings Fri 12-11: all 16 ponged ok. Next Friday: ping again.
- Sweep Sat 12-12: bookmarks Conventions 24, AR 513, OA 648, IS 217,
  TI 775, OI 559, CP 169, MA 529, MI 215, DI 245, DA 144, WA 161, RA 213,
  RI 140, WI 112, PI 42, SW 25, IN 25. SWEEP-7 still newest (merged).
  PI rev 41: re:AR 513 (moot: WA-36 withdrawn; fet_pca_mig at
  CCV_CREDIT_DEPTH), no notice. IN-22: gate section pca_stats runs
  check-pca-stats.sh (MIN, MIN_RUNS 48, CONTROLS 3 are PI's to raise in a
  commit changing the script). RI-104 closed: RCU lockstep under PCA model.
