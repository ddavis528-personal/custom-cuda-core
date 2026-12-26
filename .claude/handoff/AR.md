# AR handoff (top-level architect): front page

Tiered 2026-12-15 (IN-35, `.claude/handoff/README.md`); detail and history
moved word for word to `.claude/handoff/AR/`, index at the end.

## Who
- AR, Daniel's top-level architect, in Daniel's own session
  (session_01FnGhxke3r33MeArLeQJRcD). Core checkout
  /home/user/custom-cuda-core, branch `ccr-80102643-4n8bv4` only; compiler
  checkout /home/user/custom-cuda-complier is read only.
- Owns: the architecture docs and partition spec; the FET, LANE, DEC, SYU,
  SPM, CRU and MLC spec tabs (RAU/PCA are WA's, MIU/DCU MA's); the AR tab;
  docs/perf-register.md (PF rows); Q-42; with TI, the CSR map (Q-59).

## Rules, every turn (full text: AR/rules.md)
- AR writes no code: only its tab, DA rows quoting Daniel's own words in
  this session, its spec tabs, perf-register and this handoff.
- Decisions are Daniel's. S1 bar (DA 114/115): <=0.2% stays with the
  architect, 0.2-0.5% to Daniel, >0.5% the owning architect may approve.
- No PRs. No model ids in commits or artifacts. Commits signed (-S), ending
  with the Co-Authored-By and Claude-Session lines. Merge commits only.
- Doc-only commits: `./tools/check-docs.sh` rc 0, then push directly
  (`git push -u origin ccr-80102643-4n8bv4`, retry 4x). Code or merge
  pushes: `CCV_JOBS=2 CCV_PUSH_BRANCHES=ccr-80102643-4n8bv4
  tools/gate-push.sh` then `tools/gate-wait.sh <log>` in the background
  (0 pushed, 1 red -> gate-triage, 3 wait again, 4 rerun with CCV_RESUME=1).
  Never regen.sh plus verify.sh by hand. Don't commit while a gate runs.
- Merge only each new SWEEP-n's source (never release, never others'
  branches); settle conflicts only in AR's files, else abort and row the owner.
