//===-- dcu_wb.sv - DCU writeback buffers: dirty victims on their way to MLC -===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263): slice 2
//       part 2, "eviction and writeback" (the victim's read, the writeback
//       buffers, DI-21's wait for a free buffer, the CE and UE on a victim
//       read) and the module partition's dcu_wb row; the port NGD budgets
//       of part 2 (dcu_wb's inputs from dcu_bdat at arrival 0: the 8:1
//       route, its fanout and the fix, about 18 NGD to the buffer's flops);
//       MA rev 498 (3)(i): free buffers offered round robin over the banks
//       with a victim read waiting, with the wait bound stated.
//
// One instance for the DCU. Two buffers (Config::wb in the DCU model), each
// the victim's 1,024 corrected data bits, its line (PA[47:7]) and its miss
// buffer entry ({bank, entry}, the writeback's req_id).
//
// Tags are this module's own: the buffers' state is a loop through the
// banks (offer, read, fill), so it sits at one stage, 05, with a phase
// counter for the read's four cycles, as dcu_fix's does; the offer's inputs
// arrive at 03 and 04, the read's data at its own stages, 07 to 09.
//
//   offer  A bank's dcu_bctl holds a victim read (EvictR) as a queue waiter
//          and raises ewt, from its flop, while it holds one that has no
//          offer (DI-21: the read waits for a free buffer). With a buffer
//          free and no offer outstanding, this module offers one to the
//          next waiting bank after the last one offered (round robin over
//          the 8), from a flop (wof, a level until the bank's read); the
//          buffer is reserved for it. One offer is outstanding at a time,
//          so the victim reads come one at a time, and one route and 8
//          fixes serve both buffers.
//   04  G     the bank's read (vr, dcu_bctl's grant flop), no earlier than
//             the cycle after its wof rose (dcu_bctl decides an access a
//             cycle ahead); its line and entry follow a cycle on (vpa,
//             vent, from its flops)
//   05  G + 1 the line and entry routed 8:1 by the buffer's bank, flopped
//   08  G + 4 the bank's line from dcu_bdat's flop behind the macro (dq,
//             held through G + 4) with its recomputed check bits (rc):
//             routed 8:1 by the buffer's bank, each code word corrected
//             (ccv_common_secded_fix), flopped into the buffer with each
//             word's CE and UE (sec, ded), as dcu_fix's
//   09  G + 5 the read's CE and UE from those flops, flopped
//   10  G + 6 the buffer is full: offered to dcu_fill's request pick (wv,
//             with the line, the entry and which of the two is older:
//             writebacks go oldest first); the CE and UE leave from flops
//             (dcu_err: a CE counted, no rewrite since the line is leaving;
//             a UE is core-fatal, AR 370, and the writeback is not sent:
//             its buffer is held unsent, never offered again, until the
//             machine check's reset)
//   sent  dcu_fill's pick launches the request's payload (snt): the buffer
//         frees.
//
// The wait bound (MA rev 498 (3)(i)): a bank whose ewt stays raised is
// offered a buffer before any other bank is offered twice: at most 7 offers
// go ahead of it, each held until its bank's read and then until its
// buffer's request launches, which needs only a credit on ccv_dcu_mlc_req.
//
// Not here yet: part 4's probe uses of the buffers (a dirty probe's read
// into a buffer, a probe that cancels an unlaunched writeback, the ack's
// data select), and the buffer's output to dcu_prb.
//
// Every output from a flop but wv, a full buffer's flop masked by its UE
// flop. The reference is the DCU model's eviction
// (sim/dcu/dcu_core.cpp: pickVictim, serve's EvictR, the writeback's send),
// and test/dcu/wb_tb.cpp holds this module to a value model of it, bit for
// bit with sim/skel/secded.h.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_WB_NOFIX (the victim's line buffered as read, uncorrected) and
// CCV_CTL_WB_FIXED (offers by fixed priority, lowest bank first: a high
// bank waits past the bound); the bench's --control unoffered reads a
// bank's victim with no offer, which wb_read_offered must catch.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h

