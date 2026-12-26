# FA handoff (FET and DEC architecture)

FA, the FET and DEC architect (Daniel, 2026-12-17). Session
session_01QPk2jxMKvAaEL9GZtTCYRW, in the roster. Branch
`ccr-6ab7d45c-wdow9c` (custom-cuda-core; the compiler repo has the same
name, unused). Start at `docs/frontend-arch.md`; this file is FA's own.

## Who and what
- FA owns the FET tab (file 7ce32955-b51e, body 75d75b94-1614, rev 250) and
  the DEC tab (file 81386e9d-b797, body 1d1fdcda-739e, rev 101) of
  *Per-block specs* (DJeg9Hh8rkPDecq4hrAz35). Both carry FA's owner line.
  **FET F15 then F14, and DEC D15, D14, D13, D12, D11 then D10, win over older text in their tabs.** Pinned copies:
  `docs/design-snapshots/fet-spec.md`, `dec-spec.md`; refresh both together
  with `tools/snapshot-doc.py` whenever either tab changes.
- FA writes only its register tab (node f114ad24-72d4), minting FA-n.
  Interface and parameter changes: rows with TI in Needs; gate asks: IN.
- FI (FET) and EI (DEC): started by Daniel (2026-12-17) on FA's advice,
  each allowed a merge of FA's branch. Register tabs made by FA: FI node
  71a5a4de-1ecf (file 1ae777ec-ea2f), EI node 91c71b6a-6a49 (file
  80eb71ed-2230); roster entries with session null, which they fill.
  Handoffs `docs/fet-impl.md`, `docs/dec-impl.md`; FA answers their rows.

## Working rules beyond CLAUDE.md
- FA signs rtl/dec/ and rtl/fet/ CCV-L23 feedback declarations ("by": "FA";
  DA-135, IN-128, AR 583), not AR. Signed: dec_emit cc_cd01h (FA rev 144,
  EI-29); ccp_cd01h: SIGNED (FA rev 182, re:IN-152) as {"copy_of":
  "cc_cd01h", "by": "FA"} in dec_emit.feedback.json, EI writes it once
  IN's 1defe4b0e is in a SWEEP; stands only if lint verifies. Same for any
  DEC/FET loop register that drives an output.
- No block flop or area budget; don't be wasteful; meet every timing and
  power rule (Daniel, DA tab 2026-12-17, re: FA-7).
- Decisions are Daniel's; his S1 bar (DA rows at revs 114-115): a gain of
  0.2% S1 or less the architect decides; 0.2-0.5% goes to Daniel; over
  0.5% the architect may approve if the NGD rules hold.
- No dated tasks, no daily task: wake on a notice; at session start sweep
  the register through `register-reader` from the bookmarks below.
- Never write the working tree while a gate runs; draft in the scratchpad.
  A scoped gate that a SWEEP merge widens runs about 4 hours (ngd, cg).
- Merge the newest SWEEP-n source before a push, and, woken by a notice,
  before answering it (`notice.py fresh`). Merge commits only.