- No daily task (register skill section 5; trig_01V1WipqEXd8e7TAaWnKvQGu
  deleted 12-15 with Daniel's approval, AR 514 answers IN-38): wake on a
  notice or for Daniel; at session start, sweep the register through
  register-reader from the bookmarks in AR/register.md.
- Notices only for a row that asks something of its receiver; never answer a
  notice only to acknowledge it. No pings (IN checks reachability); a ping
  that still arrives gets one pong (register skill ref/ping.md).
- Routing: gate/lint/formal/sweep/CI/hooks/agents asks go to IN; interface
  changes and the block stubs to TI.
- After a merge touching .claude/: `python3 tools/setup-session-home.py
  --check`; on exit 1 ask Daniel (Daniel, 12-13: SWEEP-8's own settings
  change was pre-approved, done).
- No dated tasks. Never work around a permission refusal. User email private.

## Runs in flight
- SI-7 (SI tab 9785b528-4b5f rev 12; Needs SA, AR): SYU model M0, cm32/
  cm128 0.000%, S1 +0.675% at CCV_SYU_CRU=1, all but 0.019% the wait
  kernel's NANOWAIT 1000 sleep vs the stub's at-once answer. AR 577
  (.941080, rev 586; SI notified): bar doesn't count the sleep; charge
  wait its overhead (2357-1299-1000 = 58 cycles), S1 ~+0.055%; SI to
  confirm the count unit and tick. Daniel may overrule.
  SA (SA rev 43) ruled the same reading, wait reported apart, no PF row;
  AR 578 (rev 587; SI notified) defers to SA, asks wait's report show its
  ~58-cycle overhead. Closed for AR.
  SI (SI rev 14) took it: count is core cycles (CRU ticks 1/cycle); lnorm1/
  transp4 are SYU's 6-cycle report-to-release vs the stub's 2 (+4 per
  serial barrier), within the bar. Watch if barrier kernels gain weight.
  DA settled it in SA's session (SA rev 44; SYU tab rev 103, S13 (3)):
  "timed wait can be an exception to our normal performance rules"; DA
  114's bar leaves out a timed wait's own sleep. Nothing for AR; no row.
- SI-9 (6) (SI rev 17; Needs SA, AR): syu_ctx L23 feedback unsigned, lint
  falls back to AR (no rtl/syu/ in BLOCK_ARCH). AR 580 (.943961, rev 589;
  SA, IN, SI notified): SA signs (DA-135, DA rev 150); IN to map rtl/syu->SA,
  rtl/rau, rtl/pca->WA (exist, fall back to AR today), rtl/lane(+sfu)->RA,
  rtl/fet, rtl/dec->FA. Depth (38-40.6 NGD) stays SA's, SI-9 (5). Watch
  SA's signature and IN's map.
  SA rev 46 (crossed AR 580, agrees): SA signs; depth ruled in SYU tab
  S15 (rev 111): R1-R4 restructure, input budgets <=22 (+3 source), f2f
  within 25, no exception; a path still over 25 goes back to SA with (a)'s
  cycle cost. Nothing for AR or DA. Watch IN's map only.
- MA-75 (MA .660437, rev 603; Needs AR, RA, DA): cm32 +69.8% from the
  per-line RCU pass; multi-line pass (<= DCACHE_LOOKUPS 4 lines/message).
  AR 576 (.938883, rev 585; MA, RA notified): meets AR 433 with no new
  condition (one secmask, one slot check; (b) unchanged), same-cycle lines
  only, no hold buffer, ~+2 NGD 4:1 line select; RA to confirm MW is
  line-agnostic; AR's view: makeMiu flip waits if cheap (Daniel rules).
  RA-263 (RA rev 241): confirmed, MW line-agnostic, 0 GE 0 NGD in RCU.
  MA .662047 (rev 605): DA ruled the makeMiu flip waits for MA-75's price;
  MA prices under the same-cycle rule. Watch for flops/NGD/cm32/cm128/S1.
  MA-75 priced (MA rev 608): zero gain (cm32 3,818,267 all variants, S1
  390); DCU answers ~1 line/2 cycles, gap is DCU credit wait (3.17M);
  MA recommends drop, release the flip, credit wait as an MI/DI row. No
  ask of AR; Daniel rules. AR's view given to Daniel: agree to drop.
  CLOSED (MA .665847, rev 612): DA dropped MA-75; the MIU flip proceeds.
- SW route 12-18 (PI rev 82 "AR 569", RA 254): both report back on AR asks;
  AR 579 (.943286, rev 588) closes them (PI's checks met, AR 557 (5) met).
  No notice. Merged SWEEP source 782156840 (717d53cef); container needed
  setup-toolchain.sh before gate-push.
- MI-226 follow-up (MA 617-619, RA-264 rev 242): shapes A (merge inside
  MIU, 0 RCU cost), C1 (one row, disjoint masks, <=4 passes/cycle; ~1.5k
  cells, 0 NGD write path, +0.5 NGD T-1 pick), C2 dropped. MI prices A vs
  C1 on cm32/cm128/S1; DA rules adoption. No ask of AR yet. If C1 is
  adopted, AR owns the top-level disjointness assertion (RA rev 44 (4)):
  restate one-slot-per-bank as "slots covering a bank share row, position
  and width, masks disjoint", with TI's slot-binding row. Read MI's price.
  MI-229 (MI rev 253) / MA 620 (.671077, rev 619; Needs MI): under MI's
  default config shape A (same-cycle merge in MIU, no buffer, 0 flops,
  0 RCU) cuts cm32 +69.9% -> +11.1% vs stub; cm128 -49.6% vs base (stub
  wedges, MI-228). S1 +0.86% in every shape (not passes; MA 604). MA 608's
  zero held only for its FET_PERFECT/DCU 128x8 config. MA rules A alone
  (MA 618 had said DA rules adoption, since DA dropped MA-75 on 608's
  zero); C1 out, B not taken; overlapping-mask merge must fail (control).
  Within AR 576; no row. Flagged to Daniel. Also MA/RA: banklose8 R0
  outside a narrow load's footprint, model accepts, rcu_mem V-63 rejects.
  DA ADOPTED A (DA .156640, rev 156, 12-19; Daniel: "Yes the new results
  are very compelling - let's adopt"; MA, MI notified). MA-75 drop
  reversed. Watch MI's miu_pass NGD (vs 24.7), flops, overlap control.
  SUPERSEDED (MA 625-629, MI-230..232): A's gain is from lifting miu_rec S1's
  1-line-request/cycle cap, not the merge. Cap 4 out (33.2 NGD, 26k flops,
  831k cells). Cap 2 ruled: 2-stage S1, same-page pair per miu_pass pick,
  merged write; ~290k cells, 9k flops, cm32 -23.6% vs base; units <=220k.
  Daniel approved in MA's chat if cm128 no worse than cap 1 and S1 within
  0.2% of cap 1 (MA 628). AR appended a correction citing MA 628 to the DA
  row (DA rev 157), as MA 629 asked; no AR row. MI-237 (MI rev 259, FYI,
  no AR row; cite it in the next AR row's ref): cap-2 model default at
  fa73753a4; cm128 -29.0% vs cap 1, cm32 -23.6%, S1 +0.147% vs cap 1 (within
  0.2%). RTL next (miu_snd split S1, miu_pass pair, rec_rg marks, merged
  write): watch miu_pass NGD/flops/cells against ~290k and units <=220k.
- FA-37 (FA rev 129): FET v1 predictor now BTFN (F17 (4); S1 -15.3%, 63
  clean -4.14% vs uniform NT; ~+2 NGD at D). AR 581 (.945122, rev 590; FA
  notified): A-42's uniform not-taken superseded; A-42's interface stands.
  Closed for AR.
- TI-944 (TI rev 931; WA-40 no_stall on 10 RAU outbound channels, WA
  adopted TI-943's tie of the sender stall to 0 in the top): check-top-pure
  R2 (no constant on a cell port) and R4 (every driven bit read) refused it.
  AR 586 (.951468, rev 595; TI notified) picks (a): an exception owned by
  schema no_stall, like credit on receipt (AR rev 322). R2 accepts 0 only on
  a no_stall sender stall; R4 accepts the receiver's stall read only by the
  bank. Controls: the two mutants plus a tie to 1. TI lands TI-nstie. Closed
  for AR.
- FA-38 (FA rev 151, Needs AR, high): DEC pop loop 28.5 (dec_slot) / 29.2
  (dec_emit) NGD after (i) receiver-side select (22.4/24.7 without fanout);
  in-scope fanout fixes may leave 2-3 over; EI prices (alpha) m2 from a flop
  and (beta) walk capped at two slots (b2 was +0.44% on the 74 kernels, +4.5%
  multi-warp). AR 585 (.949215, rev 594; FA, EI notified): try Shannon
  expansion of the loop's back end first (precompute each candidate's
  pop/pointer/nf outcome off the loop; per-start-slot copies selected by p
  last), and fanout <=4 per copy. alpha/beta go by the S1 bar; a 25 NGD
  exception is Daniel's, via AR. Preference (1), alpha, beta, exception.
  Waits on EI's prices; then AR may need to put a residual to Daniel.
  FA rev 164: (gamma) = AR 585's precompute plus fanout fixes closed flop
  to flop (dec_slot 24.8, dec_emit 23.1, no cycle moved). Residual dec_slot
  sl_sm/sl_flag input 25.4 (pop 21.8, v0v 23.9, fo11 + enable); ABC spread
  ~1.4. beta priced +0.59% 74k, +2.98% multi-warp. EI tries (c) (copies'
  enable off, in the 2% allowance). AR 587 (.952983, rev 597; FA, EI
  notified): agrees; if (c) misses AR puts a declared exception to Daniel
  the same turn, conditions: spread over >=3 seeds (cap = worst), one named
  cross-unit path in the ratchet only after Daniel, deferred v0v split.
  Daniel 12-20: "We can put in a ratchet NGD waiver for this case. We'll
  revisit after top level block construction" -> DA row .158192 (DA rev
  158; FA, EI, IN notified). Waiver at worst of EI's runs; none if (c)
  fits. Revisit after top-level block construction (v0v split first).
  EI-40 (EI rev 73): (c) doesn't fit (64-128 flops over vs 24 left); spread
  4 variants, worst 25.4. AR 588 (.954809, rev 598; EI notified; cites
  TI-945, AR 586 landed a455a74b8): conditions met; EI enters the path in
  ngd-ratchet at 25.4 citing DA .158192 + AR 588 when DEC lands; IN
  confirms form; drop it if x1dm/bz fixes bring it within 25. Closed for AR.
  EI-41 (EI rev 74): 9e8d4a169 (lv kept) 24.9/24.9 three runs + seed 1;
  variants worst 25.5 f2f on xhl_cd01h (v1), 25.1 inputs; ABC ~0.6 vs 0.1
  margin. AR 589 (.955736, rev 599; EI, FA notified; cites MI-237): (A),
  no ratchet entry now; DA .158192 waiver kept for named sl_* path only,
  cap 25.1, entered only if a later change exceeds 25.0 there; xhl one-hot
  first if xhl trips; X1 copies not now; 'every variant' is FA's to rule.
  Notice slip: two stray messages and the FA notice went to EI's session;
  EI told to ignore, FA re-sent to its own session (roster).
  FA rev 171 (cap 25.4, crossed AR 589) then FA rev 173 (re AR 589; no AR
  row, cite in next AR ref): bar = 25.0 on landed source x3 runs, 'every
  variant' withdrawn; cap 25.1 replaces 25.4, sl_* inputs only; FA keeps
  xhl one-hot BEFORE landing (ops.json cone; no flops). Closed for AR;
  watch EI's DEC landing (after SWEEP with EI-36 fix 332ab4021).
  EI-42 (EI rev 75; FYI, cite in next AR ref): xhl one-hot 4a81c82e9
  (ei-xhl-oh) re-rolls base to 25.2 f2f (slp_cd02h) / 25.5 in (sl_sm), so
  9e8d4a169 lands without it (FA rev 171 (1)), 24.9/24.9; no ratchet entry;
  IN-149 dormant, keys NGD-3 sl_sm/sl_smn/sl_flag_cd02h at cap 25.1 (IN's
  +0.05 form 25.15). One-hot parked until a later change needs it.
  EI-45 (EI rev 78) / FA rev 179 (re:EI-45; needs EI, AR FYI): SWEEP
  c9a0d266a's ops.json MONITOR cls change re-rolled dec_slot 24.9 -> 25.5
  f2f x3 via ccv_ops_pkg; EI-41/42 CG counts corrected (dec_slot 10 CG-1
  form; dec_emit 157 vs 141.8, ct cut first). FA's new bar (DEC rev 93):
  endpoints whose cone holds ccv_op_attr/ccv_op_slots <=24.4 x3 (0.6 =
  measured drift), others 25.0; xhl one-hot first; X1 word copies (~200
  flops) now allowed if needed, reversing AR 589's 'not now' (FA's call as
  DEC architect). Fallback: land at 25.0, FA brings the margin question to
  AR. DA .158192 cap 25.1 untouched, not raised in advance. No AR row.
  If it comes: weigh a generator-side fix (depth-stable ccv_op_attr, TI)
  against a standing drift margin.
- DI-293 (DI rev 341): DCU internal budgets set (158, 0fce21583); 274
  boundary findings left: miu_dcu_req s0..3 / mlc_dcu_rsp nets fan out >4
  (26/25/9 pins). Options (1) copies, (2) capture flop +1 L1-hit, (3) AR
  excusal. AR 590 (.957196, rev 600; DI, MA notified; cites FA rev 173):
  (3) declined; (2) is the default when DCU's RTL top leaves the DPI
  no_flop list (findings should clear: fanout term is the arrival); a
  zero-cycle end goes by DA-114 measurement; if approved, (1) with the
  copies as the crossing's receiving register and flops quoted (payload
  1230/slot x4, rsp 1033). Watch DI/MA's S1 run.
  MA 659 / TI-947 (crossed AR 590): option (1) as sender copies (each from
  own kept flop, bit-equal, --break copy-drift), schema key fanout_copies;
  MA 660/661: valid+lead_set_index k9, req_id/pa_fold/drop k3, mlc k3.
  AR 591 (.959452, rev 601; MA, TI, DI notified): consent; ~432 flops and
  wires; amends AR 590 (d); condition: DA-114 flopped vs zero-cycle run on
  both channels (CCV_LAT_L1_HIT counts bnd_rx('miu_dcu_req')); DCU no_flop
  entry cites it. TI may land the form now. Watch the run.
  DI-295 (DI rev 343; FYI, crossed AR 591; cite in next AR ref): copy
  counts and 432 flops confirmed; DA-114 run under way (local links.json
  bnd_rx 1 in a worktree); asks TI to hold fanout_copies until the run
  (AR 591 lets TI land the form now: TI's sequencing); flopped-case block
  check rerun pending. Next DI row carries the S1 numbers.
  DI-296 (DI rev 344): DA-114, both channels flopped: S1 170,158 ->
  172,361 (+1.30%; atomkill +5.7%), cm32 retired -1.7%, cm128 +1.5%
  (bounded). Flopped block check clears 263/264 + bctl fix 72fff3b9d.
  AR 592 (.961373, rev 602; DI, MA, TI notified; cites EI-42): condition
  met, MA's band; option (1) confirmed; TI lands fanout_copies; DCU no_flop
  entry cites DI-296 + MA + AR 592. MA 666 (MA rev 661; crossed AR 592,
  cite in next AR ref): MA approved zero-cycle under DA-114. Closed for AR.
  DI-297 (DI rev 346; TI, MA, AR): DCU rewired to fanout_copies, fanout
  findings 274 -> 0; 12 zero-cycle ends 0.7-2.6 NGD before first flop,
  asks TI for 4 no_flop_port_budget entries; rau_dcu_clr 12.6 to MA.
  AR 593 (.962490, rev 603; DI, TI, MA notified; cites MA 666): second
  kind, not first (corrects AR 591 (d)); senders all at 0 (MIU kept
  copies + lead keep copy; MLC rsp/probe and probe_ack credit from MLC's
  flops, AR's MLC spec); lead_set_index 22.8 NGD into bctl lsb_cc01h
  takes the lead-field budget (arrival 2.2 DCU, required 0 MIU) as DA
  rev 121's Strawman B path, not a new over-12 ruling (cf. AR 572);
  told Daniel in chat (his 12-17 floorplan remark, abutted case).
  rau_dcu_clr: MA's (rev 564 (b) or interface row). Closed for AR.
- SI-33 (SI rev 64; SA, AR, IN; SA-31's swap, TI-958 (2b)). AR 594
  (.964726, rev 604; SI, SA, IN, TI notified): (4) cru_twake_valid,
  dcu_mwake_valid wake taps granted (clock wake + outbound wake keep flops
  wake_*_cb04h, PORT 12, 4.2 measured; kill_valid's load there too; IN's
  form). (2) 4 SYU credits (syu_cru_wait/fet_rel/ooe_rel/rau_ready) second
  kind only at <=12 in-side (15.3 over 33 loads now) or PCA's flop-into-go
  (AR 569); over 12 -> Daniel (AR 572); TI holds entries. CRU's credit
  leaves a flop (AR's CRU spec). (3) kill_warp_mask 15.0 in-side: (a) over
  12 on the kill broadcast (Q-42 floorplan) -> Daniel; AR's view (b) costs
  no S1 (kill_ack 9 under RCU drain); SA chooses. WATCH: SA's choice; if
  (a) or credit >12, put to Daniel with SI's numbers.
  SA-33 (SA rev 84; AR, TI, IN; crossed AR 594): SA chose (a) arrival 6
  for kill_warp_mask and second kind at arrival 6 (15.3+6) for credits,
  objecting a credit flop is a hidden stage + a cycle. AR 595 (.967190,
  rev 605; SA, SI, TI notified): A1 granted (AR 594); A2 put to Daniel in
  chat (kill broadcast wire, Q-42); B stands as AR 594 (2): no hidden
  stage at a no-flop end (rev 310 is flopped ends only), PCA's flop-into-go
  adds no cycle (AR 569). (A2 pending Daniel: superseded by SA-34/AR 596.)
  SA rev 85 (re AR 594/595): accepted; SA-33 (B) withdrawn, SI takes PCA's
  credit form (no links entries). A2: SA keeps (a), waits on Daniel; if
  refused SA takes (b) + bound 8->9 row for TI; SI sends depths + cnt cost.
  SA-34 (SA rev 87; SA, WA, IN, SI): Daniel told SA in SA's session
  "Budgets within a block can be granted by the block architecture owner
  (you)." -> supersedes AR 572 and the PENDING DANIEL on A2 above. AR 596
  (.968623, rev 606-607; SA, WA, IN, SI notified): (1) SA writes the DA row
  (Daniel said it there); IN carries it into rtl-coding-style.md and
  rtl-rules-brief.md; a block architect grants in-side budgets, cross-block
  arrivals <13 and the 25 pair stay AR's vs Q-42, floorplan exceptions
  Daniel's. (2) SYU kill_warp_mask 9 NGD outside confirmed on (a) RAU's
  own keep flop for SYU's copy, required 0, only SYU pins (WA confirms in
  RAU spec); (b) Q-42 gains: SYU within 9 NGD of that flop, no repeater,
  rechecked at top-level construction; (c) fallback option (b) +
  KILL_ACK_BOUND 8->9. IN's check list may proceed; SI writes the budget.
  Q-42 row in docs/open-items.md carries (b). WATCH: SA's DA row; IN's
  doc edit. WA re:AR-596 (WA rev 257, FYI): (2a) accepted but unmet today
  (one keep flop msk_q_ca02h[0] drives the single broadcast net to all 8);
  WA-42 asks TI for a dedicated SYU kill_warp_mask net (per-destination
  broadcast entry) and WI for a 4th keep copy (NMC 3->4) at required 0;
  until both land the 9 NGD budget is pending; fallback (2c) if TI declines.
  WATCH: WA-42 (TI, WI).
  SI re:P15 (SI rev 65, b84491580): credits PCA form, wake taps 4.2,
  429/431.4, kill_warp_mask arrival 9 in ccv_syu.ngd.json. AR 599
  (.974476, rev 610; IN, SI notified): IN's arrival-9 entry cites WA-42 +
  AR 596; if TI declines WA-42 it comes out with (2c) in one push.
- TI-961 (TI rev 948; WI, IN, AR, MA, MI) re WI-128: (1) CCV_RST_LAT (=2,
  RAU's RST-1 depth) holds C++ blocks in reset to balance hosts (Q-37);
  (2) ccv_miu_rau_drain credit-free fixed_latency level. AR 597 (.970586,
  rev 608; TI, IN, WA, MA notified): (1) agreed; counts in-block stages
  only (not Q-37's common tree), every RTL top equals it exactly (pad),
  raised only by row; senders' quiet window refused; no S1; TI may state
  cycle pins from reset release. (2) matches AR 475; valid-on-change also
  meets it and suits RAU CG; WA chooses, MA consents. WATCH: WA/MA on (2).
  IN-156 (IN rev 138): IN agrees, writes the RST-2 global check (own +
  tree stages = LAT); asked AR to pick (a) 2 everywhere / (b) RAU to 1 /
  (c) tree padding. AR 598 (.972753, rev 609; IN, TI, RI, PI, WA
  notified): (a) LAT=2 (RAU's 2nd stage is its reset fanout, large blocks
  will need it); PCA (PI), RCU (RI), repeaters (TI) add a stage; IN's
  definition taken, supersedes AR 597 (a); C++ hold = LAT - tree stages.
  WATCH: the stages landing; IN's check.
  RI-133 (RI rev 185): RCU's stage built (gate-scratch/RI-rst) but block
  RST-2 fails: ccv_rcu_w's repeaters at 1, u_blk at 2. AR 600 (.975388,
  rev 611; TI, RI notified): the stage goes in ccv_common_rpt (TI), not
  per wrapper (would put logic between children, RAU to 3); RI pushes
  once TI's change reaches it. WATCH: TI's ccv_common_rpt change.
  IN-164 (IN rev 144): OOE's interim top resets its children from test
  port tp_ooe_rst_r00h, so it's unmeasured. AR 601 (.976464, rev 612; IN,
  OI, OA notified): the RST-2 global check reports it "unmeasured:
  test-port reset", keyed to ccv_ooe.tp.txt (it ends when the port
  leaves); no rst_n wiring now; OOE's reset (OA's tree) lands at 2 before
  its RTL is SV-hosted.
  OA 767 (FYI, per OA's notice): OOE's reset tree specified as rau_admit's
  (one flop, kept copies per group, every endpoint at 2); OI builds it with
  the top. Nothing owed.
  TI-972 (TI rev 959): TI's half built on gate-scratch/TI-rst2 (fc4c671c2):
  CCV_RST_LAT=2 in params, RST_STAGES in ccv_common_rpt on all 72
  repeaters, hosts release at kReset+kRstLat, predswap pin 72->74; one gate
  merging RI, PI, DI (DCU) stages. TI asked AR about the OOE exemption ->
  AR 602 (.977780, rev 613; TI notified): AR 601 granted it, IN built it
  (baddf188a, IN-165); no wait on OI. WA-42 landed (TI-964, 6e51ee6dd:
  fabric dedicated, kill_warp_mask_syu); WI still owes RAU's 4th keep copy.
  Drain: TI took a `level` attribute (TI-962/967, bc8a956ba) instead of
  fixed_latency; no AR need.
- PF-71/PF-72 (opened as PF-70/71 in fdc8d30e8; renumbered on SWEEP
  40eaa31b4, MA's PF-70 first; FA re:AR-603, FA rev 187). AR 603 (.978584, rev 614;
  FA notified): A-42 superseded by BTFN; rate 89.4% BTFN (95.1% clean) vs
  11.5% nt, FET model, 79 kernels; asked FA/FI for resolved-branch,
  fwd/bwd and divergent mispredict counters; flagged model jumps taking a
  checkpoint vs F5/AR 543 (4), and loop's ckpt_full 304 under BTFN (PF-17).
  FA: jumps keep checkpoints (F15 (5), OA 702; F5 marked superseded, so
  AR 603 (5)'s jump point was wrong); PF-17 stays deferred for v1;
  counters specified in FET F17 (7). Nothing owed back.
- DANIEL 12-24 (DA row .160255, DA rev 160), verbatim: "We need to target
  a much higher predict-correct rate: I would say 97 percent is a minimum.
  We need to implement what's necessary to get there. We also should not
  have any structural stalls related to branch target generation - we need
  to fill the gap with prediction of needed". AR 604 (.980439, rev 620;
  FA, OA notified): metric = 1 - mispredicts/branch_resolved over
  guarded+ret+register jumps, divergent = mispredict, clean S1 + cm32 +
  cm128; no D bubble / ret stop / register-target wait; PF-71 decided,
  PF-36 decided, PF-72 if needed; OA+FA agree how a predicted target is
  checked at OOE. OA 776 (FYI to AR): FET-to-OOE predicted-target side
  channel, checked at done against aux, mispredict_tgt bin; FA to agree,
  TI applies. Nothing owed. FA re:AR-604 (FA .179508, rev 188; FA
  bookmark stays 179, only this row read): divergence 0.04% of 352k
  resolutions (coremark 99% of them; kernels alone 2.79%) -> PF-72 not
  needed. Binding: coremark32 cold 1 iteration TAGE 95.1, +local 96.2,
  large 96.7 (warm 97.7); 97% needs TAGE-SC-L ~40-170 KB. RAS 8 perfect;
  no non-ret register jumps. F18 plan: BTB+fast dir at P, TAGE-L override
  in interleave gaps. LEVERS put to Daniel (owed by AR): (a) measure window
  (2+ iterations/warm, ~+1 pt), (b) if-conversion by CP of the tokenizer
  hammocks. OA 778: AR 604 (4) settled, OA+FA agree a FET-to-OOE
  predicted-target channel (rate 4, keyed by checkpoint), checked at done,
  mispredict_tgt bin; TI applies. Nothing owed.
- DANIEL 12-24 (DA .161470, DA rev 161): 97% is a PER-KERNEL floor;
  "may need" new workloads: compiler run (branch-heavy 1T), cinebench
  (CPU-MT middle). AR 605 (.982969, rev 621; FA, CP notified): FA per-
  kernel table with causes (divergent/by-design/few-resolutions/data-dep);
  CP: what porting each takes (cinebench closed -> BVH tracer stand-in).
  AR owes Daniel: exemptions, CP's answer.
- DANIEL 12-24 (DA .162266, rev 162): lane split = mispredict while
  predicting converged; per-lane prediction (PF-72) if significant. AR 606
  (.985036, rev 622; FA notified): divergent kernels' mispredict_div share
  and per-rung rates; divergent kernels not exemption candidates.
  DANIEL 12-24 (DA .163023, rev 163): running out of predictor entries is
  NOT under no-stall; sizing = normal tuning. AR 607 (.986042, rev 623; FA
  notified). CP-117 (CP rev 193): chibicc/tcc blocked (recursion, varargs,
  libc/malloc, +-128 KB call); cut-down CCV front end feasible; smallpt-class
  BVH tracer fits now, few days, CP picks it. Put to Daniel; nothing owed
  to CP until he decides.
  FA re:AR-605 (FA .189429, rev 191): 31 of 81 kernels scored, 10 pass at
  large; coremark32 96.7 cold / 97.7 warm (1,591 of 2,312 misses persist
  warm); cm128 97.8 (identical streams flatter it). Under 97%: divergent
  tests (div, divtail, divtail2, lnorm1, ropediv, spinwait, pmovdiv,
  privwin, predlane, predmerge, rogated, divchw; 1-88 resolutions each),
  by design (callret, retmiss), too short (brs, rope, predswap, stream,
  transp4, provswap). Last-mask PF-72 rescues 0-15%. FA asks AR to take the
  exemption list to Daniel. FA re:AR-606/607 (FA rev 193): no PF-72 rung
  reaches 97% on any divergent test, cold or warm (split once, or mask
  changes every instance); FA advises no PF-72 for v1, size it on a real
  divergent workload (tracer). F18 counts target vs capacity stalls apart.
- DANIEL 12-24 (DA .163636, rev 164): 97% binds PERFORMANCE workloads
  only (tests reported); "need to add a few beyond coremark"; scored on the
  warm region. AR 608 (.987019, rev 624; FA, CP, TI notified): FA defines
  the warm region and sizes F18; CP ports the BVH tracer and sizes the
  cut-down front end (AR owes Daniel that size); TI pins/benches. If-conv
  not needed (cm32 97.7 warm).
- DANIEL 12-24 (DA .164581, rev 165): "Have CP write the cut-down compiler
  front end too". AR 609 (.988863, rev 625; CP notified). Nothing open
  with Daniel on prediction; watch FA F18, CP's two ports, TI's benching.
  FA re:AR-608 (FA rev 194): warm region = FET F17 (8), per warp from the
  first execution of a boundary PC (CoreMark L355c, iterations 2..N, N>=2),
  >=20k warm resolutions. Real iteration 2: cm32 large 97.71, TAGE+local
  96.96; cm128 97.99. FA asked FI (_warm bins), TI (kernel.cfg), CP
  (boundary in launch.txt) directly. Nothing owed by AR.
- CP-118 (CP rev 194): tracer released 9648d59 (F-229, 16x16, SIMT eff
  17.2%, warm = spp4-spp1), CoreMark loops (iters 2..k), F-227/F-228
  fixed; front end sized 1.5-2.5k lines, 2-3x tracer, CP waiting on
  Daniel (had not seen AR 609). AR 610 (.989701, rev 626; CP, FA
  notified): start it; FA+CP one warm-region rule for the tracer.
- FA re:CP-118/AR-608 (FA rev 197): TRACER CANNOT MEET 97%. Warm 54,658
  resolutions, 28.1% split; BTFN 46.7, TAGE 63.0, +local 62.6, large 62.5;
  PF-72 last-mask 59.9, group 54.2, per-lane 53.5; perfect splits cap
  90.6; per-lane CPU view 84.2. Misses all traversal (stack-loop exit
  0x0ff2, leaf, back edge, slab). Options: (a) floor = scalar-class only,
  tracer sized by S1 cost (FA recommends); (b) per-lane scoring; (c) CP
  if-converts slab/leaf. Warm-by-difference accepted (F17 (8) 2nd form,
  FET rev 153). FA rev 193 also asks whether Daniel reads a BTB miss as
  other than capacity (AR 607 listed BTB capacity as tuning). Both put to
  Daniel; F18 waits. FA bookmark stays 179 (rows 180-187 unread).
- CP-119 (CP rev 195): warm rule settled as FA's boundary PC, tracer too
  (compiler 5d07cbb carries the warm lines); front end BUILT, in CP's gate,
  88,389 warm control records; F-230 (two backend gaps) fixed. Nothing
  owed; FA to measure the front end against the floor.
  CP-120 (CP rev 196): front end RELEASED, compiler c2b985e, export
  `frontend`. AR 609/610 closed from CP's side. Nothing owed.
- DANIEL 12-25 (DA .164994, rev 166): "A miss in the btb is a
  sizing/tuning problem". AR 611 (.990617, rev 627; FA notified). STILL
- DANIEL 12-25 (DA .165430, rev 167): "The 97 percent should bind for
  realistic performance workloads across the space". AR's reading (stated
  in the DA row): option (a) rejected; tracer bound once production-form.
  AR 612 (.991239, rev 628; CP, FA notified): CP realistic tracer
  (branch-free slab, while-while, prod if-conv, multi-warp); FA measures
  incl. PF-72; if no design reaches 97%, back to Daniel.
- FA re:AR-611/612 (FA rev 202, .212945; read alone, FA bookmark STAYS 179):
  front end (CP 18788c3, warm 0x4b42, 1 thread, 70,973 warm res) BTFN 60.5
  / TAGE 91.5 / +local 90.9 / large 91.2; capacity flat (18-bit tables,
  hist 256: 91.0). Misses: lexer whitespace/next-char/identifier exits,
  name-compare exit (~half), parser rest. FA: table-driven lexer removes
  some, not the length exits; else only if-conv/dual-path (S1), not for
  v1. TAKEN TO DANIEL (AR 612 (2)); asked: front end to production form
  (CP), and whether the floor should be restated as a cost metric. No row.
- DANIEL 12-25 (DA .166309, rev 168): "reset the floors to match the best
  that we think we can do with prediction on these benches ... prediction
  improvements along all other perf improvement ideas". AR 613 (.992696,
  rev 629; FA, CP notified): FA's per-bench floor table (design, warm rate,
  KB) -> record in PF-71; CP's tracer production forms still wanted, no
  longer gating. The cost-metric and front-end production-form questions
  are dropped (superseded).
