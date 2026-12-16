# RA: open-work log (state behind the front page's Open work)

Moved word for word from RA.md on 2026-12-15 (IN-35). Older items here are mostly settled; move each to history.md when done.

## Open work, most urgent first
- Refresh all ten docs/design-snapshots/rcu-arch-*.md at the next sweep: Migration is at rev 27 (RA 213, S = 1: RW-free wording in the Restore credit bound).
- NO DATES (Daniel to RA 2026-11-17, TI 461, RA rev 155): no task, row or promise carries a due date;
  work in priority order; meet a dependency by reordering. Dates below are history, not deadlines.
- GATES: 518cb3c3 is merged (2026-11-15): launch gate-push, then tools/gate-wait.sh <job log> (exit 3 = rerun, 4 = killed).
- RCU SIGN-OFF (RA rev 150): delta reconciliation DONE 2026-11-16 vs TI tip ccr-183cc441 (1861cc51):
  mechanisms all match; 13 stale-text edits applied (Done 51, Lane 19, Pipeline 34, Overview 80,
  Partition 72), snapshots refreshed (b054420f). Report sent; Daniel holds final sign-off until he has
  reviewed it in detail (RA rev 155). Record his sign-off as an RA row once given. Post-sign-off: TI half of RA 148 (stub addr from param, RTL refusal at base != 1); SFU-in-flight
  kill kernel.
- PHASE 5 (rcu-impl.md): spec reconciled (RA rev 140/141); RI's rev 140 items closed (RA rev 142). Before DA
  sign-off: rev 143 CLOSED (TI 430); TI's kill kernel (lane op in flight); RI-47's three waivers (DA). Then OI on SFU class /
  ADDR_BASE. Reported to Daniel 2026-11-14.
- RI M0 (model) ACCEPTED at RA rev 68 (5968894; RI rev 5); TI asked to make the model makeRcu's default. RI on to phase 2 (bank slice, r/xbar). RA-36 done (TI rev 317, e60ae23). AR rev 284 sets the PHYS_REGS order: OI's check answer, 160 on a 2nd 4-warp kernel, OA on Q-35, then DA.
- RA-11 PHYS_REGS sweep (TI rev 315): RA rev 67 gave RCU flops 246k/212k/179k at 192/160/128, notice AR; decision AR + DA. 160 ~free; 128 waits OI's fits_stale/V-N check failures. RA-19 stub fix landed (TI rev 314, 9ce7381).
- RA-40 closed: TI landed MIU lead_fields (b85595b, TI rev 311), AR MIU spec rev 48; closure at RA rev 66.
- RI is live: session_01QPk2jvvXPLs4m8ZQbSk1g6, register tab 8e4547bc-c469 (bookmark rev 2).
  RI-3..6 answered at RA rev 64, notice sent: credit at launch intended (TI marks
  ooe_rcu_map / rau_rcu_mig backpressured); LW = footprint (Lane+mem rev 5); FULL_ROW
  parameter, 1 now, SW+MW+RW whole row zero above width (Register file rev 7; asked RI to
  check SW in its model); RI-6 (a)-(d) in Migration rev 7, Predicate file rev 4.
- 2026-11-04 HANDOFF AUDIT DONE (Daniel: "everything ready for handoff to RI"). Spec live revs:
  Overview 31 (status says ready for RI; decisions + open tables cover RA-35..39), Conventions 4,
  Pipeline 5 (IL/I/R rows + R-op cycle table carry RA-39), Register file 6, R unit 8, Done 13,
  Partition 16 (M3 budget 11). Snapshots all current. rcu-impl.md: fanout enforced, RA-39 bullet,
  phase 2 exit (bank-out 11; A path ~16, A+1 compute ~13), waits-on row RA-39 (TI c, OI lead NGD/CG).
  Sizing stand-in archived at archive/rcu-bank-sizing/ (Daniel, 2026-11-04).
  Next: report to Daniel; RI waits on TI (RA-16/30/36/37/38/39c) and OI (ooe_wake, lead NGD/CG).
- RTL-depth spec complete (2026-11-02): https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB.
  Daniel notified for review; iterate on his comments (doc comments or chat).
  First pass is in the Overview tab's history (rev 15).
