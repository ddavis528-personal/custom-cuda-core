//===-- dcu_park.sv - DCU park: one bank's parked answers, re-read and pins -===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, rev 219: "Response slots and late answers (MA-67)",
//       "Where the park, pin and level sit (DI-142, MA rev 451)" (1)-(5),
//       the module partition's dcu_park row, and the port NGD budget rows
//       "dcu_park outputs" and "dcu_bctl inputs from dcu_park; dcu_park
//       inputs from dcu_bctl and dcu_rarb"); DI-153 (the write stages below,
//       which wait on MA's ruling).
//
// One instance per bank (8). It holds the bank's late answers that found
// no response slot, and the reads whose CE needs a second answer, as
// descriptors (req_id, set, way, hit, ownership_granted, mlc_miss, ce, a
// saturating 4-bit age from the bank read: DI-143), NE = k + i of them
// (CCV_DCU_PARK_BANK + CCV_DCU_PARK_INFLIGHT). From them it gives dcu_bctl
// and dcu_rarb, all from flops: the oldest entry's re-read request (want,
// set, way, req_id, flags), the cap (k entries valid, CE entries counted),
// the pin answers for the bank's checks, and the old bit (an entry PARK_W
// or more cycles from its read) for the slot-guarantee level.
//
// Stages, counted from the bank read D (DI-153 (2); CG-5: no enable is an
// input, so each write is enabled by this module's flop of the input a
// cycle on):
//
//   D3  dcu_bctl's answer valid for the bank (av), flopped: the lead of the
//       descriptor's capture.
//   D4  the answer's descriptor, from dcu_bctl's pipeline carry, captured
//       (s1); dcu_rarb's lost bit, flopped (lsq).
//   D5  a lost answer's entry written from s1 under lsq; s1 copied to s2.
//   D6  dcu_bdat's "this read CE'd" (a flop of its D5 classification),
//       flopped (ceq) for a read s2 holds (one that answered).
//   D7  a CE entry written from s2 under ceq. A read both late and CE'd
//       holds one entry: its lost entry (age 7 now, written at D5) takes
//       the ce bit, so its first re-read sends the first answer with the
//       CE flag and the entry stays for the corrected second (rev 219 (1)).
//
// So R, a read's cycles to the last cycle it can take an entry, is 7
// (CCV_DCU_READ_TO_SLOT, MA rev 460); NE follows the params.
//
// The re-read (rev 219 (2)). An entry is eligible once its merge window is
// past (age 7 or more: the ce bit it carries is final) and it is not in
// flight. While no request stands, the oldest eligible entry (highest age,
// the lowest entry on a tie) loads the request's flops and want rises; the
// pick is then frozen, so the payload is its own flops and never changes
// under a go. dcu_rarb's go (flopped there) marks the picked entry in
// flight for one cycle, the re-read's read (L-3), and drops want for that
// cycle; at its end the entry frees, or, a late answer's entry with the ce
// bit, keeps the ce bit for its second re-read. Want is down the cycle
// after a go, so no bank goes on two consecutive cycles (asserted, DI-146).
//
// The pin (rev 219 (3)). dcu_bctl presents each check's set a cycle ahead:
// the fill's victim pick (vck: a way mask answered), and the store write
// or probe invalidate (wck, set and way: one pinned bit; a bank's write and
// invalidate never share a cycle), and the store read's (sck, a set: a way
// mask answered, spin; MA rev 578 (4)). Compared are the valid entries and the
// two staged descriptors of reads that may still park: s1 at D5 (the
// lost write in flight, or a read that may yet CE) and s2 at D6 and D7 (the
// CE write in flight). So a read is pinned from D5 to its re-read.
//
// The victim check (DI-157, MA rev 464 (b)). vck names the set two cycles
// ahead of dcu_bctl's snapshot; in a cycle dcu_mshr's F+1 lead comes for
// the bank (flv, its own flop, with its line's set as data), the check is
// the new fill's set instead. Its rows also take dcu_bctl's D3 carry: the
// answer at D3 (av) and at D4 (its flop), with the row dcu_bctl read
// (taken at D2, held through D4). So at the check, cycle T, every read at
// D3 or later is compared: a read is pinned from D3 to its re-read.
// The window it covers: from the check T to the snapshot at T+1. A read
// at D0 to D2 at T, or granted after T, whose data read still comes before
// the fill's first write W (a later one is tag-stale and looks up again),
// is not compared here; the model holds the fill's write while its victim
// is pinned (MA rev 408), which closes that gap, and the RTL's form of it
// is DI-158's ask to MA.
//
// Clock gating (CG-5: every enable is this module's own flops). Each
// entry's descriptor is behind its allocation (lsq or ceq, and the target
// from the valid bits); the valid, lst and ce bits and the cap behind any
// event (lsq, ceq, the in-flight flop); the ages and the old bit behind any
// age still counting or any event; s1
// behind av's flop, s2 behind s1's valid; the request behind "no request
// stands and an entry is eligible". The pin answers are computed from
// inputs and are nearly always 0: neither a gate nor 75% toggling can hold
// them, so they are ungated (DI-153 (4); MA rev 460: the allowance first,
// a waiver if they do not fit; they do not), with the leads' flops (av and
// s1's valid, under lead waivers), the lost, CE and go flops, s2's valid,
// want and its port copy and the flopped reset, in the allowance.
//
// Depth: the age pick of NE (about 6), the pin compare (set and way
// equality, the valid AND, the way decode, the OR: about 7) and the
// write-in rows (the same); every output straight from a flop.
//
// Stage tags: the descriptor's capture 07 (s1), s2 08, the entries, the
// request and the answers 09 (the latest write, D7), with same-stage
// feedback as dcu_mshr's entries.
//
// Controls (build): CCV_CTL_PARK_PIN_BYPASS, the write-in rows not
// compared (park-pin-bypass); CCV_CTL_PARK_CE_KEEPS, a CE entry kept past
// its second re-read, its pin leaked (park-ce-keeps; MA on DI-164 (1));
// CCV_CTL_PARK_NO_MERGE, a read's CE written beside its lost entry
// (park-no-merge: two entries one req_id);
// CCV_CTL_PARK_CAP_IGNORES_CE, CE entries
// left out of the cap (park-cap-ignores-ce); CCV_CTL_PARK_REREAD_CE_RETIRES,
// a re-read's CE ignored, its entry retired at D7 (park-reread-ce-retires,
// MA rev 461); CCV_CTL_PARK_NO_CARRY, the answers at D3 and D4 not
// compared (park-pin-no-carry), and CCV_CTL_PARK_NO_LEAD, a fill lead's
// cycle checked against vck (park-pin-no-lead; DI-157, MA rev 464). The
// bench must fail each.
//
// test/dcu/park_tb.cpp holds this module to a value model of the same
// rules, a cycle at a time.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_park #(
  parameter  int K     = ccv_prov_pkg::CCV_DCU_PARK_BANK,            // k, the cap, 2
  parameter  int NI    = ccv_prov_pkg::CCV_DCU_PARK_INFLIGHT,        // i, 3 (4 at R = 7)
  parameter  int PW    = ccv_prov_pkg::CCV_DCU_PARK_W,                 // the level's age, 8
  parameter  int WS    = ccv_prov_pkg::CCV_W_DCU_SET,                  // set index, 9
  parameter  int WAYS  = ccv_prov_pkg::CCV_DCU_WAYS,                   // 8
  parameter  int WI    = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,            // req_id, 6
  localparam int NE    = K + NI,                                       // entries, 5
  localparam int NB    = $clog2(ccv_params_pkg::CCV_DCU_BANKS),        // bank bits, 3
  localparam int WR    = WS - NB,                                      // set in the bank, 6
  localparam int WWY   = WAYS > 1 ? $clog2(WAYS) : 1,                  // 3
  localparam int WD    = WR + WWY + WI + 3,                            // descriptor, 18
  localparam int WAG   = 4,                                            // age, saturating
  localparam int AGL   = 6,                                            // a lost entry's age when valid (D6)
  localparam int AGC   = 8,                                            // a CE entry's age when valid (D8)
  localparam int AGM   = 7                                             // a lost entry's age at its merge (D7)
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // dcu_bctl, D3: an answer from the bank's read (its av to dcu_rarb).
  input  logic                   av_cc05h,
  // dcu_bctl's pipeline carry, D4: the answer's descriptor.
  input  logic [WR-1:0]          ds_set_cc06h,
  input  logic [WWY-1:0]         ds_way_cc06h,
  input  logic [WI-1:0]          ds_rid_cc06h,
  input  logic                   ds_hit_cc06h,
  input  logic                   ds_og_cc06h,
  input  logic                   ds_miss_cc06h,
  // dcu_rarb, D4: the bank's late answer found no slot (its flop).
  input  logic                   lost_cc06h,
  // dcu_bdat, D6: the read's CE needs its second answer (its flop).
  input  logic                   ce_cc08h,
  // dcu_rarb: the re-read's go for this bank (its go flop).
  input  logic                   go_cc08h,
  // dcu_bctl, a cycle ahead: the fill victim pick's set, and the store
  // write's or probe invalidate's set and way.
  input  logic [WR-1:0]          vck_set_cc08h,
  // dcu_mshr, F+1: a fill's lead for this bank (its flop) and the set of
  // its line (the same read's entry, data): that cycle's check is the new
  // fill's, its snapshot at F+2 (DI-157, MA rev 464).
  input  logic                   flv_cc07h,
  input  logic [WR-1:0]          fls_cc07h,
  input  logic [WR-1:0]          wck_set_cc08h,
  input  logic [WWY-1:0]         wck_way_cc08h,
  // dcu_bctl, a cycle ahead: the set the store read's next grant reads
  // (MA rev 578 (4)).
  input  logic [WR-1:0]          sck_set_cc08h,
  // The re-read request (to dcu_bctl; want to dcu_rarb as well): ce is the
  // entry's ce bit, first that the answer has not gone yet (a late
  // answer's), so a CE entry's re-read with first 0 is the corrected second.
  output logic                   want_cc09h,
  output logic [WR-1:0]          rq_set_cc09h,
  output logic [WWY-1:0]         rq_way_cc09h,
  output logic [WI-1:0]          rq_rid_cc09h,
  output logic                   rq_hit_cc09h,
  output logic                   rq_og_cc09h,
  output logic                   rq_miss_cc09h,
  output logic                   rq_ce_cc09h,
  output logic                   rq_first_cc09h,
  // The cap (to dcu_bctl), the old bit (to dcu_rarb), the pin answers (to
  // dcu_bctl): the victim pick's pinned ways, the write's or invalidate's
  // way pinned, the store read's set's pinned ways.
  output logic                   cap_cc09h,
  output logic                   old_cc09h,
  output logic [WAYS-1:0]        vpin_cc09h,
  output logic                   wpin_cc09h,
  output logic [WAYS-1:0]        spin_cc09h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // The descriptor's fields, packed.
  function automatic logic [WR-1:0] d_set(input logic [WD-1:0] d);
    d_set = d[WD-1 -: WR];
  endfunction
  function automatic logic [WWY-1:0] d_way(input logic [WD-1:0] d);
    d_way = d[WI+3 +: WWY];
  endfunction

  // ---- D3, D4: the leads and the capture -------------------------------------
  logic avq_cc06h, s1v_cc07h, s2v_cc08h, lsq_cc07h, ceq_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    avq_cc06h <= !rst_r01h && av_cc05h;
    s1v_cc07h <= !rst_r01h && avq_cc06h;
    s2v_cc08h <= !rst_r01h && s1v_cc07h;
    lsq_cc07h <= !rst_r01h && lost_cc06h;
    ceq_cc09h <= !rst_r01h && ce_cc08h && s2v_cc08h;
  end
  logic [WD-1:0] s1_cc07h, s2_cc08h;
  logic          s1_en_cc06h, s2_en_cc07h;
  assign s1_en_cc06h = avq_cc06h;
  assign s2_en_cc07h = s1v_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (s1_en_cc06h) begin
      s1_cc07h <= {ds_set_cc06h, ds_way_cc06h, ds_rid_cc06h, ds_hit_cc06h, ds_og_cc06h, ds_miss_cc06h};
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (s2_en_cc07h) begin
      s2_cc08h <= s1_cc07h;
    end
  end

  // ---- The entries -----------------------------------------------------------
  logic [NE-1:0]  v_q_cc09h, lst_q_cc09h, ce_q_cc09h;
  logic [WAG-1:0] age_q_cc09h [NE];
  logic [WD-1:0]  d_q_cc09h [NE];
  logic [NE-1:0]  p_q_cc09h;               // the request's entry, one hot
  logic           gq_q_cc09h;              // a go last cycle: p_q's entry in flight
  (* keep *) logic want_q_cc09h;           // a request stands (internal)
  (* keep *) logic wo_q_cc09h;             // its copy for the port (NGD-7)

  // In flight (MA rev 461, DI-155 (3)): the go's entry from the cycle after
  // the go (its read, D0) to the re-read's D7. A counter an entry, loaded
  // at D0 and counted down to D7 (fd: done), and the re-read's CE flopped
  // at D7's edge (rcq, as ceq for a read that answered), under one gate
  // that is open while any entry is in flight.
  localparam int WFC = 3;
  localparam int RD7 = 7;                  // D0 to D7
  logic [NE-1:0]  fly_q_cc09h;
  logic [WFC-1:0] fc_q_cc09h [NE];
  logic           rcq_cc09h;
  logic [NE-1:0]  go0_cc09h, fd_cc09h, inf_cc09h;
  assign go0_cc09h = gq_q_cc09h ? p_q_cc09h : '0;
  always_comb begin
    for (int e = 0; e < NE; e++) begin
      fd_cc09h[e]  = fly_q_cc09h[e] && fc_q_cc09h[e] == '0;
      inf_cc09h[e] = go0_cc09h[e] || fly_q_cc09h[e];
    end
  end
  logic fl_en_cc09h;
  assign fl_en_cc09h = rst_r01h || gq_q_cc09h || |fly_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (fl_en_cc09h) begin
      for (int e = 0; e < NE; e++) begin
        fly_q_cc09h[e] <= !rst_r01h && (go0_cc09h[e] || (fly_q_cc09h[e] && !fd_cc09h[e]));
        fc_q_cc09h[e]  <= go0_cc09h[e] ? WFC'(RD7 - 1) : fc_q_cc09h[e] - WFC'(fly_q_cc09h[e]);
      end
      rcq_cc09h <= !rst_r01h && ce_cc08h;
    end
  end
  // The re-read's CE on an entry without one: the entry takes the ce bit
  // and stays for the corrected second answer.
  logic rcv_cc09h;