- Before claiming a spec is at model depth, run an independent gap check
  (a general-purpose agent reading the tabs as the model's author).
- Docs edits: `update` engine "prose", ops replace/insert with find or
  blocks targets; ids in full (specs prefix m30rdwkg40n, register
  m8yvbw8rqgz). Notices: `notice.py compose`, send_message priority later.

## Register bookmarks (revs read 2026-12-17)
AR 649, OA 778, TI 1015, IS 240, CP 207, WA 230, SA 8, FA 264, FI 95, EI 83, OI 613, IN 134. Others as
the first sweep left them: Conventions 24, OI 594, RA 216, RI 159, MA 585,
MI 233, DI 300, WI 142, PI 75, IN 66, SW 37, DA 149. Newest sweep:
source a1c70b703 (merged 83e12b252).

## Runs in flight
- none at writing.

## Open work, most urgent first
- EI-23 (sel_fn 46.2 NGD) ruled as DEC D14 (rev 71, FA rev 134): 2 heads,
  picks to E, (c2) first else (c1); (c3) rejected. Watch for EI's (c2)
  number, the bypass path (X1's flopped count into the map), and S1 cost of
  any take-to-send 4 (FA takes <=0.2%, 0.2-0.5% to Daniel).
- EI-24 ruled as DEC D15 (rev 72, FA rev 135): heads flopped in dec_emit
  (+3.7k flops; watch CG DCGE and x_new's path), index list across X1/X2,
  per-head killed flop for the kill. TI owns (c) pay_d budget (FA backs 16).
- EI-25 (FA rev 140, DEC rev 73): D15 built (kill by reload at kill_valid,
  list +64b, formation 12.3 so pay_d 16 not needed; TI told). (c2) failed
  at 38.1 -> (c1); bypass 39.8 -> take-to-send 4. EI-26: S1 +0.07%, 74
  +0.68%, redirect +1.4-3.5% ACCEPTED (FA rev 141, DEC rev 74); no
  remainder relief; EI builds (c1) RTL. EI-27 (FA rev 142, DEC rev 75):
  RTL at 41.8; fix (1) EI's; fix (2) approved (head state a cycle late,
  crack remainder waits 2 cycles; chwidth.multi n: 3ceil(n/6)-2 vs
  2ceil(n/6)-1) on a directed microtest. pay_d: use D15 (1)'s E flops.
  sm port ~27: EI tries first. EI-28 (FA rev 143): fix (2) built and
  cycle-exact; 'both hosts' = directed RTL run now + skeleton/SV-hosted
  microtest at ccv_dec (open at DEC M0 until then). dec_slot NGD still
  25.8-27.3, cross-slot 28.4: EI brings options; no waiver meanwhile.
  EI-30 (FA rev 145, DEC rev 76): pop loop 26-27 after in-scope fixes.
  Direction b2: p+3 offered only when other 3 offer nothing (lane 0);
  no budget, no latency. WAIT for EI's b2/b1 model cost (S1, 74,
  single-warp) + b2 check-ngd; FA takes b2 if <=25 and S1 <=0.2%.
  EI-31 (FA rev 148, DEC rev 77): b2 WITHDRAWN (74 +0.44%, contend +9.5%,
  loop still ~32: select 9.3 + compose 12 + pop 11). Direction (i)
  receiver selects from 4 candidate maps by own pop-flop copies (+equiv
  assertion, neg control), then (ii) pair precompose only if (i) >25.
  Cycles must be identical. Still no budget/waiver/latency; >25 -> AR.
  EI-32 (FA rev 149, DEC rev 79): directed RTL run accepted (3ceil(n/L)-2,
  L=1..5; worst 46 vs 31 at L=1 stated). Asked EI to confirm the
  remainder-wait bin. Skeleton/SV microtest still open at DEC M0.  EI-33: bin c1_rem2 confirmed.
  EI-34 (FA rev 151, DEC rev 80): (i) built, cycle-exact, loop 28.5
  (dec_slot) / 29.2 (dec_emit), 22.4/24.7 without fanout; (ii) unbuildable,
  withdrawn. EI: in-scope fanout fixes, then price (alpha) m2 from a flop,
  (beta) walk capped at 2 slots, in the model. FA-38 (open, AR): raised
  early; when numbers land, add them to FA-38 and get AR's choice: a cut
  at <=0.2% S1, else a declared exception. No budget/waiver/moved cycle in
  RTL until AR rules.
  AR 585 (AR rev 594; DEC rev 81; FA rev 153): (gamma) Shannon-expand the
  loop's back end (per-candidate pop/pointer/nf/bz outcomes; per start slot
  for p, select last) + fanout <=4 per leaf, FIRST; then alpha, beta.
  alpha/beta by Daniel's S1 bar (74 + multi-warp reported); a 25 NGD
  exception is Daniel's only, via AR.
  EI-35 (FA rev 157-158, DEC rev 82): fanout work -> 27.2 both units (2.2
  over; logic 23.5/23.6); alpha WITHDRAWN (no level); beta priced S1 0.0%,
  74 +0.591%, multi-warp +2.978%, contend +6.23%, RTL 24.4/24.6 = fallback
  only (black eye). Waiting on EI's gamma (residual ptr->pon/nfo/hold->pop
  is its target). L23: IN-128 done at ebcb0bc61 (IN's branch), reaches EI
  with next SWEEP; FA's signature then stands.
  EI-37 (FA rev 159-160, DEC rev 83): gamma built, cycle-exact, loop
  itself <25; residual fanout: dec_slot 26.0 (dec_map pair bits, ABC +-1.6),
  dec_emit 25.4 (em select fo60). Directed: em select copies (<=~800 flops
  ok), per-group pair bits; bar <=24.5 both units on 2 consecutive runs;
  explain dec_emit cells +47% (59.5k->87.6k). Not to AR unless these miss.
  EI-38 (FA rev 161-162, DEC rev 84): dec_emit CLOSED 23.1 (0 flops; k2
  via m2); area +28k = gamma's per-pointer compositions, ACCEPTED. dec_slot
  25.0-25.5 (candidate-map next state, off the loop): beta REFUSED for it
  (+3% multi-warp for 0.5 NGD). EI does (a) row bit fo17->16, (b) retime
  row select across pop copies. Bar = rule: <=25.0 on 3 consecutive runs
  (replaces 24.5). Miss -> AR/Daniel, FA recommends exception over beta.
  EI-39 (FA rev 163-164, DEC rev 85): (a) built; flop-to-flop CLOSED both
  units (dec_slot 24.8, dec_emit 23.1/23.7). (b) withdrawn (no tail room).
  Residual: dec_slot input sl_sm 25.4 (cross-unit gamma selection loop,
  fo11 + enable). EI tries (c) enable-free latest pop copies within the
  2% allowance. FA-38 SENT TO AR (rev 164): if (c) misses, FA recommends
  Daniel grant a declared exception <=0.5 NGD on that input path over beta.
  EI lands (i)+gamma+step1+(a) after CG/lint/run-rtl + EI-36's SWEEP.
  AR 587 (AR rev 597; FA rev 165 relayed): agreed (c) then exception over
  beta; AR takes it to Daniel same turn on: (1) spread >=3 variants, cap =
  worst; (2) one named cross-unit path, ratchet only after Daniel; (3)
  deferred v0v-split fix named with cost + trigger. Waiting on EI's (c).
  DANIEL RULED (DA rev 158, via AR; FA rev 166-167, DEC rev 86): ratchet NGD
  waiver OK for dec_slot sl_sm/sl_flag input path only; revisit after
  top-level block construction; beta NOT taken. Entry only if (c) misses,
  cap = worst of >=3 variants, cites Daniel + v0v split. FA-38 closes when
  EI lands. dec_slot sl_en 74% medium returns if still <75%.
  EI-40 (EI rev 73; FA rev 168-170, DEC rev 87): (c) does NOT fit (64-128
  flops over per variant vs 24 left, union 170). Entry made by EI with its
  landing (OI-318 interim precedent; row to IN if check-ngd refuses a new
  key, FA backs): sl_sm/sl_smn/sl_flag inputs, cap = worst of 4-variant
  rerun (25.4 today). x1dm (25.3 f2f, v2) and bz NGD-7 (13.4/12, v3) fixed
  inside the rules first. Notified EI.
  EI-41 (EI rev 74; FA rev 171-172, DEC rev 88) SUPERSEDES: 9e8d4a169 (lv
  kept) meets rule 24.9/24.9 x3 -> (A): NO ratchet entry at landing; rule held
  on landed source, not margin over variants (spread ~0.6, margin 0.1).
  EI adds xhl one-hot fix before landing (cone from ops.json); no X1 copies.
  Waiver ready for the named pop path alone if a later change puts it over
  (cap 25.1 per AR 589; FA rev 173-174, DEC rev 89-90 replace 25.4); other
  paths fixed in-rules by the changer. FA RULED: rev 84 bar = landed source,
  3 runs, NOT every variant (rev 168 wording withdrawn). AR 589 took (A);
  FA still wants xhl before landing. Notified EI + AR.
  EI-42 (EI rev 75; FA rev 175-176, DEC rev 91): xhl one-hot built
  (4a81c82e9, ei-xhl-oh) but re-rolled base to 25.2/25.5 -> PARKED; 9e8d4a169
  lands at 24.9/24.9 after EI-36 SWEEP, no entry (IN-149 dormant; keys NGD-3
  sl_sm/sl_smn/sl_flag_cd02h). Re-roll from elsewhere (ops.json) -> EI, not
  its maker; named path >25.1 with no in-rules fix -> FA -> AR.
- EI-44 (EI rev 77; FA rev 178, DEC rev 92 amends D13 items 3/8/9):
  u_cg + CSR hdr + wake flop in ccv_dec on core_clk (CCV-L22); dec_ctl keeps
  wake hold, ack counter, quiesced. Kill: RCU's core_clk detector in ccv_dec
  (kv_q, mask/epoch under kv_q, kill_valid in wake); each child re-flops kv_q
  into its OWN flop = the enable (CG-5 as written; FA does not read CG-5 to
  admit a parent flop). Timing unchanged. Gated-kill control at ccv_dec.
- EI-45 (EI rev 78; FA rev 179, DEC rev 93): real check-cg fails both units
  (dec_slot 10 CG-1 form; dec_emit 157 vs 141.8 from ct_cd02h -> gp/gn/adj
  from ct.cr). SWEEP ops.json re-rolled dec_slot 24.9 -> 25.5. NEW BAR:
  endpoints with ccv_op_attr/ccv_op_slots in cone <=24.4 x3 (0.6 margin);
  others 25.0; xhl one-hot then X1 copies allowed; else land 25.0 and FA
  takes margin to AR (AR informed). Top's kill mask = data only.
- EI-46 (EI rev 79; FA rev 180-181, DEC rev 94-95): rev 92 kill rework +
  dec_ctl built (50aa5d181): run-rtl/CG pass, dec_emit 22.7, dec_slot
  25.1/25.1 (xhl f2f; sl_sm = waiver path at cap -> entry due at landing).
  Ruled: quiesced waits for credits home; ack clears at kvq; ct gate OK.
  NEXT for EI: X1 word copies (no one-hot), gated on rq's enable. If xhl
  stays >25.0 -> FA takes (A) xhl named path to AR for Daniel. B refused.
- EI-47 (EI rev 80; FA rev 181, DEC rev 96-97): OUTCOME 1 on f928ceebc:
  xhl own word copy (48 flops) + rsz reset copy -> dec_slot 24.5 f2f, ops
  cones 23.7, sl_sm 25.0 (meets rule: entry only if check-ngd reports over;
  waiver dormant). (P) accepted: ack/ka/epoch copy in ccv_dec on core_clk,
  ack <= !kill_valid && (ack||set); ccv_dec 6/7 outside (nothing more w/o
  FA); epoch 2 bits. Next: step 5 ccv_dec, landing on EI-43 form.
- EI-48 (EI rev 81; FA rev 183, DEC rev 98 amends D11 (5)): ccv_dec built
  with (P), two gates (CCV-L25). RR pointer froze under gate vs model ->
  (B): advance only on a cycle with a tier-1 slot occupied (model + RTL);
  assertion gated => none occupied; M0 rerun, S1<=0.2%/74<=0.5% FA's call.
  (A) phase counter refused (sleep toggles, CCV-L22, 7/7); (C) refused.
- EI-49 (EI rev 82; FA rev 184, DEC rev 99): (B) built on ei-dec-emit
  192f0a613 (gate-scratch/EI). S1 0.0%, 79 kernels -0.388% (contend -8.2%,
  vadd4 +0.17, vadd6 +0.15): ACCEPTED. Kernel bound now read on all of
  build/oracle (79). Sample point = ne at cycle start (into D11 (5)).
  dec_kill_wake widened to kvq||ka!=0, ka+kac both kept (8-flop gate),
  children measured with CG_LIVE override open: all accepted (IN FYI).
  ccv_dec 176 flops, 170 in 2 gates, 6/7 outside, NGD 5.0/3.2, 211 cells.
  Landing row (FA rev 184 (7)) must carry: ccv_dec nums, dec_emit ops-cone
  vs 24.4, dec_slot 3-run figures, lint verdict on ccp_cd01h, contend trace.
- EI-50 (EI rev 83; FA rev 186): IN-152 in SWEEP 40eaa31b4 (merged here);
  lint accepts ccp_cd01h copy_of. check-ngd: sl_sm_cd02h over 25 on landed
  source -> outcome 1: EI asked IN for INTERIM_BASELINE dec_slot
  {'NGD-3 sl_sm_cd02h': 25.15} (AR 589 cap 25.1 + 0.05). FA confirmed cap
  (not depth+0.05), sl_sm only. FA-38 waits on IN's key in a SWEEP, then
  EI's landing row.
- AR 603 (AR rev 614; FA rev 187, FET rev 150 F17 (7)): BTFN recorded,
  A-42 superseded. Daniel opened dynamic prediction + predicted mask rows
  on AR's branch fdc8d30e8 as PF-70/PF-71, CLASHING with MA's PF-70 in
  SWEEP 40eaa31b4 -> asked AR to renumber (PF-71/72). FI to add bins:
  branch_resolved (at resolution), jump_resolved, mispredict_fwd/bwd,
  mispredict_div, ckpt_full_jump. Jumps keep checkpoints (F15 (5), OA 702);
  F5 sentence marked superseded. loop ckpt_full 304 cyc = PF-17 signal;
  PF-17 deferred for v1; FA brings ckpt_full figures to AR when bins land.
- EI-57 (EI rev 90): fd0695f48 = default c1=1/15 + remtwo; svh DEC PASS L=6/3, control fails both hosts. FA rev 264: DEC M0 complete, TI flips makeDec now (+ sim/dec/ in rcu_ls). AR told of FA-38 correction.
- TI-1028 (TI rev 1015): 78adcee pinned at d2b046700 (FMIN in). FA rev 263: FI runs pathtrace-prod and -pred at 12 KB/24 ckpts (cycles, mispredicts, F17 (8) warm rate, split share, TI-1022 status). NEXT: state prod floor = FI rate - 0.3 (predsim 49.13 -> ~48.8) in F18 (1); -pred vs prod cycles > 0.2% -> CP if-conversion estimate. -mw waits TI-1024 streaming oracle (provisional 49.1). Also told OI: RH drop all oi503 oracles (stale pin).
- EI-54 (EI rev 87): c1=1/15 default, 79 clean. S1 stub 1363 / c1=0 1366 (+0.22%) / default 1367 (+0.29%); total stub 171,910 / c1=0 +1.44% / default +2.09% (+0.63% over c1=0, accepted). FA rev 261: (c1) cost accepted, push default+microtest; BUT c1=0 vs stub drifted -0.388% (EI-49) -> +1.44% unexplained: EI bisects 192f0a613 vs now (vadd, atomkill, loop, provswap, divtail2, div, spinwait) + vadd stall bins; TI HOLDS the makeDec flip until FA answers.
- EI-55 (EI rev 88): S1 gap = stub take-to-send 0 vs model 4 (vadd trace shifted 4). FA rev 262: drift WITHDRAWN (FA misread EI-49's -0.388%: rule (B) vs prior model, 174,637->173,959, not vs stub); bar vs stub was the wrong measure; default held to accepted (c1) costs. Hold lifted: TI flips after EI's landing row (default + remtwo + svh DEC section passing).
- EI-53 (EI rev 86): model default was c1=0 (dec_core.h), RTL is c1=1/parts 15. FA rev 260 / DEC rev 101: (a) model default = RTL's form; EI reruns 79 kernels + svh (S1 within 0.2% of stub, total within 0.2% of EI-26/27's accepted); remTwo microtest plan accepted (L=6 and 3, c1-rem1 control in both hosts; CCV_DEC_LANES out of reported runs); then TI flips.
- EI-52 (EI rev 85): flip DEC model to default (makeDec, as makeMiu 024b0215a); EI says Daniel asked in EI's session (told Daniel in FA's chat). FA rev 259: M0 met except item 2's remTwo microtest in check-sv-hosted (EI-28 'both hosts'), which precedes the flip; then TI flips + sim/dec/ into gate-scope rcu_ls.
- EI-51 (EI rev 84): DEC RTL landed 360c601c3 (SCOPED PASS 29/40). FA rev 258 accepts: sl_sm 25.0 (rule 25), block CG 246/13,410 = 1.83% (22 flops spare); FA-38 closed under DA rev 158's ratchet (FA rev 264 corrects rev 258's 'no exception': sl_sm reads just over 25 without the entry); EI-57 caps it at 25.05. DEC rev 100: u_cg/u_csr_hdr take kill_detect_rst_cd01h_n (RST-2).
- FI rev 95: 12 KB + 24 ckpts on F17 (8): cm32 (A, ret by RAS) 98.91 passes 98.6 ((B) 98.55); cm128 97.36 is ONE iteration, cold (never reaches 0x455c), not its warm N=2 floor figure (predsim warm 98.94). FA rev 257: asked TI for a streaming oracle (gates cm128 N=2, prod-mw, prod-pred-mw floors), FI whether already raised.
- FI rev 93 (re:CP-131): pathtrace 78adcee 12 KB/24 ckpts: 9,395,593 cyc; every-resolution 70.56 (incl 16,129 jumps), branches 62.62, w/o splits 89.99; splits 66% of 22,359 mispredicts; jump_ids stall 0.08%; penalty 8.27. MIU pred-memory check fails late (TI-1022: stale P1, with MI/OI). Prod forms wait on TI's FMIN (79dc9236a, rides 78adcee pin) and -mw on a streaming oracle. **FA rev 255 / FET rev 249 F17 (8): the floor measure = warm guarded branches + rets (predsim's count), jumps excluded.** Asked FI which measure FA-43's cm figures used: every resolution (jumps in). FI rev 94: cm32 24.7 KB on F17 (8)'s measure 98.55 (rets redirect until ptgt compare) or 98.91 counting rets by RAS pop. FA rev 256 / FET rev 250: a ret counts by FET's predicted target (98.91 passes); FI reports both until the ptgt compare lands, then they must agree; asked for cm32/cm128 at 12 KB on this measure.
- re:CP-131 (FA rev 254): CP released 78adcee (PF-73 (2): zero-base .shared, branch-negate fold; includes 1cdd677's -pred twins). Negate = guard pred_neg, DEC already decodes it. predsim 12 KB (24.7) / split / warm groups on 78adcee (extract cc8, cfgs k12, oracles bench/o12, r12_*/rc12_*): prod 49.13 (49.19) 39.60% 1,383,305; -mw 49.38 (49.52); -pred 55.58, 36.51%, groups +0.5%, mispredicts -46%; -pred-mw 56.21, -47%. Recon 0 breaks. Asked TI to pin 78adcee (not 33c866c), FI to run FA-44 tracer on 78adcee (4 prod forms + pathtrace, 12 KB, 24 ckpts: cycles, rate, mispredicts). Provisional floors 48.8 prod / 49.1 -mw. If -pred > 0.2% in cycles: CP estimates an if-conversion pass.
- **AR 633 (DA rev 173), Daniel's three decisions:** (1) 24 ckpts stand, ~12,150 flops (OA 792: jump ids only for BRA/C_BRA/CALL; rets and reg jumps take storage ids; squash frees jump ids; ptgt 6; OOE ~3,450; OI-514 confirms, will measure rob_w/rat mux level). (2) v1 = 12 KB predictor. (3) pathtrace-prod AND -mw (62.98 < 63.1 at 12 KB on 885d950) floors re-based = FI warm rate - 0.3 on TI's pinned release (33c866c) at 12 KB + 24 ckpts, once FI's FA-44 cycles confirm the layout gain; provisional prod 48.3 (predsim 48.61, scratchpad r11_p.txt). Divergent prediction stays a study (unscheduled). FA-48 (FA rev 253; FET rev 248) applies them: TI rows TAGE_ENTRIES 1024, TAGE_TAG_BITS 9, LHT 128, LPHT 4096 (CKPT_PRED_BITS -> 140); FI default. NEXT: state final prod/-mw floors from FI's FA-44 rates.
- **AR 632 (DA rev 172): Daniel approved 24 checkpoints (6/slot) + storage-free jump ids.** FA-47 (FA rev 252; FET rev 245: Checkpoints paragraph + F15 (5) amendment, ckpt_ids_full bin): TI params CCV_P_BR_CKPTS 4->6 (storage), new CCV_P_BR_CKPT_IDS 8 (ids >= BR_CKPTS are jump ids), W_CKPT_ID 3, ckpt_free 8/slot, schema contract text. OOE DOES need a small change (FA corrected AR 632's "no OOE change"): ooe_rat C / ooe_rob_w, ooe_redir NK storage 4->6, ids 8, jump ids write no RAT ckpt/record; ~3,200 OOE flops; total ~11,900. Awaiting OA confirm, TI params, FI default, EI width.
- CP-130 (FA rev 251): rotation doesn't apply (clang rotated); merged conditions -5..-13.5% controls, +0.4..2.3% groups: no twins unless Daniel declines 24 ckpts. CP moves to PF-73 (2).
- FI rev 89 (re:CP-128 + AR 627): cm32 cycles vs 16 ckpt jumps-checkpointed, 33c866c (base): 16+jump-nockpt -1.87% (-0.37%); 24 -6.14% (-5.18%); 24+jump-nockpt -6.68% (-5.46%); at 24 release = base. FA rev 250 to AR for Daniel (asked in chat): 6 ckpts/slot + jumps on the 2 spare ids (3-bit id, 8 ids) with no storage, no OOE change; ~8,700 flops; ids-full 210 cycles. On yes: TI rows CCV_FET_CKPTS 6, CCV_FET_CKPT_IDS 8, widths; F15 (5) amendment. CP told: rotation after PF-73 (2) (reversed). AR 628: -pred twins stay twins; floors on natural form; FA reports FI cycles + lanes, split share, predict-correct; >0.2% gain -> CP estimates if-conversion. TI-1007: FA-42 landed a9d68b60e (CLOSED); 885d950 pin next (TI must still move to 33c866c).
- CP-129 (CP rev 205): traversal study done (f61e5d6, release in flight): pathtrace-prod-pred / -pred-mw source twins (PT_PRED branch-free inner step); warm controls -42%, groups -1.0% / -0.5%. FA rev 249: rotation (CP-128 b) ahead of PF-73 (2); on release FA runs predsim (split share, ceiling, rate) vs prod for Daniel's FA-46 question; FI adds both twins to FA-44 (24.7 KB, 16 ckpt, N 48). If-conversion pass ranked after cycles. NEXT on release: fetch, mkcfg, gen-oracle, sizesR + recon.
- AR 627 (AR rev 643): N = lowest geomean of cycle ratios to N=48 over divergent benches; guards no bench >0.2% worse, S1 within 0.2%, never off. FI runs cm32 at 24 ckpts on 33c866c + base. CP-128 (CP rev 204): cm32's warm controls +5.7%, all unconditional jumps (6,012 -> 10,219) from two latch jumps in core_state_transition. FA rev 248 ranked (b) CP rotates loops first, (a) no checkpoint for jumps (OOE PF row, OA 702) measured by FI's model switch at 16/24 ckpts; Daniel's 24-ckpt question waits on those runs (told AR; tell Daniel).
- FI re:FA-44 partial (FI rev 88; FA rev 247): 548a464 vs base, F18 24.7 KB 16 ckpt: cm32 +1.03% slower (warm ckpt_full +12%, layout adds controls), cm128 -1.82%; no splits. Asked CP for control counts base vs layout. S1 (13,814) is N-invariant, so FA proposed to AR: N by fewest cycles summed over the multi-warp benches, never off. Tracer benches on 33c866c wait on TI's FA-42 push.
- re:CP-127 (FA rev 246): 33c866c separates nested loops before merging latches. Warm, exact: prod = 548a464 (1,413,575 @48, 1,120,355 @1024, 9.19 lanes, 48.58 predsim, no region breaks); tracer = b2e75a3 (1,658,489 / 1,395,620). TI pins 33c866c; FI's tracer benches on 33c866c. Release extract scratchpad cc7 (cfgs k11); oracles deleted.
- re:CP-126 (FA rev 245): b2e75a3 (src df0a06c) adds -ccv-merge-latches (default on). Warm groups vs 548a464: tracer -15.5% @48 (1.66M), -19.1% @1024 (1,395,620; 8.24 lanes); prod +2.1% @48 (1,443,069), +2.6% @1024 (1,149,000; 8.98). Predsim 24.7: prod 53.60 (split 37.98, ceiling 62.02 < 62.8), tracer 66.30 (split 27.56). FA: keep on; CP separates nested loops next. recon.py's region test flags continue arms to the merged latch (prod 0x5a6c/0x5c20, tracer 0x57da/0x582c): overstated late, not a defect. TI may pin b2e75a3; FI runs FA-44's tracer benches on b2e75a3. Oracles: scratchpad bench/o9 (cfgs k9, release cc6; warm prod 0x4b4e, tracer 0x493c, fe 0x4aa6).
- AR 622 final (FA rev 244), from FI's FA-43 (FI rev 86): cm32 12k +0.02% cycles (98.67 vs 98.68), cm128 cold +0.45% (97.28 vs 97.40), BTFN +60.5/+31.5%. FA recommends 12 KB for v1. Penalty 7.36 cyc at FET input (+4 link +OOE compare). 24 ckpts (6/slot) -5.2%/-5.1% for ~8,700 flops + ckpt_id 2->3 bits: Daniel's (asked in chat); on yes, TI row CCV_FET_CKPTS 4->6/slot. D empty issue: OOE back-pressure 74% cm32 / 88% cm128. Also asked Daniel: FA-46 (a) re-base prod floor vs (b) divergent study.
- FA-46 (FA rev 243; FET rev 241): **Daniel ruled (in chat, 2026-12-25): floors count every resolution, lanes agreeing or split; if divergent prediction is needed to reach goals, show it clearly.** DA rev 162 stands; lane-agreeing only beside a floor. F18 (1) now has a divergence table (split share, ceiling = 100 - share, F18 rate, floor, met?). Only pathtrace-prod at 548a464 fails: ceiling 59.19 < floor 62.8 (F18 48.58, lane-agreeing 82.07). PF-72 rungs on 548a464 prod (pf72w.py, 23KB): base 48.51, last mask 44.98, group 39.60, lane 39.31, lowest-n 47.54, trip 33.57; perfect split 89.4. To Daniel via AR: (a) re-base floor on 548a464 after FI's FA-44 cycles (FA recommends) or (b) fund a divergent-prediction study. pf72w.py's --diff path is broken (rec undefined); tracer twin not run.
- AR 624 (AR rev 640) on FA-45: FAIR_N goes up if (a) FI sweeps N 48,64,128,256,512,1024,2048,4096 in cycles over S1 + running benches (TI takes best N passing the S1 bar), (b) FA names a forward-progress kernel + worst wait, (c) never off. FA rev 241: test/kernels/spinwait (check-kernel runs it at CCV_FAIR_N; -fairness=0 control hangs); ccv-sim lane 1 first issues at ~2N picks (106/2058/8202 at 48/1024/4096); worst case 32 x N picks (M0 assertion AR 543 (2)); CCV_W_FAIR_CNT = clog2(N) widens by derive. Lane-agreeing floor basis goes to Daniel (departs DA rev 162): FA reports both forms per bench meanwhile (rev 241 has them). FI-34 (2) answered rev 242: AR's eight points, F18 24.7 KB at 16 ckpts (not BTFN), N>63 waits on TI's FAIR_CNT widening (FI-34 (1)). FA-44 amended rev 240: FI measures 548a464 vs base (base twin byte-identical to f8e394b's). TI-999: 548a464 runs from the pin.
- CP-125 (CP rev 201): layout for reconvergence released 548a464 (default on; sel on). FA rev 239 (AR 623 after + FA-45): recon.py on 548a464 prod (warm 0x4b4a): 0 invariant breaks, 7.58 lanes (base 3.34), 1.41M groups; all late splits are fairness's. FA-45 asks AR: CCV_FAIR_N 48 -> 1024 (prod groups 1.41M@48, 1.62M@256, 1.120M@1024, 1.1198M@4096, 1.1196M off; tracer warm 0x493c 1.96M@48, 1.72M@1024, 1.66M off); FI's sweep-fair.sh confirms cycles before TI moves it. Predsim 548a464 24.7/12: fe 92.03/92.00, tracer 65.83/65.95, prod 48.58/48.61 (split share 40.81%; lane-agreeing 82.1% vs base 81.0%). Proposed floors for divergent benches over lane-agreeing resolutions. Oracles: scratchpad bench/o6 (cfgs k6; cc5 = 548a464 release).
- TI-997 (TI rev 984): F18 params landed 363fad9fc; FA rev 238 confirmed BTB_WINDOWS = entries (256 sets), CKPT_PRED_BITS 141 derive (12 KB rung gives 140 by itself), HALF_BITS; optional: derive the literal 4 predictions from ways x slots. cm128 one iteration now peaks 8.1 GB in FI's model.
- FI-33 (FI rev 83) answered FA rev 237, FET rev 239: F18 (9) and (4)'s ret bullet marked as the rule after OI-501 (every ret stops its group until then, per (14)). FI-31 closed (3e91d4b30). FI's FA-43/44 runs: cm32 done, cm128 and release-vs-base running.
- AR 623 (AR rev 639) answered FA rev 235: (2) recon.py (FA/recon.py <oracle.jsonl> <warm>: CFG from the oracle, ipdoms, each divergent split on time/late at its ipdom, AR's invariant per region). Base pathtrace-prod: with fairness off (CCV_FAIR_N=100000000 gen-oracle into bench/o5) all 7,799 invariant-ok splits on time -> no HW hint, no PF item. Breakers: layout (55% of splits; loop-body arms jumping to header 0x5d96 = the 4 traversal branches, fix single latch at top PC; blocks past join 0x7fda->0x4e54, 0x704c->0x711a) and FAIR_N 48 (3,229 late at ok regions) -- but fairness off costs +53% issue groups today (1.94 vs 3.34 lanes). Keep N 48 until CP's layout lands, then sweep-fair.sh and ask TI to raise it. Before: 3.34 (base) / 3.10 (f8e394b) lanes, 33%/34% on time. After: rerun on CP's flag. (6) FA-44: FI runs coremark32/128 f8e394b kernels/ vs kernels-base/ (after FA-43); TI asked whether S1 can run from an unpinned release's exports.
- CP-124 (CP rev 200): PF-73 (1) released f8e394b with release/kernels-base/ twins; CP finds divergent kernels swing tens of % with layout. FA rev 234: predsim on f8e394b (oracles in scratchpad bench/o4 via k4/ cfgs; warm: opt fe 0x4abe, opt prod 0x4c1e, base as before): prod 65.49/65.28 (opt) vs 63.27/63.19 (base, = 885d950), warm res +10.9%, split share 18.85 vs 21.87; fe unmoved. Told AR: layout moves 2.2 pts > rung gap 0.08-0.38, strengthens 12 KB; divergent floors re-base per pin. CP's twin export (traversal restructure) is CP's next task.
- TI-993 (TI rev 980) re:FA-42: cause found. 19 ISA opcodes missing from params/ops.json (shifts, XORI, SETP_*_NP, CVT_F32_*, FABS/RCP/C_FMAX/C_FMIN) -> DEC kFaultIllegal; plus the skeleton padding a folded source wrong (FFMA_F0 R14,R5,R10,R5) -> false wrong-path CHECKs and wrong DEC uop sources (check EI's DEC model doesn't share it). Not the frame. Fixed: frontend 2,649,667 cyc, pathtrace (warm 0x4af6, NOT 0x4ac6) 10,016,357, prod 11,549,744, all clean at 885d950; mw clean on a prefix. Lands on TI's next push with pin 885d950 and test/bench entries; then FI runs the four for AR 622's revisit and RH reruns OI-503. Nothing asked of FA.
- AR 622 (AR rev 638, DA rev 171): size decided on the benches that run now (coremark32/128), revisit after FA-42. FA-43 (FA rev 232) asks FI: cm32 at 12k, cm128 at 24.7/12k/BTFN (test/bench, one iteration per TI-991), penalty with B's refill, optional cm32 12k at 24 ckpts. Interim to AR (FA rev 233), predsim at FET rev 235 (sizesR.py: NSLOT=4 SLOTRANK=1 EQ=whole FILT=1 DEDUP=16 BLK=1 HASH=fold; tracer by --diff pathtrace pathtrace-spp1), 24.7/12 KB: cm32 98.95/98.93, cm128 98.95/98.94, fe 91.93/91.88, tracer 62.55/62.55, prod 63.27/63.19, mw 63.36/62.98. Recommends 12 KB + 24 ckpts; reverse if FI's cycle gap > 0.5%. Next: FI's numbers -> final report to AR.
- OI-503 coremark load-use (RH, FA rev 229 to CP): rev 229's per-cycle shares VOID (slot counts over cycles); corrected FA rev 231: loads are 34.0% (cm32) / 29.2% (cm128) of retire.head_wait, lane_confirmed (execution latency) 38.0% / 40.3%, so (4) scheduling ahead of (3) for coremark. OI-504: divide by active slot-cycles; FA asked OI for retire.slot_cycles (rev 230) and RH for load share of retire.head_wait meanwhile. RH keeps its six oracles (22 GB) for the FA-42 rerun.
- FA-42 (FA rev 228; TI, FI, AR): the skeleton can't run frontend/tracer (18788c3) or pathtrace-prod/-mw (885d950) from launch.txt cfgs (RH's runs at 1634d25b5: early finish, mem_mismatch, check_failures; RH guesses launch.txt's frame line, IS-25/O-83, unconfirmed). FA's figures were ccv-sim oracle only. Blocks AR 620 (2) and OI-503 on those four; coremark32/128 run. AR 621 (FA rev 227): asked CP for a pathtrace-prod twin with 0x5f2a/0x5f34/0x5f64/0x5f6e restructured (bound 63.1->69.3%). RH (session_01QPk2jvfKM1V5rRfip8FC86) runs OI-503's sweep.
- CP-123 (PF-73 survey; CP rev 199) answered FA rev 225: agreed if-conversion ranks 5th (tracer hard branches are BVH loop-level divergence; FA withdrew rev 224's claim). Cycle breakdown per bench: FI = D empty-issue cycles by cause (with AR 620 runs; OOE back-pressure separate); OI-503 = load-use from retire.head_wait.load_at_miu + load_unissued (FA rev 226 confirmed; OI sweeps six benches); divergence = CP's SIMT efficiency. FA owes CP one joined table per bench when FI and OI report.
- AR 619 (PF-73, compiler optimizations, DA rev 169) and AR 620 (DA rev 170: predictor size waits for FI's IPC) answered FA rev 224. AR 620: FI asked for six benches x {f18 24.7 KB, f18 12k, BTFN} at 16 ckpts (cycles, warm rate), S1 IPC, penalty; kernel.cfg recipe given inline (mkcfg.py not yet in a SWEEP). Told AR: S1 can't separate the rungs (13,794 under F18 and BTFN). AR 619: FA gives predsim figures per CP release, FI cycles. Hard-branch list for CP (hard.py: NSLOT=4 SLOTRANK=1 EQ=whole FILT=1 DEDUP=16 BLK=1 HASH=fold python3 -I hard.py <oracle dir> <warm pc>; imports s8lib.py): prod's six branches 0x5e04-0x5fac hold 52% of misses (mostly lane splits). bench/oracle/pathtrace (tracer) has no warm 0x4ac6 in this oracle: not re-run.
- FI-31 (FI rev 82) answered FA rev 223, FET rev 235: (c) a confirm whose branch list differs from L0's record = history override (restore, apply B3's record, rewrite L0, restart younger lookups; FTQ block stands; l0_rec_stale). Keep the 4-branch record. FI-30 result: cm32 98.92 (floor 98.6), -37.7% cycles vs BTFN. Checkpoints 24/32: cm32 -5.2%/-7.4% cycles, S1 -0.1%: told AR (CCV_P_BR_CKPTS is OA/TI's; FA backs 24).
- FI-30 + FI-29 (6) (FI rev 80) answered FA rev 222, FET rev 234: FI's cm32 94.95 was F18's 2-controls-per-window BTB rule (predsim had no BTB; predsim7e.py NSLOT=2 gives 94.96; NSLOT=3 96.76; NSLOT=4 98.90; fe 86.79/90.22/92.04). Fix: a window lists its 4 lowest controls in up to two ways of its set (half bit, entry 77 b); c = 0 for lowest, 1 rest (SLOTRANK=1: cm32 98.95, fe 91.93, prod 63.27). L0 entry carries its block's history record (<=4 guarded branches: path 2 + LHT entry 8, count 3; 2,752 flops, not yet in (12)'s inventory), applied at B0; override restores. Asked FI to price 24/32 checkpoints (ckpt_full_warm 7.5% of cycles). TI told CCV_FET_BTB_HALF_BITS 1. Run predsim7e via sizes8e.py with EQ=whole FILT=1 DEDUP=16 BLK=1 HASH=fold [NSLOT=4 SLOTRANK=1].
- FI-29 (FI rev 77) answered FA rev 221, FET rev 225: all five readings stand (L0 miss: B1 in B0's cycle; issued L0 end control stands, L0 rewritten, l0_stand bin; duplicate dropped whole: predsim7e.py EQ=whole cm128 98.90 vs EQ=tage 98.59 vs application 98.68, others equal; upd_steal as FI read; 12 KB tag fold 9/8). FI-28 closed by FI.
- FI-28 (8)-(11) (FI rev 76) answered FA rev 220, FET rev 222: BTB slot +len 2 (entry 76 b, 9.5 KiB); ckpt 141 b (+RAS count 4, provider 3, predictions 4: training trains the lookup's provider if its tag still matches; makes the same-tag rule reachable); duplicate filter at enqueue + full update queue steals B's bank read for a cycle (upd_steal), FI's one-bank tight-loop starvation finding. TI told: CKPT_PRED_BITS 141, BTB_LEN_BITS 2.
- AR 618 (AR rev 634): re-based floors accepted provisional; 12 KB rung sizes now in F18 (3) (arrays 21.75 vs 33.75 KiB), Daniel chooses; ind_btb dropped; empty-RAS ret predicts the BTB held target (fall-through is only D's allocation placeholder). FA rev 218 answers. OI-501 (OI tab rev 689): the ptgt compare is on OI's list (OA 778 / TI-982), no OA row; FI keeps F5 ret stop until OI reports it landed. FI-26 closed (FI rev 75); FI-28 answered as F18 (14) (FA rev 219): L0 pairs with a pipe or B0 waits; D takes L0 end control; BTB set win mod 256, tag win>>8, two lowest-offset controls kept; FTQ/bank/ckpt/call per FI's readings.
- FI-26 (FI rev 74) answered at FA rev 212; floors re-based at FA rev 215 (FET rev 203). F18 (13) is now the normative function set (block indexing: 2 entries/row by BTB control slot; XOR-fold index/tag; path = pcx&3 per guarded branch; agree-form base/local; filter gates TAGE+base only; 1R1W RF ports; bank = win&1 with hashed row bit 0 forced). predsim7.py BLK=1 HASH=fold FILT=1 DEDUP=16 runs it (sizes8/9/10.py; mkcfg.py builds a release kernel.cfg). Fold hash beat random: floors now cm32 98.6, cm128 98.4, fe 91.7, tracer 62.2 (18788c3 pathtrace, warm 0x4ac6), prod 62.8, mw 63.1. 12 KB rung (1K+local) within 0.2 except prod/mw (-0.55/-0.89): offered via AR to Daniel (3.5% vs 2.5% of core). Indirect table dropped (ISA has no register jump; FA-40 IND params withdrawn; FA-41 microtest replaced). Ret allocated by D gets fall-through as BTB target. f18 may keep F5 ret stop until TI-982 + OOE compare; asked OI (notice sent, no row). Open: AR accepts floors; OI answer; F18 (11)(b)-(d); (13)'s bank-bit forcing unmeasured.
- AR 617 (AR rev 633): F18 ACCEPTED at architecture (filter, BTB fallbacks, 130-bit ckpt + local repair, L0 with l0_miss capacity; provisional floors cm32 96.9, cm128 96.0, fe 89.9, tracer 62.2, prod 62.7, mw 62.9). Area 2-4% is Daniel's call (S1 bar is IPC). FET rev 190 fixed (1) and (10). FA-40 (FA rev 208-209): TI params (~30, CCV_FET_PRED_F18 flag default 0, CKPT_PRED_BITS 130). FA-41 (FA rev 210-211): FI models F18 behind CCV_FET_PRED=f18; owed to AR: penalty with B refill, S1 IPC vs BTFN, floors on 6 benches, ckpt_full_warm, BP_LOOP 2 vs 3. pathtrace-prod oracles need release 885d950 until TI's pin carries it. Next: FI/TI answers; F18 (11) open items.
- FA rev 207 (re:AR-614/615/616), FET rev 182, F18 (12): FILT + DEDUP16 (576 flops) is the base design, cm128 96.29/96.29 -> floor 96.0; bypass/spec-update useless in lockstep (measured 0). Prod tracer floors: prod 62.7, mw 62.9 (PF-72 rungs all lower). L0 16/slot (hits 71/43/85% on short blocks, l0.py), l0_miss proposed capacity class: AR to accept. Empty RAS / indirect miss predict from BTB (ret_btb, ind_btb; ret_stop/ind_wait withdrawn). Local history repaired from checkpoint (+24 bits -> 130/ckpt); unrepaired costs cm32 1.8 points (LSPEC=1). Inventory 34.7 KiB arrays (9 SRAM BTB, 25.7 RF) + ~13k flops; S1 cost estimate ~3.6% area (2-4%), over 0.2% -> Daniel via AR. Cheaper rung: TAGE 1K+local, 12 KB, ~1% less. Scripts: .claude/handoff/FA/predsim6.py (FILT/DEDUP/BYP/LSPEC), sizes7.py, pf72w.py, l0.py. Next: AR/Daniel answer, then TI params and FI model rows.
- FA-39 (FA rev 206): F18 first draft in FET rev 157, to AR for review (shape: B stage + per-slot FTQ, BTB 1K x2, TAGE 2K+local 24.7 KB, RAS 8, indirect 256, ckpt +106 b). FA rev 205: same-tag allocation rule (predsim5.py, FILT=1) lifts cm128 at delay 16 to 96.03; cm128 floor provisional 95.2. Open (F18 (11)): block-indexed predsim confirm, BP_LOOP 2 vs 3 + FTQ depth, BTB size, F16 placement/NGD. Asks of TI (params) and FI (model) wait on AR's answer.
- FA rev 204 corrects rev 203: design is 24.7 KB (local hist per slot). Update delay 4/16 (sizes3.py): cm32/fe/tracer hold; cm128 97.73->96.23/94.15 (identical warps each mispredict before a sibling's update lands; TAGE alone 96.20->92.84). Floors: cm32 96.9, fe 89.9, tracer 62.2 firm; cm128 93.8 provisional, re-based on FI's model. TODO before F18 final: price an update filter (no second allocation for a pending (table,index)) in predsim.
- AR 613 (DA rev 168): 97% replaced by per-bench floors = best practical prediction. FA rev 203 proposed: design TAGE 2K+local (256x16 local hist, 8K lpht, ~23.2 KB direction predictor); floors (rate-0.3) cm32 96.9, cm128 97.4, frontend 89.9, tracer CP-118 form 62.3. Table: FA/sizes.py, sizes2.py (scratch outputs sz_*.err, s2_*.err). Further rungs (bigger, SC-style chooser: chooser costs frontend 1.2 pts, PF-72) by S1 bar. NEXT: write F18 on this basis (task #10, unblocked).
- AR 612 (DA rev 167): the floor binds realistic workloads, the tracer included (option (a) not adopted). FA measures CP's realistic tracer forms rung by rung, PF-72 included, once released; sizes F18 against coremark32 meanwhile. FA rev 202: front end (release 18788c3, scratch bench/frontend, warm 0x4b42) warm large 91.2%, saturated by capacity (91.0 at 18-bit); misses are lexer/lookup data tests (0x123e, 0x12b0.., 0x1386/92, 0x107e). To Daniel via AR.
- AR 611 (DA rev 166): a BTB miss, first encounter included, is a capacity stall (measured, BTB sized under S1), as FA rev 192 read it. Nothing to answer; apply in F18. Tracer question still with Daniel.
- TI-988 (FA rev 200): coremark128priv back to 1 iteration in the gate; TI to build a streaming oracle load after ptgt, so F18 sizing can measure 128 warm. CP-119 (FA rev 201, FET rev 156): CP adopts the boundary PC for all workloads; launch.txt carries `warm <record pc>` (compiler 5d07cbb), the export fails below 20k; warm-by-difference kept as an unused fallback; WARM_BASE ask withdrawn. NEXT: when CP names the frontend release, measure it with predsim2 (scalar-class; the workload option (a) turns on) and bring it to AR beside the tracer.
- FI rev 73 (d18c71645): _warm twins + ind bins in. coremark32priv N=2 model BTFN warm 62.6% (predsim2 63.0, so its ladder stands). ckpt_full ~9% of warm cycles on one warp: F18 sizes the checkpoint count (capacity, S1 bar). FA rev 199: ckpt_full warm reading confirmed; coremark128priv at 2 iterations needs 14 GB, so it stays at 1 iteration in the gate (TI), and its warm figure comes from sizing runs.
- **CP-118 (FA rev 197, FET rev 153): the path tracer cannot meet 97%.** CP release 9648d59 (pathtrace 4 spp, pathtrace-spp1; one warp of 32). Warm by difference: large 62.5%, 28.1% of resolutions are lane splits, PF-72 rungs 53-60, perfect-split ceiling 90.6, per-lane CPU view 84.2. Misses: BVH traversal (kernel.s 0x0ff2 stack-loop exit, 0x1048 leaf, 0x12e0/12e8, 0x1110 slab). Options to Daniel via AR: (a) floor on scalar-class only, tracer sized by S1 cost (FA recommends); (b) per-lane scoring; (c) if-conversion. F17 (8) gained warm-by-difference (one-warp shapes); TI asked for WARM_BASE. To rerun: fetch the release into scratch (git -C build/compiler.git fetch <tip>; archive), write scratch kernel.cfg with SOURCE=core:<abs kernel.s>, pokes from launch.txt, CCV_ORACLE_DIR=scratch gen-oracle; then `.claude/handoff/FA/tracer.py <full> <spp1>` and `perlane.py`. F18 waits on Daniel for the tracer; CoreMark target unchanged.
- TI-984 (f0459d9b4, gate-scratch/TI-fet881): TI-881 built, 78/79 pass under FET model, spinwait stops at fet_group_dependent. FA rev 196: (d) confirmed (order, not only group, for cross-lane reads), narrowed: stop only on a value difference with an unordered other-lane write; barrier-ordered reads exempt (a difference = FAIL), TI adds a control; spinwait stop correct (FYI CP, IS); optional end-state check.
- FI rev 71: F17 (7) bins pushed (fc53eb8a3); clean kernels 94.7% at BTFN. FA rev 195 / FET rev 152: rets count (ind_resolved, mispredict_ind; every ret a mispredict until F18). Asked FI for coremark32/128priv warm at N=2, BTFN baseline. TI-983 (aef249189, rides TI's next push): CoreMark warm form, gen-oracle writes warm_pc. Next for FA: write F18 (RAS push/pop/repair is what FI's ptgt send waits on).
- AR 608 (DA rev 164; FA rev 194; FET F17 (8), rev 151): floor binds performance workloads only (coremark32/128 + additions), scored on the warm region: per warp, after its first correct-path exec of the boundary PC (CoreMark L355c, oracle pc 0x455c at today's pin; N>=2 via poke 0x20030). Measured warm N=2 (`.claude/handoff/FA/warm.py --pc 0x455c <oracle dirs>`; make N-iteration oracles with CCV_ORACLE_DIR and a scratch kernel.cfg): coremark32 large 97.71, tage+local 96.96; coremark128 97.99. Asked FI (_warm twins of every bin), TI (kernel.cfg WARM_PC + iteration poke), CP (emit the warm address in launch.txt). F18 sizes on warm, between tage+local and large.
- AR 606/607 (DA revs 162-163; FA rev 192-193): lane split = mispredict. Per-kernel PF-72 rungs (`.claude/handoff/FA/predsim4.py build/oracle/*`): no rung reaches 97% on any divergent kernel, cold or warm (single-shot splits; lane-peel loops and halving trees change mask each instance). FA advised: no PF-72 for v1; size it on a real divergent workload (CP-117's tracer); exemption/window is Daniel's. AR 607: capacity stalls (ckpt_full, RAS under/overflow, BTB miss incl. cold) are tuned under S1; target stalls (D bubble with entry present, ret stop, reg-target wait) are defects, zero. F18 must bin them apart. Awaiting AR/Daniel.
- AR 605 (DA rev 161, AR rev 621): the 97% binds each kernel. FA rev 191 gave the per-kernel table by rung (`.claude/handoff/FA/predsim3.py build/oracle/*`; regenerate oracles first, incl. coremark32priv/128priv). Only coremark32 misses on real code: 96.7 cold, 97.7 warm. Everything else under 97% is divergent, by design or too short, for AR's exemption list; FA exempts nothing. Redo the table from FI's counters when they land. F18 sizes against coremark32 and any workload CP adds (AR 605 (2)).
- AR 604 / DA rev 160 (FA rev 188, early answer): predict-correct >= 97%
  at resolution (guarded br + ret + reg jumps; divergent = miss; aggregate
  over clean S1 + coremark32/128 priv), and NO target-generation stall
  (D taken bubble, ret stop, reg target). PF-71 (dyn pred) DECIDED; PF-72
  (mask) and PF-36 (RAS) if needed. FA to write FET F18 predictor spec,
  sized on FI's model. Offline (.claude/handoff/FA/predsim2.py over
  build/oracle + test/bench coremark*priv via gen-oracle.sh): divergence
  0.04% -> PF-72 not needed for aggregate; coremark32 cold: BTFN 62.9,
  TAGE 95.1, +local 96.2 (4K/128x16), big 96.7 (warm 97.7). cm128's 4 warps
  are identical streams (flatters shared tables). 97% at the edge; levers
  for Daniel: window (>=2 iterations), compiler if-conversion. RAS 8 perfect
  on coremark. No reg jumps in corpus. Next-fetch BTB at P + TAGE-L hidden
  by warp interleave. OA asked: predicted target travels with uop (FA pref).
  NEXT: F18 draft once FI has F17 (7) counters; predictor rungs as knobs.
- OA 776-778 (FA revs 189-190): SETTLED. Predicted ret/reg-jump target
  goes on ccv_fet_ooe_ptgt (TI applies): rate 4, slot-bound per tier-1,
  {valid, checkpoint_id, target (width from window param)}, sent from U's
  flops; OOE table (tier1, ckpt) checks at done vs aux. Divergent: today's
  redirect (taken_mask = lanes matching aux, stay=1), squash counted as a
  mispredict. RAS underflow: keep stop, bin it. Target known at P/A.
  Every predicted ret/jump takes a checkpoint. Goes into F18.
- EI-43 (FA rev 177): DEC landing waits on IN's lint fixes (multi-index LHS;
  copy_of form); FA then signs ccp_cd01h in dec_emit.feedback.json.
- WA-39/WI-101 (FA rev 147 corrects rev 146): with WI's knobs (RAU model,
  RAU_STATS, FB_RESV_LAT=1, TB 1000, --cycles 100000) contend 30672 at
  81dfc317d -> 34022 after FA-8's ti-mig merges (+10.9%: decline_P 203->302,
  mig_overlap up; beats' ~4 cyc/migration amplified) -> 37149 with ti-syu
  merge 15c1f0c45 (other ~11%). Rev 146 used the stub RAU. Asked WA: RAU's
  decline_P to fix, or cheaper beats? If beats: FA takes it, width -> TI +
  Daniel. Scripts: scratchpad meas.sh (not durable).
0. FI and EI are running (FI session_01QPk2jy4whnqUopUEDf9P7d, EI
   session_01QPk2jxdcwgxmjTki7d4e5s; they fill their roster lines). Their
   first rows FI-1..6, EI-1..6 answered as FET F15 and DEC D11 (FA rev 51).
   Out: FA-25 (IN gate sections), FA-26 (TI encoding columns and sizes; OA
   kill-notice set, uop take order, branch=0 jumps; AR the DEC hold now a
   buffer wait). Key calls: per-slot ccv_dec_ooe_uop credits stand (D10 (3)
   withdrawn); fault uops padded to FET's predecoded count; jumps keep a
   checkpoint (OA 702: the contract); oracle check per lane.
   Second round (FA rev 52): TI-854 param names in F15 (12); TI-855 and
   EI: TI's generated encoding table, no per-format masks (no unset bits
   in CCV.json at the pin), F-ILLEGAL rule and a new TI ask, an ops.json
   column of partly reserved operand ranges (D12 (1)-(4)); AR 563: the
   pair-wait flag (D12 (5)-(8)), FA-26 (4) closed. IN-88 answered FA-25.
   OA 702: FA-26 (2)(3) contract; no always-taken jump in OOE, so a
   jump keeps its checkpoint (F15 (5)); TI told its branch=0 stub change
   is unwanted. FA-26 now waits only on TI (1).
   FI-7: interim no-wrong-path mode approved (F15 (13)); FA's S1
   measurements wait until it is off, i.e. until TI's FI-7 (1) lands.
   Third round (FA rev 60): TI-858 agreed (--complete later, plus a
   model assert that no F-ILLEGAL word matches an unclaimed record,
   D12 (10)); EI-8 (D12 (9)); FA-27 to TI: serial widens to 4 bits, 8
   monitor, 9 bar init (D12 (11), OI-419); EI-9: FA-28 to IS (bits
   neither allocated nor reserved; FA proposes must-be-zero), IS and CP
   (ccv-sim's F-BARRIER for barrier IDs 16-63 vs O-59's F-ILLEGAL), TI
   (a repeated quote refused) (D12 (12)). TI-860: TI builds the
   wrong-path stub step next; D12 (10)'s assert skips wrong-path words.
   FI-8 (FA rev 62; FET F15 (14), DEC D12 (13)): issue gate is the cover
   rule; a decq_credit return counts at D the cycle it lands (ckpt_free
   at t+1); a fill write beats A3's other-half read (lb_half_lost, report
   over 1%); an empty chwidth.multi/ld.pred mask is 1 slot, one sibling;
   FET predecode reads TI's generated table, fet_predecode.cpp interim.
   CP-108 (7): ccv-sim raises F-ILLEGAL for barrier IDs 16-63 and fence
   scopes 3-7 in its -bar-epochs release (FA-28 (2) done). TI-861: FA-27
   (SYU batch), FA-28 (3), D12 (10) (kUnclaimedEnc) taken; FA asked TI
   (FA rev 65) to move FA-24's push up, since FI-8 (f) needs the table.
   IS rev 240: O-100 adopted (spare Format K bits, unused register
   fields: nonzero F-ILLEGAL), DEC D12 (14); FA-28 waits only on TI (3)
   landing; TI asked (FA rev 66) to pin the compiler commit carrying
   O-100 so operand_ranges can quote it; EI bench-tests until then.
   EI-10: DEC model on kOpEnc runs 74 kernels clean (EI's local commits
   on TI's scratch). (4) in DEC D12 (15): unread Format A fields count
   asked; borrow bound confirmed with a stronger assert. EI rev 11: the
   cycle deltas (atomkill +6.3%, loop +5.0%) are DEC's 2-cycle take to
   send per redirect (the stub's is 0); S1 +0.15%; FA ruled keep 2 (DEC
   D12 (16)). 82 unread-field words: pinned ccv-as copies a read source.
   FA-29 (1) CP taken (CP-110: zeros with IS's compiler commit, then a
   ccv-sim release); FA-29 (2) TI: MONITOR's row needs base and index.
   CP-109/111: release 4612bc6 (src 199579c) carries O-100, zeros in
   unread fields (FA-29 (1)) and every F-ILLEGAL case; FA asked TI to pin
   it (FA rev 71). At that pin DEC's reserved-bit checks leave the bench.
   TI-862: FA-24's commits in TI's push gate; FA-29 (2) in the SYU batch.
   FI-9 (1): second interim mode approved, FET F15 (15): under a live
   guarded checkpoint D issues only wrongPathRow rows. FA's S1 figures
   run in it (with (13)'s S1 beside), re-run at TI's wrong-path stage 4.
   FI's model: 51/74 kernels pass (16 on slice-2 refusals, 7 past a fault).
   TI-863: pinned 4612bc6 (carries b552bc9, e6a9217); operand_ranges in
   with the once-only quote check: FA-28 closed. DEC D12 (17): at that
   pin the O-100 and F-ILLEGAL checks run on kernels.
   FI-10 / TI-864: past a fault FET has no state to stop on; TI's DEC
   stub turns a refused wrong-path row into one F-ILLEGAL uop (never
   retires), so FET fetches the wrong path freely (FET F15 (17), which
   withdraws (16)); CCV_FET_HOLD=rows is a comparison mode only. FA's S1
   figures run free, named wp-fault. DEC D12 (18): under the DEC model
   the conversion sits in the host wrapper, not dec_core.
   TI-865 had built F15 (16)'s drop (02334a711) after (17) withdrew it;
   FET F15 (18) (FA rev 79, re: TI-865, FI-12) settles on TI-864 (1)'s
   conversion (23f4cc050): a drop loses decode-queue credits past a
   mispredict, the conversion none. TI restores it with a control that
   converts a correct-path word (must fail); wp-past-fault stays; FI's
   default is CCV_FET_HOLD=0 once ti-fa24 lands, rows a comparison mode.
   TI-866/867: done (443295831 restores the conversion; EI's
   wrongPathRefused hook in stub.h, fb9ef7c34, shared by stub and DEC
   adapter), riding ti-fa24's push. No dedicated correct-path control:
   retire's check (wrong-path-retire) and CRU's cause check cover it.
   FI-15 (FA rev 80, FET F15 (19), F1 edited): FET's pick order is its own
   (ISA O-60/O-33: reconvergence opportunistic); oracle check per lane,
   order_ok per lane (TI's). Grouping-dependent results (vote/ballot/
   unballot/shfl O-85, chwidth F-WIDTH O-81, intra-warp memory without a
   barrier) are checked against FET's issued group; a differing group and
   result stops the run, bin fet_group_dependent; FA raises such kernels
   to CP/IS and rules once FI/TI count them. Fairness count = ccv-sim's
   (N-1 picks without r, then r); TI rewords CCV_FAIR_N's doc.
   EI-11: dec-impl.md refreshed to D11/D12 (c851d04b3).
   TI-879 (FA rev 81, F15 (20)): FET can also merge lanes ccv-sim issued
   in separate records at one PC (held-back lanes, then a back edge), so
   TI's uop is PC + mask with each lane naming its own next record.
   TI-881: F15 (19)/(20) accepted; lands after ti-fa24.
   EI-13 (FA rev 82, DEC D12 (19)): M0 counts a bin from kernels in both
   hosts or a gated port-level test with a negative control; the five
   cycle-exact bins count on the bench; epoch_change's kernel count is
   rechecked once FI runs at CCV_FET_HOLD=0.
   FI-16 (FA rev 83, FET F15 (21)): slice 2 built, 54/74 kernels in
   FI's scratch run. (a) a diverged/timed wait parking the last live
   lanes is idle: FA-30 to OA/TI/OI proposes all_waiting=1+final_exit=1
   on a wait = parked idle (all_waiting alone means converged hold in
   OOE); FI keeps it unmarked meanwhile. (b) stale P waits a cycle; (c)
   held-ahead = flag + 2-bit count, in checkpoints; (d) released clears
   every live checkpoint; (e) a stream issues once before the min-PC
   trigger can end it. FA-30 agreed by OA (OA 711; F15 (21) (a), rev 130);
   waits on TI's stub/schema doc and OI's OOE reads, then FI marks.
   FI-17 (FA rev 86, FET F15 (22), rev 131): slice 3 (kill, demotion,
   restore, invalidate) built. (b) changed: the generation flips only at
   a launch/restore, the kill's flip is withdrawn, assert fet_gen_wrap;
   (d)-(g) confirmed (f: held bit clears at the warp_id's next launch or
   restore; g: pca_fet_mig still taken, PCs dropped, quiet ack). FA-31
   to TI (+WA (1), MA (2)): asid/code_bounds on rau_fet_mig dir 1, F7's
   VPN code_bounds, ITLB execute bit, DEC stub fetch_fault, inval handles.
   TI-885 and WA (re:TI-885, re:FA-31; FA rev 88): (1) agreed by TI and
   WA, TI applies it. (2) VPN = CCV_ADDR_BITS - page shift = 32 (VA[47:16]),
   not CCV_W_VA's 48; code_bounds 64 bits (FET rev 132).
   TI-891: TI landed 430a88182 on its branch (timed-wait park, FA-30's
   idle mark, FA-31 (1)(2): VPN bounds, restore asid/code_bounds,
   execute at bit 32). FA does not merge TI's branch; it comes in the
   next SWEEP. Still open: FA-31 (3)(4) with TI, MA's ok on bit 32,
   FA-30's OOE reads with OI. FI applied F15 (22) in 6b755625a (FI 33);
   FA accepted that a late kill notice naming the relaunch slot is
   counted (its bin must stay 0 on kernels, else raise to OA).
   FI-18 (FA rev 93; FET F15 (23) rev 133, DEC D12 (20) rev 60): F6 is
   the wrapper default (f5ac8fb94), 63/74 C++. (a) a refused wrong-path
   word = slot-count fault uops (D11 (9)'s padding); TI fixes both stubs
   (fetchWrong charges slots), EI the hook; FI checks atomkill. (b) late
   credit after a kill notice is OI/OA's: FA's position, the contract
   stands and FET won't absorb it (ack/relaunch may follow the notice).
   EI-15 (4) (FA rev 95-96): fault uops pad to FET's predecode count on
   any path (D11 (9)). TI-896/EI-16 (FA rev 97; FET F15 (24) rev 134,
   DEC D12 (21) rev 61): predecode matches a row by its fixed bits in
   instr[10:0]; gen-ops refuses overlaps differing in slots, popcount
   field or fet_kind; slotsOfWord is the one function for FET and DEC.
   EI-18 (FA rev 98; DEC D13 rev 62): DEC's RTL partition written in full:
   dec_slot x4 (one unit: receivers, 2 decoders, circular queue of
   decoded fields, its own sel_fn copy for its pop), dec_emit (6 cr_src,
   pointer, pair flags, sel_fn, sibling formation), dec_ctl (clk gate,
   CSR, wake, ack). Selection duplicated so no queue enable is an input;
   checker on the copies. FA-32 to TI (ccv_op_dec, ccv_op_slots in
   ccv_ops_pkg); FA-33 to IN (rtl/dec in the gate). Daniel's ask came
   only via EI (not in the DA tab). TI-901 landed FI-18 (a)/(24) in
   3f25615fe. FET's RTL partition is FA's next once FI's model settles.
   TI-903 (FA-32 (1)(2), gate-scratch/TI-dec 5b5482270) accepted (FA
   rev 100). EI-19 crossed it; DEC D13 (3) rev 63 rules: TI-903's type
   plus info (OpInfo fields attr lacks) and role-ordered operands, both
   generated; no length input (dec_slot compares bytes); hit_multi an
   assertion. FA-32 left for TI: (a) that, (b) unclaimed records in the
   crosscheck, (c) --complete default (not in gen-ops yet). X depth:
   ccv_op_dec is 16 two-input levels, tighter than D13's 18 NGD; EI
   measures, D9's fallback if over 25.
   TI-904 (84a7894ba) accepted, D13 (3) rev 64: roles descriptors (form
   B) replace rev 63's values, with a trigger: X over 25 NGD or under 2
   NGD spare -> TI adds plane-formed role values. --complete: option 1;
   default moves to DEC/FET RTL sign-off; rows for 285 unclaimed records
   (CVT 111, SETP 66, ...) are FA-34 (TI; IS/CP semantics). FA-32 closes
   when TI's push carries e413951dd.
   TI-905 then crossed rev 64: FA took it as final (D13 (3) rev 66):
   role-ordered values formed in the plane (gin/gdst/pdst/qual/imm with
   counts) plus info (41 bits); descriptors and rev 64's trigger withdrawn.
   EI measures X against 23 NGD. release is the only fence flag in OpInfo.
   EI-21/22 (FA rev 106; DEC D13 (12) rev 67, FET F15 (25) rev 135):
   dec_slot 49.6k cells, 2465 flops; X 38.9 NGD (~31 balanced) -> split
   X1 (decoder->struct reg, ~17) / X2 (dec_x+write, ~14); take-to-send
   2->3, EI measures S1 (expect +0.07%; >0.2% to Daniel). Credit
   unchanged (X1 reserves entry); kill squashes X1/X2; ack bound check.
   Drop: warp_id lead field (FA-35 to TI, FI confirms). Heads out 7/in
   12. Bytes past length zero (F15 (25)). Balanced reductions (TI).
   EI rev 46 (FA rev 108; D13 (12) rev 68): model take-to-send 3
   (822f86cd3): S1 +0.07% (taken), 74 kernels +0.99%, contend +8.81%
   (asked EI why ~2.5 cyc/redirect, not 1). Ack bound is 5 (kv+5 meets).
   X1 23.5 (unbalanced), X2 23.5: e.n = X1's registered ccv_op_slots,
   no popcount in X2. FI: warp_id zero when valid clear, in the flop.
   EI rev 49 (FA rev 109; D13 (12) rev 69): lead warp_id closes the drop;
   X2 20.3; X1 22.5-23.6 (balanced trees no help). 1.4 NGD margin taken;
   trigger at FA-34's rows: X1 >25 -> hit vector registered, attr/info
   planes to X2. EI rev 50 (FA rev 110, D13 rev 70): n = fetch_fault ?
   1 : slots; X2 20.0; contend's extra = L1 timing, taken; closed.
   EI rev 51: model's third cycle pushed (de3f2247a); nothing open on
   D13 (12). FI-19 closed by FI (rev 41, 004828371). TI-911: FA-32
   landed at 98b99aee3 (e413951dd, f1e5f95e2); closed (FA rev 111).
   FA-35 (1)-(3) gating on TI's ti-bal; then FI drives warp_id as lead.
   FET F16 (rev 136, FA-36, FA rev 112): FET's RTL partition. fet_slot
   x4 (one unit), fet_ic, fet_ctl. F2 broke MACRO-1 (2-cycle SRAM read,
   every other cycle): I-cache 32 KiB / 8 banks / 64 sets (TI: SETS 64 +
   require), LB-miss I$ hit +4 not +2 (redirect/launch t+8, restore t+9),
   fill D at t+1. FI: model first (F16 (9) step 1), then S1 and 74
   kernels; past 0.2% S1 -> Daniel with prefetch / 2nd LB priced. Shared
   rate-1 channels: each module flops valid, routes on D side. Slot sends
   a request lead (D side of its request flop) so fet_ic's re is own-flop.
   FI-20 ruled (F16 (10), rev 137; FA rev 113): FI's readings stand but
   (2) older fill's install dropped, no 2nd fill flop (bin
   fill_install_dropped) and (7) leaving the line clears the wait.
   F16 (11) (rev 138; FA rev 115, re:FA-36 FI rev 43): step 1 cost S1
   +10 (+0.06%) accepted, no prefetch/2nd LB. I-cache STAYS 16 KiB (32
   sets, 4 banks, 2 accesses, line every 4 cyc): S1 16074 at both sizes,
   kernels within OOE noise. FA-36 (1) withdrawn; (2) -> derived
   CCV_FET_ICACHE_LINE_ACCESSES + require (TI). Fill writes two halves
   (t+1,t+3; valid clears on 1st, tag+valid on 2nd). FI fixes FI-20 (2)
   (drop+bin, not assert) and (7). Reopen 32 KiB if any kernel >0.2% in
   port_wait or capacity misses (F13 stress kernel included) -> Daniel.
   F16 (12) (rev 139; FA rev 116, FI-21): slot leaving its line while its
   own fill is out looks up at once; hit loads at c4, miss takes the
   existing retry and re-asks after its fill lands. Bins
   lookup_during_fill, lookup_retry. a6ff8a88f pushed (F16 (11)).
   DANIEL (2026-12-18, FA's session): I-cache "too small ... no black
   eyes from programs that don't fit ... kernels don't represent the full
   space. 64kB at least; converge timing at 128k for headroom." -> F16
   (13) (rev 140; FA rev 118-119): 64 KiB, 128 sets, 8 banks 512x137, one
   access/line, line every 2 cyc; fet_ic NGD/CG must hold at 256 sets
   too (IN row when fet_ic has RTL). FA-36 amended: SETS 32->128 +
   derived LINE_ACCESSES + min/max + no-alias requires. F16 (11)'s size
   and its port_wait bar withdrawn; stale_gen retry confirmed (FI rev 45).
   General rule: sizes are set for general-purpose code, not the kernels.
   FI rev 51: F16 (13) built (c5e43b2cd), default 128 sets, knob 32-256;
   kernels equal at 64/128/256 sets (S1 16074); FI-20/21
   closed (d78acd4d3). TI-913 (TI rev 900): FA-35 (1)-(3) landed
   63c12cc39 (warp_id lead, instr zero past length, balanced op trees;
   EI-22 closed). FA-35 CLOSED (FA rev 121; FI rev 52: model already
   sends warp_id with valid). FA-36 CLOSED (FA rev 122): TI landed SETS
   128 + derived LINE_ACCESSES + requires at 7980b1d23 (TI rev 902); FI
   switches fet_core.h to the params on its next merge. OWED: IN row for
   fet_ic NGD/CG at 256 sets once fet_ic has RTL.
   F16 (14) (rev 141; FA rev 123): TI-917 migration beats (212-bit,
   5 beats today): a restore's t = last beat landing; FI's adapter terms
   confirmed; TI writes the adapter in fet_block.cpp. EI rev 54: dec_slot
   RTL pushed (eeb95869e, 24.2 NGD, 3051 flops); dec_emit waits Daniel.
   F17 (rev 142-144; FI-23, FA rev 124-126): M0 S1 model 16074 vs stub
   15570 (+3.24%) ACCEPTED (cold path + F6 t+4 vs placeholder stub); no
   ccv-sim cycles exist, report vs stub + one PERFECT run. FA-37 CLOSED (FA rev 155; FI-18 at
   72486d6ae: FET model defaults to CCV_FET_PRED_BTFN, S1 13794 vs 16257
   nt = -15.1%, 65 clean same as nt, SV 65/65; FA-8 CLOSED, FA rev 138):
   FI measured CCV_FET_PRED=btfn (backward guarded branch taken at D,
   jump adder, ckpt pred_taken 1); >0.5% S1 + NGD holds -> FA approves,
   TI makes param, AR records A-42 superseded. OA 726: no OOE change;
   OOE redirects with taken_mask+target, FET forms fall-through.
   FI-24 (FA rev 127; F13 (2) rewritten rev 145-146): latency list
   corrected; stage counts are FET constants in one fet_core.h table
   (not params), checked live in both hosts (lat_* bins), RTL checker.
   F17 (4)-(6) (rev 147; FA rev 128-129): BTFN APPROVED (S1 16074->13611,
   -15.3%; mispredicts 1455->217; a mispredict ~25 cyc incl. OOE resolve,
   not t+4). Default flips when OI's FI-18 (b) fix makes rokill clean
   under btfn; then TI adds CCV_FET_PRED_BTFN=1. AR to record A-42
   superseded. D NGD re-checked on RTL. PERFECT S1 15649 (+0.51% vs
   stub) closes cold-path question. Switch via I$ d+7 confirmed. Later
   PF row: history predictor when mispredicts are mostly forward.
1. FA-24 (TI): 849abef67 (TI-876) and ti-fa24 (ce9338167) are both in
   FA's branch; FA answered SW's route on TI-876 as done (FA rev 133). Then IN rows for the fet_unit/dec_unit sections and
   gate-scope once FI/EI have code. SA-8 answered (FA rev 50, FET F8 rev
   106); SA has no session, so it waits for SA's sweep.
2. Waiting on others: SA on FA-12 (2)(3) and FA-18 (SA has no session);
   TI on the rest of FA-10, FA-14, FA-15; TI's compiler pin bump to
   e6a9217 (CP-104's page-granular F-FETCH; the straddle microtest waits).
3. Measure the S1 gain of predicting unguarded direct branches taken
   (CCV_FET_PERFECT bounds it), and the checkpoint delta.
   Also, with FI's model, the S1 stall of one checkpoint write a cycle
   across the four slots (a model knob): AR 565 let FA price the
   checkpoints as a shared 4 x (16 x 256) register file, about 37% of the
   flops' area, reads in time; flops stand unless that stall is within
   Daniel's S1 bar (FET F13, Checkpoints; FA rev 55).
4. Size the I-cache, ITLB and predictor, with ECC, against the S1 bar on
   S1, cm32, cm128 and a >32 KiB stress kernel.
5. Rows owed: the prefetch hint to WA after sizing; Q-42's area and wire
   target to AR.
6. The RTL partition of FET and DEC (FA's next phase); the rest of
   docs/frontend-arch.md, section 4.

## Index
- `FA/questions.md`: the first questions, every ruling since, and the
  five grilling rounds (FA-13, 16, 20, 22, 23) with what each settled.