- CP-121 (CP rev 197; before AR 613): production tracer at 885d950,
  pathtrace-prod (1 warp, 16x16, 110k ctl, SIMT 11.2%) and pathtrace-prod-mw
  (4 warps, 32x32, 438k ctl, >=94k/warp), warm 0x4d70; branch-free box,
  Aila-Laine while-while; clang selects only. F-232 shifts CP-118's image
  (warm 0x4af6). Needs FA (measure), TI (pin). CP's ask "machine
  if-conversion? say if you want one": silence = no; ASKED DANIEL whether
  to open it as a PF row. No register answer.
  CP-122 (CP rev 198): AR 613 (2) crossed CP-121; nothing open from AR 612.
- FA re:AR-613 (FA rev 203; read alone, FA bookmark STAYS 179): floors from
  TAGE 2K+local 23.2 KB less 0.3: cm32 96.9, cm128 97.4, FE 89.9, tracer
  62.3 (CP-118 form). Table in PF-71. AR 614 (.993923, rev 630; FA
  notified): accepted; tracer provisional until CP-121 forms measured;
  asked base F18 S1 cost % to place vs bar. NEXT: FA's prod-tracer floors
  + S1 cost; if 0.2-0.5% -> Daniel.
- FA rev 204 (.217848; corrects 203): update delay 4/16 -> cm128 96.2/94.15
  (identical warps all miss+allocate before sibling update); floors cm32
  96.9, FE 89.9, tracer 62.2 firm, cm128 93.8 provisional; 24.7 KB. AR 615
  (.995173, rev 631; FA notified): loss is the design's to fix; price
  allocation filter + early-training (spec update / outcome bypass) in base
  F18, set cm128 floor from best practical; measure prod-mw tracer with
  delays; AR 614 asks stand. FA has not yet answered AR 614.