`ifdef CCV_CTL_PARK_REREAD_CE_RETIRES
  assign rcv_cc09h = 1'b0;
`else
  assign rcv_cc09h = rcq_cc09h;
`endif

  // The merge: a CE for the read whose lost entry was written at D5 (age 7,
  // no ce yet). One read a bank every other cycle, so at most one matches.
  logic [NE-1:0] mrg_cc09h;
  always_comb begin
    for (int e = 0; e < NE; e++)
`ifdef CCV_CTL_PARK_NO_MERGE
      mrg_cc09h[e] = 1'b0;                                       // the control: a read's CE takes its own entry
`else
      mrg_cc09h[e] = ceq_cc09h && v_q_cc09h[e] && lst_q_cc09h[e] && !ce_q_cc09h[e] &&
                     age_q_cc09h[e] == WAG'(AGM);
`endif
  end
  logic mrg_any_cc09h;
  assign mrg_any_cc09h = |mrg_cc09h;

  // The targets: the lowest free entry for a lost write, and for a CE
  // write the lowest free after it when both write this cycle.
  logic [NE-1:0] tl_cc09h, tc_cc09h;
  always_comb begin
    logic took;
    tl_cc09h = '0;
    tc_cc09h = '0;
    took = 1'b0;
    for (int e = 0; e < NE; e++)
      if (!v_q_cc09h[e] && !took) begin
        tl_cc09h[e] = 1'b1;
        took = 1'b1;
      end
    took = 1'b0;
    for (int e = 0; e < NE; e++)
      if (!v_q_cc09h[e] && !(lsq_cc07h && tl_cc09h[e]) && !took) begin
        tc_cc09h[e] = 1'b1;
        took = 1'b1;
      end
  end
  logic [NE-1:0] wl_cc09h, wc_cc09h;      // written this cycle: lost, CE
  assign wl_cc09h = lsq_cc07h ? tl_cc09h : '0;
  assign wc_cc09h = ceq_cc09h && !mrg_any_cc09h ? tc_cc09h : '0;

  // The next valid, lst and ce bits.
  logic [NE-1:0] v_nx_cc09h, lst_nx_cc09h, ce_nx_cc09h, sty_cc09h;
  always_comb begin
    for (int e = 0; e < NE; e++) begin
      // A re-read's end, at its D7: the entry frees; or a late answer's
      // with the ce bit sent its first answer and stays for the second; or
      // the re-read CE'd on an entry without one, which takes it and stays.
      logic keep2, cv, rt;
      keep2 = lst_q_cc09h[e] && ce_q_cc09h[e];
      cv    = rcv_cc09h && !ce_q_cc09h[e];