module dcu_wb #(
  localparam int NBK = 8,                                            // banks
  localparam int NWB = 2,                                            // writeback buffers (DI-21)
  localparam int WL  = 41,                                           // line, PA[47:7]
  localparam int WE  = 7,                                            // entry {bank, entry}
  localparam int NI  = 8,                                            // code words a line
  localparam int K   = 128,                                          // data bits a code word
  localparam int R   = $clog2(K + $clog2(K) + 1) + 1,                // check bits a code word, 9
  localparam int CW  = K + R,                                        // 137
  localparam int WD  = NI * K,                                       // 1024
  localparam int WNB = $clog2(NBK),                                  // 3
  localparam int WNW = NWB > 1 ? $clog2(NWB) : 1                     // 1
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // Each bank's dcu_bctl: a victim read waiting with no offer (its flop),
  // and the offer it holds (a level, until its read).
  input  logic [NBK-1:0]         ewt_cc03h,
  output logic [NBK-1:0]         wof_cc05h,
  // Each bank's dcu_bctl: its victim read's access (G), and a cycle on the
  // victim's line and its miss buffer entry, from its flops.
  input  logic [NBK-1:0]         vr_cc04h,
  input  logic [NBK*WL-1:0]      vpa_cc05h,
  input  logic [NBK*WE-1:0]      vent_cc05h,
  // Each bank's dcu_bdat: the flop behind the macro (code word i at
  // [i*CW +: CW] = {check, data}), held through G + 4, and the check bits
  // recomputed from its data (code word i at [i*R +: R]).
  input  logic [NBK*NI*CW-1:0]   dq_cc07h,
  input  logic [NBK*NI*R-1:0]    rc_cc08h,
  // To dcu_fill's request pick: each buffer full, its line, entry and data,
  // and the older of two full ones (writebacks go oldest first); its send.
  output logic [NWB-1:0]         wv_cc10h,
  output logic [NWB*WL-1:0]      wpa_cc06h,
  // The buffers' lines for the banks' prefetch checks (DI-245, MA rev 568):
  // two keep-copied sets of the line flops and a live bit each (the line
  // captured, until its send), copy c for banks 4c to 4c + 3, each output
  // straight from its own flop.
  output logic [2*NWB*WL-1:0]    wkpa_cc06h,
  output logic [2*NWB-1:0]       wklv_cc06h,
  output logic [NWB*WE-1:0]      went_cc06h,
  output logic [NWB*WD-1:0]      wd_cc09h,
  output logic [WNW-1:0]         wold_cc05h,
  input  logic [NWB-1:0]         snt_cc04h,
  // To dcu_err: the victim read's CE (counted) and UE (core-fatal).
  output logic                   wce_cc10h,
  output logic                   wue_cc10h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The offer: round robin over the banks with a victim read waiting ------
  logic [NBK-1:0] ewt_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    ewt_q_cc04h <= rst_r01h ? '0 : ewt_cc03h;
  end
  // A buffer's state: reserved (offered, then reading), full (offered to
  // the pick, unless its read was UE); free when neither. Its bank (one-hot)
  // from the offer; its read's phase (1 to 5: G + 1 to G + 5; 0 none).
  logic [NWB-1:0]     rs_q_cc05h, fl_q_cc05h;
  logic [2:0]         ph_q_cc05h [NWB];
  logic [NBK-1:0]     bk_q_cc05h [NWB];
  logic [NBK-1:0]     of_q_cc05h;            // the outstanding offer's bank
  logic [WNW-1:0]     ob_q_cc05h;            //   and its buffer
  logic [NBK-1:0]     hi_q_cc05h;            // the banks after the last offered
  logic [WNW-1:0]     old_q_cc05h;           // the older full buffer
  // The pick: the first waiting bank after the last offered (CCV_CTL_WB_FIXED:
  // the lowest waiting bank). Read only by the state's flops (the loop's
  // N - 1 side).
  logic [NBK-1:0] pk_cc04h;
  logic           go_cc05h;
  logic [WNW-1:0] fb_cc05h;
  // Lowest waiting bank after the last offered, else the lowest waiting:
  // two fixed-priority picks over prefix ORs, no rotation.
  function automatic logic [NBK-1:0] lowest(input logic [NBK-1:0] x);
    logic [NBK-1:0] r;
    logic           seen;
    r    = '0;
    seen = 1'b0;
    for (int j = 0; j < NBK; j++) begin
      r[j] = x[j] && !seen;
      seen = seen || x[j];
    end
    lowest = r;
  endfunction
  always_comb begin