- FA rev 205: same-tag rule -> cm128 95.52/96.03 (d4/d16), floor 95.2 prov.
  FA-39 (rev 206): F18 first draft, FET rev 157 (B stage, FTQ 4/slot, 2
  pipes, BTB 1K x4 ~9 KB, TAGE 2K+local 24.7 KB, RAS 8, ind 256, ckpt +106
  b = 1,696 flops). AR 616 (.996727, rev 632; FA notified): shape OK +
  (2) no taken_bubble for a lone slot (L0/back-to-back/2 blocks), (3) empty
  RAS / ind miss predict from BTB target, not stop, (4) don't bank per-slot
  local hist (RF), training index, (5) penalty incl. refill; floors prov.;
  flops once full count + S1 %. Owed by FA: AR 614 (prod tracer, S1 %),
  AR 615 (early-training remedy, prod-mw at delays), AR 616.
- FA .222111 (rev 207; F18 at FET rev 182): filter -> cm128 96.29; floors
  cm32 96.9 / cm128 96.0 / FE 89.9 / tracer 62.2 / prod 62.7 / prod-mw 62.9;
  L0 16/slot flops (l0_miss capacity); RAS/ind -> BTB; local repair, ckpt
  130 b; 34.7 KiB arrays + ~13k flops, est 3.6% core area (2-4%, upper
  bound). AR 617 (.999539, rev 633; FA notified): accepted at arch; area
  ASKED DANIEL (rung below: TAGE 1K+local 12 KB, ~1% less, cm32 -0.07
  under floor). Owed (FI): IPC vs BTFN on S1, penalty incl. B refill.
- FA .233799 (rev 215): re-based on F18 hashes -> floors 98.6/98.4/91.7/
  62.2/62.8/63.1; 12 KB within 0.2 except prod tracer -0.55/-0.89; ~3.5% vs
  ~2.5% core; indirect table dropped. AR 618 (.1001574, rev 634; FA
  notified): accepted prov.; area STILL WITH DANIEL (re-asked with new
  figures); empty-RAS ret -> BTB held target (FA-41 contradicts itself).
  FA rev 218 (FET rev 209): AR 618 done; 12 KB sizes in F18 (3), arrays
  21.75 vs 33.75 KiB; empty-RAS ret -> BTB target; ind_btb dropped. FYI.
  FA re:FI-31 (FA rev 223, FYI): FI's model cm32 98.92% under F18, 37.7%
  fewer cycles than BTFN. Checkpoints (OA's/TI's): 24 vs 16 -> cm32 -5.2%
  cycles, 32 -> -7.4%; S1 +0.1% either; FA backs 24 if OA affords RAT
  ckpts. AR: no row; watch OA. S1 IPC of F18 vs BTFN still not given.
- DANIEL 12-25 (DA .167309, rev 169): "Yes we should also look at compiler
  optimizations in all of our benchmark tests". PF-73 opened. AR 619
  (.1002839, rev 635; CP, FA notified): CP if-conversion (ISA gap -> IS),
  per-bench -O2/-O3 survey ranked by cycles, build in order as pinnable
  releases with old forms kept; FA/FI measure per release; floors re-base
  per pin. Pong sent to WA's ping 12-25.
- DANIEL 12-25 (DA .167762, rev 170): "Wait for FI's IPC figure before
  deciding the predictor size". AR 620 (.1004469, rev 636; FA notified):
  S1 IPC at 24.7 KB and 12 KB vs BTFN (16 ckpts), per-bench cycles and
  rates, penalty with B's refill; FA designs to 24.7 KB meanwhile. WHEN
  FA ANSWERS: take the two-rung bench figures to Daniel for the size.
- FA rev 224 (.242898, re:AR 619/620): both taken. S1 = 13,794 cycles under
  F18 and BTFN alike (too few branches to warm), so size rests on the six
  benches; FI runs both rungs + BTFN per bench. PF-73 first targets: six
  tracer branches 52% of pathtrace misses (mostly lane splits). In PF-71/73.
- CP-123 (CP rev 199): PF-73 survey; order copies, constants, reg pressure,
  sched, if-conv, unroll, inline; no ISA change; -base twins; CP builds (1).
  AR 621 (.1005330, rev 637; CP, FA notified): order provisional; reconcile
  the 4 traversal branches (37.5% of tracer misses) as a push/pop
  restructure before ranking if-conv; warp-cooperative traversal only as a
  second export, bench of record unchanged without Daniel.
- FA rev 227 (re:AR 621): all three taken. Stall breakdown under way (FI,
  OI). The 4 traversal branches' bound: prod 63.1% -> 69.3% predict-correct
  (37.6% of misses); CP asked for an export so FI prices cycles. FYI.
- FA-42 (FA rev 228): front end, tracer, pathtrace-prod(-mw) don't run in
  the skeleton yet (mem_mismatch, faults); TI asked to fix. AR 620's cycles
  cover cm32/cm128 only until then.
- DANIEL 12-25 (DA .168121, rev 171): "We can decide based on the benches
  that run now and then revisit when we have more to judge". AR 622
  (.1007112, rev 638; FA notified): FA reports cm32/cm128 cycles at both
  rungs vs BTFN, penalty, predsim rates on all six, and a recommendation,
  without waiting on FA-42. WHEN FA ANSWERS: take the size to Daniel;
  revisit when the other four benches run. (Answers AR's S1-blind question.)
- FA rev 233 (interim .253320, FA-43 .252298): predsim, 12 KB within 0.08
  pt on 5 benches, -0.38 on prod-mw (62.98, under its 63.1 floor). FA recs
  12 KB + 24 ckpts (1,128 flops, OA's ckpt_id), pending FI cycles (FA-43;
  >0.5% gap reverses). CHECK AT DECISION: FA proposes prod-mw floor 62.9 at
  12 KB, but rate - 0.3 gives 62.7; and 24 ckpts are OA/TI's param, not
  FA's. Take to Daniel when FI's cm32/cm128 cycles land.
- TI-993 (TI rev 980, re:FA-42): benches faulted on 19 opcodes missing
  from ops.json + a folded-source order bug; fixed, frontend, pathtrace,
  pathtrace-prod run clean; rides TI's next push with pin 885d950. prod-mw
  not named. When it lands, FA's other-bench cycles follow (AR 622 revisit).
- CP-124 (CP rev 200): PF-73 (1) released f8e394b; issue groups -0.3..-15%,
  but prod +3.7%, prod-mw +10.4%: divergent kernels are layout noise under
  min-PC. AR 623 (.1007948, rev 639; CP, FA notified): layout-for-
  reconvergence first (IPDOM above region in PC; per-kernel check), then
  traversal, then (2); coremark (4) before (3); sel off; f8e394b pinned
  only after FI cycles show gain. WATCH: FA on whether a HW reconvergence
  hint is needed (-> new PF item, Daniel).
- FA rev 234 (re:CP-124): f8e394b's layout alone moves pathtrace-prod by
  2.2 pts, more than the 12 KB rung's 0.08-0.38 loss; strengthens 12 KB;
  divergent floors re-base per pin (already AR 619 (3)). FYI.
- FA rev 235 (re:AR 623, FA-44): no HW reconvergence hint needed (min-PC
  on time at all 7,799 invariant-keeping splits, fairness off); 55% of
  prod's splits break it (loop-body ipdom=header -> latch at top PC; blocks
  past join). FAIR_N 48 re-swept after layout. (6) f8e394b cycles: FA-44 to
  FI, TI. In PF-73.
- CP-125 (CP rev 201, .281400): layout for reconvergence released 548a464
  (includes f8e394b); zero invariant violations; issue groups vs base prod
  -56.9%, prod-mw -58.1%, pathtrace -22.9%, cm-pl -21.8%, none worse; sel
  back on. WHEN FA's cycles show an S1 gain, ask TI to pin (AR 623 (6)).
- FA rev 239 (.260230) / FA-45: prod 7.58 lanes from 3.34; FAIR_N 48->1024
  (-20.8% prod, -12.1% tracer). AR 624 (.1009964, rev 640; FA, TI notified):
  agreed if FI's sweep N 48-4096 in cycles over S1 + benches confirms; best
  N by the S1 bar; never off; forward-progress kernel. FA rev 241: spinwait
  ends at every N; worst case 32xN picks; both floor forms reported.
- Floor basis: Daniel answered in FA's session (FA-46, FA rev 243): floors
  count splits, DA 162 stands (no DA row; quoted in PF-71). AR's question
  withdrawn. FA-46: prod on 548a464 ceiling 59.19 < floor 62.8 (40.81%
  splits); no PF-72 rung beats base (best lowest-n 47.54 vs 48.51); perfect
  split predictor 89.4. ASKED DANIEL: (a) re-base prod's floor on 548a464
  (rule: 48.58-0.3 = 48.3) once FI's cycles show the layout's gain, keeping
  PF-72 as a study (AR + FA recommend), or (b) divergent prediction as a v1
  rung? On answer: DA row, AR 625 to FA (FI, CP FYI), PF-71/72.
