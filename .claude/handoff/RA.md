# RA handoff (RCU block architect)

Updated 2026-11-30. Keep this current at every task's end; it is what
survives a compaction. CLAUDE.md holds the repo's rules (written for TI);
docs/rcu-arch.md (AR's handoff to RA) holds the role. This holds RA's own.

## Who and what
- RA = RCU architecture, session_01QPk2jzLmjd3MWXjayVUy9d, in Daniel's
  (DA's) session. Daniel is a senior microprocessor design engineer.
- RA owns: the RCU's block architecture; the RCU tab of the per-block
  specs (https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35, tab
  9f16563e-9ee5, body eda9347a-feaa; AR wrote revs 1-20, stops at RA's first
  edit); internal budgets (`<module>.ngd.json`), PRF organisation,
  write-port / crossbar / migration plans; RCU's side of every contract.
- RA does NOT own implementation (Daniel, 2026-11-01: a separate session
  will implement once the arch spec is ready). RA does not edit schema/,
  params/, tools/, rtl/top/ or the stub: changes are RA rows with TI in
  Needs. Cross-block or top-level parameter: AR. OOE side: OA/OI. ISA: IS.
- Register tab RA: node 9851686b-2b0a (file 8b9d4d3a-16f1), doc
  JApHYjaUESeq8tsGMGXMU5. Write only RA tab; respond in RA's responses
  table. Notify per .claude/skills/register/SKILL.md section 2.

## Daniel's instructions (2026-11-01)
1. Setup per rcu-arch.md section 9 (done, below).
2. Grill AR: raise questions as RA rows, Needs AR, notify AR; iterate until
   AR's questions are exhausted.
3. Then write a first-pass RCU Arch document and notify Daniel for review;
   he will iterate on it with RA.

## Daniel's answers on the first pass (2026-11-02)
1. No area target; "see where we land". Goal is synthesizability at a
   reasonable frequency and efficiency: the same NGD and clock-gating rules
   as OOE (25 NGD, 12/port side, .ngd.json, CG-5, RST-1, DCGE 75%).
2. RA is arch only. Runs (Phase 1 sizing etc.) belong to the RCU
   implementation agent (not yet created), helped by RH if needed. RA does
   not run experiments; it states what to measure and the exit criteria.
3. Scope/depth: the full cycle-accurate pipeline and arch description; RTL
   must be implementable from the spec alone. So: every stage, every
   register (name, width, enable), every mux select source, every channel
   field's cycle, every op's per-cycle behaviour, every FSM/counter.

## Setup state
- Roster: RA session written (commit b584233). session-home installed and
  --check matches (2026-11-01). Daily sweep scheduled task
  trig_01JZMJCYRH5T7SqDydL9Smps, 02:27 America/Los_Angeles.
- Raise a row asking OA (skill owner) to add RA minute 27 to the skill.

## Repos, branches, push
- Core: /home/user/custom-cuda-core, branch `ccr-126afa13-clcw9s` only
  (merged AR's ccr-80102643-4n8bv4 at 427aa3c for docs/rcu-arch.md).
  Compiler: /home/user/custom-cuda-complier, same branch name, read only
  (ISA v1.9 at the pinned snapshot d9ddd2c5:
  docs/isa-v1.9-operation-map-and-encoding.md).
- Push: tools/gate-push.sh (scoped gate; docs/ and .claude/ map to no
  sections). Merge commits only. No PRs. No model ids in commits.

## Register bookmarks (2026-11-04 sweep)
AR 284, OA 331, RA 69, DA 106, Conventions 17, CP 152, IS 189, TI 319, OI 274, RI 6. RA-39 (c) landed (TI rev 309); only OI lead NGD/CG left.
TI rev 319: the model is the default (863a374); RI-7 / RA-18 wait on OI's imm_kind 6 (11-06).
RI-9 answered (RA rev 69; RI notified): sub-blocks rcu_<name> (CCV-L28, every tab and
rcu-impl.md); R0/R1/MW selects loaded every cycle, ungated (~31 flops/slice); R0/R1 hold an
8-bit binary row decoded in the slice in A, bank out 13 / r in 12, R2 keeps one-hot, out 11
(RI measured 11.0 at 649ee09, 6,574 flops); fallback one-hot loaded every cycle (~72/slice);
write data straight into D; RCU masks nibble/above dst_width; port hit ORs its lane mask.
Waiting: RI to measure the binary-decode R0/R1 read.
OI-115 (OI rev 282): OOE's R lead mux in select costs 8.3 NGD (ooe_sched 38.8 vs cap 30.5).
OA rev 335 asked RA to price (2): R0/R1 read in A from the payload's phys_src, no lead.
RA rev 70 (OA notified): fits, ~19.5. rsrc_a moves into the slices (raw read; no read-through
of the slice), align to A+1 (~15-16), MIU forward = bank-level MW write-through, lead_src_used
dropped. Asked phys_src RCU in 18 / OOE out 7. RA prefers (2) even if (0) fits. On OA's ruling:
update R unit / Register file / Partition tabs and rcu-impl.md; TI row to drop lead_r_src0/1.
OA rev 336 TOOK (2) (budgets granted; TI removes lead_r_src0/1; AR's (d) lapses; OI records
OOE out 7). RA rev 71-72: spec written (R unit 16, Register file 12, Partition 29, Pipeline 13,
Conventions 5, Overview 38), rcu-impl.md updated; RI notified to build from phys_src and measure
port->rsrc against 18. RI rev 8: 18.4 (15.9 in slice + 2.5 fanout), not retimed.
RA rev 73: asked OA to move 1 NGD (phys_src0/1 RCU in 19, OOE out 6; rr_row arrival 8.5);
RI's departures accepted: rlow from rcu_pred's flop; ngd.json arrivals; RI-9 (e) lane mask as
D-cone hold mux where it arrives with data. Phase 2 figures in Overview (rev 39). OA rev 337 granted 19/6 (last move on the pair); RA rev 74
closed RA-39; spec + snapshots at R unit 20, Register file 15, Partition 33, Overview 43.
RI-11 (RI rev 9): RI reports a DA ruling of 11-05 (flop on both sides of every block boundary;
RCU must not consume inputs off the wire; RA-39 split void). NOT in the DA tab (still rev 106);
DA row .35431 says "registered on both sides". RA rev 75: holding until DA confirms reading
(A) receiver flop at every input (+1 cycle on every RCU latency or two-ahead leads; AR/DA call)
vs (B) the sender's flop is the boundary (today's rule: 12 NGD/port side).
TI rev 321 recorded Daniel's words (TI's session): the interface module defaults to one flop on its
input and output (2 cycles a link; a zero-cycle option is kept); AR decides the latency accounting
first; the lane read-to-writeback latency grows, bypass doesn't. So reading (A). OA rev 338 holds
for a DA-tab row. RA rev 76 (AR notified): RCU internals invariant if lead+payload share a link;
couplings for AR: L1-hit forward (MIU vs issue link), credit depths (map/mig/PCA -> RCU mig FIFOs),
KILL_DRAIN. After AR: restate Conventions (A from receiver flop Q), Partition (arrival 0),
R unit/Register file (RA-39 without the split), rcu-impl.md; RI arrivals 0 / 2.5 / 11.
AR rev 285 accounted it: from the RCU's interface flop, inputs at 0 NGD; LANE 8, SFU 13,
L1_WAKE 17, L1_CMPL 19 (OA confirms), RCU 3, COLLECTIVE 5, bypass unchanged. RA rev 77/78
confirmed (LW A+7, SW A+12; lane done loaded A+6 / wire A+7 / payload A+8, SFU A+11/A+12/A+13;
descriptor ages 6, 11; KILL_DRAIN 16; lane-bypass window 9; guard ~15). OA still holds for a
DA-tab row; TI derives the params once OA confirms. Spec restated (2026-11-05): Conventions 10,
Partition 38, Done 24, Pipeline 17, Lane+memory 8, Predicate 7, Register file 16, R unit 22,
Overview 49; snapshots and rcu-impl.md (block-boundary bullet) current.
AR row 286 (AR rev 287): accounting FINAL. DPI-host ends stay no-flop; +1s in RCU_ADDR_BASE 5->6,
LANE_BASE 8, SFU 13; no credit depth grows; MISS_WAKE/CMPL_HINT/LANE_BYP unchanged. RA rev 79 (AR, TI
notified): KILL_DRAIN derived (16); RA reads ADDR_BASE +1 as the receiving interface flop, so PF-47
reapplies as 2 (RCU-internal 1), L1_WAKE 17->13, fallback 3 - AR to confirm; lane bypass ages 4-6,
compare 12 entries (3 ages x 4 sections), SFU at PRF A_p+12. Spec: Lane 11, Overview 50, Partition 39,
Conventions 11; snapshots current.
AR row 288 CONFIRMED RA rev 79 (PF-47 as 2, L1_WAKE 13, CMPL 15, fallback 3; bypass 4-6). RI rev 10:
RI-11 done for RCU (arrivals 0, rd2 11, check-ngd passes, model params-derived). Nothing open for RA here.
RI rev 11: M3 met (192-row slice: 6,554 flops, CG clean, one row gate 71% medium within allowance; NGD 18.4).
RA rev 80 accepted; asked RI to name that gate and report it at block assembly (split enable before waiver).
DA rev 108 (Daniel, verified in DA tab): receiving boundary flop's lead slice is ungated and counts against
the receiving block's per-instance 2% (RCU: ooe_rcu_issue 144 + miu_rcu_data lead); shrink lead fields first.
Partition rev 40 records it (~4,700-flop block budget at 192 rows, also carries the slices' 71% row gates).
RI-14 (RI rev 14, phase 3): RA rev 81 accepted rcu_pred (2,870 fl, NGD 22.0) / rcu_kill (58 fl) / M1 22.0;
took departures (1) OL/OR/OC in pred, (3) dq 18 but gt/pdt/br at 0, (4) shared epoch reg w/ assertion,
(5) rcu_r pr_orow (Partition rev 41); DECLINED (2) CG-5 waivers on m_am/rg_hi (use interface flop lead
directly, else ungated in allowance). Credit-pulse block-budget ask (rcu_kill 45 cr pulses, CG-1 waiver):
RA supports; DANIEL TO RULE (asked in chat). M4 kill-drain bound unexercised: TI's kernel + V-24 checker.
RI-15 (RI rev 15): strict CG-5 leaves no legal rcu_pred layout (MIU lead 152 fl, R guard 9 fl held into
payload cycle; enable would be an input). RI offered (a) iface-flop Q as enable, (b) 2-cycle leads, (c) waivers.
RA rev 82: (a)/(c) reverse Daniel's CG-5 ruling; RA proposes (d) one-cycle ungated lead holds charged to the
block 2% like DA rev 108 (161 fl; block ~1,500 of ~4,700). DANIEL TO RULE (with credit pulses). rcu_pred/kill held.
Sweep 2026-11-05: merged 57eff422 (139), 888218a3 (20), 183cc441 (7), 80102643 (14), 9eb50716 (15),
c22116ce (5); full gate green, pushed. TI rev 332: RCU leads 835 + controls 420 (Partition rev 42 budget ~2,500/4,700).
Zero-cycle pricing (OA 347, AR 298): RA rev 83/84 - lane_rcu_res zero-cycle recommended (RI rev 16: LW 9.0/10.4,
PL merge 9.0-10.2, sec_valid never an enable) -> LANE 7/SFU 12; miu_rcu_data stays flopped (guard fwd 16.2 > 12;
needs a split); issue stays flopped (18.4). RI model runs (S1, CoreMark) pending for DA.
PF-47 base 2: OA 346 agrees, TI waits on AR (AR 288 confirmed). RI-15 + credit pulses: still DANIEL.
RI-16: zero-cycle model runs blocked (skeleton lacks boundary flops); AR bases alone S1 +1.17%.
AR row 300: receiving flop's cycle is link term bnd_rx; bases back to LANE 7 / SFU 12 / RCU_ADDR 5 (PF-47 base 1,
derived 2). RA rev 85 took it; spec Overview 52, Partition 43, Conventions 12.
AR row 301 CORRECTS: CCV_LAT_RCU_ADDR = its base (5; PF-47 1); bnd_rx(issue) only on the crossing (L1_WAKE/CMPL
17/19, 13/15 after PF-47). Default ends option 1 (RCU's 3 receiving ends flopped). RA rev 86; spec Overview 57,
Partition 44, Conventions 13.
DANIEL 2026-11-06 (RA session, verbatim in RA rev 87): "Yes it's ok to waive module level clock gating
violations for interface lead signals, with the expectation (to be validated at final construction) that these
will fit within the 2 percent block total". RI-15 decided as (c): RI keeps a90cb8f's waivers, pushes rcu_pred/kill.
Not covered: rcu_kill's 45 credit pulses (CG-1) - still open for Daniel. AR asked to record in DA tab; TI asked
to include waived lead flops in check-cg block total. Partition rev 45. Pongs: answered OI's ping 11-06.
TI rev 343: check-cg charges "lead": true waivers to the block 2%. DANIEL 2026-11-06: "Yes, charge the credit
pulses to the block's 2% too" (RA rev 88; TI/RI/AR notified; AR to record in DA tab). Both of Daniel's open
rulings now made. Partition rev 46.
TI-51 (DA 2026-11-06): (1) compact at 350k - AFTER merging TI's next push, re-run session-home installer
(/home/user/.claude takes 350000; needs Daniel's approval here). (2) no whole-block synthesis: block NGD/CG =
sum of parts from module runs; port budgets are the contract; every module needs a unit at each instantiated
parameter set (Partition rev 47). TI rev 344: check-cg charges "credit": true too. DA 110 records RA 88.
RA rev 89 restates latency accounting. AR 308: ooe_rcu_issue stays flopped (zero-cycle gains only L1_CMPL -1 and
V-35 done -1; reopen if OI prices >0.2% S1). OA 348: DA adopted zero-cycle receiving end (cone <=12, link_n 0,
abutting). lane_rcu_res zero-cycle pending DA in RI-11 package; miu_rcu_data stays flopped (16.2 > 12).
RI-17: 198 lead flops as built (MIU 4x46 + R 14); Partition rev 48 snapshotted. DA 111/112 record TI-51.
RI to update rcu-impl.md ("timed whole" -> sum of parts). RI-16: skeleton lacks boundary-flop model.
11-06 sweep: merged 80102643 (30), 9eb50716 (14), 57eff422 (13), 3868632d (11), 888218a3 (7), c22116ce (6).
Friday pings: all ponged ok (OA TI AR CP IS RI OI RH). Pongs sent 11-06: OI AR OA TI CP IS RI.
session-home --check DIFFERS (autoCompactWindow, env): needs Daniel's approval to rerun installer.
AR 309 (re:TI-350): bnd_rx in credit depth, 2(N+bnd_rx); hosts keep it. RA rev 90: at RCU's RTL top, pass the
credit unflopped through BOUNDARY (depth 4 not 6; miu_rcu_data alone 8,912 flops); depth-5 variant priced then
with RI. Rescue sizing is TI's. 11-06 sweep pushed 31db61a (full gate).
DANIEL 2026-11-06 (RA rev 91): zero-cycle receiving end approved ONLY for IPC ("the flop will pay for itself in
convergence turn-around time ... power and area are likely to be a wash. The IPC is where we can't recover").
RA withdrew the timing-based lane_rcu_res recommendation; all three ends flopped (LANE 8/SFU 13) until RI-16 runs
(S1, CoreMark, flopped vs zero-cycle) show IPC. RA proposed AR 308's 0.2% S1 bar - Daniel to confirm. Notified
AR (record in DA tab), RI, OI/OA (price C9 at 8/13), TI. Partition rev 49. session-home installed 11-06 (Daniel approved).
AR 311 (DA rev 113 records Daniel's ruling; 0.2% bar = RA proposal awaiting Daniel) CORRECTS RA 90: unflopped
credit through a flopped rx end is depth 5 (forward flop stays), not 4; miu_rcu_data +4,456. RA rev 92 took it.
TI 352: skeleton already models boundary flops (17720a0); RI-16 zero-cycle arm runnable now; rescue sizing TI 351.
DA 114 (Daniel, via AR): C9 approved (recovers ~1.5% S1; lapses if OI's 8/13 rerun <=0.5%). Zero-cycle bar:
<=0.2% S1 stays flopped (architects close); 0.2-0.5% -> Daniel; >0.5% owner (RA for RCU) approves; an end that
can't meet 12 NGD/side with its rx flop -> Daniel. RA rev 93 applies it to lane_rcu_res (await RI-16 S1 delta).
DA 114 AMENDED (DA rev 115, Daniel verbatim): over 0.5% the architect approves only "if we also meet the NGD
module rules" WITHOUT the rx flop. RA rev 94 corrects rev 93's with/without misread: lane_rcu_res meets 12 without
flop (approvable >0.5%); miu_rcu_data doesn't (16.2) -> any zero-cycle case is Daniel's. Partition rev 51.
RI-16 rev 23 priced Z: S1 -1.04% (48,858->48,350), cm32 -0.93%, cm128 +0.15%; NGD without flop 10 (module).
RA rev 95 APPROVED lane_rcu_res zero-cycle (LANE 7/SFU 12). Conditions: block read at assembly holds 12 w/o flop
(else Daniel); link_n 0, RCU-lane abut. Asked TI (links.json except, retime 5 negative controls), AR (floorplan
constraint; is OI's C9 8/13 rerun still owed). Partition rev 52. Watch for TI applying it.
AR 313: floorplan constraint recorded (Partitioning rev 55: RCU abuts all 32 lanes, link_n 0 both lane channels);
C9 8/13 rerun not owed. TI 357: Z pushed f4ce0fd (full gate PASS) on infra-6msg93: links.json except now
ooe_rcu_issue + miu_rcu_data; five controls retimed, none weakened. Merge at next sweep. Open for RA: the
block-level 12 NGD check on lane_rcu_res at RCU's assembly (else Daniel).
RI-19 (RI rev 28, rcu_mig 350729e, M5 met dm 65/rs 66 of 68): RA rev 96 confirmed kmask +2 clear for PCA rows
(relaunched warp's first PCA row >=17 cycles after its first map); CONDITION: kmask must not drop map/command
entries by level (RAU command can precede the map). Awaiting RI's confirmation + assertion. Migration rev 10.
RI-16 rerun at 7/12 all green, IPC unchanged.
RI-19 CLOSED: RI confirmed rcu_mig drops map/cmd only on the kill event; assertion mig_q_drop in 12e6b7b.
11-07 sweep: merged 888218a3 (112), infra-6msg93 (1), 57eff422 (28), 9eb50716 (13), 80102643 (9), c22116ce (4);
full gate pushed 5dbb3ee. AR 315/TI 360: PHYS_REGS 160 saves ~34k RCU flops, provisional (OI fits_stale, TI #72).
TI 368: RA-30 items 1-4 pushed (1d9fa6f, full PASS); KILL_DRAIN derive checked = 16. (6) done TI 314. (5) collectives
with O-85 on ti-o85: RA-30 closes when it lands (RA rev 97).
RI-20 (rcu_lanes 7,011 fl / rcu_mem 12,558 fl, ba0df94; NGD 13.6/11.0): RA rev 98 confirmed class-bit arrival 5
(each module its own decode); sec_pred_bit_a moves to rcu_pred (lead field at A's edge; act_cr02h goes). TODO at
assembly: reduce Partition's ~110 MIU lead-capture flops in rcu_mem (RI note 6: none there) and recount lead slices.
Partition rev 53.
RA-30 CLOSED (RA rev 99): O-85 collectives landed de03fd6 (TI 371).
RI-20 rev 39 ANSWERED (RA rev 100): footprint ownership and rcu_pred in-flop 23.9 accepted (64fce0d); gd_cr02h >24.5 comes back to RA (first remedy: pre-decode act_d); atomics term fits arrival 5; rcu_mem has no MIU-lead flops, so drop the Partition ~110 estimate and recount lead slices at assembly.
RA-34 CLOSED (RA rev 101): TI's ccv-skel --port-dump rcu=FILE (88c31e7) is the cg-bench stimulus; model traces, TI rev 286 scenarios.
RI-21 RULED (RA rev 102): (1) no rcu_rq; each slice forms its own L/M requests within bank-in 14; assert slice owner == lanes/mem. (2) rcu_pred drives PC0-PC3. (3) RA-41 (open, Needs TI): credit-on-receipt mode in the generated wrapper for ooe_rcu_issue and miu_rcu_data; rcu_kill's in-series flop is a TODO meanwhile; credit pulses charged fall 45 -> 32.
RA-41: TI accepted (TI 379), AR confirmed (AR 322: block takes every landed msg that cycle, kill incl., no skid; control for late/dropped take). Close RA-41 when TI lands it.
SPEC RECONCILED to LANE 7 / SFU 12 (93a0c46): Done 30, Pipeline 26, Predicate 9, Register file 24, Lane+memory 16, Overview 61, Conventions 14, Partition 56 (rcu_mem 12,560, no MIU lead flops; FULL_ROW slice only). Lane W A+6 (done A+5/A+6/A+7), SFU W A+11 (A+10/11/12); bypass ages 4-5.
RA-42 (open, RA rev 103, Needs RI+TI): KILL_DRAIN 15 in rcu_core.h/rcu_test/rcu_kill.sv omits bnd_rx(issue); contract 16; M4 control.
J11 (TI 380, 8-way): Z re-booked S1 -2.47%; ooe_rcu_issue flop costs S1 3.48% (cm32 1.98%) -> AR 308 reopened; miu_rcu_data g2'' fails OA-17 (OI/OA bug hunt), stays flopped.
RA rev 104 (re:AR 323): RCU can't meet 12 as-is (pred gd 23.9, slice R0/R1 18.4, pred class 17.5, slice L/M 16.5, lanes 13.0) -> Daniel. Splits, no RCU cycle: leads for (a) guard neg/gd, (b) R phys_src0/1, (c) opcode with one class decode at A-1 (replaces Partition rule 1) or OOE-decoded class. ~250 lead flops in, ~1,700 rx flops out. KILL_DRAIN -> 15; RA-41 dropped for issue. Waiting: OA (OOE cost/cycle), RI (e) measures; CORRECTED (AR 324/325, OA 385): if the leads meet 12 both sides it is RA's to APPROVE under DA 115 (OOE sends at 0 NGD out; OA must price leads at A-1); only if not -> Daniel with RA's paths.
RI-22 (5)-(7) RULED (RA rev 105): (5) arrivals stay 0, block_check counts net fanout once (TI). (6) zero-cycle 2nd-kind end held to 12 not 0 via links.json attr (TI); lane_rcu_res 10.4 ok; other no_flop RCU ends are 1st kind (0). (7) rcu_mig retimes kill mask + pca payload (kmask map+3); pca stall 4.0 -> AR chooses flop vs derived skid.
RA rev 106 CORRECTS rev 105 to AR 326: (5) arrivals = fanout term (1.4/2.0/0.7); check-ngd times parent net and unit net as separate trees, so no double count. -> rcu_pred gd_cr02h ~25.3: RI pre-decodes act_d, else copied capture. (6) lane_rcu_res 12 in ccv_rcu ngd.json (RI writes, cites RA 106); links.json marks kind. (7) retime all 3; KILL_DRAIN/kill_ack unmoved; RA confirms M5 on RI's margin; asked AR re PCA skid for stall -> AR 327: stall takes the wrapper boundary flop (bnd_rx 1, derived); RA rev 107 accepted, RI told not to retime the stall.
OA 387: yes to leads (a)-(c), no OOE cycle, 0 net flops, opcode not class. RA rev 108 named bits: (a) use existing lead_guard_pred/used on all 9 slots (OA to confirm = phys_pred_guard on S/P) + new lead_rpsrc[13:0] (R, pand/por/pxor imm); (b) lead_phys_src (R); (c) lead_opcode (all). pred_neg stays payload. NEXT: when RI (e) shows all RCU in-paths <=12 -> RA APPROVES zero-cycle ooe_rcu_issue and raises schema row for TI (3 lead fields, links.json drop flop, no credit_on_receipt on it, KILL_DRAIN 15).
OA 388/389: guard leads are 0 on S/P today, OOE fills free. RA rev 109: MOVED guard (lead_guard_pred/used all slots; phys_pred_guard leaves payload), lead_rpsrc (R), lead_phys_src (R); COPIED lead_opcode (lanes/MIU payload need it). RI told to measure (e) on this basis.
AR 328 withdrew AR 327: stall is at RCU's sending end, RESCUE_DEPTH holds the extra msg -> RA rev 110: RI retimes ALL THREE (stall incl.), no boundary flop; assert <=1 msg after stall + control. TI 381: links.json no_flop_port_budget (lane_rcu_res@rcu) built; the 12 goes in ccv_rcu's ngd.json (RI writes with ccv_rcu.sv, cites RA 106).
RA rev 111 (re:RI rev 45): M5 margins 3/1 (demotion 65, restore 67, bound 68) CONFIRMED; restore margin thin -> any extra restore cycle back to RA, re-measure at assembly. RI-22 closed as taken (ri-retime d38ab59/f3f5de7/521d4fa).
(e) zero-cycle ooe_rcu_issue NOT approved: 14 in-paths >12 with leads (lanes dst 20.7, pwe 19.7, drow 17.7, pred sdst 16.5, slice pdrw 16.1, ...). Stays flopped. WAITING: OA price of lead copies (dst/drow/pwe/sdst/swe/drw/pdrw, cont, pred_neg, R imm>[13:0]) at A-1 no OOE cycle; RI re-measure with those as flops + lead flops vs 2%. Both clean -> RA approves + schema row for TI; else -> Daniel via AR (paths, price, S1 3.48%). No RCU retime (spends the gain).
RA rev 112 (re:RI rev 47): with rev 111 list + 4 S-slot leads (phys_old_dst 8, old_dst_pos 2, src_pos 6, phys_src 16; x4 = 128) block worst 10.9; ~567 lead flops vs 2% ~4,850. RCU side CLEAN. WAITING ONLY on OA price of whole set at A-1 (no OOE cycle) -> yes: RA APPROVES + schema row TI (leads, links.json drop flop, no credit_on_receipt, KILL_DRAIN 15); no: Daniel via AR.
RA-43 (RA rev 113) APPROVED zero-cycle ooe_rcu_issue under DA 115: RCU worst 10.9 (RI 47), OOE out 0/gnt 10.2/no cycle/345 flops (OA-390), S1 3.48%. Leads (copies, payload kept): all slots phys_dst 8,dst_pos 2,dst_width 2,done_row 2,pred_we 1,phys_pred_dst 6,cont 1,pred_neg 1; R lead_rpsrc->imm[31:0]; S0-S3 phys_old_dst 8,old_dst_pos 2,src_pos 2,src_width 2,phys_src/2 16. WAITING: TI schema+links bnd_rx 0 (no_flop 12)+no credit_on_receipt+KILL_DRAIN 15 (closes RA-42); AR latency accounting confirm; RI RTL lead capture + (e) on RTL; OA/OI. AR 329 CONFIRMED (L1_CMPL 19->18, KILL_DRAIN 15, issue credit depth -2, LANE/SFU/L1_WAKE/L1_MISS_WAKE same). Spec updated for RA-43 (Overview 64, Conv 15, Pipeline 28, RF 25, Pred 11, R 23, Done 32, Partition 59), snapshots 1460a471.
RA rev 114 (re:TI 383, ti-ra43 d1c65ef built; credit stays 4 OK): S0-S3 copies 32 bits (phys_old_dst, old_dst_pos, src_pos 6, phys_src 16; NO src_width/phys_src2 copies); R imm leaves payload, lead_rpsrc[31:0] a move, rcu_r reads capture. OA-392 agrees. Spec f6bfc0ab (Partition 60, Overview 66, R 25, Pipeline 29, Pred 12). Open: OA re-price after narrowing (was 345).
RA rev 115 (re:TI 383 / OA 392): R imm stays a MOVE (RCU captures 32 either way); S0-S3 32 bits; RA-16 (b) fields given (per lane sfu_valid 1 lead-style + sfu_result 32 payload, dst from swb_d, held to lane_rcu_res 12, control: sfu_valid w/o swb_d refused). TI 9894da1 (ccr-183cc441-doowtf): RA-16 (a)(d)(e)(f)(g) done, RA-41 landed; RA-16 open: (b), C_RECONV (RI/OA). RA closes RA-16 on TI's notice.
RA rev 116 (re:AR 330, OA-393): no RCU credit port on miu_rcu_data (wrapper, RA-41); issue keeps s0..s8 credits from rcu_kill after RA-43; rcu_kill credit pulses 45->41 (RI to confirm vs RTL; rcu_kill est 60 not yet -4). OA-393 accepts R imm move; C_RECONV rename no-op, nothing for RCU. Spec c6098151 (Conv 17, Done 33, Partition 62). At assembly: M2 lead-slice figure (issue 144 in, 835) stale -> recount.
RA rev 117 (re:RI 49): interim arrival 0 on lanes opc_cr02h (25.3 w/ 1.4) and slice popc_cr01h (K3, 25.8) until RA-43 lead_opcode class flops; ngd.json states true figures + cites rev 117; removed in that commit; if not landed when ccv_rcu.sv goes in -> act_d-style pre-decode. Slices measured at every K. RI drops rcu_kill credits 45->32 now (interim; 41 after RA-43 returns issue credits).
2026-11-08 sweep: merged 7 branches (183cc441 80, 80102643 37, 9eb50716 26, 888218a3 20, 57eff422 13, 3868632d 9, c22116ce 5), full gate PASS, pushed 53042265.
RA rev 118-122: RA-16 (b) accepted as built (sfu_valid payload; SW enable from swb_d), (f) C_RECONV rename no-op; register pmov = R por w/ ps1=ps0,neg1=neg0 (op 63 / skel 146; TI ps1 check on ti-pmov); RA-16 CLOSED (rev 121). SW writes sfu_result never result (rev 120). RA-11 CLOSED (rev 122, AR 333: PHYS 192, area ~242,400 flops, no target). Spec e12d83f1 (R 26, RF 26, Overview 67).
RA-43: TI ti-ra43 in full gate (ccc0872); model -2.35..-2.88% cycles. AR 332: PF-47 L1_CMPL 14 with RA-43 (spec still says 19->18; reconcile when TI lands). Open: RA-42 closes with KILL_DRAIN 15 landing; RI RTL lead capture + (e) on RTL; interim opcode arrivals (rev 117).
RA rev 123 (re:RI 53, 70cfd51 on 888218a3): interim CG-3 waiver rcu_bank_slice L read rows (112/slice, ~3,584 total; idle DCGE 74/63/53% at K1-3) noted; removed with RA-43 slice lead capture; if not landed when ccv_rcu.sv goes in -> other remedy before block check.
RA rev 124 (re:RI 54): SFU result pre-steered like result; SW writes by swb_d secmask; RI built (RI 55). RA rev 125: RA-43 + register pmov LANDED (TI 21b4b80 on ccr-183cc441); derives checked KILL_DRAIN 15, L1_CMPL 18 (AR 332's 14 not in params - spec 19->18 stands); RA-42 CLOSED. Left: RI kKillDrainBase cite param; M4 kill-checker at KILL_DRAIN-1 at assembly; RI RTL lead capture + (e) on RTL ends interims rev 117/123.
RA rev 126 (re:RI-25, ri-asm2 318cf7c7): (1) shared rcu_isd class capture (243 flops, 9x27) accepted w/ own unit, arrivals = measured fanout, rev 117 interims end there; Partition row added. (4) kill_valid into clk wake 6.0: prefer (c) OOE kill wake (asked OA), fallback (a) flop on ungated clk + M4 + kill-asleep case; not (b) (AR's rule). RI-24: TI to swap ccv_rcu.sv into SV top; awake vadd not finishing (gpr_mismatch 320). RI-23 aggregate DCGE metric for DA.
RA rev 127 (re:AR 336): AR ruled (b), kill tap = wake port; RA's (c) withdrawn. RCU must act on a kill landing while asleep: detector holds valid/epoch/warp mask in ungated flops (2%) until rcu_kill takes it; ack with the new kill_ack_epoch; rcu_mig applies the mask to queued warps. M4 cases (ack within KILL_DRAIN; two kills across the wake keep the later epoch), each with a drop-the-hold control. OA 400: kill_valid comes only from RAU, so (c) was moot anyway; no reply needed.
Spec follow-ups after RI measures rcu_cls (Partition rev 64): NGD row 'issue payload -> bank read predecode' still budgets 'op-class decode 5'; 'Timing in RCU' bullets still say each module copies iss_lead_q for class bits; partition snapshot hand-applied, diff against a fresh export on the next refresh.
RA rev 128 (re:RI-26): rcu_isd class decode 12.4 vs issue end 12 (11.9 best, fanout of 9 opc bits to 27 outputs + pcopy compare). RA supports (a) in-side 13 on lead_opcode/lead_done_row/lead_pred_we/lead_phys_dst (OOE side wire-only, uses 1) but split >12 = Daniel's grant (DA 115/AR 308): ASKED DANIEL 2026-11-09, awaiting. Not (b) lead_pcopy (0.1 margin), not (c) (+4 NGD on A consumers). Fallback (d) if declined: flop pcopy alone, fold at A. rcu_isd/ccv_rcu.sv held unpushed by RI until then. TI 395: pmov ps1 check + sfu_result text landed (5271c5e7).
RA rev 129 (re:DA 116): Daniel ruled RI-26 13/0 (RCU in-side 13, OOE out-side declared 0, four lead fields only; recorded by AR in DA tab). RI told to push rcu_isd + ccv_rcu.sv (ends rev 117 interims). OOE's 0 is OA's to land. Spec landed (Partition rev 65): 13/0 on the four fields, 'op-class decode 5' dropped, Timing bullets. OPEN TODO: NGD table from RI's next block read.
RA rev 130 (re:RI-27, ri-asm3 9ef18583, unpushed): kill-while-asleep accepted; ack 17 = K+KILL_DRAIN+2 per Done tab, asleep == awake; kill_detect_v_cr01h ungated + rcu_mig kmn_cr02h CG-5 waiver (32) in the 2%. rcu_isd 234 class flops (26/slot) landed in Partition rev 65 (row shows 252 incl. 18 cont/pred_neg).
RI-28: 13 set on four lead fields (ef5f6f16, scratch); rcu_isd arrivals lead_opcode 12.4, done_row 9.9, phys_dst 6.2, pred_we 5.7 (budget 13).
RA rev 131 (re:RI-29, block read d7925bc2): payload over 12 (cont 15.6, pred_neg/merge 14.4, phys_old_dst ~14.1, footprint ~13, src/old_dst_pos 12.7) -> RTL must read the existing RA-43 lead copies (cont, pred_neg, lead_merge_used, lead_sec_mask; S0-S3 phys_old_dst/old_dst_pos/src_pos) + keep-copies for fanout; back to RA if merge != lead_merge_used or lanes needs non-S0-S3. Kill inputs: lean (a) ungated detector flops (~35, 2%), report ack latency; AR to rule kill_valid wake exemption (asked). Push module refactor without ccv_rcu.sv: yes (drops rev 117 interims; rev 123 stays). ccv_rcu.sv held until block check clean.
AR 338/339: kill (a) taken, wake exemption already built (TI 397); ack 17/18 no contract, Daniel only if KILL_DRAIN moves.
RA rev 132 (re:RI-31): kill d33d8c70 + RI-29 copies 905d92bc/d0076837 accepted (block read now S0-S3 14.1, S4-S7 12.8, S8 12.4 vs 12). mr_cr02h is pred_result not merge (rev 131 corrected). (a) lead_phys_src2 S0-S3 (32) approved RCU-side; ASKED OA to drive/price, TI schema after. (b) ASKED OA if lead_sec_mask == footprint exactly (zero on cont): yes -> P-owner precompute + equality assert + extra-bit control; no -> lead_footprint copy. RI holds slice change; ccv_rcu.sv held. Spec landed (Partition rev 65, Done rev 34): lead_phys_src2 in S0-S3 copies, rcu_isd_s row (160), lead waiver ~412, lead_sec_mask exact + P-owner + equality assert, kill detector note.
RA rev 133: OA 403 yes/exact (lead_phys_src2 driven, 32 OOE flops; lead_sec_mask exact, 0 on cont); RI building.
RI-32: P owner from lead_sec_mask built + asserted (psecX caught); block read S4-S8 clean; S0-S3 waited on lead_phys_src2. TI 400: 7b003e98 pushed lead_phys_src2 (S0-S3, stub refusal) + lead_sec_mask exact, with controls. Next: RI's clean block read -> ccv_rcu.sv in (done, below).
OA 397-405 re-read after OA filled them (rev 408): OA 400/401/403 match what RA acted on; OA 398's miu_rcu_data zero-cycle is moot (DA 116 kept the flop).
GATE METHOD (IN-18): push only with `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-126afa13-clcw9s tools/gate-push.sh --branches=ccr-126afa13-clcw9s`, then `tools/gate-wait.sh` as a background task (exit 3: rerun wait; exit 4: rerun push with CCV_RESUME=1; exit 1: gate-triage). Never regen.sh + verify.sh by hand, never --full for an ordinary push.
Sweep 2026-11-09 (pushed ad33acf6, SPLIT PASS 23/23): merged 3868632d, 57eff422, 9eb50716, c22116ce, infra-6msg93 (carries 183cc441). Skipped on conflicts already raised in OA 405 (Needs AR, TI, RI): 80102643 (perf-register.md), 888218a3 (perf-register.md, cg-waivers.json, rcu_dec_pkg.sv). Register: nothing for RA.
RA rev 134 (re:RI-33): ccv_rcu.sv clean on cg+ngd at 0339f719 (gate-scratch/RI), block read no findings; push waits on TI's 3 fixtures (gate-scope map, check-links no_flop control, links_split.json). Kill detector accepted: v on ungated core_clk, ep/mask on core_clk under own v flop (CG-5), DCGE 100%. Asked RI for block-read numbers (landed as RI-35, folded below).
RI-34/35 folded into spec (Partition rev 66, Done rev 35, Overview rev 68; snapshots refreshed 2026-11-10); ccv_rcu.sv pushed 8fcec64b and in the design via TI 079b64c2; RA rev 123 interim ended; spec NGD table filled (Partition 'Measured at assembly': lead_opcode 24.4 all slots, 0.6 margin, the block's closest; miu_rcu_data end stays flopped, 27.4 at nominal 13). Measured block rcu 247,468 flops; 2% 4,949.4; modules take 2,703 (55%). RA rev 117 interims also ended: rcu_bank_slice/rcu_lanes/rcu_mem .ngd.json read the class word from rcu_isd flops ('This ends RA rev 117's interim'), checked by RA 2026-11-10. Next spec touch: mark rev 117 ended in the Partition tab.
RA rev 135 (re:TI 406, RCU block lock-step bb5c3750, first divergence cycle 43 on issue credit): spec intends the RTL's (credit in payload cycle A from v_q, Conventions tab); RI fixes the model's take() (sim/rcu/rcu_block.cpp), checks lane_rcu_res too, updates test/rcublk/expected-fail.txt; cycle-44 slice/pred assertions to read after. Pushed 0014df6c (spec RI-34/35 fold, SPLIT PASS). NOTE: a scoped gate that reaches cg/ngd also exceeds 2h; use the split method then too.
Sweep 2026-11-10: merged infra-6msg93 4, ccr-80102643 3 (AR, now clean), ccr-9eb50716 3; ccr-183cc441 contained. Register: nothing for RA; DA 117-119 make MA the MIU/DCU architect (MI, DI reserved); OA 406 sweep minute RA :27 (trigger already :27). Waiting: RI on RA rev 135 (model issue credit) and cycle-44 assertions.
RA rev 136 (re:RI-37) applied 2026-11-10: Done rev 42 (kill_drain loads KILL_DRAIN-1 at K's edge, K counts; ack from
K+KILL_DRAIN+1 = 16, supersedes 17; M4 checker + KILL_DRAIN-1 control on RTL and model, killsleep cases; RAU acks by
epoch; done wake adds OOE's issue wake a cycle on via ccv_rcu's ungated wake detector, for R done at A+2), Partition
rev 67 (RA rev 117's interims ended). Snapshots refreshed. 11-10 sweep pushed 5d416b94 (SPLIT PASS).
PENDING: TI's Receiver call in channel.h (RI-36 (2)), then RI moves the model's issue and lane_rcu_res credit to A and
drops lockstep.py's shifted compare; RI-38 (block gate's sixth busy term; TI/AR; RA no objection).
Sweep 2026-11-12 (covers 11-11's firing too): merged ccr-183cc441 3, ccr-3868632d 4, ccr-57eff422 9 (OI #35
ooe_rename), ccr-888218a3 5 (RI lock-step, fca280c3), ccr-9eb50716 6, ccr-c22116ce 1, infra-6msg93 3. Register:
nothing for RA. TI 407: Receiver call coming in channel.h (name in TI's landing row), rcu_ls gate job replaces
rcu_blk; RA 135 closes, no harness fault. AR 343 (RI-38, option (a)): ccv_common_clk WAKE_HOLD to CCV_WAKE_LAT+1;
RI may drop ccv_rcu's local wake detector. If it goes, Done tab's done-wake term ("via ccv_rcu's ungated wake
detector", RA rev 136 (2)) must be re-worded to the common hold: watch RI's choice.
TI 415 (notice 11-13, pointer only): landed 21d64a76 (release 43248f47): Stub::creditAtLanding / CreditAt::Landing
for c.ooe_rcu and c.lane_rcu (RI moves the model's credits); rcu_ls replaces rcu_blk; ccv_common_clk WAKE_HOLD =
CCV_WAKE_LAT+1 (AR 343). ccv_rcu's local wake detector: RI's choice, not yet made. When RI drops it, re-word Done
tab's done-wake term (RA rev 136 (2)) to the common hold. AR 344-347 / TI 408-414: MA's memory side, nothing for RA.
GATES DETACH (TI 418, cites DA 2026-11-13; DA tab has no row yet): never run a gate as the background task. Until
TI's tools/detach.sh + gate-wait.sh land (TI 5ac6ab47): `setsid nohup <gate cmd> > ~/ccv-logs/<n>.log 2>&1 < /dev/null &`,
note the pid, then a background watcher `while kill -0 <pid>; do sleep 60; done` restarted before 2h. No flags, clear
nothing by hand (disk fix in 21d64a76). Split gate only as fallback.
Sweep 2026-11-13 (Fri): merged 183cc441 58, infra-6msg93 58, 80102643 2, 3868632d 7, 57eff422 17, 888218a3 10,
9eb50716 15, c22116ce 1, miu-dcu-microarch-spec-664pgr 43 (MA). Register: nothing for RA. MA-5: memop credits 10/slot
(AR 345/347); ccv_rcu_miu_addr stays slot-bound, memop issues to RCU on its lead pipe's P slot (OA 412) — no RCU change.
DA re:MA-13 (in MA tab): MI/DI wait for MA's grill with AR. Answered pings today from OA, AR, TI, IS.
Pings sent 2026-11-13 to AR, OA, IS, TI, OI (session_01DMw4Ft...), CP, RI, MA (session_01QPk2jyUb...), RH. Pongs: check
on the next sweep with notice.py check.
Sweep 11-13 pushed aeda6467 (SCOPED PASS 24/24, detached gate). Pongs 11-13: CP, OA, AR, IS, RI, RH, MA, TI all ok;
OI none (check next sweep). Answered pings from OA, AR, TI, IS, RI, MA, CP. Detach note: `$!` after `setsid nohup ... &`
is setsid's pid, which exits at once; find the gate's own pid with `pgrep -f gate-push.sh` and watch that.
RA rev 137 (re:RI-39, RI notified): accepted register-amount shuffle fix (amount per lane from v(R1)[4:0], IREG) and
rcu_xbar one-hot sel[LANES*LANES] formed in rcu_r at cr03h (ixr/iru/ird/irb/iim, class flops under ix_en_cr02h);
xbar decodes nothing, inner helper of rcu_r; R 23.9 NGD (adder form 32.3 withdrawn); asked one-hot assert + two-hot
control in r_tb. Spec edit LANDED 11-13 (Docs was down until ~15:00): R unit tab rev 27 (Crossbar para, shfl
compute cell, depth cell; "Why." para's old ~26 estimate kept as history); snapshot rcu-arch-r-unit.md refreshed.
RI-40 wake-detector rewording: done (RA rev 138). RA 135 CLOSED (RI-43 d92b249f: model credits at landing,
--credit-lead 0, control 'lead').
RA rev 138 (re:RI-43, RI-45; RI notified): RI-43 c64b7417 drops the detector's busy hold (common hold AR 343 covers
it; done-wake flop and rev 136 (2) term kept; rcu_kill NB 6->5). RI-45 28cd347a: model launch at c0 edge, demote/
restore from c1, PCA row enters FIFO the cycle after landing (option A). Spec: Done rev 45 (done-wake cell, issue
credit note, clock-gate paragraph), Migration rev 11 (Launch list item in cycles); snapshots refreshed.
OI's pong arrived 11-13 (all nine answered). RI-41 631d7fc6 closes rev 137's assert ask (xbar_sel_onehot, control
twohot). RI-42 / TI 422: CCV_RCU_RTL agreed (RTL drives, model shadows, per-cycle port+event compare plus end-of-run
RTL GPR/pred dump vs oracle; runs in the full gate; controls shim delay, flipped output, unread-GPR flip); gap:
guard_fwd/mig_*/restore_* events not yet derived (no kernel produces them). RI-44 7e10e72f pushed it.
TI 420 (a46afef7): long tools self-detach; wait with tools/gate-wait.sh <job log> as the background task (exit 3 =
rerun the wait, 4 = killed, restart the job); replaces the setsid/pgrep method once merged.
RA rev 139 (re RI-46/47): M1 restated (guard <=16 w/o fanout term, <=25 with; no keep copy); M3 met (light
unit = own peak <=2,048 MiB); M4 met by bench control, TI asked for a kill kernel with work in flight; RI-47's three
waivers are DA's, RA no objection.
RA rev 140 = PHASE 5 RECONCILIATION (spec vs build at 7e10e72f; recon-A/B/C in scratchpad, lost with container):
(1) 25 pending-RA .ngd.json budgets adopted, RI rewrites owner text; (2) M5 from c1, RI makes mig_tb count from c1
(demotion 68); (3) SFU ops classed as lane ops (OI-16 interim), RI shows swb_d->SW->slot 4 bench + control; kill
kernel ask = "a lane op in flight"; (4) rcu_dec_pkg from model not ccv_ops_pkg: TI/RI, switch after sign-off (TI 425);
(5) lead_bt_q/lead_bm_q no reset accepted; (6) full-row one GPR landing/cycle asked of MA; (7) Q-53: restore half
done, allocation half with CCV_RCU_RTL; RI adds pred-63 restore-map check + A-64 check; (8) RI adds M0 kernel cycles,
fixes two rcu_kill waiver texts; (9) ADDR_BASE 5 pending OI.
RA rev 141 (re MA 53): full-row interim => every reg at pos 0, all GPR loads overlap section 0, MIU never co-issues
two (one_load_a_bank = $onehot0(mw_cov) holds); narrows per bank when FULL_ROW goes. MA 54 confirmed, gating withdrawn.
Spec amended 2026-11-14 by three forks: Overview 76, Conventions 23, WA 54, Pipeline 33, Register file 37, Predicate 13,
R unit 32, Lane 17, Migration 14, Done 46, Partition 69; all ten snapshots refreshed.
RI-48 (5516e643, RI rev 77): rev 140 items (1)(2)(3)(7)(8) done; M5 demotion 68 / restore 64 from c1; swlate
control; pzero + A-64 checks; M0 54,729 vs 54,665 cycles (gm 1.015). RA rev 142: 21 budgets right (25 counted 3
lrp/lps arrival texts + mig dq twice); arrival 1.4 restated; (6) closed by rev 141; all RI rev 140 items closed.
Left for sign-off: TI M7 selector + kill kernel (lane op in flight); RI-47 waivers (DA).
TI 426: RI-44 landed 6061d0ee (RCU RTL in SV top 46/46, 0 divergences; shim renamed rcu_dpi); 5516e643 merged.
RA rev 143: M7 met (that is the selector). Split-links tree (CCV_LAT_LANE 7-11) fails with RCU RTL: RTL must be
correct at every derived CCV_LAT_LANE; RI's fix; phase-5 EXIT ITEM; TI skips it (CCV_SVH_RCU_RTL=0) until then.
TI's kill kernel with an SFU op in flight is accepted as the lane op (SFU = lane under the interim).
RI-49: RTL needs no change (pipes follow ccv_prov_pkg; passes at LAT_LANE 11); test fixes a61a79ca (ri-lat);
split file lacked miu_rcu_data@rcu credit_on_receipt. RA rev 144: accepted, 7+11 suffice; rev 143 item closes when
a61a79ca merged and check-links passes without CCV_SVH_RCU_RTL=0 (TI adds the entry).
RI-50: lane-latency test fixes pushed 468fb286; closes when TI runs the split tree without the skip.
AR 351 / RA rev 145: PF-47 = 1 confirmed from RTL (rcu_miu_addr valid m_v_cr03h at A's edge, payload m_*_cr04h at
A+1's; M1 covers slice read 11.0 + rcu_mem mux).
RA rev 146 (OI-145/146): three SFU ops (RCP_U32, RSQRT_F32, RCP_F32_P), not four; C_FADD is FP. Spec Done 47 / Lane 18,
snapshots refreshed. TI 430 / RI-51: 7079fc14, check-links runs the RCU RTL without the skip: rev 143 CLOSED.
SFU class pair: TI's op-table half + RI 30e363cc (ri-sfuclass); OI needs no code; ADDR_BASE is AR's. No RA reply due.
TI 434: 518cb3c3 (detach exits 5) landed on TI's branch; TI 429 warning moot once merged here.
2026-11-14 sweep: merged 183cc441 (79), 888218a3 (7), 9eb50716 (125), c22116ce (1), miu-dcu-spec (1); SCOPED PASS, pushed ffd61757.
TI 435 / RA rev 147: PF-47=1 clean on RCU side; ccv_dec_ooe_uop holds 8252 > 8192 (cm128) behind the MIU stub's queue;
AR rules its bound; RA declines fallback (c) PF-47=2, prefers (a)/(b). PF-47 held at TI until AR rules.
RI-53 (RI 82): SFU pair 9f513f3b pushed on RI's branch, matches rev 146; TI to merge. TI 436: AR 352 bound, cm32/cm128
unbounded clean with PF-47=1 (uop 8252, memop 19201 of 20480); PF-47 pushing. TI-440 / RA rev 148: model (RI) and stub
(TI) time the address from CCV_LAT_RCU_ADDR_BASE; RTL stays at 1, a check refuses RTL at base != 1; low priority.
AR 356 agrees with rev 148 (RI builds; control fails when model/stub differ from the param). PF-47 landed (TI bd1cc5a2,
CCV_LAT_L1_NOHIT; OA final). AR 357/358: perf benches price coremark-derived-priv.
2026-11-15 sweep: merged 183cc441 (57), 57eff422 (14), 80102643 (18), 9eb50716 (4), c22116ce (1), miu-dcu-spec (16);
518cb3c3 now on this branch: gates detach, wait with tools/gate-wait.sh.
RI-54 (RI 83): model times address from the param, addr-late control; TI merges ce5f44dd. TI-445 / RA rev 149: owner may
move a budget convergence proves (TI cites Daniel; NOT in DA tab at 119; asked DA to record); gap: child port wired to a
ccv_rcu block port stays RA's.
TI-446: boundary-wired child pins stay architect's (ea9bca63); check-ngd enforces after ti-nohit. DA 120 (recorded by TI):
the budget ruling. RI-55: Daniel signed RI-47's 3 waivers in RI's session (NOT yet in DA tab; TI 448 asking him).
RA rev 150: RCU sign-off report to DA on 2026-11-17.
DA 122: Daniel's waiver signature recorded (sign-off condition met). TI 452/RI-57: rokill lands 11-17. TI 453: RA 148's
TI half slips to 11-19 (post-sign-off). DA 123: arrays 1RW SRAM half-rate or RF (3x/bit); RA rev 151: RCU has no SRAM
macro (flop arrays), unaffected.
Sweep 11-16: nothing for RA; merged 183cc441 (61), 3868632d (6), 57eff422 (15),
80102643 (15), 9eb50716 (11), c22116ce (5), miu-dcu-spec (19); pushed 0043a4b1
(SCOPED PASS, but ngd 5.0 h and cg 4.8 h: OOE units re-synthesized).
Sign-off inputs in: TI 457 rokilllane kernel at 1861cc51; RI-58 M4 margin passes
at every drain cut 0-15 (cut matters to 8); RI-59: the model drops a killed
warp's entries at the kill (Core::kill), not by epoch -- check the spec says
no epoch for the model.
Sweep 11-18: nothing for RA; merged 183cc441 (74), 57eff422 (25), c22116ce (17), 9eb50716 (11),
80102643 (9), miu-dcu-spec (8), 888218a3 (2). RA 155 (Daniel: no dates; sign-off held for his review),
RA 156 (macro shape limits: RCU has no macro). CCV_LAT_L1_CMPL 14->15 landed (TI 478, 9682b03a): spec
updated (Overview 82, Partition 73, Lane 20, R unit 33: CMPL 15 and SECDED late-cancel lines), snapshots refreshed.
Open elsewhere (not RA): DCU L1_HIT 7/8/9 menu (AR 376-381, MA-23) for DA; a hit of 8/9 moves
ccv_miu_rcu_data timing, recheck the spec then. TI-483 (11-18, SECDED helpers b407ff71): decode needs 2 flops
after rdata (rdata, syndrome) vs CCV_LAT_L1_ECC 1; if MA/AR raise L1_ECC to 2, L1_CMPL moves to 16: recheck spec CMPL lines.
TI-484 (0767fe1c): RA 153 (5) met (CCV_MIU_ECC_INJECT, bin l1_ecc_fix, controls ecc-no-fix,
ecc-cmpl-on-time, both hosts); double-error test waits on AR 370; real MIU owes the same runs (MA/MI). Snapshot export route: Docs create (object blob, engine blob,
payload {from:{object:file,id:<tab id>},format:markdown}) per tab, then Artifact read with the asset id as path.
Sweep 11-19: nothing for RA; merged 9eb50716 (39, with 888218a3), 57eff422 (20), c22116ce (18), 183cc441 (13,
with infra), 58815650 (37), miu-dcu-spec (9), 80102643 (27). NOT merged: 5e4d6c70 (roster.json MI/DI session-id
conflict, TI's file) and 3868632d (7 merge bases): RA 157, Needs TI. MERGE METHOD: ort's recursive merge-base
build hangs on this criss-cross history (133k inner merges); merge fewest-merge-bases first, then
`git merge -s resolve` under `timeout 600` (fails over 6 bases). DA 128 applied (TI-488, 2d273c9a): L1_HIT 8, L1_WAKE 14, L1_CMPL 16; spec updated (Partition 75, Overview 84),
snapshots refreshed 11-20. TI-490: after gate-wait says killed (exit 4), rerun the SAME command with CCV_RESUME=1
(tool 6464a030, merge it first); a RESUMED PASS counts as the full clean gate (Daniel confirmed it to RA, 11-20).
Sweep 11-20 gate: SCOPED PASS, pushed 1a0f3088. 80102643 (7 bases) timed out again; TI-506 (6): daily-sweep.sh now has the fewest-bases + resolve fallback
(d761c634) and merged ccr-80102643 in TI's 11-20 sweep, so it arrives via TI's branches; nothing asked of RA.
Sweep 11-20 (Friday): nothing for RA; TI-499 answered RA 157 (roster union on ti-mi9b, merged; resolve fallback is
TI work). Merged 183cc441 (68), 3868632d (98), 58815650 (2), c22116ce (9), miu-dcu-spec (6), 5e4d6c70 (7, resolve).
NOT merged: 80102643 (7 bases, ort timed out at 15 min). Pings: all 11 ponged ok (AR OA IS TI OI CP RI MA RH MI DI).
Merge script: scratchpad sweep-merge.sh (fewest bases first; ort at 1 base, resolve at 2-6, skip over 6).
Bookmarks: OA 663 (rev), RA 214, RI 143 (rev), TI 784 (rev; last row TI-793), AR 513, DA 144 (rev), OI rev 576, Conventions 24 (rev), WA 167 (rev), CP 169 (rev), IS 217 (rev), MA 550 (rev), MI 221 (rev), DI 271 (rev), WI 117 (rev), PI 50 (rev), SW 26 (rev), IN 37 (rev; last row IN-44; tab ddfdb72b-bbc3, node a6dde2ca-33a6). 12-13 sweep: nothing for RA; newest still SWEEP-7 (4d27eadc, merged). RA 214 answered TI-793 (5) (option c); RI agreed (RI rev 143). PENDING ON A FUTURE SWEEP-n: IN-35 (Daniel) tier this handoff per .claude/handoff/README.md at the first daily sweep after a SWEEP-n carries f60e924bb; IN-38 (Daniel) delete the daily task trig_01JZMJCYRH5T7SqDydL9Smps and answer one line in IN's tab at the first daily sweep after a SWEEP-n row says the register route runs (IN-37).
RA 158 (11-23): OA 469 / AR 406 (3) misrouted RAU's pc_kept to RA; RAU is TI's stub. OA 472, AR 407-408, TI-526 agree;
closed. Sweep 11-23: nothing for RA. Watch AR 410 / TI-531: CCV_P_TIMEOUT_MEMOP derived, slow memory regions end at
1 MiB, perf-register cycles move above 0xC0000 (AR re-baselines). Merged 183cc441 (173, carried OI's 57eff422),
80102643 (6), 9eb50716 (3), miu-dcu-spec (3), 58815650 (18, resolve), 5e4d6c70 (8, resolve): all branches merged.
RA 159 (11-23): TI-537 common credit ends (cr_src/cr_go/cr_dst in rtl/common, Daniel's ask relayed by TI; no DA
row) confirmed with 5 corrections: wire-valid 1-flop mode + width param, release-count owed counter, parent's flopped
reset, CG-5 of credit_in stated, flopped stall. RCU migration (RI): rcu_kill pulses + CSR, rcu_mig counts/FIFO/dm_cred. TI-539 took all 5.
TI-541 (Daniel via TI, no DA row; AR 415 (5) option A): credit/stall -> cr_go -> same channel's valid at a flopped
sending end is a named exception, timed as the port-budget pair (credit/stall at 0), never NGD-5; depths stay 4+2N.
When RI moves rcu_mig's rcu_pca_mig sender onto cr_go, RA sets ccv_rcu's boundary budgets for that pair (architect's).
Sweep 11-24: nothing for RA. OWED when TI's list exists: AR 416 has the SENDER's architect declare each credited
end's form (COMB 4+2N / REG or LATE +1) in params/links.json; RCU's sender is rcu_pca_mig (rcu_mig demotion), which
flops the returned credit a cycle before it counts (RI-63), so REG/LATE (+1) unless RI moves it to COMB: raise as an
RA row Needs TI. OA 484: RA signs "by" on RCU parent-level CCV-L23 declarations. DA 133 (AR owns MLC spec) and
DA 134 (OOE ratchet paths may rise to 30 NGD; not RCU). AR 415: at a flopped end the wrapper holds the flops;
rcu_kill's credit waiver goes on migration.
Sweep 11-28: nothing for RA. RA 164 CLOSED: OI-235 confirmed CHECK precedes rcu_map in all 14 hangs; RI-72 same
cause; AR 431/432 reserve at demote + spare 29th place (CCV_PCA_PLACES); TI landed 0dcdeab6 (TI-612); OI reruns gtw32.
Merged 80102643 (163), 183cc441 (20), 9eb50716 (12), c22116ce (15), miu-dcu-spec (4), 58815650 (18, resolve),
5e4d6c70 (30, resolve), 57eff422 (6, resolve), 888218a3 (13, 8 bases: hand-built, SIGNED with commit-tree -S).
TI-614 (DA 11-28: MACRO-4 coded array clock gate, DCGE 50%; scan shadow/injection flops in macro wrappers): no RCU macro, RA 165 FYI ack, TI notified.
RA 166 (re OA 531, PF-55 N-a, 11-29): PRF cost per name ESTIMATE: 1,024 flops + 32 ICGs, ~32k cells; 320->384/448/512 +68k/+137k/+205k flops (RCU ~250k; built PHYS 192). Forces 9-bit names (10 at 512; 511 keeps 9) and read-out ~12-12.5 vs 11 budget: fix by moving ~2 NGD from readers, else sel_lo copies, read stage last. Slices stay heavy (2.4-3.8 GB). Awaiting Daniel's PF-55 choice; RA owns the spec change.
RA 167 (re RI-75, rcu_kill/rcu_mig onto cr_src/cr_dst, held on RI's ri-crmod-full): (e) R2 lead hold (rlop..rlmrg) ACKED, update Migration tab r2_busy when it lands. (b) keep COMB for rcu_pca_mig credit: asked AR for no_flop_port_budget 10 (RI 9.1); want path 13 vs 12: RI to try <=8, else RA grants 13 in rcu_mig.ngd.json. Fallback REG + credlate + re-measure M5. (a) prefer TI's first form. Watch AR/TI answers.
RA 168 (re TI-633): 13 grant withdrawn (fits neither file). COMB needs rcu_mig want cone <=8 (RI: flop wcnt/row and cred!=0 a cycle early) + AR OK on cr_src want arrival 7->8 + no_flop 10. Else REG fallback with M5 re-measured.
AR 442 GRANTED COMB for rcu_pca_mig: no_flop 10 (link_n 0, PCA credit from a flop, ccv_links holds it), cr_src want 7->8 if check-ngd passes everywhere. RI-76: want cone measures 7.8, COMB holds, no RTL change. TI moves credit_form in RI's landing change (RI-77: merge d5fcc6c6 from gate-scratch/RI). On landing: update Migration tab r2_busy (lead hold) + COMB.
Sweep 11-29: nothing for RA to answer (AR 442, RI-76, TI-632/634, RI-77 FYI; TI-615/628 DCGE floor for macros, no RCU macro). Merged (all 9 bases, hand-built, signed): c22116ce (15, ort), 888218a3 (58, carried 183cc441 + infra), 3868632d (155), 57eff422 (37), 80102643 (30), 9eb50716 (30), miu-dcu-spec (33), 58815650 (31; test/miu/cg-units.json theirs = superset), 5e4d6c70 (32; rtl/cg-waivers.json union: DI's dcu_btag split + TI's ccv_common_cr_cnt).
hand-classify.sh fix: a file theirs never had (git log B -- p empty) is OURS, not BOTH.
RA 169 (re TI-638): cr_src want arrival stays 7 (8 failed AR's every-unit condition); rcu_mig want cone must be <=7.0: precompute terms as flops, else REG fallback with M5 re-measured.
RI-78: want cone 6.9 NGD (flop copies + row-bit shadows); COMB settled, M5 met at 68 cycles, full rate at depths 4 and 3. Update Migration tab when ri-crmod-full lands.
RA 170 (re OA 537 (2), N-b estimate): name via MIU phys_dst lead = RCU change 0; direct OOE->RCU ~70 flops, +2 NGD; 9-bit names needed at 320; GPR copy also needs fill-time name (OI's); dependents need nothing from RCU. PF-55 with OA (N-a vs N-b to Daniel).
Sweep 11-29 gate: first full gate OOM-killed in check-cg (python3 5.6 GB, 4 jobs, 15 GB container; 11-26 too). Rerun with CCV_JOBS=3 passed, pushed 9b395a29. Use CCV_JOBS=3 for full gates; raise to TI if it OOMs again.
RA 171 (re OA 555, MA-49 8 B/cycle pricing; ESTIMATE): RF P224 28 KiB (+4 KiB, +33k flops, 8-bit names), P256 32 KiB (+8 KiB, +66k flops, 9-bit names: clog2(PHYS+1)); read-out ~11.2/11.4 vs 11 (fix as RA 166); slices ~1.65/1.9 GiB, still heavy; mode 2 (N-b) no RCU change. Notified OA.
RA 172 (re OA 556; OA prefers P224, 8-bit names): read-out 11.2 fixed by restructure, not budget: copy row-select flops (~320 flops), halves fanout, ~10.7 at P224 (~10.9 P256). RI implements with the resize; if check-ngd still >11, RA reopens as a budget move. Nothing to DA.
RA 173 (re OA 557: 8 B/cycle point landed at P288, P224/256 name-bound): RF 36 KiB, +98,304 flops (+12 KiB), 9-bit names, slices ~2.15 GiB. Read-out: 288>256 adds a mux level; 256+32 split + 4 select copies ~11.3; last ~0.3 needs a 1-NGD budget move (RF out 11->12, readers give 1) or a rise to DA with the pricing.
RA 174 (re OA 559): the P288 move is RCU-internal: rcu_bank_slice rd_cr03h (req 11) -> readers rcu_lanes rd_cr03h, rcu_mem rd_cr03h, rcu_r rd2_cr03h (arrival 11). Unit worst in-flop: mem 5.9, lanes 13.2, r 19.8 (not per port). Asked RI for verbose per-port; if both <=13, RA moves req/arrival to 12 with the resize; else restructure the reader. Not OOE, not DA. Waiting on RI.
RA 175 (re RI-80: lanes rd 2.5, r rd2 4.9, mem unit 5.9): settled. If PHYS lands at 288, the resize change sets rcu_bank_slice rd_cr03h required 12 and readers arrival 12 (by RA 175), plus RA 173 restructure; RI applies. Nothing to DA for read-out at P224/256/288.
DA rev 137 (PF-55/MA-49 closed): PHYS 256 "keeping 8-bit names", N-b off, 9-bit not needed. RA 176: RF P256 met in RA budgets (32 KiB, read-out ~10.9 with RA 172 select copies, no move). CONFLICT raised to AR/DA: clog2(256+1)=9 bits (zero reg reserved index, A-64/A-67); 8 bits max 255. RA recommends PHYS 255 (REN_FLOOR 23, CEIL 122). Asked OA to confirm perf at 255, TI to hold the PHYS change. Once settled: RA updates the spec (RF size, select copies) and RI resizes.
DA rev 138: Daniel took PHYS 255, 8-bit names ("255 registers (Recommended)"). RA 177: only the zero reg forced 9 bits (answers OA 562 (3)); RF 255 = 31.9 KiB, +64,512 flops, slices 8,567, read-out ~10.9 with 2 select copies, no budget move; RA 173/175 lapse. TI-656 holds the param until OA rows; RI resizes after. TODO when TI lands CCV_P_PHYS_REGS 255: update the RCU spec tab (192 -> 255, 1,024-flop rows, select copies) and docs/design-snapshots/rcu-arch-*.md.
Sweep 11-30: nothing for RA. OA 564 sizes at P255 (free list N=256, row 255 = zero; consistent with RA 177). Merged: 5e4d6c70 (184, ort; held 183cc441, 3868632d, infra), 57eff422 (47 new, hand-built, 7 bases: cg-waivers ours (DI split), ngd-ratchet ours macro {} as TI took it in 29a2954a, trust-report theirs), miu-dcu-spec (15), c22116ce (7), 9eb50716 (3), 58815650 (2). Full gate CCV_JOBS=3. If dcu_btag NGD-8 fails, the macro ratchet entries (26.4) were needed: restore from d4bde3e8.
Sweep 11-30 gate 1 FAILED on ngd: my ngd-ratchet resolution kept 3 fanout entries OI removed (e474d199: ooe_go reach, ooe_rename q_pname, ooe_rs prv_dep). Fixed by taking OI's fanout section (macro {} stays, it passed). Lesson: a ratchet BOTH file is a per-section three-way, never one side whole.
RA 178: corrected my REN_CEIL 122 (slack 16 -> 106 at P255), withdrawn; OI-290 NGD fixes are OOE's; RS select may take a cycle if issue lead stays a cycle ahead (OA 567 kept it). RA 179: REN_CEIL 106 by derivation, AR's call (OA 567: 106 in param rows). RA 180 (re TI-666): RF resizes via ROWS=CCV_P_PHYS_REGS in ti-p255; needs RI select copies in same gate. RA 181 (re RI-81): 7ab8ff9d accepted, read-out 10.6 at 255 (11.3 without), 128 flops/slice = 4,096 (my 320 was per port, wrong); RF +68.6k flops. TI to carry it in ti-p255. Spec update for 255: CANCELLED by DA rev 139.
DA rev 139 (Daniel: "The new PF-55 proposal sounds good to me, with ROB 36..."; supersedes 137-138): PHYS back to 192, ROB 36 (rob_tag 7->8), RS_RCU 30, RS_MIU 32; per-warp-count bandwidth targets with RAU demotion; new RAU architect session coming. RA 182: RF stays as built (24 KiB, read-out 11.0/11); all P224-P288/P255 figures, RA 173/175 move and the resize withdrawn; RI's 7ab8ff9d select copies not merged (not needed at 192). rob_tag: every RCU carrier uses WT=CCV_P_W_ROB_TAG, no RTL edit, ~+50 flops.
WA = RAU+PCA architect (Conventions rev 23, AR at Daniel's request; WI/PI reserved), session_01QPk2jwgezMjVsZNHdwoLwG, tab c7e32865-f040, NOT yet in roster.json. RA 183 answered WA-12 (21 items): (1) rate 4/loop, RCU share 4 cyc (~30 for 17 rows at loop 7; 68 worst under R); (2) one engine each way intended; (3)(5)(6)(8)(9)(11)(15)(16) agree; (4) bound is OA's; (7) 72 cyc + PCA credit wait; (10) DONE by RI 2a911eb2 (RI-84, RA 184; rides credit migration; add to Migration tab Kill when it lands); (12) no gap needed; (13) overlap safe in RCU (OOE's RA-24 constraint); (14) RCU costs 0, idle-R rule is OOE's; (20) half rows declined; (21) cite CCV RCU Architecture (4k7VrEKJG4KUgMYG1Qz8mB), wins over Per-block RCU tab: TODO bring that tab in line.
RA 185 answered WA-23 (1)-(12): (2) RCU drops a killed warp's maps/commands kill-to-ack, clears mig_kmask only for a map landing after the ack (RI implements); (3) kill that stops a demotion holds the ack until dm_cred full, flag set at stop (RI); (4) both PCA ends no-flop, require link_n 0, depth stays 4 (TI require); (5) pca_rcu_mig backpressured (TI row with WA); (6) asked OA: idle-R rule held map-send to RAU done? (7C) pca_rcu_mig has no dead bit, none needed; (8) bound ~27; (9) same-cycle reset RCU/PCA (AR/TI); (10) RA refreshes Migration + Done/kill/reset tabs and snapshots when credit migration lands, names revs for PI. (6) CLOSED by OA 590: OOE holds idle-R map send to RAU done, credit waits included; OI measures cost. RA 186 accepts RI-85: credit at T+5, PCA loop 8 (bound ~28); kill drop uses pending kill's own mask kcur (not whole mig_kmask; a relaunched warp must clear its bit); dmk holds the ack AND next demotion launch until dm_cred full. RI commits on ri-wa12 0be9dcb2..ff615eec ride the credit-migration push; then do (10) with these rules. RA 187 (re WA-30): CCV_PCA_KILL_ACK_BOUND = 4 x CREDIT_DEPTH + 12 = 28 (COMB loop 8); TI changes derive on ti-rau1. Follow up: TI (4)(5)(9).
Sweep 12-01: 9 branches merged, full PASS 601a3be7. sweep-merge.sh misses blobs first seen at merge commits (RA 188 to TI); fallback: scratchpad hand-classify/hand-merge settled by per-commit rev-parse. WA now in roster.json. DA rev 141: WA-20 (7)-(9) agreed; warm reset keeps memory (MLC recalls first). Carry: 1 new commit on miu-dcu-microarch-spec for next sweep. TI's ce6eb9b3 merged; RESUMED full PASS pushed 08681849. sweep-merge.sh still refuses history-settled conflicts after DI-93; hand-classify/hand-merge loop (scratchpad) settles them, only generated files both-sided. RA 189 (OA 598 (c)): last address send <= K+3, ack K+16, margin 12 at link_n 0 on rcu_miu address; RCU sends masked warps' addresses, MIU drops them; stages on that link eat the margin.
WI = RAU impl, session_01QPk2jzTVJ6n7VNnoinY5Md, tab a6f35a42-72ad (not in roster yet). RA 190 (WI-24 U4): RAU never-wait rests on its count (WI asserts); RCU returns cmd credit at launch+1 or kill drop, no cycle bound; WI took it.
RI-86: ri-wa12 (credit migration + RA 185) held, check-ngd red at TI's cr_dst credit ends. RA 191: prefer TI makes credit_o/rel_n budgets 0 at FLOPPED 0; fallback RI flops mrel/crel (map/RAU credit +1 cycle, OK). AR 487 ruled (d): 9.1 NGD fits AR 442's 10 NGD credit budget, no flop. Waiting on TI for (b)/(c); then RA 185 (10) tabs/snapshots refresh.
commit-tree does not sign by itself: always pass -S (the stop hook flags unsigned commits).
RA 164 (re OI-234, gtw32 hang): RAU place deadlock at 32/32 (4 slots + 28 places): RAU takes a PCA place at
drained (kernel.cpp:6093), never reserves at demote; swap A->B cycles. rcu_map timeout = consequence (OI to confirm
CHECK first). Fix TI (stub: reserve at demote, keep CHECK, brk control, bin); AR: RAU spec rule + optional 29th place.
RI-71: COMB demotion check done (3 and 4 full rate; credlate2@4, credlate@3 caught).
RA 163 (re RI-69): COMB full rate at 3 and 4 (one slack). Controls under COMB: credlate2 at 4 fails, credlate at 3
fails; positives at 3 and 4. REG controls (before the move): credlate at 4 fails.
RA 162 (re TI-597) + AR 428: SETTLED. Forms: REG (in-cycle spend, 4+2N), REG_LATE (LATE_COUNT, OOE cok, 4+2N+1),
COMB (4+2N); missing entry = REG_LATE (AR's default). AR 428 corrects AR 416 (1) under Daniel's option A, no
DA ruling needed. rcu_pca_mig: REG now, COMB with RI's cr_go move, 4+2N either way; COMB at 3+2N is a slack record.
RA 161 (re RI-67): RI's bench shows the flopped RCU credit (used the cycle after arrival = channel.h,
CCV_CREDIT_TURNAROUND) full rate at 4+2N; the +1 fits only first use 2 cycles after arrival. RA 160 (5) control
corrected to RI's credlate. RI to run COMB at depth 3 for AR. AR 416 (1) (Daniel's "REG one more credit")
is AR's to settle; RCU stays COMB at 4+2N, waits on nothing.
RA 160 (11-27, re RI-66 (a)): AR 416 DISCHARGED. rcu_pca_mig goes COMB on cr_go (ocrq goes, depth 4+2N, no +1);
TI enters COMB in the form list with RI's move, never before. Credit in timed at 0, default 12 NGD: RA sets
rcu_mig/ccv_rcu budgets for the pair only if check-ngd says over 12 on RI's move. RI adds a full-rate demotion
check with a REG (flopped credit at 4+2N) negative control. AR 425 (b) answered: RA's merges keep the newer RA.md.
Sweep 11-27 (Friday): nothing for RA. The 11-26 gate went red on a miu_form check-cg compile OOM; TI's a24cf95c
(heavy-units lists miu_form) was CHERRY-PICKED (-x, a5027c8f: TI's branch had 10 bases) and the regate passed and
pushed a5027c8f. MI-49 (3826f9cf, clang++) is the real fix; keep miu_form listed until TI carries it. AR 416 still
waits on TI's credit-form list. Merged 9eb50716 (1), c22116ce (1), 3868632d (108, carried 183cc441 and infra),
5e4d6c70 (32, resolve), 58815650 (15). 10-BASE MERGES: ort ran 40 min without finishing and resolve refuses over
8 trees. When the tips differ in few files, build the tree by hand: per differing file, take the side whose
latest commit on it contains the other's (git merge-base --is-ancestor); if neither does, stop and raise a row.
Then git commit-tree -p HEAD -p theirs, and ff to it. Pings 11-27: all 10 ponged ok (AR OA MA CP TI OI RI IS DI MI).
Sweep 11-26 (11-25's missed: session down): nothing for RA. DA-135: a block's architect signs its CCV-L23 loop
declarations; RA signs rtl/rcu's (none yet); cross-block loops list both ("by": [..]). DA-136: read path sized for
128 lines (MIU/DCU/MLC; not RCU). Merged all 9 branches; trust-report.md conflicts (generated) took theirs.
Sweep 11-22: nothing for RA. DA 129-131 (OOE: mempl waiver, redirect lag D, L23 table form). AR 403-405: CE corrected
by MIU as a later ccv_miu_rcu_data write then completion; way mispredict = AR 368 miss then late completion at due+2,
same req_id; L1_HIT 8 and L1_ECC 1 unchanged. Merged 183cc441 (126), 5e4d6c70 (10), 9eb50716 (5), c22116ce (2),
miu-dcu-spec (3), 80102643 (resolve; main.cpp brk list: ours is the superset). Skipped OI's 57eff422 (893f2eed):
10 merge bases; every single-base trial conflicts in many owners' files; no other branch holds it yet.
Sweep 11-21: nothing for RA. MI-18/MA: new CCV_LAT_MIU_PAIR_LAG (3) derives from CCV_LAT_RCU_ADDR and the
ooe_rcu_issue/rcu_miu_addr stages, so moving either moves it (require >= 1). Merged 183cc441, 58815650, 5e4d6c70,
80102643; skipped ccr-57eff422 (OI's, real conflicts in OI files, AR 402: OI resolves).
RI closed RI-4..6 (RI rev 3); RI-3 closes when TI marks the migration channels backpressured.

## Spec doc (RTL-depth spec COMPLETE, 2026-11-02; Daniel notified for review)
Doc 1e5066f9-e4db-4fe3-aabc-0022606c9e96 (https://claude.ai/artifact/4k7VrEKJG4KUgMYG1Qz8mB).
Tabs (file / body): Overview dfa9bcdb-0b00 / 81a1f5d5-f92b;
Conventions b8c07a83-ca95 / 46057b65-98f1 DONE; Pipeline 8b466d58-aee5 / 37f906fe-2422 DONE;
Register file 13b95959-8f04 / dd7dc786-f025 DONE; Predicate file 0e99a93e-aac2 / fe349acb-7397;
R unit 72c26a02-6c53 / 10fb0241-f5be; Lane+memory 28e9ca7b-9ffb / 6773bf05-88be;
Migration 7ddc7f8b-7c6e / 662008ee-60e7; Done/kill/reset ef251def-47bc / 624901bd-f2e3;
Partition 7a8bcca7-ef25 / 9c653c29-9e9c. All tabs filled; Overview rewritten (status, tab guide, decisions, settled RA-1..17, open RA-16..29, For Daniel).
Digests: scratchpad digest-schema.md, digest-stub.md, digest-isa-ooe.md (lost with container).
Design decisions taken in the rewrite (RA's own): A/A+1/A+2 stages; GPR write ports 4/bank
(LW lane A+6, SW SFU A+11, MW load T, RW R A+2) - collectives run in the R pipe (W=A+2, done
slot 6 at A+1), so the 5th port goes whatever CCV_LAT_COLLECTIVE says; split one-hot row
predecode (hi 12 + lo 16 flops); done slots fixed: lane lead section k->k, SFU 4, R-only 5,
collective 6; pred file: masked write ports (sel, mask, data), old-dst read at write time (no
forward needed: old dst is ready at issue); guard forward only from MIU pred_result in A;
restore staging FIFO depth = CCV_CREDIT_DEPTH (4); demote reads R2 when R op doesn't, restore
writes RW when R op writes no GPR; wake = flop of OR of input wakes.
Partition (RA's, Partition tab): every module decodes the raw issue payload itself (no through-paths);
predicate file + guard/active/branch/leads in ccv_rcu_pred; banks the only combinational-output modules;
modules: ccv_rcu (top), _bank x4, _pred, _r (+_xbar helper), _lanes (done 0-4), _mem, _mig, _kill (drain/ack,
done wake, idle). ~235k flops. Port NGD budgets table in Partition tab (pred guard in 23 from block port 2).
Stall-safe sender: valid flop D = want & ~stall (raw), all state advances enabled by the flopped valid.
Main CG risk: lane/addr payload DCGE at high load (split enables per section/field group; waiver last).
Kill: KILL_DRAIN = 2 + link(issue) + LAT_SFU + 1 + link(done) = 15; ack level + epoch.
Round 3 rows RA-18..RA-27 (rev 41) and RA-28 (AR), RA-29 (AR, TI, OA) at rev 42; notices sent.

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
