# MA handoff (MIU and DCU architecture)

Session `session_01QPk2jyUbWA7fW9YpUwqdxk`, started 2026-11-13. Start doc:
`docs/miu-arch.md`. Branch `claude/miu-dcu-microarch-spec-664pgr` in
custom-cuda-core; no worktrees (wt-px and the scratchpad's pricing scripts
were lost with a container change, 2026-12-13). Earlier history: this
file's git log and `MA/history.md`.

## Rules every turn (full text: `MA/rules.md`)

- MA never edits schema, params, tools or RTL; a change is an MA row with
  TI (or IN, the owner) in Needs. MA owns the MIU and DCU spec tabs (doc
  DJeg9Hh8rkPDecq4hrAz35), sim/dcu/dcu_pf.h, sim/dcu/dcu_p1.cpp,
  docs/miu-arch.md, miu-impl.md, dcu-impl.md, docs/ma-70/.
- Register: MA tab node `1f971016-3f72`, Responses table m8yvbw8rqgz.9397;
  insert rows by blocks side end (MA/rules.md has the op form). Rows about
  100 words; ring (send_message, priority later) only for an ask.
- Wake only for a notice or Daniel (IN-38, SWEEP-8): no daily task, no
  Friday pings; a stray ping gets one pong (notice.py pong).
- Before a push, merge the newest SWEEP-n source (release_check).
- Push only with tools/gate-push.sh, then tools/gate-wait.sh in the
  background; never edit the main tree while a gate runs; never push red,
  rebase or force-push. Commits -S with the Co-Authored-By and
  Claude-Session trailers, no model ids.
- Daniel's bar: 0.2% on S1, 0.5% elsewhere. Model grids at most 2 runs at
  once (OOM). Gate needs ~15 GB free (prune the synth cache to 4 GB).

## Bookmarks (register revs)

Conventions 24, OA 769, IS 217, CP 169, OI 646, RA 249, RI 183, MA 712, FA 86, SA 32,
DA 156, MI 283, WA 269, DI 361, TI 954, AR 608, SW 70, IN 163. MA 556
and MA 561 answered SW's route (11 and 7 rows: AR-515, AR-516, OA-664,
TI-794, TI-798, WA rev 168, WA rev 169) with one single-Re pointer row
each, so the route counts them: write every answer with one exact row id in Re, never
"DI-209, DI-210" (notice.py route() reads one `re` per row).

## Runs in flight

None beyond the push of this commit.

## Open work, most urgent first

Full detail of every item, word for word: `MA/open-work.md`.