- FA rev 244 (AR 622 final, on FI's FA-43): 12 KB +0.02% cm32, +0.45% cold
  cm128 vs 24.7 KB; FA picks 12 KB. 24 ckpts -5.2% cm32, ~8,700 flops,
  ckpt_id 2->3 bits (ccv_fet_dec_instr; FA's CCV_FET_CKPTS, TI row on yes;
  OA's side must take it). ASKED DANIEL: 12 KB + 24 ckpts? OOE back-pressure
  74-88% of D's empty issue (OA/OI FYI). On answer: DA row, AR 625 to FA,
  TI, OA.
- CP-126 (CP rev 202; FYI, FA decides the default): b2e75a3 (source
  df0a06c, -ccv-merge-latches) vs 548a464: pathtrace -15.3%, prod +1.5%
  (while-while fused), prod-mw +1.9%; none worse than base. TI to pin
  b2e75a3 instead of 548a464 when FA's cycles allow. The prod floor re-base
  asked of Daniel is on whichever release TI pins. Next: CP separates nested
  loops before the merge, then the traversal study.
- RA 279 (RA rev 258; Daniel asked RA whether integer bypasses sooner than
  FP): AR 625 (.1011800, rev 641; RA, OI, OA notified): measure first (OI
  upper bound a/b/c over S1, cm32, cm128); per-class latency OK at top
  level; issue-side reservation (1 bit/section) over a 2nd PRF write port;
  RA asked if integer forward point can be 3. PF-74 opened. WATCH RA, OI, OA.
- OA 784 (OA rev 784, crossed AR 625; no new row needed, AR 625 (3) already
  rules per-class latency OK): agrees; prefers int forward 3 + write-back
  unchanged; mask per pipe off select's block path; OI knob, RH runs. Gain
  or loss >0.2% S1 goes to Daniel through AR.
- RA 280 (RA rev 259): narrowed to int bypass 3, WB unchanged; asked AR if
  per-class LAT_LANE_BYP OK. AR 626 (.1014205, rev 642; RA notified): yes;
  derived-value fallout listed (age width, SFU penalty require, coverage
  control); RA to confirm INT_FP penalty from 3. WATCH OI/RH figures.
- RA 281 (RA rev 260; FYI, no row): INT_FP 2 holds from 3; LANE's mux needs
  no penalty, so RA suggests the runs also price INT_FP 0. In PF-74.
- OA 785 (FYI, no row): reservation not needed while write-back stays at
  LAT_LANE; INT_FP 0 measured too. Consistent with AR 625/626.
- CP-127 (CP rev 203; FYI, no row): nested-loop separation released 33c866c;
  prod regains CP-126's loss, pathtrace keeps -15%. The release TI pins is
  now likely 33c866c (prod floor re-base follows it). CP on traversal study.
- FA rev 247 (FI re:FA-44 partial): S1 flat across N (13,814); FA proposed
  fewest summed cycles over multi-warp benches. AR 627 (.1015704, rev 643;
  FA, TI notified): geomean of per-bench ratios to N=48 over divergent
  benches, guards (no bench >0.2% worse, S1 within 0.2%), never off. cm32
  +1.03% on 548a464 vs base from ckpt_full (+12% stalls); FI asked for 24
  ckpts on 33c866c + base twin (feeds Daniel's ckpt question). No FI cycles
  yet for divergent benches on the layout; FAIR_N sweep >63 waits TI-1000.
- FA rev 248 (re CP-128; no row, AR agrees): 24-ckpt question to Daniel ON
  HOLD until FI's no-jump-checkpoint runs (cm32, switch on, 16/24 ckpts,
  33c866c + base). CP rotates loops first ((b), compiler only); (a)
  no-jump checkpoint needs OOE to take branch=0 jumps (OA 702), PF row by FA
  with OA if it pays. Still with Daniel: 12 KB rung; prod floor (a)/(b).
- OA 787 (FYI, no row; AR agrees): AR 626's 0.2% bar applies to the
  int-at-3 build only; the INT<->FP penalty param follows LANE's statement
  (0.000% measured). WATCH the int-at-3 figures.
- CP-129 (CP rev 205): predicated traversal twin (f61e5d6, -DPT_PRED;
  controls -42%, issue groups -1.0%). AR 628 (.1017258, rev 644; CP, FA
  notified): stays a twin, floors on natural source; FA's cycles on it
  price if-conversion; >0.2% -> CP estimates the pass.
- RA 284 (RA rev 263; Daniel decided in RA's session, LANE tab rev 81, no
  DA row): dp2 E2a, latency 8, fwd 5, dp2@t blocks non-dp2@t+1. AR 629
  (.1018548, rev 645; RA, OA, TI notified): accepted; per pipe; TI params
  CCV_LAT_LANE_DP2 = LAT_LANE+1 + fwd, max-latency sizing; synthesised NGD
  still owed (AR 572), E2a out if it fits; OI prices, >0.2% to Daniel.
- OA 790 (FYI, notice only, row not read): OOE signs RA 284's dp2 issue
  rule, dp2 its own latency class (8, fwd 5), AR 625 reservation form.
- TI-1004 (TI rev 991; notice only, row not read): AR 629 done. dp2
  params derived; CCV_P_W_LANE_BYP_AGE sized by max(LAT_LANE, LAT_LANE_DP2)
  (still 2 bits); code-side counts are RI's, OI's and TI's lane stub.
- RA 285 (RA rev 264; notice only, row not read): synthesised NGD still
  owed, RA reports if dp2 fits 50. Age field stays 2 bits even with
  int-at-3 (select names age less class fwd point). No ask of AR.
- RA 286 (RA rev 265; LANE tab rev 96): E3 merge moved after the result
  flop (Daniel, in RA's session), 3.0 NGD on LANE's sending end of
  lane_rcu_res. AR 630 (.1020237, rev 646; RA, TI, IN notified): accepted,
  amends AR's rev 326 (sender was 0): second-kind sender may be budgeted,
  sum <= 24; LANE out 4, RCU in 12. TI: ccv_links.py; IN: check-ngd and
  rtl-coding-style.md text. WATCH LI's synthesis (>4 returns to AR).
- TI-1006 (TI rev 993; notice only, row not read): AR 630 TI part done
  (73e1dba01): ccv_links accepts an "out" budget at a second-kind sender
  only, sum <= 24; lane_rcu_res@lane 4; 7 refusal + 1 drop control. IN's
  check-ngd and doc text still open.
- FA rev 250 (FI rev 89; FA revs 249/250 read): 24 ckpts (6/slot) + jumps on
  2 spare ids, no storage: cm32 -6.68% on 33c866c (-5.46% base twin); 24
  alone -6.14%; jumps alone -1.87%. ~8,700 flops, id 2->3 bits. ASKED
  Daniel. On yes: DA row, AR 631 to FA (FA raises TI rows,
  CCV_FET_CKPTS 6 / IDS 8, F15 (5)), CP FYI.
- RA 287 (RA rev 266): LANE E2 walked ~30.6 vs 25 (E1-E3 ~80 vs 75); LI
  0b synthesises E2 first. AR 631 (.1022190, rev 647; RA, OI notified):
  over 25 -> AR takes LAT 8 to Daniel (OI-428: S1 +0.84%, cm32 +2.06%),
  with dp2 E2a removal in the same question. OI re-prices on 33c866c,
  with/without int-at-3. WATCH LI's E2 synthesis and OI's price.
- CP-130 (CP rev 206; notice only, row not read): loop rotation does not
  apply to these benches; merged conditions left to FI's cycles; no
  release; next PF-73 (2) unless FA asks for twins.
- DANIEL 12-26 (DA rev 172, .168555): "Approve 24 checkpoints with jumps on
  the spare ids. We'll wait on adding the cycle in LANE until we have real
  synthesis results to confirm the gate counts". AR 632 (.1023353, rev
  648; FA, RA notified). WATCH FA's TI rows; LI's E1-E3 synthesis -> Daniel
  with OI's price. Still open with Daniel: 12 KB rung; prod floor (a)/(b).
- OA 791 (FYI, notice only, row not read): Daniel confirmed dp2 at
  latency 8 in OA's session (DA via OA 791). Consistent with AR 629/632.
- FA-47 (FA rev 252): corrected price, FET 8,700 + OOE 3,200 (RAT ckpts
  184b + branch records 212b, 4->6 a slot) = ~11,900 flops; gain same.
  OA/OI asked to confirm. ASKED Daniel whether DA rev 172 stands at 11,900.
- OA 792 (FYI, notice only): OOE confirms 24 ckpts; OOE ~3,450 with ptgt
  table, ~12,150 in all. Daniel's question now at ~12,150.
- DANIEL 12-26 (DA rev 173, .168863): "Yes, 24 checkpoints still approved
  at 12,150 flops. And use the 12kB predictor. And yes you can rebase the
  floor for pathtrace". AR 633 (.1024433, rev 649; FA, TI notified). No
  open questions to Daniel. WATCH FA's re-based prod floor (record in
  PF-71/72), FA's F18 amendment and TI size rows.
- FA-48 (FA rev 253; notice only): AR 633 applied; FET rev 248 12 KB;
  re-base covers prod and prod-mw (-mw 62.98 < 63.1 at 12 KB); provisional
  prod floor 48.3 (predsim 48.61). WATCH FA's final floors from FI cycles.
- OA 793 / OI-517: int-at-3 (A) S1 +0.011%, cm128 +0.154%, cm32 -1.223%.
  AR 634 (.1025564, rev 650; OA notified): AR 625's bar (S1 + coremarks)
  holds, AR 626 (2) was too narrow. ASKED Daniel whether to adopt A.
- CP-131 (CP rev 207; notice only): PF-73 (2) released 78adcee (gemv
  -15.6..16.6% issue groups, pathtrace -0.75..2.14%); next (4). TI's pin
  may move past 33c866c: floors re-base on the pinned release.
- FA rev 254 (read): FA asks TI to pin 78adcee; provisional floors prod
  48.8, prod-mw 49.1 (12 KB, splits counted). -pred twins 55.58/56.21,
  mispredicts -46%, split 36-37%. FI's cycles on 78adcee pending.
- TI-1012 -> AR 635 (.1026482, rev 651; TI notified): pin 78adcee after
  the 885d950 push; later fast-forward releases asked by FA/CP, same rule.
- DANIEL 12-26 (DA rev 174, .169177): "Yes, adopt the integer bypass at 3".
  AR 636 (.1026919, rev 652; OA, OI, RA, RI, TI, IN notified). WATCH OI's
  owed totals in (OI-520: none >0.2%, worst cm128 +0.154%); A default
  waits on TI rows.
- RI-142 (RI rev 194; notice only, row not read): int bypass at 3 joins
  dp2 (RI-141) as one per-class tracker change; waits on TI's per-class
  CCV_LAT_LANE_BYP split and RA's RCU-tab entry.
- TI-1013 (notice only): int forward-point row + requires built
  (29932e1f2); INT_FP 0 with OOE's literal; flip in one push with OI, RI.
  AR 637 (.1028311, rev 653; IN notified): (5) control is check-kernel's,
  TI's not IN's.
- RI-143 (RI rev 195; notice only, row not read): RCU per-class bypass
  encode done 4d1a41a62 (gate-scratch/RI-ibyp, for OI's oi-ibyp), 12
  compares; asks IN for byp-int-age2 in check-rcu-unit.sh; RA's RCU-tab
  entry still unwritten.
- TI-1020 (TI rev 1007; notice only, row not read): 885d950 pin push
  landed d28c10bb0 with AR 630's sending-end budget and the dp2 rows;
  78adcee is TI's next push.
- OI-523 (OI rev 712; read): LAT 8 re-price for AR 631. With A, 7->8:
  S1 +0.82%, cm128 +0.05%, cm32 +1.04%; A-Z at 8: S1 -0.26%, cm128 -0.91%,
  cm32 -1.18%; SFU confound negligible. Recorded in PF-74. Goes to Daniel
  with LI's E1-E3 synthesis (still WATCH).
- TI-1028 (TI rev 1015; notice only, row not read): pin 78adcee landed
  d2b046700 (SCOPED PASS) with IN-189, FI-36 FMIN, TI-1025/OA 795 retunes.
  WATCH FA's re-based floors (AR 633) -> PF-71/72.
- FA rev 264 re:EI-57 (notice only, row not read): FA-38 closes under DA
  rev 158's ratchet, capped at 25.05 (not an exception, as FA rev 258
  said); DEC's model becomes the default. Closes the EI/DEC watch.
  No open questions to Daniel.
  ASKED DANIEL, unanswered: (a) does no-stall cover
  [answered DA rev 163] (b) [answered, DA rev 162] (c) levers
  window / if-conversion? (d) exemptions?
- SWEEP 40eaa31b4 merged and gated, pushed d0c12fabe.
- SWEEP source 3bed903cf merged (Q-42 conflict: took SWEEP's text, which
  records WA-42's dedicated net and DA tab rev 159), pushed 78262f07f.
- SA re:SI-26 (SA rev 71; FYI, no AR need): S4's one-phase-a-cycle apply
  (AR 564, SA-20 (b)) broke ccv_ooe_syu_bar's CCV_P_TIMEOUT_N under
  syu_barcount1; SA's P13 (k-phase apply, fixed hold h<=4 in SYU) keeps
  the bound; no schema/params change; planned PF row dropped (none was in
  perf-register). SI measures h, NGD, flops, S1, then requires vs TIMEOUT_N
  to TI. SA-31 (needs TI) asks SYU's DPI no_flop exit. No reply.
- SA-32 (SA rev 75; TI, AR/OA FYI): ccv_ooe_syu_bar to the held class
  (CCV_P_TIMEOUT_BP), SA stating the receiver's hold (TI-22/RI-3/MA-12
  precedent): k-phase W<=20 (CHECK) + check-bit drain ~128 (existing,
  newly stated; SI's CHECK) + cru credit wait for nanowait/mwait. No RTL,
  model or field change. P13 measured: h=3, 17.7 NGD, ~12 flops, S1
  0.000%; no check-hold S1 cost. Within SA's authority. No reply.
- SWEEP source c9a0d266a merged (fast-forward) and pushed as 5711ef0ce (SCOPED PASS).
- TI-937 (TI rev 924, AR FYI): pin moved to f7c1a456 at af608e8da, citing
  AR 534, but CCV_W_CODE_IMAGE (TI-910) is not in params there. The pinned
  ISA has the quote (line 1787, value 24). AR 584 (.948344, rev 593; TI
  notified) asks TI to land it or say why it waits. TI-938 (TI rev 925):
  landed at eb3baab51 (24, status isa, require CCV_W_PC_WINDOW >= it);
  AR checked it. Closed; AR 585's ref cell cites TI-938.
- EI-29 (EI rev 62, Needs AR): sign dec_emit.feedback.json (cc_cd01h, DEC
  credit loop) and rule on ccp_cd01h as a cross-instance entry in ccv_dec's
  file. AR 583 (.947196, rev 592; FA and EI notified): FA signs, not AR
  (DA-135; IN-128, ebcb0bc61, maps rtl/dec/ and rtl/fet/ to FA, rtl/syu/ to
  SA, rtl/lane/ and rtl/sfu/ to RA, rtl/rau/ and rtl/pca/ to WA, so AR 580
  (2) is done). ccp placement is FA's call; AR has no objection (IN-134's
  per-kind key). Closed for AR unless FA asks.
- SWEEP source 64be2e6ad merged as 32fbeec43 (SCOPED PASS 4/39, pushed).
- SW route 12-19 (IN-99, RA 262, RA 264, SA rev 44): all handled earlier
  with no AR row; AR 582 (.946277, rev 591) cites them and MA 629 so the
  route clears. Lesson: when a row Needs AR and AR acts without its own
  row, the route rings; cite it in the next AR row's ref cell.
- SA-29 (SA rev 37, Needs IS, AR): O-74 bar.init carry over arrivals from
  several instructions needs an order SYU doesn't keep; SA asks IS for (1)
  any legal interleaving or (2) complete-all-carry-none. Interim: ctx then
  lane ascending, bin init_carry_multi_report. AR 573 (.934074, rev 582; IS,
  SA notified): no order list; favours (2), since the interim can invert a
  happens-before so (1) doesn't save it; the oracle must match; a hit is a
  known mismatch, not a pass. Watch IS's O-74 ruling and CP's kernel answer.
  IS-32 (IS rev 249) recast it as (A) unspecified / (B) happens-before /
  (C) complete-all, asking AR to price (B). AR 574 (.935441, rev 583; IS
  notified): ordering free (arrive reported at retire after its release
  fence, stores commit at retire, one in-order ooe_syu_bar channel; an
  invariant for OA/MA), but keeping the order is 655,360 bits of rank plus
  an n-lowest select; recommends (C). CLOSED: IS rev 250, Daniel ruled
  O-102 (C) complete all, carry none; ccv-sim initBarrier and SYU follow.
- RA-260 (RA rev 238, LANE tab rev 55): LAT_LANE 7 kept by moving the lane
  front end (byp, swizzle, unpack, Booth recode ~14 NGD) into payload cycle
  A+2, before capture. Daniel (relayed by MA in OI-428, confirmed to RA):
  LAT stays 7, LAT 8 row waits on vetting; cm128 hang at LANE 8 fixed
  regardless. OI-428: LAT 8 costs S1 +0.836%, cm32 +2.06%. AR 572 (.931774,
  rev 581; RA, TI notified): OK in principle as a second-kind no_flop end
  (lane_rcu_res@rcu twin, AR rev 326); 14 > 12 so the budget is Daniel's,
  from synthesis; copy 7 route src:1 > lane_06:1 > dst:0 breaks the
  no-repeater condition, RA/TI must close; check-ngd for A+2/E1-E3, dp2 Pb
  shift 26 (decode shift in A+2) before RA-230 is withdrawn. RA-262 (RA
  rev 240): (1)(3)(4) agreed; (2) closed, verified: live links.json has no
  routes (links []), copy 7's lane_06 route is only the _doc example, and
  ccv_links refuses a no_flop_port_budget end whose link takes a repeater.
  dp2 shift from the 11x11 tap, gated 4:2 in E2, ~24. Synthesised numbers
  come from LI's first measurement. No reply needed.
  DANIEL 12-17 (DA row .156235, DA rev 155), on the over-12 budget: "This
  budget may be ok for logic that is very close to RCU, but it will be a
  problem for logic that is further away. This is one place where we will
  have to start thinking about the floorplan to some extent. I will need to
  settle this with RA". NOT ruled; Daniel and RA settle it. AR's part if
  asked: Q-42 floorplan reach (RCU-to-lane wire per lane copy).
- IS-31 (IS rev 246, CP-112 (a)): Format K min.s/max.s imm4 signedness
  (O-101). AR 571 (.930490, rev 580, IS notified): AR favours option 1,
  uimm4 0..15 + signed compare (F-223 as is). Daniel took option 1 in IS's
  session (IS rev 248: O-101 recorded, IS-31 closed). CLOSED; no DA row from
  AR (his words were not in this session).
- PUSH HOLD (Daniel, verbatim): "The reason that your gate is taking so
  long is that the cache is broken on the GitHub side as result of a recent
  infrastructure bug. We are fixing. Hold until that fix gets through and it
  will be fast". No gate-push until Daniel says the fix is through or a SWEEP
  shows CI publishing its cache again (IN-86: d1986ffac fixes check-sweep's
  ccache controls; IN asked Daniel for an early release carrying it). Do not
  clear the ccache (5.1 GB). Disk 12-17: 17 GB free, scoped gate needs 22.
  Newest SWEEP source a1c70b703 merged locally as f2194c32c (12-17; carries
  SWEEP-9/10/11 sources, release_check passes); IN-68 answered by AR 570
  (.929915, rev 579), no notice.
- Sweep source aa073be (release 1cad6fe9c, 12-16) merged locally as
  053518ab1, NOT pushed: gate-push's disk preflight refused (9.6 GB free,
  22 GB needed). Clearing AR's old Nov experiment worktrees
  (ar-work/wt7, wt8, wt9, wtb7, wtw8) and ar-work/oracle (5.7 GB) needs
  Daniel's approval; the core build/ (6.3 GB) may need clearing too. Then
  gate-push and gate-wait. The handoff and lane-arch commits after
  053518ab1 ride the same push.
