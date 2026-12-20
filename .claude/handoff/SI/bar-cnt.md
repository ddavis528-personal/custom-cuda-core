# syu_bar_cnt (S18): structure, ports, leads, bench

Model order per cycle: kill, A, M, C (drainP8: apply, test from head,
new head over check after M and apply), X, wakes, Op (O2 applies: op 1
clears check[sl] and the slot's count entries; op 0 clears check[sl] and
the slot), D. X reads entries after M (forward M's write; the drain never
touches X's slot, P7).

## State
- Entries 64 x {n 10, counter 10, parity 1}; z bit (n == 0) per (slot, id),
  128. Slot copy 8 x {valid, base 6, count, mask 32}, from O2's op 1/op 0.
- Check set 8 x 16 and chk_any (to front). Drain head dh {v, sl, id, n0},
  own copy of the test (dt v/sl/id) for dtok.
- X->M: p (pop of lanes), rem = p - need (need = n - counter, M forwarded),
  phases-zero flag; M copy {v, kind, sl, id, entry}; hold/nxf flops one
  cycle ahead (xhold to front; mnxf to row; kill at t applied at t-1).
- C1, C2 {v, sl, id, parity, first, final}; c1hit/c2hit 32-bit flops to
  the slices (slot mask), with keep copies per S18 (6).

## M (count rule)
- phases 0: counter += p. Else each phase completes (parity ^= 1, counter
  0, mclr); more = rem >= n: rem -= n, M holds; else final: counter = rem.
- Default (n == 0): counter += pop(lanes & ~seg_old) (pipe's flop, mnew);
  complete as row's dflt (mv & mar & mdf & cpo & mown & (rvo | msnz)).
- Init (kind 7, lanes): n = aux; z; n == 0 sets check; else counter >= n
  completes (mclr).
- Exit: unless the CTA has no live lane after it, check |= ids < count with
  z and (OR of the slot's rv at the id) -- needs row's rv_o, lnz and X's
  'exit leaves no live lane' (cnt flops it at X from row's live_o and fx
  lanes, M's same-context exit forwarded).

## Decided ports (to confirm with SA in a row)
- cnt, not pipe, drives mnxf and xhold (both from its phase count); row's
  port comment says pipe for mnxf: fix when wiring syu_bar.
- pipe gives cnt mnew (popcount of new lanes, default rule).
- front gives cnt O1's slot, base and count (new outputs o1sl/o1bs/o1ct_o,
  keep copies of O1's flops, asserted equal: syu_front_o1_copy) beside
  o1k, and its existing vb_o and qne_o (X's lead).

## Leads (CG-5: cnt's own flops, a cycle ahead)
- Entry e (21 flops): M's next entry (fx's arrive or init with lanes; a
  held M's), the test's next entry, O1's op 1 range base..base+min(count,
  16)-1 (wrapping, alw). Slot s's n = 0 and check bits (16+16): M's next
  slot (init or exit), the test's, O1's op slot. Slot copy (44): O1's op
  slot. X-to-M (p, rem, phase, first, no-live, init lanes, init n): xld_q
  = (vb || qne) two cycles back, or fxv last cycle; or xhold. The first
  cut used vb || qne || fxv one cycle back: missed a report D takes at its
  landing (the bench found it). C1 on cl (M or the test next cycle), C2
  on C1.
- Assertions: syu_bar_cnt_lead (no entry/slot bit changes under a closed
  gate), syu_bar_cnt_clead, syu_bar_cnt_apply_x.

## Bench (test/syu/cnt_tb.cpp, syu_bar_cnt_tb.sv)
- BarRec v4 adds b_land (front's vb is the next record's), e_bqn (qne),
  O1's slot/base/count. Row's state as cnt's input = the last record's end
  (rv, live, lnz, e_dtc). xhold compares with the record's own e_xhold.
- Checked at the start: mdf (arrives), mclr, mnxf, xhold, slot copy,
  check-any, head (+n0), test (+bit), C1 and C2 (hit = slot mask). At the
  end: 64 entries, check set; n = 0 bits of live slots (next start).
- Model test init-zero (S5a: init n = 0 sets the check bit) added for
  cnt's init_set bin: 51 tests. 51 traces, 343,017 checks exact.
- Mutants: CNT_NOFWD, CNT_NOMORE, CNT_HEADSELF, CNT_EXITLIVE, CNT_LEADHOLD.

## P9 (uncommitted in p2 after 4ce62e31e)
- Ports pv/pe/pn (pipe's pending count, budget 3.0), frc (front, 3.0),
  output mi1_o (row); mutant CNT_NOPEND.
- pc_q: one shared adder (counter + pending if this entry's), csel/csum/
  tst; mi1_q marks the init's first cycle. mci_cb01h = minn0_q ? mc_q :
  pc_q feeds fic, mcn's init, k2/k22/g2/s2/s22, fph/fmo's mnw terms, fr2.
  pc_en = mel_q && (mdf_q || mi1_q). mc_q is back to hold ? mc_q : xc.
- Pending kept-needs write port (RTL only): wndp/wnd2p under wn_en =
  mel && (!mdf || msl_l); pnv_n = mew && wn_en && !aclm (aclm: O2's op 1
  range covers mei). Per-entry pld/pnd flops in each entry's gate (pli_q's
  fanout of 131 was the cause); ndp_n[e] = (de ? sat6(n) : pne[e] ? wndp :
  ndp[e]) | aclr[e]. X reads (pne ? wndp : ndp) & xoh.
- Slot lead msl_l_n = hold ? mi1_q : ((xin && xinz && fxax==0) || xex):
  the fxax term fixes CG-3 on chk/z during an init's first cycle.
- M's counting group (mp mn mc mnl minz minn minw minn0 msmk msmko mpre
  msoh mlow mioh) is its own gate, xmc_en = xlc_q || xhold_q; xlc_q
  beside xld_q loads (xar||xin||xex) when fx moves, else frv && frc. 74%
  -> about 91% (CG-3). Assertion syu_bar_cnt_xlc.
- Drain head: first-slot tree ftd/fti/ftv gives idae, ida, za, fso, fsl;
  wm = dhnew && winm selects M's last. dhio/dhso stay AND-OR (a mux form
  made Yosys extract an enable from inputs: CG-5).
- NGD: flop-flop 27.0, in-flop 22.4. Only the drain head's endpoints
  (A's find-first, M's win, the select into ~40 flops: 21.5 without
  fanout, 25.4-27.6 mapped) and mc_q (~25.1) exceed 25. SI-24 asks SA to
  let M's new check bits join the drain a cycle later (no winm); RTL-only
  fallback: split A/M head flops with copies of the flopped select.
- Scratch copies: scratchpad/cnt.p9g-p9o.sv (p9o: before xlc/frc).

## Depth to 24.0 (SA re:SI-22 2nd: margin), on top of P12
Before: flop-flop 25.7 (minn0 -> mci -> forward -> mcwa 26.1; mei[5]
fo140 -> csel -> tst -> mclr 25.3; dhio -> drain head 25.7). After: 23.2
flop-flop, 21.4 in (map -r; map's own worst is the drain head, 24.3).
- meoh_q: M's entry one-hot from front's fxoh (64 flops, xmc_en group),
  the 64:1 counter select's (csel); assertion syu_bar_cnt_meoh.
- The forward's operands: AND-OR on one-hot cases (fc0, fc1, fc3, fc4) from
  its own copies, mclr_f, mphn_f, minzn_f, mnz_f. They are kept INVERTED
  (except mclr_f): Yosys merged same-valued (* keep *) copies into the
  originals. Assertion syu_bar_cnt_fcopy.
- gi2: an init leaves a need iff n != 0, so fg's init term, g2 and s2/s22's
  flags read !minn0 with no compare (assertion syu_bar_cnt_gi2).
- mn_q holds an init's n (fxax) as it enters M, so fd = mn, fn = mn
  (assertion syu_bar_cnt_mninit).
- mcwa_n from mclr_n's terms with the forward's carry (fsc) last
  (assertion syu_bar_cnt_mcwa).
- The drain head's one-hot (fto) goes through the slot select beside the
  encoding: no decode.
- wndp/wnd2p moved under mf_en (read only the cycle after pnv): CG-3 at
  30% was over the module budget.
- Tried and dropped: mc_q taking csum in mi1 (mci = mc): its 3-way D lost
  the hold gate (CG-3 34%) and put pv at 23.6.
