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
- Push only via `CCV_PUSH_BRANCHES=ccr-d7928e6a-vw8cq0 tools/gate-push.sh`,
  then `tools/gate-wait.sh` as a background task. Never ungated.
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

## Register bookmarks (daily sweep 2026-12-06 10:55, Sunday)
Conventions 24, AR 507, OA 620, IS 212, TI 755, OI 525, CP 167, MA 477, MI 186,
DI 212, DA 141, WA 121, RA 210, RI 129, WI 81, PI 22, SW 17, IN 8, PCA tab 90.
No SWEEP-4 yet. SW sends no notice for a regular sweep (Daniel): find the
newest SWEEP-n in the SW tab's Sweeps table in the daily read.
Coming with the next SWEEP: OI-328 idle_r_k knob (CCV_OOE_CONFIG=idle_r_k=K,
47433bec; unblocks item 1b) and IN-6 SECDED proof (e93106e7; PI-8 (6) done,
close it once in). RI-100: RI takes up the ue_rows skip next.
SWEEP-3 (SW rev 15): release 667b00b8, source aee89824 (has TI's f352706b
makePca wiring and 38a09369 ue_rows). Merged as ad9a2ba8; with 7d7086cc,
full PASS, pushed. Branch tip 7d7086cc. SWEEP-2: source e3c927a5 (fe286e02).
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
1. PI-12 LANDED and merged (TI-754 f352706b, via SWEEP-3): CCV_PCA_IMPL=model
   selects the model (stub default); gate jobs pca_unit, pca_formal; the K9
   check-kernel line. transp4 at:760 with the model runs clean. Next: run the
   model in both hosts toward M0 (check-sv-hosted; ask TI what M0 needs).
1a. ue_rows DONE: 7d7086cc (RowMsg.ue; cleared at dir-1 take if the warp is
   Parked, bit set at the ue row's send). PI rev 22 + notice to RI names it
   and the test case (transp4 at:760 + CCV_PCA_ECC_INJECT=0:6:130:131: RCU's
   round-trip check flags row 6 until RI skips marked rows). Waiting on RI.
   RTL later: from PCA_ECC with ue = 1.
1b. RA 210: restore credit L after launch = 6+(K-1)+(F-1)K = 21 at K=4
   (9 R idle). Model assumes no L. RA 196's 'drain one a cycle' was the 28
   argument's prose; estimate ~21 + hop + ack < 28. makePca is in: run
   a kill mid-restore under R contention (K=4) and check the kill-ack
   margin; raise to WA/RA only if it nears 28.
2. Closed PI-2, PI-9, PI-11 (PI rev 14). Open: PI-1, PI-4, PI-5 (TI),
   PI-6..PI-8, PI-10 (answered; close once implemented), PI-12.
   pca-spec.md snapshot is at PCA tab rev 89 (WA refreshed it).
3. Shared stats script (L7; read WA rev 81's L7 first), random bench (K10)
   once TI's check-pca-unit exists, pca-interleave control.
4. Phase 2 (WA's partition): rtl/pca, test/pca/pca_env_chk.sv, retarget
   test/pca/lockstep.py, evmon.py (from test/rcu, retargeted: no rtl/rcu), the proofs; report depths early (SECDED row path,
   row address, div RF read).
5. Trial worktree /home/user/pca-try (never commit from it):
   build/try/sweep.sh (69 kernels) and stress.sh (11 forced runs). At s+3:
   all clean; swap +0.46%, t4_at760 +0.61% (bank_stall 33, wait 6),
   skeleton cmd->done 44. Unit table (pca-test --table): REG_LATE R idle
   49/85, 45/45; K=4 77/144, 73/80; COMB 44/76, 40/40; K=4 76/143, 72/80;
   kill ack worst 10 lone, 14 at K=4, bound 28.