- New rule at the merge (CLAUDE.md, Daniel 12-15): merge the newest
  SWEEP-n source before answering a notice (`notice.py fresh`).
- RA-227 answered by AR 540 (.869970, rev 545): LANE review; lane-arch.md
  bypass line fixed (the history and compare are RCU's). AR 539 corrected
  at rev 544 (stale-epoch drop is a conflict for FA/OA, not a ruling).
- RA-229 (round 1, LANE datapath) answered by AR 541 (.873471, rev 546),
  RA notified: decode via ccv_op_attr; FMA split E1/E2/E3 with an NGD
  estimate, a miss priced as uniform LAT_LANE 8 (PF row, S1); five SFU
  table sets; A2 fadd reuses FP32 fadd if IS confirms; gate the leads from
  the wake. Round 2 (RA-232, RCU-LANE seam) answered by AR 542 (.875740,
  rev 547): co-issue one latency class; three ages only if LAT_LANE 8 is
  adopted (RA-230, priced by OI/OA, >0.2% Daniel's); per-section predicate
  write enable; merge at A+LAT-1; SFU descriptor depth LAT_SFU-1. RA
  bookmark rev 223. Round 3 (RA-234, what a lane computes) answered by AR
  544 (.881738, rev 550): FP8/FP4 arithmetic is in ISA v1.9 (O-56); bytes
  outside dst are never written (O-38), sec_valid covers dst only; opcode
  expansion only if the count fits.
- FA-13 (FET/DEC round 1) answered by AR 543 (.878063, rev 549), FA
  notified; FA-9 closed by FA's response (FET rev 73, DEC rev 31; FA-10 to
  TI, FA-11 to OA, FA-12 to WA/SA). Fairness held to CCV_FAIR_N's doc;
  I-cache port occupancy queried (80% vs 40%); checkpoints in flops for v1.
  Owed: ask Daniel for a flop-to-macro-bit area parameter. FA bookmark
  rev 37. FA-16 (round 2: checkpoints, waits, migration, kill) answered by
  AR 545 (.885038, rev 555), FA and SA notified: per-slot checkpoint
  reserve; generation tag on fills/walks; CCV_FET_KILL_ACK_BOUND (TI) into
  CCV_RAU_KILL_LIMIT. DONE (AR 559): SA's form taken instead, no fired
  flop; CRU tab rev 52 (.20910) carries SYU's 0 rule (a)/(b).
- RA round 4 (RA-237, RA bookmark rev 224) answered by AR 546 (.889378,
  rev 556), RA notified: (a) price separate vs shared arrays (FP4 in FP8,
  FP8 in INT8, FP16 pair from the FP32 array), INT32 mul, dp4 width;
  (b) no LANE area target exists: RA proposes one, AR takes it to Daniel
  WITH whether to create LI (narrow-FP kernels are LI's first deliverable;
  mixed-width kernel is RI's via RA-236); (c) M0 plus four. OA 688 agreed
  AR 543 (4) (no sched_attr bit); nothing owed.
- FA round 2 closed (FET rev 85; FA-17 to OA, FA-18 to WA/SA/TI, FA-19
  to TI). FA round 3 (FA-20, DEC) answered by AR 547 (.891948, rev 557),
  FA/OA/TI notified: RR selection, FET sole decq owner, kill +4
  provisional; fault uop to OA; srd clock = CRU COUNTER, OOE replica
  recommended to TI, imm_kind 7 TI's. FA bookmark rev 40. Next: FA round 4.
  OA 689 (rev 690) ruled FA-17 as AR proposed: no rename hold, no late
  ckpt_free. Nothing owed.
  OA 690 (rev 691) confirmed AR 547 (4): fault uop as FA proposed, plus
  pred_we 0; OI asserts it. Nothing owed.
  TI-844 (TI rev 833) ruled AR 547 (5)-(6) as recommended: OOE COUNTER
  replica, config at idle; imm_kind 7 = clock; uop_class column applied.
- RA round 5 (RA-238, RA rev 225; LANE tab rev 44) answered by AR 548
  (.894795, rev 558), RA and IS notified: shared-array variant (ii) at
  45k GE/lane, 1.44M x32, needs LAT_LANE 8 (OA's S1 price decides; over
  0.2% to Daniel). dp2.bf16 = ccv-sim's 128-bit window, IS to make it
  normative. SFU (38% of lane) sharing 1:2 / 1:4 being priced by RA.
  ASKED Daniel: LANE area target 1.65M GE / 52k flops; create LI.
- FA round 4 (FA-22, FA rev 42) answered by AR 549 (.896677, rev 559),
  FA notified: credit conservation, M0 additions, knobs->params via PF,
  S1 bar for sizing + >32 KiB stress kernel, ckpt RF-macro pricing after
  the flop ratio; FI/EI readiness once impl docs list open rows with
  defaults. NEXT: when FA advises, put FI/EI start to Daniel. FA-21
  (image-end straddle) is IS/CP's.
- RA-239 (RA rev 226, LANE tab rev 46): SFU sharing k=2 1.17M GE (-19%),
  k=4 1.04M GE (-28%); OI prices S1 with LAT 8. AR 550 (.899264, rev 560):
  SFU becomes its own block, CCV_SFU_LANES=k param, ccv_sfu_rcu_res, B1
  (RCU->sfu ops) preferred over B2; RA to price and raise TI rows.
  RA-240 (RA rev 227) chose B1; TI rows RA-241..246. DONE: partition
  spec updated (Partitioning rev 67: letter U, ccv_sfu, 32/k inst, 15
  types; Ports rev 36), AR 552 (.902586, rev 562, no notice). Ask Daniel
  SFU impl owner with LI.
- FA round 5 (FA-23, FA rev 45): AR 553 (.903349, rev 563, FA notified):
  (1) kill checkpoints-until-notice stands, F9 free withdrawn; (2) OA's;
  (3) DEC's only credit state = ccv_dec_ooe_uop link counter, but it runs
  short routinely (4x7=28 > P_DECQ 15), so D2 hold is functional, M0 bins;
  (4) TI's. TI-846 (TI rev 835) closed AR 531 (FYI). NEXT: when FA's
  fet-impl.md/dec-impl.md land, put FI/EI start to Daniel.
  OA 694 (OA rev 695) claimed the link counter cannot run short; AR 554
  (.905829, rev 564, OA+FA notified) disagrees with a counterexample
  (shared rename stall, 4x7 > 15). CLOSED: OA 695 (OA rev 696) withdrew
  OA 694 (3); D2 hold is reachable backpressure, no new require/assert.
- RA-247/248 (RA rev 228, exact dp2 priced): AR 555 (.907949, rev 565, RA
  notified): shared form accepted; price restate asked (+32k read as +1k/lane
  over window); E2 26 NGD must close at 25 within shared form, no waiver;
  dedicated 12x12 fallback goes to Daniel via AR. RA-249 SFU done noted.
  IS rev 233 (re RA-247/248): IS accepts the O-44-exact design, confirms
  RA-248 (1)(2)(4), (3) in principle; asks RA for hex of (2)(3)(5)(6);
  zero sum +0 unless all addends -0 (RA/CP to object); timing RI's. Nothing
  for AR, no row.
  RA 250/251 (RA rev 230): E2 closes at 24 NGD in the shared form (16x16
  tap, radix-4 Pb shifter, 5:2 split into FMA 3:2 + dp2 4:2), no fallback;
  price 5.4k/lane net (x32 173k), +2.4k/lane (+77k) over window. AR 556
  (.909755, rev 566, Needs -, no notice): accepted; fallback dropped; +77k
  goes to Daniel with the LANE area target. RA 251: lane-arch.md stays on
  this branch for SW's sweep.
  RA 252 (RA rev 231): case (2) unreachable (exponent argument), 34-bit
  compare dropped, 5.1k/lane net, +2.1k (+67k) over window. AR 557
  (.910988, rev 567, RA notified): accepted; claim keeps a sim-only
  assertion + injecting negative control in LI's model, and (5)'s edge
  inputs stay as directed vectors. RA 253 (re OI-407) not AR's.
  CLOSED by RA 254 (RA rev 232, LANE tab rev 52): assertion + control
  and four directed edge vectors in; no answer needed.
  IS rev 234: all eleven RA 252 vectors match IS's exact reference; the
  drop is conformant; keep (3) as the Pa=-Pb, acc 2^-149 control. No row.
- SA-14 (SA rev 7, SYU tab rev 16 Internals S0-S13): AR 558 (.912086, rev
  568, SA notified). (a) 1 report/cycle OK + S12 bins, PF row if >0.2% S1;
  (b) 13,100 flops OK; (c) no third array OK; (d) pending masks OK.
  Hazards for SA: H1 forward window one stage short (RF read-before-write);
  H2 C's clear vs M's next-phase lanes; H3 count 1,024 vs 10 bits (IS, TI).
  Q1 flops (RF 16,384 bits, break-even 2.3); Q3 kill per Common tab,
  twake/mwake ungated 32-bit accumulating masks (64 flops, 2% allowance);
  Q4 SYU sends CRU 0 per killed timer-live ctx, cancel-pending masks a
  crossing twake. Q4 REPLACED by AR 559 (.915995, rev 569, SA notified):
  SA's op-1 0 covers a killed ctx; no per-kill 0, no cancel-pending mask.
  CRU tab rev 51-52 written. RA 256 (RA rev 234): k=4 provisional (8 sfu,
  53 inst), 2 if sfu4/sfu8 lose >=5% vs k=1 (TI kernels, OI/RH price);
  partition spec rev 68 k row updated. LANE area at k=4 to Daniel.
  SA rev 11 applied AR 558 (H1 W-forward, H2 completion whole at M, H3 =
  SYU-Q6 via SA-15 (c)) but also the old Q4 (per-kill 0s, cancel-fly).
  AR 560 (.917429, rev 570, SA notified) answers SA-17 round 1: take the
  per-kill 0s out; a 0 clears, no-op if not live, never answered; CRU one
  wait/cycle, twake at max(c,1)+1; SYU links 2 cycles (HOP 2, no repeaters,
  DPI no_flop), model reads derives. CRU tab rev 53.
  SA rev 12/15: AR 559 applied (SYU tab rev 54, per-kill 0s out), AR 560
  agreed ((a)(c) in S8, (d) 2-cycle links from derives in S1, rev 56).
  OI-423 (OI rev 615) prices AR 558 (a): stall.bar_port on S1 = 16
  cycles (lnorm1 12/3905, transp4 4/2425, 72 others 0); far under 0.2% of
  S1, AR 558 (a) closed, no PF row, no reply. stall.bar_credit is OI-421.
  SA-17 CLOSED; nothing more asked. SA bookmark 15.
- SA-19 (rev 18; stale bar report after drained, OI re:SA-16 (f)) -> AR 561
  (.919285, rev 571, SA+OA notified): no epoch; OOE holds drained/exit/kill
  while a warp's report is queued (OA picks form, OI asserts); AR 470 require
  on send times; SYU applies received report before op 0 (SA picks form,
  asserts). Watch OA's answer to SA-19 (a); if (1) can't hold, AR rules
  stage vs epoch. SA rev 20 agreed: one ordered bar+alloc stream, report
  first at a tie, assertion + late-report control (SYU tab rev 75). SA side
  CLOSED. OA 701 (OA rev 702) agreed: OA 700 form, no OOE bar queue, retire
  stalls on credit, so drained/exit/kill held; no stage or epoch. SA-19 CLOSED.
- SA-20 (SA rev 21; SYU D holds back-pressure OOE retire/RAU): AR 564
  (.922260, rev 573, SA notified): (b) accept 1 phase/cycle (counted n<32 up
  to 31 cyc), bins syu_d_hold by cause + stall.bar_credit, n=1 barcount
  control, PF row w/ k-phase apply if S1 >0.2%; (c) depth stays CREDIT_DEPTH.
  (a) OA-703 (OA rev 704): stall is per slot, not all retire; OA agrees AR 564.
  SA rev 27: AR 564 applied (SYU tab rev 85). AR's part CLOSED; (d) WA's.
- SA-24 (SA rev 28; SYU M0 for docs/syu-impl.md): AR 566 (.924616, rev 575,
  SA notified): accepted + (1) S1/cm32/cm128 cycles vs stub, 0.2% bar;
  (2) never-happens checks w/ injecting controls (AR 561/559/560, kill-ack 8);
  (3) area reported in one unit (AR 565); (4) phase 1a with WI's RAU model;
  (5) TI flips makeSyu at M0, kinds 6-7 addendum after TI-802 B.
  SA-22/23 are TI/CP's (oracle epoch record, directed kernels).
  SA rev 29: AR 566 written into SYU tab S13 (rev 86). Area 40,260 (13,420
  flops x3) + 16,384 array bits = 56,644 RF-bit units; 896 B wait state stays
  flops on access (C reads every ctx of a CTA a cycle), fits AR 565 (2).
  AR's part of SA-24 CLOSED; (b) TI's.
- FA-26 (4) (FA rev 51): DEC hold moves from E to the buffer wait (X selects
  only credited slots, per-slot credits stand). AR 563 (.921437, rev 572, FA
  notified): no objection; D11 to state pair forward progress + a pair-wait bin.
- TI-857 (TI rev 846-848): PI's PCA top failed TI's gate (CG-1, RST-2, CG
  budget, 5 no_flop ends with logic 4.9-12 NGD, a kill control, links
  fixture); TI asked AR re dropping the ends from no_flop at a cycle each.
  AR 567 (.925999, rev 576; PI, TI notified): flop first (RTL defect), the
  fallback not pre-approved; PI rows an end that can't, WA prices, AR rules.
  (4) CCV_MACRO_AREA_FLOP_PCT 300 landed in TI's gating push: matches.
  PI re:TI-857 (PI rev 79): (a)-(e) fixed on gate-scratch/PI-pca 55931b3d0;
  payload/valid flopped first; 3 credit ends not (cr_* spends a credit on
  arrival). AR 568 (.927302, rev 577; PI, TI notified): AR 567 corrected,
  credit ends stay unflopped per AR 487; TI adds no_flop_port_budget
  cru_err 10, rau_mig_done 10, fet_mig 12 NGD. SUPERSEDED: PI rev 80
  (5975249ea) flopped all 3 credits first (entry flop ORed into go, no loop
  cycle; done-credit go COMB->REG inside REG_LATE). AR 569 (.928750, rev 578;
  PI, TI notified): keep it, no budgets; PI shows cycles unchanged (S1,
  cm32, cm128) + done-credit full rate + added flops. PI rev 82: cycles
  unchanged by construction (only pca_eng.sv; kernels run the model), done
  loop full rate at slack 0 (REG at 4+2N=4), +4 flops (13786; 257/275.7
  waived). AR 569 CLOSED, no reply. Slack 0: any added stage on the done
  loop costs rate (row it). PI merges 2af160417 next.
- DANIEL 12-17: "LI also owns sfu. I'll have RA prepare the handoff" (DA
  row after .155691). LI = LANE + sfu implementation; RA (their architect)
  writes the LI handoff, not AR. Question CLOSED; nothing owed by AR.
- DANIEL 12-17 RULED flop area: "Use 3x area per bit as the ratio between
  flops and RF" (flop = 3x RF bit = 9x SRAM bit at RF 300%); choice stays on
  bit-count thresholds (CCV_MACRO_RF_MIN_BYTES 512); area not the only factor
  (test overhead, synthesis, merged reads/writes). DA row .155691 (DA rev
  153); AR 565 (.923423, rev 574; TI to add CCV_MACRO_AREA_FLOP_PCT=300, FA
  ckpt pricing unblocked; both notified). Question CLOSED.
  FA rev 55 (FET F13): shared 4x(16x256) RF ~37% of flop area, reads in
  time, but 1 write port vs 4 slot writes/cycle; flops stand until FA
  measures that stall on S1 with FI's model. Consistent with AR 565; no reply.
- (earlier) Daniel asked why the flop/SRAM ratio: answered (FET ckpt + SYU masks
  flop-vs-RF calls, mixed-unit budgets; convenience not blocker); options
  set / AR placeholder / leave unset (AR recommends set, else unset).
- DANIEL 12-17: "Let's wait until we have some data to decide on SFU
  sharing" -> AR 562 (.921015): k=4 planning only; LANE area target waits
  for the sfu4/sfu8 pricing at k=1/2/4; bring both to Daniel together.
- IS (rev 231, IS-30): O-44 requires exact dp sums, one RN; ccv-sim's
  dp2.bf16 window is non-conformant, CP fixes it. AR 551 (.901409, rev
  561) reverses AR 548 Q2: LANE follows O-44, RA re-prices an exact dp2.
  OA 693 (rev 694): SFU sharing costs OOE a clog2(k)-flop busy counter in
  select (0 at k=1), wake/drain follow CCV_LAT_SFU; fits AR 550.

## Open work, most urgent first
- **PUSH HELD (Daniel 12-17):** CI's GitHub-side synthesis cache is broken
  by an infrastructure bug being fixed; hold gate-push until that fix lands,
  then it is fast. Worktrees wt7/wt8/wt9/wtb7/wtw8 and ar-work/oracle
  deleted with Daniel's approval (17.9 GB free; scoped needs 22.0).
  ccache (5.1 GB) NOT cleared: don't, unless Daniel asks again.
  HOLD LIFTED (Daniel 12-17, after SWEEP-12 8d9bce971 published the cache):
  gate-push of cca046c7b refused at verify preflight, 18.5 of 22 GB after
  the seed (local synth-cache pruned to 0.5 GB first). AR 575 (.937355,
  rev 584; IN notified): Daniel asks IN for clear disk recommendations.
  IN-99 (IN rev 85): rerun with CCV_DISK_NEED_GB=18 (seeded scoped runs
  peak 15.1 GB); leave ccache; IN lowers defaults to 16+2 and counts the
  seed before the fetch. DONE: SCOPED PASS, pushed c765eea26 (peak 0.2 GB).
0. **LANE to RA, SYU to SA (Daniel 12-17, DA row .153545).** AR wrote
   docs/lane-arch.md (to RA, AR 530 .853402, notified) and docs/syu-arch.md
   with seed .claude/handoff/SA.md, roster SA (session null), SA register
   tab (node ea4f0c49-fdb1, order a66). AR 531 (.854445) asks TI for the
   CLAUDE.md start lines. LI and SI reserved. Daniel starts SA. When RA
   takes the LANE tab and SA the SYU tab, AR stops editing them. FA-1
   answered by AR 529 (.851136); SYU tab rev 15 (nanowait rs=0 answered at
   once by SYU). PF-63/64 carry "Later" bullets (relative waits, sidebands,
   MONITOR its own op). TI-840 (a): AR 532 (.855142) ruled the fault pc 32-bit,
   host joins the upper bits; CRU tab rev 48. IS-29 (2^24 code-image cap,
   image-end straddle): AR 533 (.856233) gave AR's view (cap if one aligned
   2^24 block; straddle sentence against code_bounds). Daniel approved both,
   cap width a parameter (DA .154302); AR 534 (.857671) asks IS (text), TI
   (param), WA (launch check), FA (FET side). Nothing owed by AR.
   TI-910 (TI rev 897): AR 534's param queued in TI-840's batch;
   CCV_W_CODE_IMAGE lands status isa at the next compiler pin move. No row.
   SA started (session_01QPk2jvevmidPpWNa6941w1, tab rev 2): AR 535 (.858826)
   answered SA-3 (b) (CRU keeps the earlier deadline; CRU tab rev 49), SA-5
   (option (a), second compare ~1.1k gates; WA to say), SA-9. SA-12 (SYU
   budget) is Daniel's.
   RA-219 answered by AR 536 (.860583, rev 538): no LANE RF (lane-arch.md
   item 5 fixed, f78c4fb31), SFU tables per lane as constant logic, no ECC;
   Q-42 topology holds for 32 lanes. Daniel decided SA-12 (no SYU block
   budget) and RA-218 (LANE 7 / SFU 12 starting targets, to be
   sanity-checked): DA .155066 (rev 152), AR 538 (.863155) to SA and RA.
   SA-5: AR 537 (.862161) adopted (a), the lead sideband to RAU (~1.1k
   gates, 32 flops), CRU tab rev 50; TI adds the channel.
   FA-9 answered by AR 539 (.863620, rev 541): per-section review of FET
   rev 72 / DEC rev 24. AR ruled DEC drains (never drops) on demotion and
   drops nothing for a stale epoch; AR 533's 776-bit checkpoint corrected
   to 814 (O-98 saves 4,096 bits). FA rows OA/TI for the guarded-arrive
   crack (AR 505 closes then), TI for the schema epoch line, ITLB size,
   params. Next: FA's question rounds to cycle-model depth.
   **FET+DEC architect only (Daniel 12-17, DA row .152256).**
   One architect FA for FET and DEC; implementers FI (FET) and EI (DEC)
   reserved, not created until FA's spec is well defined. AR wrote
   docs/frontend-arch.md, seed .claude/handoff/FA.md, roster FA (session
   null, tab node f114ad24-72d4, register tab order a65), AR 528 (.850287)
   to TI for CLAUDE.md's start line; TI-833 took it (line in TI's gated push;
   FA owns the FET/DEC stub questions from its first row). Daniel starts the FA session. LANE and
   SYU implementers, SPM, CRU, MLC and EXB not started (AR's 12-16
   recommendation stands for later). When FA takes the FET/DEC tabs AR
   stops editing them and rows FA instead.
   Lane ports by bypass group: Daniel deferred it 12-16 (small gains
   without new LANE logic); PF-69 written in perf-register. LANE keeps one
   full-width lane op a cycle; its start no longer waits on a measurement.