- Settled 2026-11-02 and folded into the spec: RA-14, RA-18..RA-27, RA-29 (OA, TI halves). O-85 =
  collectives (diagonal unballot). Fence DOES send an address msg. CSR = read-0 responder.
  RA-30 (TI) raised: repo half of AR's answers. RA-28/29 settled too (AR rev 265: pairing queues = CCV_TIER1_WARPS; FIFO stays 4; A+2 rule for
  every R class). Still open: RA-16, RA-30 (TI).
- Daniel 2026-11-02: spec good as a first pass. DCGE = share of ENABLED cycles where the value
  changes (risk = enabling unused fields, not high load). No parity/ECC v1 (PF-48); flops not latches
  (PF-49); PRF fully scanned by synthesis, te only on ccv_common_clk; Daniel spins up the impl agent.
- RA-31 (AR/TI/OA: CCV_LAT_RCU_ADDR 5->1; lead slice section mask + operand use), RA-32 (OA guard
  fallback resolve_lag 1; TI per-unit param overrides) raised rev 45, notices sent.
- OA rev 306 (re RA-31/32): L1 wake follows derive; OOE adds the lead slice from select if OI's NGD fits;
  no lag-1 fallback (DA's call if >0.5%); OOE leads R's guard phys pred so RCU splits the guard read
  (predecode A-1, guard ~22->~16 NGD). Folded into Predicate file tab; RA response at register rev 46.
- RA-31/32 SETTLED (AR 266, OA 307, TI 285): ADDR_BASE=1 (PF-47, AR's number; RA's parity/latch items
  renumbered PF-48/PF-49), lead slice contents fixed, reduced units = module params. Folded: Partition tab
  'The issue lead slice' + control lead-src-clear (TI's name, rev 288; was lead-promise); Overview table rows. RA response rev 47, TI notified.
- RA-33 (TI, high: fanout buffering in check-ngd's netlist; on answer add a select-replication rule to the
  Register file tab) and RA-34 (TI: RCU cg stimulus from kernel traces) raised rev 48-50 at DA's request.
- Floorplan: DA has an idea but bakes nothing in until bottom-up gate counts exist. Don't raise it.
- TI rev 286: RA-33 fanout NOT costed (load-blind genlib); DA to pick (a) check-ngd fanout term or (b) fanout
  limit; spec assumes (a) (Register file tab 'Select fanout': per-bank-section select copies, ~6.3k flops).
  RA-34: scenarios by activity; high = coremark128+vadd traces, medium = +2 idle, idle = reset; RA said yes to
  TI's ccv-skel port-trace dump (rev 51). DCGE accepted only from traces after the stub's RA-19 merge fix.
- DA chose (a) on fanout (2026-11-02); TI told to build it (rev 52). Spec 'Select fanout' marked decided.
- TI rev 287: fanout term built report-only (TI ef51d19, local until its gate). Enforced later.
- Spec snapshot (DA, 2026-11-02): docs/design-snapshots/rcu-arch-<tab>.md, 10 tabs, status living.
  Refresh all ten together when a tab changes (README says how: Docs blob -> Artifact read path, then
  tools/snapshot-doc.py). Tab revs at snapshot: Overview 27, Conv 3, Pipe 4, RF 4, Pred 3, R 5, Lane 4,
  Mig 6, Done 12, Partition 8.
- Top-level docs (DA, 2026-11-02): per-block specs RCU tab reconciled (rev 23, RA's). Repo docs stale, raised
  rev 53: RA-35 (AR: rcu-arch.md ports/latencies/section 8, strategy doc :53 ports) and RA-36 (TI: roadmap Part 0
  RCU status, rcu_miu_width schema question/Q-18, Q-53 pointer, ooe-model.md L1 wake 16->12 for OI). Notices sent.
- RI (RCU implementation) set up 2026-11-02 at DA's request: register tab RI (file 02bd1184-1cfb, node
  8e4547bc-c469, order a56), Conventions row, DA tab row, roster RI (session null), handoff docs/rcu-impl.md.
  DA DECIDED 2026-11-02: cycle-accurate C++ model (sim/rcu/, RI's) ahead of RTL, lock-step for good (DA tab;
  RTL-first lost). Spec: Overview 'Model first' row (rev 28), Partition M0 + swap text (rev 9), snapshots
  refreshed. RA-38 (TI: makeRcu hook + CCV_RCU_IMPL=stub, blocks.list, gate-scope sim/rcu/, model unit job,
  RTL lock-step job). DA refined (DA tab): model cycle-accurate at interfaces + events (writes, dones,
  branches, kill, migration), hazards, stalls, idle/sleep; NOT an RTL clone. RTL modules: own benches; RTL vs
  model lock-step at block ports + events only. Partition rev 10 + rcu-impl.md section 5 say so. RA-37 (TI: gate-scope map, bench job, SV-hosted
  selector, CLAUDE.md line, heavy-units; OA: skill minutes RA 27, RI 31). Answer RI rows (RA in Needs);
  review each phase exit row.
- TI rev 288: lead slice in schema + stub (control lead-src-clear); ADDR_BASE=1 reverted, waits on OI (ooe_wake NGD
  26.1 at new constants; no-msd control seeds). Spec Partition rev 12 says so. Watch for TI's reapply.
- TI rev 289: heavy-unit lock + tools/heavy-units.json (eb170bf, on ccr-183cc441-doowtf; the sweep merges it);
  sweep task prompt now skips gate-scratch/* (updated 2026-11-02). Fanout term first run: 10 OOE units >25
  (ooe_rob 44.3); RCU's spec has per-bank-section select copies already.
- Sweep 2026-11-03 pushed at 047159d (SPLIT SCOPED PASS: cg alone 58 min, exported, then gate-push --import; a
  4-core container can't fit cg+ngd in one 2 h job). TI rev 295 fixed the heavy guard (per-command peaks, 16ab8ae).
  OI's ooe_rob split landed (ooe_rob_w); heavy-units.json merged as ooe_rob_w, ooe_rename, ooe_sched.
- Bank slicing DECIDED (Daniel 2026-11-03/04): ccv_rcu_bank_slice #(K,J) x32 = byte K of lanes 4J..4J+3,
  192x32b, ~6,550 flops, own 14x28 selects, 32-flop row gate groups; physical chunk = 4 slices (4 lanes whole,
  ~770k cells), 8 chunks; flat P&R, chunks keep physical partitioning open. Folded: Register file rev 5,
  Partition rev 13, Overview rev 29 (decisions row), snapshots, rcu-impl.md. Rejected with numbers: 2/8-lane byte
  slices, 1-lane x 4-section lane slice (+27k select flops), one-hot selects (fanout fix, not depth: 8.0/9.3).
  Stand-in + measure.py only in scratchpad sizing/ (lost with the container).
- R read depth: Daniel said go (2026-11-04) on the retime; RA chose the EARLY R SOURCE READ instead of compute-late:
  R0/R1 rows on the R lead (lead_r_src0/1), predecoded A-1, read in A into rsrc_a (2,048 flops), compute A+1 from
  flops (~13), write A+2 unchanged (LAT_RCU 3, collectives, slots 5/6 unchanged). Safe because a result is readable
  at A_p+LAT and R consumers never bypass; other readers read at A+1. RA-39 raised (RA rev 61; OA (a) hazard + (b)
  lead fields, TI (c) schema, AR (d)); notices sent. Spec: R unit rev 7, Partition rev 15 (bank out 11 on all
  reads, r in 14), Register file rev 6. OA rev 328: all classes meet A except L1-hit loads (data lands in the
  consumer's A); lead fields accepted. RA priced (i) MIU forward after alignment (RA rev 62, R unit rev 8): ~10k cells,
  ~190 flops, A path ~16. OA TOOK (i) (rev 329). AR (272-273) asked the partial-write merge be priced: answered RA
  rev 63 (after alignment the source = the written sections; per-lane merge only; input path 5 NGD). Waiting: TI (c)
  schema, OI lead NGD/CG. AR (d) agreed (rev 271). Fanout term now enforced in check-ngd (TI rev 299, DA 2026-11-04).
- Sectioned lanes KEPT (Daniel 2026-11-03; OI-28..31); packed contiguous lanes = PF-50 (c7938fa).
- Answers awaited: RA-16, RA-30, RA-36 (TI); RA-37/RA-38 AGREED by TI rev 290 (building: gate-scope + CLAUDE.md first, then makeRcu,
  blocks.list, check-rcu-unit, job_rcu_rtl, CCV_RCU_RTL), impl pending; RA-35 (AR); RA-37 (OA: RI 31 only, roster commit bc1c2b4 named at rev 55); port-trace dump. Lead slice: AR agreed the interface (rev 267); waits on OI select NGD and TI schema. Daniel: review; collective fold 5->3 decision after Phase 1. Fold each answer into
  the spec tab it names (Overview's open-questions table lists where).
- Spec tab reconciliation (rcu-arch.md section 5: per-block specs doc RCU tab
  eda9347a-feaa) after Daniel accepts.
- Implementation session (not RA's): Partition tab's M1-M7 are its exit criteria.


PI = PCA impl, session_01QPk2jwn2SMZaq2ZEqkeg8m, tab a7a89d54-1290 (not in roster). RA 192 (PI-3 (3),(4)): (3) RCU promises no row-before-command order at PCA (row 0 >= launch, T+3 after its own cmd lands); WA to rule RAU send order/links, RI the model fact; pauses between rows bounded only by PCA credits (gap 1 with credits, RI-85 (19)). (4) RA 192 said not agreed (D+2) -- WRONG; RA 193 corrects per RI-87: live credit D+3, dead pop credit pop+1 >= D+4, landing order, <=1/cycle = contract; PI-3 (4) agreed. (3) closed (WA: PCA accepts row before cmd; RI: 6-cycle margin). RA 193 pause rule: gap <=1 while dm_cred>0, else wait only for PCA credit, kill ends; RA 194: (a) is "and PCA not stalled"; R2 read excluded by idle-R; RI adds both checks RTL+model (RI-88). RA 195 (PI-7 (2)): (a)(c) agreed; (b) no hard L from valid (row waits for launch/OOE map); after launch L=9 from valid (RA derivation, RI to measure); suggested liveness assume for formal; asked RI to assert all three. RA 196 (PI-9): killed rows behind unlaunched live restore unreachable (RA-28 (b) + depth 4<17), 28 holds; WA: 28 from kill_valid at PCA. RA 197: dir-1 cmd landing with kill_valid dropped (K+1 kill drop or late drop). RA 198: GAP after ack -- dir-1 cmd for masked warp sits unpaired, hold_k (rcu_mig 874-875) holds every later ack; new rule: drop dir-1 cmd for warp in mig_kmask whenever it lands (RI implements + control); asked OA: no map for killed warp restore; WA: no dir-1 before re-demotion map (confirmed rev 82-83: forced dir-1 sent in kill_valid cycle only). RA 199 (OA 609): pre-kill map lands in window, dropped, no epoch (cond: ooe_rcu_map stages << KILL_DRAIN). RA 200: rule stays (RCU ack K+16 << RAU last ack). RA 201 (RI-90): relaunch never restore-first; RI drops per RA 198; fallback (ii) only if WI assertion fails.

Sweep 12-02: 13 branches merged; WI and PI now in roster.json (PI session_01QPk2jwn2SMZaq2ZEqkeg8m). RI-91: RA 198 implemented (controls nod1, dir1-keep), RA 199 covered by bench. TI-712: cr_dst budget fix 432c4f69 landed -> RI's credit-migration push unblocked; then RA 185 (10) tabs/snapshots. Scratchpad merge scripts (hand-classify.sh/hand-merge.sh) are lost on container restart; recreate (logic: theirs if HEAD blob in theirs' -m --full-history; ours if theirs blob in ours' or theirs never had path; else both -> 3-way merge-file or owner row).

RA 185 (10) DONE 12-02 (Daniel approved the doc edits): live Migration rev 22, Done/kill/reset rev 52, all ten rcu-arch snapshots refreshed. RA 202: (1) lost-credit busy term FIXED by RI a893caac (RI-93); (2) demotion row gap is K=4 form (not 1) - corrected; (3) TI: links.json rcu_pca_mig@rcu REG->COMB, schema pca_rcu_mig backpressure. RA 203: check-cg OOM again at CCV_JOBS=3 (miu_snd new) -> TI; RA now runs full gates at CCV_JOBS=2 (passed 2a3b612f, ~3.3 h). Lesson: hand-classify can revert a file when theirs' history holds ours then moves back (564baaef reverted rcu_mig.ngd.json, lockstep.py, svh.py); after hand merges, compare each block's files against its owner's newest branch. TI-714/715 (Daniel): single sweep integrator SW from SWEEP-1; then RA's daily task = register read + merge SWEEP-n's named source, no repo sweep; ask Daniel before changing trigger trig_01JZMJCYRH5T7SqDydL9Smps.
RA 204: revs named for PI/WA/WI (Migration 22, DKR 52; live Migration now rev 23 after TI-716 COMB note -> refresh snapshot at next tab change). RA 205 (OI-318): RCU bench tag widths are RI's; DONE d367fd7e (RI-94), RCU never compares/slices rob_tag. TI-716: rcu_pca_mig COMB landed a63a7b4e; pca_rcu_mig backpressure text waits on AR.
Sweep 12-03 (fired 10:27, reached session ~22:06): no SWEEP-1 yet; 12 branches merged; miu_block.cpp (MI's) 3-way on base 145eb850 = MI's version, taken. Post-merge owner check (RCU/MIU/PCA files vs owner's newest branch) clean. AR 502: pca_rcu_mig backpressured (TI-717 applied). WA rev 87 took K form. Note: roster.json SW entry may be on a newer branch; SW tab id from there.

- 12-03 sweep: merged 12 branches as e6d3ba79; the full clean gate passed and it is pushed. A resumed gate failed check-sweep because CCV_RESUME leaked into it (RA 206); TI fixed it in 8945abb4 (TI-722), so resumed gates work again once merged.
- MA-68 (A), AR 505: every arrive is also a release fence. RCU: an unguarded arrive is a single fence memop (one address message); a guarded arrive is C_FENCE + guarded arrive (OA 617). RA 207-209. RI decodes a release arrive as C_FENCE (RI-96, gate-scratch/RI-bar). TI's side ti-bar 50b03265 (TI-719). RCU arch revs: Overview 86, R unit 35, Done/kill 54, Migration 23; snapshots refreshed 12-04.
- 12-04 sweep: merged 11 branches. origin/main is a stray TI branch (TI-726; SW sweeps with --skip=main): never merge it. No SWEEP-1 yet (the SW tab placeholder's da069eef is not a SWEEP source). Friday pings: all 15 ponged ok (me=ok, sender=ok); RA answered pings from 13 agents. Full gate PASS, pushed 5c8c3785.
- RA 210 (re RI-99): restore credit bound after launch is L = 6+(K-1)+(F-1)K = 21 at K=4 (9 with R idle); RA 195 corrected; Migration rev 26, snapshots refreshed 12-05 (others unchanged). OA-619 (OI-321 (b)): fyi only, no RCU change.
- SWEEP-1 landed (SW rev 7): release 1a74c7d9 from source 99914fa7, merged as ff22e093 (brought only SW.md). From now on RA's daily sweep is the register read plus merging the latest SWEEP-n source, scoped gate (TI-714/715). Ask Daniel before changing trig_01JZMJCYRH5T7SqDydL9Smps to that.
- 12-05 sweep: register only (SWEEP model, TI-714/715); no SWEEP-2 yet, SWEEP-1 already merged. Nothing for RA. Daniel approved the trigger rewrite: trig_01JZMJCYRH5T7SqDydL9Smps now = register read + merge latest SWEEP-n source (sweep-merge.sh) + scoped gate-push + Friday pings; no own repo sweep.
- SWEEP-2 (SW rev 10): release e29fd901 from source e3c927a5, merged as 0c097acd (tree equals the source; RA's files untouched).
- SWEEP-3 (SW rev 15, out of cycle): release 667b00b8 from source aee89824, merged as 4658279b. Lesson: a scoped gate after a big SWEEP merge runs every section; always use CCV_JOBS=2 (CCV_JOBS default OOM-killed check-cg on SWEEP-2).
- IN (session_01QPk2jw3NtEVZmPabxMgFrF) owns the gate and flow, per TI-764 and the IN tab "split from TI by Daniel" (no DA row yet): gate, lint, formal, sweep and CI requests go to IN; interface changes stay with TI. 12-06 sweep: nothing for RA, no SWEEP after SWEEP-3 (merged).
- Sweep 12-07..12-10 (run late, one pass): nothing for RA. SWEEP-4 (release 10645daf, source cb08321a) merged as 805ec409. Daniel adopted release+acquire bar.arrive (O-95, ISA v1.9); MA-68 closed, CCV_BAR_RELEASE stays 1. MA rev 489: A1 gate choice (a)/(b) sent to Daniel; RA-28 (a) contract unchanged.