`ifdef CCV_CTL_PARK_CE_KEEPS
      rt    = fd_cc09h[e] && !keep2 && !cv && !(ce_q_cc09h[e] && !lst_q_cc09h[e]);   // the control: a CE entry's pin leaks
`else
      rt    = fd_cc09h[e] && !keep2 && !cv;
`endif
      sty_cc09h[e] = fd_cc09h[e] && (keep2 || cv);
      v_nx_cc09h[e]   = wl_cc09h[e] || wc_cc09h[e] || (v_q_cc09h[e] && !rt);
      lst_nx_cc09h[e] = wl_cc09h[e] || (lst_q_cc09h[e] && !fd_cc09h[e] && !wc_cc09h[e]);
      ce_nx_cc09h[e]  = wc_cc09h[e] || mrg_cc09h[e] || (fd_cc09h[e] && cv) ||
                        (ce_q_cc09h[e] && !wl_cc09h[e] && !rt);
    end
  end
  logic st_en_cc09h;
  assign st_en_cc09h = rst_r01h || lsq_cc07h || ceq_cc09h || |fd_cc09h;
  // The cap changes only with the valid bits, so it shares their gate.
  logic cap_q_cc09h, cap_nx_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (st_en_cc09h) begin
      v_q_cc09h   <= rst_r01h ? '0 : v_nx_cc09h;
      lst_q_cc09h <= rst_r01h ? '0 : lst_nx_cc09h;
      ce_q_cc09h  <= rst_r01h ? '0 : ce_nx_cc09h;
      cap_q_cc09h <= !rst_r01h && cap_nx_cc09h;
    end
  end

  // The descriptors, each behind its own allocation.
  for (genvar e = 0; e < NE; e++) begin : g_ent
    logic d_en_cc09h;
    assign d_en_cc09h = wl_cc09h[e] || wc_cc09h[e];
    always_ff @(posedge dcu_core_clk) begin
      if (d_en_cc09h) begin
        d_q_cc09h[e] <= wl_cc09h[e] ? s1_cc07h : s2_cc08h;
      end
    end
  end

  // The ages: from the read, counted while valid, saturating. The pick
  // and the eligibility read age; the old bit reads the late age, which
  // restarts when an entry stays for a CE's second answer: a new late
  // answer from its re-read's D7 (MA on DI-164 (3) and DI-165 (3)).
  // Age and late age count by a step of 0 or 1, never a hold mux, so
  // synthesis keeps both under the ages' one gate and makes no 4-flop
  // gate an entry (CG-4).
  logic [WAG-1:0] age_nx_cc09h [NE];
  logic [WAG-1:0] lag_q_cc09h [NE], lag_nx_cc09h [NE];
  logic [NE-1:0]  run_cc09h;
  logic           age_run_cc09h;
  always_comb begin
    age_run_cc09h = 1'b0;
    for (int e = 0; e < NE; e++) begin
      run_cc09h[e] = v_q_cc09h[e] && (age_q_cc09h[e] != '1 || lag_q_cc09h[e] != '1);
      age_run_cc09h = age_run_cc09h || run_cc09h[e];
      lag_nx_cc09h[e] = wl_cc09h[e] ? WAG'(AGL)
                      : wc_cc09h[e] ? WAG'(AGC)
                      : sty_cc09h[e] ? WAG'(1)
                      : lag_q_cc09h[e] + WAG'(run_cc09h[e] && lag_q_cc09h[e] != '1);
      age_nx_cc09h[e] = wl_cc09h[e] ? WAG'(AGL)
                      : wc_cc09h[e] ? WAG'(AGC)
                      : age_q_cc09h[e] + WAG'((run_cc09h[e] || sty_cc09h[e]) && age_q_cc09h[e] != '1);
    end
  end
  // The old bit changes only with an age or a free, so it shares the ages'
  // gate, which opens for the in-flight entry's free as well.
  // old_q drives only the port, dcu_bctl's old input (MA rev 569 (4c): from
  // a keep copy in park, arrival 0), so it is that copy, kept.
  (* keep *) logic old_q_cc09h;
  logic old_nx_cc09h;
  logic age_en_cc09h;
  assign age_en_cc09h = rst_r01h || age_run_cc09h || lsq_cc07h || ceq_cc09h || |fd_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (age_en_cc09h) begin
      for (int e = 0; e < NE; e++) age_q_cc09h[e] <= age_nx_cc09h[e];
      for (int e = 0; e < NE; e++) lag_q_cc09h[e] <= lag_nx_cc09h[e];
      old_q_cc09h <= !rst_r01h && old_nx_cc09h;
    end
  end

  // ---- The re-read request ---------------------------------------------------
  // Eligible: valid, past its merge window, not in flight.
  logic [NE-1:0] el_cc09h, pk_cc09h;
  always_comb begin
    for (int e = 0; e < NE; e++)
      el_cc09h[e] = v_q_cc09h[e] && age_q_cc09h[e] >= WAG'(AGM) && !inf_cc09h[e];
    // The oldest: e beats f when older, or as old and lower.
    for (int e = 0; e < NE; e++) begin
      pk_cc09h[e] = el_cc09h[e];
      for (int f = 0; f < NE; f++)
        if (f != e && el_cc09h[f] &&
            (age_q_cc09h[f] > age_q_cc09h[e] || (age_q_cc09h[f] == age_q_cc09h[e] && f < e)))
          pk_cc09h[e] = 1'b0;
    end
  end
  logic [WD-1:0] pd_cc09h;
  logic          pce_cc09h, plst_cc09h;
  always_comb begin
    pd_cc09h   = '0;
    pce_cc09h  = 1'b0;
    plst_cc09h = 1'b0;
    for (int e = 0; e < NE; e++) begin
      pd_cc09h   = pd_cc09h | ({WD{pk_cc09h[e]}} & d_q_cc09h[e]);
      pce_cc09h  = pce_cc09h | (pk_cc09h[e] && ce_nx_cc09h[e]);
      plst_cc09h = plst_cc09h | (pk_cc09h[e] && lst_q_cc09h[e]);
    end
  end
  // A request loads while none stands and an entry is eligible; it stands
  // until its go, and want is down the cycle after.
  logic [WD-1:0] rq_q_cc09h;
  logic          rqce_q_cc09h, rqfst_q_cc09h;
  logic          rq_en_cc09h;
  assign rq_en_cc09h = !want_q_cc09h && |el_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    if (rq_en_cc09h) begin
      p_q_cc09h     <= pk_cc09h;
      rq_q_cc09h    <= pd_cc09h;
      rqce_q_cc09h  <= pce_cc09h;
      rqfst_q_cc09h <= plst_cc09h;
    end
  end
  logic want_nx_cc09h;
  assign want_nx_cc09h = !rst_r01h && (want_q_cc09h ? !go_cc08h : |el_cc09h);
  always_ff @(posedge dcu_core_clk) begin
    want_q_cc09h <= want_nx_cc09h;
    wo_q_cc09h   <= want_nx_cc09h;
    gq_q_cc09h   <= !rst_r01h && go_cc08h;
  end
  assign want_cc09h     = wo_q_cc09h;
  assign rq_set_cc09h   = d_set(rq_q_cc09h);
  assign rq_way_cc09h   = d_way(rq_q_cc09h);
  assign rq_rid_cc09h   = rq_q_cc09h[3 +: WI];
  assign rq_hit_cc09h   = rq_q_cc09h[2];
  assign rq_og_cc09h    = rq_q_cc09h[1];
  assign rq_miss_cc09h  = rq_q_cc09h[0];
  assign rq_ce_cc09h    = rqce_q_cc09h;
  assign rq_first_cc09h = rqfst_q_cc09h;

  // ---- The cap and the old bit -----------------------------------------------
  always_comb begin
    logic [3:0] n;
    logic o;
    n = '0;
    o = 1'b0;
    for (int e = 0; e < NE; e++) begin
`ifdef CCV_CTL_PARK_CAP_IGNORES_CE
      n = n + 4'(v_nx_cc09h[e] && !ce_nx_cc09h[e]);