- **MI-262 / MA 706-708 (rung MI, IN):** the interim top is in MI's gate (873e4359e, not yet pushed: MA checks the feedback file once it is). Signatures stand. ams: 4 copies by slot, or 10x4. mq's 40 ungated flops accepted, MI to cite MIU's block 2%. ids.qid stays a test port until IN's lint form for a backward read through another block (MA 707; DCU will need it too). (d) pen/pe, lv, rr accepted; tm must be the line's lanes (not am) and tl the leader's line. IN-180 / MA 709 (rung IN): IN builds the outside-leg L23 form (schema, links, DCU RTL, ahead as the sum), MA signs ids.qid for both blocks, retired once ccv_top checks it. MI-263 / MA 710: ams stays one copy (NGD closes; 4 copies pushed agu8_lc to 25.6); pen/pe/rr built; ids.lv to read own_q at 04 and flop in ids. IN-182 / MA 711 (rung MI): IN's outside-leg form landed (cb3d97065, structural); MA signs ids.qid's leg once MI declares it, given an assertion that every rcap rid is a live ids id and a bench check (with a corrupting control) that req_id returns unchanged. MI-264 / MA 712 (no ring): interim top landed at 7474415f9; lv's two flops are right (A1, then the take in A2); MIU is 1.0% outside clock gates, under 2%; cp_cm07h key accepted. Wait: MI's qid declaration, tm/tl, rr feedback entry.
- **MI-261 / MA 703-705 (rung MI):** MIU interim top (gate-scratch/MI-top 50b32c444). The 55 CCV-L23 loops are signed on DCU's terms once each empty assert/control list has one (mq x20, rec/rg.fr, rg/late.bt, rg.qv/qt, ids.qid). (a) a2 flops req_id at H+2 (2:1 of ids.pid and lead.pi by pr) with kept k1/k2 copies; (b) agu8 flops am at A2 with kept copies for a2, rg and snd; (c) mq's candidates widen to NC=7, MI to report the free-path NGD; (d) the test ports stay, MI proposes producers and MA rules each; (e) qid's loop as drafted, its why naming DCU's leg; (f) split the ports. Wait: MI's producer row for (d) and its NGD at 7.
- **MI-257 / MA 700-702 (DA ruled 2026-12-23):** cap 2 taken as landed (85ddd45d5) at S1 +0.43% (binding +0.41%); holds lifted (SW rung). Fix is PF-70 (perf-register, high priority, after block construction). MA still owes: the MIU spec tab to the cap-2 defaults (REC_CAP 2, PASS_REGS 7, S1_BYPASS 3, PASS_BIND 3) and the drain's level attribute. MA 701 closed IN-173 (DCU block-2% headroom 81 flops; DI-312: DI-310's 6-flop reset stage pending, MA's waiver rows draw on it).
- MI-226 (MI 250): cm32 gap is 91% the record path (records 4.20M,
  RECORDS=0 2.62M, stub 2.47M; DCU stub lat 20). MA reads the limit as
  RA-28 one GPR write/section/cycle (chw 0 = all 4 sections, so 1 record
  pass/cycle MIU-wide; miu_block.cpp:4049). MA 617 (rung MI): price A
  same-cycle mask merge, B N-row assembly buffer, C 2 writes/section;
  MA 618 (rung RA) prices C. MA rules after; DA rules adoption (MA-75 was
  dropped by DA). RA-264 (RA 242): C1 one row disjoint masks ~1.5k
  cells 0 NGD, up to 4 passes/cycle; C2 two rows ~0.5M cells +0.7 NGD.
  MA 619 (rung MI, RA): C2 out; C1 vs A finalists; pred_we at most one
  holds. MI-229 (MI 253) priced: cm32 vs stub base +69.9%, A=C1 +11.1%,
  B8 +6.1% (8,192 flops); cm128 A -49.6% vs base; S1 +0.86% all shapes.
  MA 620 (rung MI, RA, AR): A ruled, model default then RTL (miu_pass NGD
  vs 24.7, overlap-mask control); C1, B not taken; miu-impl.md step 1
  notes it. MA 621 (rung RA): V-63 mem_operand_owned model/RTL diff is
  RA's. Wait: MI implements A. Tell DA (MA-75 was dropped by DA).