`ifdef CCV_CTL_WB_FIXED
    pk_cc04h = lowest(ewt_q_cc04h);
`else
    pk_cc04h = |(ewt_q_cc04h & hi_q_cc05h) ? lowest(ewt_q_cc04h & hi_q_cc05h) : lowest(ewt_q_cc04h);
`endif
    fb_cc05h = '0;
    for (int k = NWB - 1; k >= 0; k--)
      if (!rs_q_cc05h[k] && !fl_q_cc05h[k]) fb_cc05h = WNW'(k);
    go_cc05h = !(&(rs_q_cc05h | fl_q_cc05h)) && !(|of_q_cc05h) && |ewt_q_cc04h;   // a pick iff a bank waits
  end

  // The read (G): the offered bank's access, and the buffer it fills.
  logic            rg_cc04h;
  assign rg_cc04h = |(vr_cc04h & of_q_cc05h);
  logic [WNW-1:0]  rb_cc04h;
  assign rb_cc04h = ob_q_cc05h;

  // The victim read's pipe to G + 4: its buffer.
  logic           g_q_cc05h, g_q_cc06h, g_q_cc07h, g_q_cc08h;
  logic [WNW-1:0] b_q_cc05h, b_q_cc06h, b_q_cc07h, b_q_cc08h;
  always_ff @(posedge dcu_core_clk) begin
    g_q_cc05h <= !rst_r01h && rg_cc04h;
    g_q_cc06h <= !rst_r01h && g_q_cc05h;
    g_q_cc07h <= !rst_r01h && g_q_cc06h;
    g_q_cc08h <= !rst_r01h && g_q_cc07h;
  end
  always_ff @(posedge dcu_core_clk) begin
    b_q_cc05h <= rb_cc04h;
    b_q_cc06h <= b_q_cc05h;
    b_q_cc07h <= b_q_cc06h;
    b_q_cc08h <= b_q_cc07h;
  end

  // ---- G + 4: the bank's line routed 8:1 and corrected; flopped ---------------
  // The buffer's bank, one-hot, piped beside the read from G + 1 (rb_cc05h,
  // below); at G + 4 one copy a code word, so no select fans out to the
  // whole line (NGD-7), as dcu_fix's.
  logic [NBK-1:0] rb_cc05h;
  logic [NBK-1:0] bs_q_cc06h, bs_q_cc07h;
  logic bs6_en_cc05h;
  assign bs6_en_cc05h = g_q_cc05h;
  logic bs7_en_cc06h;
  assign bs7_en_cc06h = g_q_cc06h;
  logic bs8_en_cc07h;
  assign bs8_en_cc07h = g_q_cc07h;
  always_ff @(posedge dcu_core_clk) begin
    if (bs6_en_cc05h) bs_q_cc06h <= rb_cc05h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (bs7_en_cc06h) bs_q_cc07h <= bs_q_cc06h;
  end
  (* keep *) logic [NBK-1:0] bs_q_cc08h [NI];
  for (genvar i = 0; i < NI; i++) begin : g_bs
    always_ff @(posedge dcu_core_clk) begin
      if (bs8_en_cc07h) bs_q_cc08h[i] <= bs_q_cc07h;
    end
  end
  logic [WD-1:0] bdn_cc08h;
  logic [NI-1:0] ded_cc08h, sec_cc08h;
  for (genvar i = 0; i < NI; i++) begin : g_fix
    logic [CW-1:0] w_cc08h;
    logic [R-1:0]  c_cc08h;
    always_comb begin
      w_cc08h = '0;
      c_cc08h = '0;
      for (int b = 0; b < NBK; b++) begin
        w_cc08h |= dq_cc07h[(b*NI + i)*CW +: CW] & {CW{bs_q_cc08h[i][b]}};
        c_cc08h |= rc_cc08h[(b*NI + i)*R +: R] & {R{bs_q_cc08h[i][b]}};
      end
    end
    logic [K-1:0] q_cc08h;
    ccv_common_secded_fix #(.K(K)) u_fix (
      .data (w_cc08h[K-1:0]),
      .syn  (c_cc08h ^ w_cc08h[K +: R]),
      .q    (q_cc08h),
      .sec  (sec_cc08h[i]),
      .ded  (ded_cc08h[i]));
`ifdef CCV_CTL_WB_NOFIX
    assign bdn_cc08h[i*K +: K] = w_cc08h[K-1:0];