`else
      n = n + 4'(v_nx_cc09h[e]);
`endif
      o = o || (v_nx_cc09h[e] && lag_nx_cc09h[e] >= WAG'(PW));
    end
    cap_nx_cc09h = n >= 4'(K);
    old_nx_cc09h = o;
  end
  assign cap_cc09h = cap_q_cc09h;
  assign old_cc09h = old_q_cc09h;

  // ---- The pin ----------------------------------------------------------------
  // Rows: the entries; s1 at D5 and s2 at D6 and D7 (the write-in rows).
  function automatic logic [WAYS-1:0] vrow(input logic v, input logic [WD-1:0] d,
                                           input logic [WR-1:0] set);
    vrow = '0;
    if (v && d_set(d) == set) vrow[d_way(d)] = 1'b1;
  endfunction
  function automatic logic wrow(input logic v, input logic [WD-1:0] d,
                                input logic [WR-1:0] set, input logic [WWY-1:0] way);
    wrow = v && d_set(d) == set && d_way(d) == way;
  endfunction
  // The write-in rows' valids (the bypass control drops the write in flight).
  logic s1pv_cc07h, s2pv_cc08h, s2pc_cc09h;
`ifdef CCV_CTL_PARK_PIN_BYPASS
  assign s1pv_cc07h = s1v_cc07h && !lsq_cc07h;
  assign s2pv_cc08h = s2v_cc08h;
  assign s2pc_cc09h = 1'b0;
`else
  assign s1pv_cc07h = s1v_cc07h;
  assign s2pv_cc08h = s2v_cc08h;
  assign s2pc_cc09h = ceq_cc09h;
`endif
  // The check's set: a new fill's lead takes its cycle (MA rev 464 (1)).
  logic [WR-1:0]   chk_cc08h;
`ifdef CCV_CTL_PARK_NO_LEAD
  assign chk_cc08h = vck_set_cc08h;                          // the control: the lead's cycle checks vck
`else
  assign chk_cc08h = flv_cc07h ? fls_cc07h : vck_set_cc08h;
`endif
  logic [WAYS-1:0] vpe_cc09h, vp1_cc08h, vp2_cc09h, vpin_nx_cc09h;
  logic            wpe_cc09h, wp1_cc08h, wp2_cc09h, wpin_nx_cc09h;
  logic [WAYS-1:0] spe_cc09h, sp1_cc08h, sp2_cc09h, spin_nx_cc09h;
  always_comb begin
    vpe_cc09h = '0;
    wpe_cc09h = 1'b0;
    spe_cc09h = '0;
    for (int e = 0; e < NE; e++) begin
      vpe_cc09h = vpe_cc09h | vrow(v_q_cc09h[e], d_q_cc09h[e], chk_cc08h);
      spe_cc09h = spe_cc09h | vrow(v_q_cc09h[e], d_q_cc09h[e], sck_set_cc08h);
      wpe_cc09h = wpe_cc09h | wrow(v_q_cc09h[e], d_q_cc09h[e], wck_set_cc08h, wck_way_cc08h);
    end
  end
  // The answers at D3 and D4, from dcu_bctl's carry (its row from flops,
  // taken at D2 and held through D4), before s1 holds them (MA rev 464 (2)).
  // The store read's check takes them too: a read at D3 or D4 may park.
  logic [WAYS-1:0] vp0_cc08h, sp0_cc08h;
  always_comb begin
    vp0_cc08h = '0;
    sp0_cc08h = '0;
`ifndef CCV_CTL_PARK_NO_CARRY                                   // the control: D3 and D4 not compared
    if ((av_cc05h || avq_cc06h) && ds_set_cc06h == chk_cc08h) vp0_cc08h[ds_way_cc06h] = 1'b1;
`endif
    if ((av_cc05h || avq_cc06h) && ds_set_cc06h == sck_set_cc08h) sp0_cc08h[ds_way_cc06h] = 1'b1;
  end
  assign vp1_cc08h     = vrow(s1pv_cc07h, s1_cc07h, chk_cc08h);
  assign wp1_cc08h     = wrow(s1pv_cc07h, s1_cc07h, wck_set_cc08h, wck_way_cc08h);
  assign vp2_cc09h     = vrow(s2pv_cc08h || s2pc_cc09h, s2_cc08h, chk_cc08h);
  assign wp2_cc09h     = wrow(s2pv_cc08h || s2pc_cc09h, s2_cc08h, wck_set_cc08h, wck_way_cc08h);
  assign vpin_nx_cc09h = vpe_cc09h | vp0_cc08h | vp1_cc08h | vp2_cc09h;
  assign wpin_nx_cc09h = wpe_cc09h | wp1_cc08h | wp2_cc09h;
  assign sp1_cc08h     = vrow(s1pv_cc07h, s1_cc07h, sck_set_cc08h);
  assign sp2_cc09h     = vrow(s2pv_cc08h || s2pc_cc09h, s2_cc08h, sck_set_cc08h);
  assign spin_nx_cc09h = spe_cc09h | sp0_cc08h | sp1_cc08h | sp2_cc09h;
  logic [WAYS-1:0] vpin_q_cc09h;
  logic            wpin_q_cc09h;
  logic [WAYS-1:0] spin_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    vpin_q_cc09h <= vpin_nx_cc09h;
    wpin_q_cc09h <= wpin_nx_cc09h;
    spin_q_cc09h <= spin_nx_cc09h;
  end
  assign vpin_cc09h = vpin_q_cc09h;
  assign wpin_cc09h = wpin_q_cc09h;
  assign spin_cc09h = spin_q_cc09h;

  // ---- CHECKs -------------------------------------------------------------
  // A bank's reads are at least two cycles apart, so are its answers.
  `CCV_ASSERT(park_answer_gap, !(av_cc05h && avq_cc06h))
  // A lost answer is an answer.
  `CCV_ASSERT(park_lost_answer, !lost_cc06h || avq_cc06h)
  // Every write finds a free entry (k + i: the cap and R, DI-153).
  `CCV_ASSERT(park_room_lost, !lsq_cc07h || |tl_cc09h)
  `CCV_ASSERT(park_room_ce, !(ceq_cc09h && !mrg_any_cc09h) || |tc_cc09h)
  // A go only on a standing request, never on two consecutive cycles
  // (DI-146; dcu_rarb asserts it too).
  `CCV_ASSERT(park_go_wanted, !go_cc08h || want_q_cc09h)
  `CCV_ASSERT(park_go_gap, !(go_cc08h && gq_q_cc09h))
  // One entry a read (MA on DI-164 (1)): a req_id owes at most one park
  // entry, its CE merged into it.
  logic one_rid_cc09h;
  always_comb begin
    one_rid_cc09h = 1'b1;
    for (int e = 0; e < NE; e++)
      for (int f = e + 1; f < NE; f++)
        if (v_q_cc09h[e] && v_q_cc09h[f] && d_q_cc09h[e][3 +: WI] == d_q_cc09h[f][3 +: WI]) one_rid_cc09h = 1'b0;
  end
  `CCV_ASSERT(park_one_entry_per_rid, one_rid_cc09h)
  // A CE entry's second re-read retires it, and its pin with it (the pin
  // rows are the valid entries'): park-ce-keeps, the control, leaks it.
  logic ce_ret_cc09h;
  always_comb begin
    ce_ret_cc09h = 1'b1;
    for (int e = 0; e < NE; e++)
      if (fd_cc09h[e] && ce_q_cc09h[e] && !lst_q_cc09h[e] && v_nx_cc09h[e] && !wl_cc09h[e] && !wc_cc09h[e]) ce_ret_cc09h = 1'b0;
  end
  `CCV_ASSERT(park_ce_retire_drops_pin, ce_ret_cc09h)

endmodule
`undef CCV_CLK
`undef CCV_RST