- RA-267/268/269, OA 724/725: closed. RCU keeps rcu_miu_addr on
  ctz(data footprint), miu_pair unchanged; MA 623's issue-pipe field
  withdrawn (returns as a TI row only if RI can't close it). MA 624
  confirmed pipes == maskOf for atomics, st.pred, fences. OI-448 (OI 636):
  RA 266 built (82ce7d17f), OOE reservation only; MA 641 (no ring) closed. RI-119 (RI 171,
  tab 8e4547bc-c469, RI session_01QPk2jvvXPLs4m8ZQbSk1g6): address on data's
  lowest pipe landed (4d9a15573). MA 642 (rung MI, RI): MI adds addr slot
  == ctz(pipes) check (model by :1121, RTL assert in miu_pair) for loads/
  atomics/GPR stores; RI's addr-lead mutation is its control. RA-271 (MA 643) and OA 730
  (MA 644) asked the same; pointed to MA 642, rung. Wait: MI.
- MI-230 (MI 254): A's whole gain is lifting miu_rec S1's one line
  request a cycle (cap 1 = base 4.20M, cap 2 3.20M, cap 4 2.75M = A); the
  merge alone buys nothing. MA 625 (rung MI): A on hold; MI commits the
  neutral merge, model default stays cap 1, prices miu_rec S1 at cap 2/4
  (cells, flops, NGD vs 25 at NR=80, any stage). Wait: MI's price, then
  MA rules the cap. MI-231 (MI 255) priced K-wide S1 (miu_snd, x40):
  two-stage K2 26.9 NGD (+8.7k flops, +278k cells), K4 33.2 (+26k, +831k);
  buffered 1/cycle S1 recovers nothing. MA 626 (rung MI): cap 2 two-stage
  provisional, K4 out, hash-order ways ok; MI prices miu_pass 2 req/entry,
  the extra first-request cycle, mark/req_id widening, S1b <=25 NGD after
  fanout fix, unit cells vs 300k. MI-232 (MI 256): S1b K2 23.2 NGD (no
  recheck), miu_pass same-page pair 24.6, marks 22.5, units <=220k, cm32
  cap 2 + one pick + extra cycle -23.6%. MA 627 (rung MI): cap 2 final as
  MA's shape (~290k cells, ~9k flops); model builds it with XPICK/XS1LAT
  as real behaviour, knob default cap 1 until DA approves; MI reports
  cm128, S1, merged-write price first. DA approved the cost in chat
  (2026-12-19) if S1 and cm128 hold; MA 628 (rung MI): flip at cm128 no
  worse and S1 within 0.2% of cap 1, then RTL; else MI reports first.
  AR recorded DA's adoption of MA 620 (DA .156640, MA-75 drop reversed);
  MA 629 (rung AR): the shape is cap 2 per MA 627/628, cite MA 628.
  MI-242 (MI 261): cap-2 RTL local: +386k cells, +16.1k flops (miu_snd
  x40 +345k/+16.1k, rec_rg x4 +36.6k at 238k/unit, pass +4.2k), over DA's
  ~290k/~9k. MA 670 (rung MI): back to DA per MA 628 with numbers; MI models
  the miu_pass room rule (way 1 drops when free < reserved+3) and reruns
  S1/cm32/cm128, lists flop trims; tx1 rides tx's beat (NF 8); mt/mt1/ml1
  arrival 2.0 signed. Told Daniel in chat. Wait: MI, then ask DA.
- DI-270 (DI 317): phase 2d route. MA 630 (rung DI): interim ccv_dcu in
  a bench with tp ports (list only shrinks); 2d exit may keep tps off the
  L1-hit path, each checked idle (one-miss kernel fails), dcu_err landed,
  sums per module over a named interim top (DI rows IN); RTL top when the
  tp list is empty. dcu-impl.md 2d row notes it. DI-271 (DI 318): 54
  CCV-L23 cross-module loop keys (358 per instance). MA 631 (rung DI, IN):
  option 3, per-kind feedback entries, if IN agrees, else 1 generated
  from them; 2 out. DI first checks phla/phv (10) and fix ce/row (7) for
  frame misnumbering; then drafts, MA signs. IN-132 (IN 123): takes
  option 3 (per-kind key dcu_bctl[*].bh verified per instance, stale if any
  instance lacks the edge, {i} for differing fields) and interim-sums.json
  for (a). MA 632 (rung IN, DI): confirmed. DI-273 (DI 320): misnumbering
  fixed by FRAME (54 to 49), 5 new assertions, draft feedback.json on
  gate-scratch/DI-top. MA 633 (rung DI): all 49 signed once bha's why is
  its own and multi-source keys' loop covers all 8. DI-274 (DI 321): both
  fixes on 0d9904683, {i} in every hop; MA 634 (no ring): final, closed
  for MA; IN's lint must substitute {i} in every hop. Wait: IN builds (a).
  DI-275 (DI 322): no kernel is miss-free cold; DI proposes CCV_DCU_WARM
  bench preload for the 2d tp-idle check. MA 635 (rung DI): accepted if
  bench-only, same lines model/RTL, data = kernel image with fill's ECC,
  only tags/data preloaded; controls: cold run plus only-0x30000-warm (one
  late miss). DI raised DI-276 (TI) and DI-277 (IN).
  DI-278 (DI 326): four tied outputs. MA 636 (rung DI): cap and pfcfg
  credit flops agreed (timing = model); dcu_cred child (17 flops, no OR in
  the parent), priced on S1/cm32, else bctl/bstd send a cycle early;
  rsp_wake named tied until the clock gate closes; controls must fail for
  their own reason, never a hang. DI-279 (DI 327): dcu_cred at 2
  cycles, S1 +0.0025%, cm32 0%; svh lock-step 0 divergences. MA 637 (rung
  DI, TI): accepted; tp-idle is a per-cycle assert in ccv_dcu_svh.sv, cold
  and one-warm must fail on it first; TI's dpi_host teardown not needed
  for 2d. Off the branch until IN-132 (a).
  OA 736 (OA 737): ld.pred/st.pred with a narrow base off P0 put their
  address above ctz(pipes)=0, a latent mispair. MA 653 (rung OA, RI, OI,
  MI): MIU pairs every address on ctz(pipes); RI moves no-GPR-data ops'
  address to P0 (RI-130 agrees); OI widens their reservation to all four
  and reports the S1 cost; MI then checks every memop, with a directed
  ld.pred case. OI done: OI-458, 7a54b3564, S1 cost zero; MA 654
  accepted (control pxfer-narrow is OA's to permit). RI done: RI-131,
  16195bf3a (no-data address on P0, mem_nodata_p0, break addr-nodata-base
  for MI's control); MA 655 accepted, sets agree with ops.json. MI-238:
  fence check done (fa73753a4); MA 658 (rung MI) unblocks the pred-transfer
  check and directed ld.pred case. MI-240: check done (a658b6234,
  pxfer-pipes control); MA 665 accepted. Directed pxferpos2 kernel waits on
  CP (LD_PRED_G/ST_PRED_G width-aware in ccv-sim), then TI's pin bump.
  Wait: CP, TI. MI-244 (pin b79c766): OOE packs narrow names at pos 0, so
  pxferpos2 held; narrow-base pred xfer memop sends pipes 1 but reserves f
  (MIU check fails, no gated kernel shows it). MA 673 (rung OI, OA, MI):
  rule (a), memop pipes = reservation 0xF; OI changes, OA confirms; MIU
  check stays. OA 749/750 confirm (MA 674/675). Wait: OI.
  MI-237: cap 2 is the model default (fa73753a4; cm128 -29.0%, S1 +0.147%).
  MA 657 accepted (rung MI); MI names TI on check-kernel re-pins. Wait: MI
  cap-2 RTL and its block sum.
  DI-293 (DI 341): DCU internal budgets set (0fce21583, 50 MA entries
  changed, accepted). Boundary fanout >4 on miu_dcu_req and mlc_dcu_rsp:
  MA 659 (rung DI, TI, MI, AR) chose option (1), sender copies of >4-pin
  fields, ceil(pins/4) by bank group, kept flops, stub-checked, arrival 0.
  MA 660 (DI-294): 8 bank copies for valid/lead_set_index. MA 661 (TI-947,
  fanout_copies form): k 9 / k 3, range 2-9, lead fields too.
  AR-590: option (3) declined; option (2), a DCU wrapper flop (+1 cycle L1
  hit/fill), is the default; zero-cycle only via DA-114 (<=0.2% S1 stays
  flopped; 0.2-0.5% Daniel; >0.5% MA approves). AR-591 consents to sender
  copies (432 flops) if zero-cycle wins. MA 662/663/664: MA 659-661
  suspended; TI holds TI-947; DI runs DA-114 (S1, cm32, cm128) and the block
  rerun. DI-296: flops cost +1.30% S1 (atomkill +5.7%, cm32 -1.7%,
  cm128 +1.5% bounded); bctl fix 72fff3b9d clears option (2) too. MA 666
  (rung TI, DI, AR): approved zero-cycle under DA-114 (>0.5%), option (1);
  MA 659-661 resume; TI builds fanout_copies (432 flops). Wait: TI
  fanout_copies, then DI rewire. AR-592 confirmed option (1); MA 667
  closed it. DI-297: rewire done (gate-scratch/DI-fan 6158d4c03,
  fanout 274->0); TI adds 4 no_flop_port_budget ends; rau_dcu_clr now
  flopped (cq 32, CG-3 fails). MA 668 (rung DI): accepted; MIU arrivals 0;
  cq waived to DCU block 2% (96 with valid/trig), (b) interface lead only
  if the sweep shows no room. AR-593 agrees (MLC senders at 0;
  lead_set_index arrival 2.2 at DCU, 22.8 inside, headroom 2.2 -> AR).
  MA 669 (rung MI): MIU ngd.json required 0 on lead_set_index + copies.
  MI-243: MIU ngd.json impossible while ccv_miu is TI's stub; MA 671
  (rung MI): pending lead_cross line until MIU RTL top, 36 entries ride
  that commit; IN only if DI's gate fails the default sum. DI-299 agrees
  (MA 672 closed).
  TI-953: fanout_copies + 4 no_flop ends landed (9c8c43a46); MA 676
  OA 769: cm128 +58% from MA 681's defaults; MA 698: keep (they are the RTL's; 7.33M was the two-lines-a-pick bug), remedy is the cap-2 flip; asked MI to reconcile RH's PASS_ROOM 3.84M with MI-246. Rang OA, MI. TI-967 drain level landed (MA 697, closed).
  MI-252: ruled (a) for the 7 miu_pass regs (reg r on slot r mod 4, outputs 4->7, 2:1 on the take); model carries the binding or shows cycle-identical; miu_lead/miu_a2 selects in budget, no stage. MA 696, rang MI.
  MI-251: S1b gate met (24.8 NGD, +4 flops, +135 cells); mode 3 (one hash) accepted. Flip waits on: cm32/cm128 at mode 3 within 0.5% of mode 2, the 7 miu_pass regs within 25 NGD and no new stage (else back to MA), the gate. MA 695, rang MI. At the flip: update miu-impl and the MIU spec tab.
  MI-250 / DA ruling: cap 2 + S1 bypass mode 2 taken, gated on NGD (S1b within 25, no new stage); MI builds in mi-c2 and reports measured cells/flops/NGD; then MA updates miu-impl and MIU spec tab at the flip. MA 693-694, rang MI.
  TI-962/AR-597/WA re:AR-597: drain is a level channel, valid on a change only, no credit, no stall (WA chose). MA 689 (no objection to (b)), MA 690 (pointer), MA 691 (consent for MIU's end; MI names reset value to TI; rang WA).
  TI-961 (2): consented, ccv_miu_rau_drain credit-free (fixed_latency), MIU drives it every cycle; MI's model same push. MA 688, rang TI, MI.
  DI-303: u_fill.rstp_cc02h CCV-L23 entry signed (rov's twin, hst_q flop); MA 686, rang DI.
  MI-248: S1 unchanged on the new baseline (+0.48%, contend +11.5%); package to DA (MA 684). DA (chat): cap 2 held, try an S1 bypass first: a one-line pick skips cap 2's second S1 stage (MA 685, rang MI). Wait: MI's S1/cm32/cm128 + RTL cost; then back to DA.
  MI-247: default cap 1+room+one-line landed (9e54e9490), cm128 room = no room. pick_one alone costs cm128 13% vs old model (RTL's own). Cap-2 package: cm32 -14.8%, cm128 -20.4% (9280713 vs 11659977) at 7 regs; cost ~+386k cells/+16.1k flops plus ~+460 flops for 7 regs (likely a stage), trim (i) -82 flops. MA 683 asked MI for S1 on the new baseline; then take all to DA. Rang MI.
  MI-246: the 14% was the model's bug (two lines a pick; RTL asks one). MA 681: default back to cap 1 + room + one line a pick (if cm128 within 0.5%); backed TI's consent to pin old pass timing on 3 DCU-stress runs; miu-impl.md updated. Rang MI, TI. Cap 2 still to DA (S1 +0.48%): wait for MI's 7-reg cost, trims, S1 rebaseline.
  MI-245: room rule costs cap 1 +14.1% cm128 in the RTL as built (miu_pass room_cm02h), unpriced by the model; cap 2 S1 +0.48% fails DA's condition. MA 680: MI makes room the model default and prices cap 1 at 5/6 regs and hold 3; cap 2 held, back to DA with the 7-reg cost + trims (told Daniel in chat). Rang MI.
  OA 757: no MIU guarantee (credit = queue entry, MA-5; loads wait behind own-warp stores, TI-27 (d)); OOE's discard reserve stays; MA 679, rang OA.
  DI-300: fwent_cc03h CCV-L23 feedback entry signed (same shape as fwpf); MA 678, rang DI.
  OA 752: memop discard-credit deadlock; OOE reserves a discard-only credit per pipe. MIU frees a discard's credit on arrival and runs it at once, so no MIU change; MA 677 (no ring).
  accepted. Wait: DI's push (rewire, bctl fix), sweep 2% check.
  MI-234 (MI 257): address-slot check pushed (9d13a0ebe). MA 652 (rung MI;
  MA 651 unused): a fence is slot 0 in RCU (footprint 0xF), MIU (ctz of
  pipes 0xF) and the schema alike; MI extends the check to fences and
  asserts their pipes are 0xF. Predicate transfers stay unchecked. Wait: MI.
  DI-289 (DI 337): bctl is on the binary strap port (107152b97), ff 26.3,
  inputs under 25 unfolded (the one-hot form did not fit); bk1..7 units
  retired. MA 650: accepted, closed. Waits: lands with IN 87799acd3 + TI-934.
  Daniel (2026-12-19, in MA's session): a strap port is never folded; only a
  parameter folds, and ports mean the instances are netlist-equivalent. MA 649
  (Re DI-285, rung DI, IN): bctl moves to the port and meets 25 NGD unfolded
  (MA suggests a one-hot strap). The eight bctl units (DI-287, 669c059d3)
  stay until then. TI-935: teardown landed (3aa125f58); no answer needed.
  DI-285/286 (DI 333-334), IN-138 (IN 122): strap ports are built (IN
  87799acd3, under Daniel's ruling that a tied constant is no start point),
  and bord, bstd, btag and mshr use them. bctl keeps BANK because without
  constant folding 3 inputs reach 25.1-25.6 NGD; whether to fold is
  Daniel's open question, via IN. MA 647 (rung DI, IN): eight bctl units
  as the interim. MA 648: IN-138 accepted.
  DI-284 (DI 332): the shared CSR header at OWN 0 fails CG-3 because rdata_q
  barely toggles. MA 646 (rung DI, TI): no to OWN 1, so ccv_dcu stays at
  OWN 0. The DCU's own words come with their map in the spec tab, not early.
  MA prefers TI's fix in the header over a waiver. Wait: TI.
  DI-283 (DI 331): block sums fail for BANK/BK 1..7 instances (no unit at
  their params). MA 645 (rung DI, IN): (c), BANK/BK become a strap input
  port that the parent ties to a constant, with one unit per module; (b)
  waives Daniel's 2026-11-06 sum-of-parts rule, so MA raises it with
  Daniel only if (c) misses NGD; (a) is out on cost. Wait: DI's NGD.
  DI-280 (DI 328): per-cycle tp-idle done (56741abbe), cold/one-warm fail
  on 'tp-idle: miss'. MA 638 (rung DI): accepted; plus a dcu_test case
  that each of 8 TpClass bits fires, with a cleared-bit control. DI-281
  (DI 329): done (5e17f6438). MA 639 (no ring): closed; UE unit case due
  when dcu_err leaves the tp list. IN-134 (IN 118): interim-sums (dcu by MA
  630), per-kind/per-writer L23 keys, svh scope pushed (42935280c); DI's
  interim top lints clean. MA 640 (no ring): closed; 2d waits on DI
  landing the interim top and its first block-sum gate.
- MI-218 / MA-75: DA (2026-12-18) flips makeMiu to the model now, MA-75
  dropped (MA 611, row .665847). Wait: TI applies the flip; MI then drives
  the six unreached bins by directed stimulus (MI-223), ahead of 1a.
- OI-428: memop response_within_n at LAT_LANE 8; LAT_LANE stays 7, the
  hang is a real bug fixed regardless (MA 593, 595). Waits on OI.
- FA-4 / MA 600: ITLB; waits on FA's entry layout, then ring TI.
- IN-69 / MI-204: unit size, lane split (MA 570); see open-work.md item 00.
- PF-64 MWAIT monitor in DCU (dcu_mon, MA 551-552); TI owes part B.
- PF-62 prefetcher: ruled and priced; state in `MA/pf62.md`.
- Waits: OI on MA-74; DI-256 (model CHECK), DI-261; IN-73; DI-239 (check
  the DCU 2% room once a sweep carries abeacac06).
- Closed, kept for reference: OA-706, SA-4, MA-54, DI-255.
- MI-224: all MI-218 bins reached/never-happens/waiting OI, CP; MA 613
  accepted (winbank = MA-27 bank yield). DI-263: MA 616 signed the
  nx_w_cc10h bypass. MA 615 (rung IN): check-yosys-strict.sh:94 flakes
  (printf | grep -q under pipefail); rerun passed.
- Older: DI-158 CE-miss bound; DI-148 credit-short price.

## Index

- `MA/rules.md`: full working rules (register op forms, notice text, session
  ids, push recipe, DA-tab recording). Read before writing a row or notice.
- `MA/pf62.md`: the prefetcher thread (MA-70/71, grids, rulings MA 517-550).
  Read before any PF-62 row or dcu_pf.h change.
- `MA/open-work.md`: every open item in full (what the front page points to).
- `MA/history.md`: settled items (MA-68, ECC rulings, fill merge, SWEEP-1,
  MI-158 ...) and old bookmark prose. Grep it, do not read it whole.