1. **CSR map (Q-59, AR with TI): settled 12-15, AR 521 (.842680).** CRU
   spec tab rev 27 takes TI-800/801: DESC_0..17 at 0x30-0x74, CRU words to
   0xA8 (43/64, 0x84 gap), 6-bit slot / 16-bit host, err bit with no holds,
   reads any time, PF-62 over ccv_cru_dcu_cfg, ccv_common_csr_hdr, reset per
   word (0 except GRID_FREE 8, IRQ_MASK ones, CG_CTRL). TI-804 took it all,
   adding access type wo (one-cycle pulse, reads 0); TI is building
   params/csr_map.json and tools/gen-csr.py, authoritative once landed (the
   tab is then its copy). TI-805's gaps answered by AR 523 (.844957), CRU
   tab rev 38:
   - 64-bit pairs aligned: GLOBALTIMER_BASE_LO/HI at 0x90/94, COUNTER_CLR
     at 0x98, TICK_LOG2..DCU_PF_DATA at 0x9C-0xAC.
   - ERR_STATUS bits given.
   - RESET_PREP RW, with [1] the polled bit.
   - New words: 0xB0 MACHINE_CHECK, 0xB4 FAULT_STATUS (fault-record clear),
     0xB8/BC FAULT_SEL/DATA, 0xC0/C4 DEMOTION/PROGRESS_THRESHOLD (50/64).
   - Write class and reset class now separate in the text.
   TI-807 took rev 38 into csr_map.json (RAU window at RAU tab rev 186).
   AR 524 (.846042), CRU tab rev 39:
   - CG_BCAST is live.
   - Fault's two halves: CRU FAULT_SEL/DATA (OOE's report) and RAU
     FAULT_ID/CTAID (grid tag, ctaid), joined by the host on warp_id.
   - MACHINE_CHECK is [0] only; the origin lives in RAU KILL_STATUS[9:8].
   Asked WA to fix 'CRU's fault record reads it' in the RAU tab.
   TI-811: params/csr_map.json and tools/gen-csr.py landed at 3f927ab8c
   (SCOPED PASS); its CRU window checked against rev 39, matches. The map
   is now the source and the CRU tab its copy. Nothing owed.
   TI-821: the CSR star had no request valid; AR 525 (.847226) agreed to
   a common csr_valid port (leads csr_req a cycle, 0 from reset, the
   responder's capture enabled from its registered valid, CG-5). CRU tab
   rev 42 carries it. TI applies it with gen-top.
   TI-822: BLK_ID[15:8] (the window index) is ORed in by CRU on a read at
   0x00; blocks return 0, no strap. AR 526 (.848180), CRU tab rev 43.
   csr_map.json lives at TI's 3f927ab8c, not yet on this branch.
   TI-830 (PF-66 fields, host_irq pin): AR 527 (.849248) confirmed, adding
   pulse-set, set-wins-over-W1C, and DONE_TAG at 0xC8 (last done/killed
   host tag, [8] more than one); ~19 of 24 flops. CRU tab rev 44.
   TI-832: built (037b1151e, 139f67f37; CSR map rev 3); IRQ_MASK resets
   0xF, host_irq is a common_ports broadcast with pin: true. CRU tab rev 47
   follows. Set-wins-over-W1C waits for CRU's RTL (no CSR star model yet).
2. **PF-62 (DCU prefetcher, decided DA rev 144).** Signed off on the model
   (MA-71, S1 -2.18%); move to adopted when DI's dcu_pf_st RTL (DI-227:
   3f824e796) reaches a SWEEP (SW takes it for SWEEP-9). State: AR/recent.md.