`else
    assign bdn_cc08h[i*K +: K] = q_cc08h;
`endif
  end
  // Each word's CE and UE flopped with the line, in its buffer's gate
  // (dcu_fix's cd); the read's event and the buffer's UE hold from those.
  logic [NI-1:0] sec_q_cc09h [NWB], ded_q_cc09h [NWB];
  logic           g_q_cc09h;
  logic [WNW-1:0] b_q_cc09h;
  always_ff @(posedge dcu_core_clk) begin
    g_q_cc09h <= !rst_r01h && g_q_cc08h;
    b_q_cc09h <= b_q_cc08h;
  end
  logic [NI-1:0] sec_cc09h, ded_cc09h;
  always_comb begin
    sec_cc09h = '0;
    ded_cc09h = '0;
    for (int k = 0; k < NWB; k++)
      if (b_q_cc09h == WNW'(k)) begin
        sec_cc09h = sec_q_cc09h[k];
        ded_cc09h = ded_q_cc09h[k];
      end
  end
  logic ue_cc09h;
  assign ue_cc09h = g_q_cc09h && |ded_cc09h;
  logic wce_q_cc10h, wue_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    wue_q_cc10h <= !rst_r01h && ue_cc09h;
    wce_q_cc10h <= !rst_r01h && g_q_cc09h && |sec_cc09h && !(|ded_cc09h);
  end
  assign wue_cc10h = wue_q_cc10h;
  assign wce_cc10h = wce_q_cc10h;

  // ---- The buffers ---------------------------------------------------------------
  // G + 1's line and entry, routed by the buffer's bank.
  always_comb begin
    rb_cc05h = '0;
    for (int k = 0; k < NWB; k++) if (b_q_cc05h == WNW'(k)) rb_cc05h = bk_q_cc05h[k];
  end
  logic [WL-1:0] pan_cc05h;
  logic [WE-1:0] enn_cc05h;
  always_comb begin
    pan_cc05h = '0;
    enn_cc05h = '0;
    for (int b = 0; b < NBK; b++) begin
      pan_cc05h = pan_cc05h | (vpa_cc05h[b*WL +: WL] & {WL{rb_cc05h[b]}});
      enn_cc05h = enn_cc05h | (vent_cc05h[b*WE +: WE] & {WE{rb_cc05h[b]}});
    end
  end
  logic [WL-1:0] pa_q_cc06h [NWB];
  logic [WE-1:0] en_q_cc06h [NWB];
  logic [WD-1:0] bd_q_cc09h [NWB];
  for (genvar k = 0; k < NWB; k++) begin : g_buf
    logic m_en_cc05h;
    assign m_en_cc05h = g_q_cc05h && b_q_cc05h == WNW'(k);
    always_ff @(posedge dcu_core_clk) begin
      if (m_en_cc05h) begin
        pa_q_cc06h[k] <= pan_cc05h;
        en_q_cc06h[k] <= enn_cc05h;
      end
    end
    logic d_en_cc08h;
    assign d_en_cc08h = g_q_cc08h && b_q_cc08h == WNW'(k);
    always_ff @(posedge dcu_core_clk) begin
      if (d_en_cc08h) begin
        bd_q_cc09h[k]  <= bdn_cc08h;
        sec_q_cc09h[k] <= sec_cc08h;
        ded_q_cc09h[k] <= ded_cc08h;
      end
    end
    assign wpa_cc06h[k*WL +: WL] = pa_q_cc06h[k];
    for (genvar c = 0; c < 2; c++) begin : g_kc
      (* keep *) logic [WL-1:0] pak_q_cc06h;   // a copy for banks 4c to 4c + 3 (fanout 4)
      always_ff @(posedge dcu_core_clk) begin
        if (m_en_cc05h) pak_q_cc06h <= pan_cc05h;
      end
      assign wkpa_cc06h[(c*NWB + k)*WL +: WL] = pak_q_cc06h;
    end
    assign went_cc06h[k*WE +: WE] = en_q_cc06h[k];
    assign wd_cc09h[k*WD +: WD] = bd_q_cc09h[k];
  end

  // A UE on the victim's read: its buffer is held, never offered (the
  // writeback is not sent; the machine check's reset frees it).
  logic [NWB-1:0] ue_q_cc10h;
  always_ff @(posedge dcu_core_clk) begin
    for (int k = 0; k < NWB; k++)
      ue_q_cc10h[k] <= !rst_r01h && (ue_q_cc10h[k] || (ue_cc09h && b_q_cc09h == WNW'(k)));
  end

  // The buffers' state: reserved at the offer, full at G + 6 (its phase
  // counts the read's cycles), free at the send. Each register sits behind
  // a named enable from this module's own flops (CG-1, CG-5): a buffer's
  // phase runs while it is reserved or counting (the read, from the input
  // vr, is data), and its full bit while it is full or completing (the
  // send, from the input snt, is data).
  // (Each enable reads the state itself, phase 5 included, at the state's
  // own stage, 05: CCV-L23. A reservation's enable is a superset, any bank
  // waiting, the offer's own condition.)
  for (genvar k = 0; k < NWB; k++) begin : g_st
    logic rs_en_cc05h;
    assign rs_en_cc05h = rst_r01h || |ewt_q_cc04h || ph_q_cc05h[k] == 3'd5;
    logic ph_en_cc05h;
    assign ph_en_cc05h = rst_r01h || rs_q_cc05h[k] || ph_q_cc05h[k] != 3'd0;
    logic fl_en_cc05h;
    assign fl_en_cc05h = rst_r01h || ph_q_cc05h[k] == 3'd5 || fl_q_cc05h[k];
    always_ff @(posedge dcu_core_clk) begin
      if (rs_en_cc05h)
        rs_q_cc05h[k] <= !rst_r01h && ((go_cc05h && fb_cc05h == WNW'(k)) ||
                                       (rs_q_cc05h[k] && ph_q_cc05h[k] != 3'd5));
    end
    always_ff @(posedge dcu_core_clk) begin
      if (ph_en_cc05h)
        ph_q_cc05h[k] <= rst_r01h                                ? 3'd0 :
                         (rg_cc04h && rb_cc04h == WNW'(k))       ? 3'd1 :   // its read (G)
                         ph_q_cc05h[k] == 3'd5                   ? 3'd0 :
                         ph_q_cc05h[k] != 3'd0 ? ph_q_cc05h[k] + 3'd1 : 3'd0;
    end
    always_ff @(posedge dcu_core_clk) begin
      if (fl_en_cc05h)
        fl_q_cc05h[k] <= !rst_r01h && (ph_q_cc05h[k] == 3'd5 || (fl_q_cc05h[k] && !snt_cc04h[k]));
    end
  end
  // The lines' live bits for the prefetch check (DI-245, MA rev 568): set
  // with the line's capture, clear a cycle after its send (the model's
  // wb_lines_ from here; from the send to the acknowledgement the line is
  // its miss buffer entry's, part 2's writeback turn in dcu_mshr). A buffer
  // held by a UE stays live: its line is never sent. One gate, the copies
  // and the buffers together, while a capture is due or any is live (CG-5:
  // the send, from the input snt, is data).
  (* keep *) logic [NWB-1:0] lvk_q_cc06h [2];
  logic [NWB-1:0] lvc_cc05h;
  for (genvar k = 0; k < NWB; k++) begin : g_lvc
    assign lvc_cc05h[k] = g_q_cc05h && b_q_cc05h == WNW'(k);
  end
  logic lv_en_cc05h;
  assign lv_en_cc05h = rst_r01h || |lvc_cc05h || |lvk_q_cc06h[0];
  always_ff @(posedge dcu_core_clk) begin
    if (lv_en_cc05h)
      for (int c = 0; c < 2; c++)
        lvk_q_cc06h[c] <= {NWB{!rst_r01h}} & (lvc_cc05h | (lvk_q_cc06h[c] & ~snt_cc04h));
  end
  assign wklv_cc06h = {lvk_q_cc06h[1], lvk_q_cc06h[0]};
  `CCV_ASSERT(wb_live_line, (lvk_q_cc06h[0] & ~(rs_q_cc05h | fl_q_cc05h | ue_q_cc10h)) == '0)

  // The older full buffer, for the send's order: at a buffer's fill, the
  // other, if full and staying, else this one.
  logic [WNW-1:0] oldn_cc04h;
  always_comb begin
    oldn_cc04h = old_q_cc05h;
    for (int k = 0; k < NWB; k++)
      if (ph_q_cc05h[k] == 3'd5)
        oldn_cc04h = (fl_q_cc05h[(k + 1) % NWB] && !snt_cc04h[(k + 1) % NWB]) ? WNW'((k + 1) % NWB) : WNW'(k);
  end
  logic old_en_cc05h;
  always_comb begin
    old_en_cc05h = rst_r01h;
    for (int k = 0; k < NWB; k++) old_en_cc05h = old_en_cc05h || ph_q_cc05h[k] == 3'd5;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (old_en_cc05h) old_q_cc05h <= rst_r01h ? '0 : oldn_cc04h;
  end
  // The offer clears at its read: data, not a hold (no enable from vr, CG-5).
  always_ff @(posedge dcu_core_clk) begin
    of_q_cc05h <= {NBK{!rst_r01h}} & (go_cc05h ? pk_cc04h : of_q_cc05h & ~{NBK{rg_cc04h}});
  end
  // The offered buffer and the round robin's mask, at the offer.
  logic ofr_en_cc04h;
  assign ofr_en_cc04h = rst_r01h || go_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (ofr_en_cc04h) begin
      ob_q_cc05h <= rst_r01h ? '0 : fb_cc05h;
      for (int j = 0; j < NBK; j++)   // reset: as if bank 0 was last offered
        hi_q_cc05h[j] <= rst_r01h ? (j != 0) : |(pk_cc04h & ((NBK'(1) << j) - NBK'(1)));
    end
  end
  // The buffer's bank, kept from its offer until it frees.
  for (genvar k = 0; k < NWB; k++) begin : g_bk
    logic k_en_cc04h;
    assign k_en_cc04h = go_cc05h && fb_cc05h == WNW'(k);
    always_ff @(posedge dcu_core_clk) begin
      if (k_en_cc04h) bk_q_cc05h[k] <= pk_cc04h;
    end
  end
  assign wof_cc05h  = of_q_cc05h;
  assign wv_cc10h   = fl_q_cc05h & ~ue_q_cc10h;
  assign wold_cc05h = old_q_cc05h;

  // ---- The CHECKs -------------------------------------------------------------------
  // A victim read only on its bank's offer, and one bank at a time.
  `CCV_ASSERT(wb_read_offered, (vr_cc04h & ~of_q_cc05h) == '0)
  // A send only from a buffer offered to the pick.
  `CCV_ASSERT(wb_send_full, (snt_cc04h & ~(fl_q_cc05h & ~ue_q_cc10h)) == '0)
  // Never both a reservation and a full line in one buffer.
  `CCV_ASSERT(wb_state, (rs_q_cc05h & fl_q_cc05h) == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
