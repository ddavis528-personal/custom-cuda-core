# syu_bar_row (S18, SYU tab rev 126)

rtl/syu/syu_bar_row.sv: rv, cov, live and lnz for the 32 contexts, every
write to them, cov_pre for X's report (cpo/rvo) and the drain's test (P8).

## Ports
- front (arrival 3.0): fx (v, w, sl, id, kd, is, gu), O1's hit and o1k
  (O1 holds an op 0 [0] or op 1 [1]; front's flop o1k_q in its o1c gate),
  O2 (v, op one-hot, hit, w, ll).
- pipe's M (3.0): mv, mar, mex, mw, msl, mid, mnxf (M holds its counted
  arrive for the final phase next), mwr, msnz, mown, mln, mcv (16).
- cnt (3.0): mdf (n = 0), mclr (a count phase or init clears), sv/smk (slot
  copy), dh (head: v, sl, id, n0), dtok (the check bit still set).
- Outputs: rv_o (rv_k copy, NGD-7), live, lnz, cpo/rvo, dtv/dtc (_k copies).

## Gating
- rv/cov/rv_k: a gate per (id, block of 8 contexts), 64 x 24 flops; enable
  idl_q[id] && blk_q[block]. live/lnz: a gate per block (264 flops), lvb_q.
- Leads, one cycle ahead, each from what is written next cycle: X's arrive
  (own bit; slot at its id), init (slot at id), exit (own context at its rv
  ids, every id if possibly final: live_q & ~(is & gu) == 0, or M exits the
  same context); M's final held phase (own bit); the drain head if it loads
  and completes, the test if it holds and completes; op 0/1 in O1 only (O2
  applies once) at ids with a bit set or a gate open.
- Assertions: syu_bar_row_lead (no bit changes under a closed gate),
  syu_bar_row_cov_rv (rv = 0 and a live lane: cov = 0; the exit's lead
  relies on it), _lnz, _apply_m, _op_m.
- 40 ungated flops (leads, cpo/rvo/dt and copies, rst) under the 52.6
  allowance. No waivers.

## Numbers
- check-ngd: flop-flop 20.8, in-flop 21.8 (msl), 38,937 cells.
- check-cg: 2,632 flops, 2,592 in 68 gates, worst enable 2.0 NGD, CG-3
  clean in idle/medium/high (first cut: 68 CG-3 findings; the cross product
  of all-id op and exit leads, and M's held phases, were the waste).
- Bench test/syu/bar_tb.cpp over `syu-test --trace-bar` (.sybr, BarRec v2):
  50 traces, 1,643 cycles, 189,053 checks, exact. drain_dead is reported,
  not required (unreachable under P7).
- Mutants (run-rtl.sh): ROW_NOFWD, ROW_OWNKEEP, ROW_NOEXFIN, ROW_NOTHERM,
  ROW_OPCOV.
- P9: input mi1_cb00h (budget 3.0) holds the lead for the init's
  second-cycle write. NGD 20.3/21.7.