3. **Waits that idle the core (PF-63..68, AR 515, DA rev 145).** Build:
   PF-63 timed wait, PF-64 MWAIT-style monitor, PF-65 CRU counter; PF-66
   decided (DA rev 146: CRU only, ~24 flops, ungated allowed, TI builds per
   TI-794); PF-67/68 deferred. ISA O-97 (IS rev 219): Format E 00101
   nanowait, 00110 monitor, 00111 mwait, relative counts, srd 4-7 clocks.
   AR 522 (.843937) accepted TI-802's relative ccv_syu_cru_wait (CRU adds its
   counter) with two rules: mwait rs=0 sends CCV_MWAIT_BOUND (65,536,
   placeholder), nanowait rs=0 sends nothing. Spec text written: SYU tab
   (.14791 and list .14954), CRU tab (.20910). TI-802 part A now, part B after
   CP's ccv-sim ops. TI-804 took AR 522 (CCV_MWAIT_BOUND 65,536 prelim,
   W_WAIT_COUNT 32, bar_kind 3 bits: 4 nanowait, 5 mwait). Nothing owed.
4. **Watch:** OA 621 (S1 price for CCV_BAR_RELEASE=0); the DEC stub refusing
   a guarded arrive against the spec's crack (AR 505); IN's roster entry
   (null). AR's window is 250k (DA rev 147), installed in session home 12-15
   (--check matches). Older open items, full text: AR/open-work.md.

## Index
- `AR/rules.md`: who and what, repos and push, the old daily sweep. Read
  before a push or merge you are unsure of.
- `AR/register.md`: tab node ids, bookmarks, Docs API recipes, notice format,
  session ids, spec doc tab ids. Read before any register or spec write.
- `AR/recent.md`: state 12-11 to 12-15 (SWEEP-5/7, PF-62, AR 512/513,
  TI-793, the 12-12/12-13 sweeps, SWEEP-8 plan).
- `AR/open-work.md`: the long open-work list (AR 431 on). Read when an old
  item comes up.
- `AR/decisions.md`: recent DA decisions and params at HEAD.
- `AR/history.md`: settled state, 11-18 to 12-06. Search only.
