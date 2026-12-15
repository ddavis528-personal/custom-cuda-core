//===-- dcu_prb.sv - DCU probe buffers: MLC's probes, looked up and acked ---===//
//
// Spec: CCV per-block architecture specs, DCU tab (live rev 263): slice 2
//       part 4, "probes, UE recovery, repair and BIST groups" (the probe
//       buffers, the probe's check of the miss buffers before its lookup,
//       the outcomes, the ack, "acks leave in the order their probes
//       finish, one a cycle") and the module partition's dcu_prb row
//       (ccv_mlc_dcu_probe's capture into 4 buffers; the line compare with
//       the miss buffers; each probe's state; ccv_dcu_mlc_probe_ack's valid
//       and payload flops, the data from dcu_wb's buffer, 2:1); the port
//       NGD budgets of part 4 (the probe's inputs at arrival 0, a no-flop
//       end into the buffer's flops; dcu_mshr's compare from this module's
//       flops, 7 NGD to dcu_mshr's flopped match).
//
// One instance for the DCU. Four buffers, matching ccv_mlc_dcu_probe's
// CCV_CREDIT_DEPTH credits and its 2-bit req_id. Each holds the probe's
// req_id, its line (PA[47:7]), invalidate-or-downgrade, and its state:
//
//   FREE  no probe.
//   LOOK  landed, or a write it waited for is done: it checks the miss
//         buffers. One probe checks at a time, round robin over the
//         buffers; a check starts every other cycle at most.
//   LKG   checking: the line (lpa) and buffer (lid) go out from flops at L
//         to every bank's dcu_mshr and to dcu_wb; at L + 1 each bank's
//         dcu_mshr answers from its flops (mm: an entry holds the line;
//         mev: that entry is a writeback; mwt: wait for a fill's write,
//         an entry filled and not written or a reserved dirty victim).
//         dcu_wb compares lpa with its 2 buffers at L, in the cycle
//         dcu_fill's request pick decides from flops, and the probe wins:
//         an unsent writeback of the line is cancelled and its buffer is
//         the probe's from L + 1 (the ack's data). At L + 1 the probe is:
//         DONE on a writeback (ack with that buffer's data if dcu_wb
//         cancelled it, else no data: the writeback carries the line,
//         AR-409); WAIT on mwt; DONE on any other entry (sent, not filled:
//         ack at once, no data; the fill brings what MLC grants after it);
//         QUE on none.
//   WAIT  until a fill's write (fwd, any bank's, from its flops: the entry
//         reads as written from the cycle after); then LOOK again. A write
//         in the look's own cycle L, which dcu_mshr's answer may have
//         missed, sends it to LOOK at once.
//   QUE   to its bank's queue: one offer at a time (qo, one hot by the
//         line's bank, PA[9:7]; qid, qpa, qinv), round robin,
//         from flops until the bank's take (qtk, from its flop), then INB.
//   INB   in its bank (the probe's tag read-modify-write, its data read
//         into a dcu_wb buffer if the line is dirty, the state change):
//         the bank's done leads by a cycle (dl, from its flop) and names
//         the buffer a cycle on (qdv, qdid). A dirty line's buffer is
//         dcu_wb's, marked as the probe's before the bank's done.
//   DONE  finished: acked in the order the probes finished (an age
//         matrix, its row written the cycle after; probes finishing in one
//         cycle go lowest buffer first), one a cycle, while
//         ccv_dcu_mlc_probe_ack has a credit, from the cycle after next.
//   ACK   the ack's valid (av) is out; its payload launches a cycle on
//         (arid, aack, adata; apb, its buffer) and the buffer frees:
//         ccv_mlc_dcu_probe's credit goes back (pcr) and dcu_wb frees the
//         buffer marked as this probe's (pcr with apb).
//
// The ack: ack = 1 and dirty_data the line iff a dcu_wb buffer is marked
// as the probe's (wpo, wpi: dcu_wb's flops), else ack = 0 and zeros (DCU's
// reading of the 1-bit field until MLC's session states it).
//
// Tags are this module's own: the buffers' state is a loop (land, look,
// queue, finish, ack), so it sits at one stage, 05; what it reads arrives
// at 04, and the ack's payload, from that state, is at 06.
//
// Clock gating: a buffer's req_id, line and kind behind its own capture
// (the flopped valid and the buffer named free); the look's line behind
// its pick, the offer's behind its pick, the ack's payload behind its
// valid. The state (each buffer's, the age matrix, the look's and the
// ack's valids, the offer's bank, the credits, the busy flag) behind one
// enable, the OR of every event that changes it, each from this module's
// flops: a landing, a look and its answer, a take, a bank's done lead, a
// write after a wait, a pick, an ack and a credit back. The inputs that
// say what happened (dcu_mshr's answer, the done's buffer) are the
// payloads of those leads. Written every cycle: the flopped reset and the
// captures of the inputs' pulses (the probe's valid, a take, a write, a
// done lead, an ack credit) and the probe credit's pulse, 7 flops.
//
// Not here yet: dcu_mshr's, dcu_wb's and dcu_bctl's sides of these ports
// (the line compare and its answer, the cancel and the buffer marked as a
// probe's, the probe as a bank queue entry: same-line order, the pin, the
// tag read-modify-write, the data read, the fold clears).
//
// The reference is the DCU model's probes (sim/dcu/dcu_core.cpp:
// probeStart, probeServe, probeDone and the ack's launch), and
// test/dcu/prb_tb.cpp holds this module to a value model of them, playing
// dcu_mshr, dcu_wb, the banks and MLC.
//
// Controls (test/dcu/cg-build.sh builds them; each must fail the bench):
// CCV_CTL_PRB_NODIRTY (dcu-prb-nodirty's RTL side: a probe whose line went
// to a dcu_wb buffer acks without its data) and CCV_CTL_PRB_FIXED (acks by
// buffer, lowest first, not in the order the probes finished) and
// CCV_CTL_PRB_NOFW (a fill write in the look's own cycle is not seen, so
// a probe told to wait for it waits on past it).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h

module dcu_prb #(
  parameter  int NBK = ccv_params_pkg::CCV_DCU_BANKS,                // 8
  localparam int NP  = 4,                                            // probe buffers (ccv_mlc_dcu_probe's credits)
  parameter  int NCR = ccv_params_pkg::CCV_CREDIT_DEPTH,             // ccv_dcu_mlc_probe_ack's credits
  localparam int NWB = 2,                                            // dcu_wb's buffers (DI-21)
  localparam int WL  = 41,                                           // line, PA[47:7]
  localparam int WD  = 1024,                                         // a line's data bits
  localparam int WP  = $clog2(NP),                                   // req_id, buffer: 2
  localparam int WNB = $clog2(NBK),                                  // 3
  localparam int WCR = $clog2(NCR + 1)                               // 3
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // ccv_mlc_dcu_probe: the valid a cycle ahead, the payload at arrival 0
  // (a no-flop end, into the buffer named free); the credit back.
  input  logic                   pv_cc03h,
  input  logic [WP-1:0]          prid_cc04h,
  input  logic [WL-1:0]          pl_cc04h,
  input  logic                   pinv_cc04h,
  output logic                   pcr_cc06h,
  // The look, to every bank's dcu_mshr and to dcu_wb (from flops), and
  // each bank's dcu_mshr's answer a cycle on (its flops; zero but the
  // line's bank's).
  output logic                   lv_cc05h,
  output logic [WL-1:0]          lpa_cc05h,
  output logic [WP-1:0]          lid_cc05h,
  input  logic [NBK-1:0]         mm_cc04h,
  input  logic [NBK-1:0]         mev_cc04h,
  input  logic [NBK-1:0]         mwt_cc04h,
  // Each bank's fill write, from its flops (a waiting probe looks again).
  input  logic [NBK-1:0]         fwd_cc04h,
  // The offer to the line's bank's queue (from flops, until its take) and
  // each bank's take (its flop).
  output logic [NBK-1:0]         qo_cc05h,
  output logic [WP-1:0]          qid_cc05h,
  output logic [WL-1:0]          qpa_cc05h,
  output logic                   qinv_cc05h,
  input  logic [NBK-1:0]         qtk_cc04h,
  // Each bank's done: its lead (from its flop), then the probe's buffer a
  // cycle on.
  input  logic [NBK-1:0]         dl_cc04h,
  input  logic [NBK-1:0]         qdv_cc04h,
  input  logic [NBK*WP-1:0]      qdid_cc04h,
  // dcu_wb's buffers: each marked as a probe's (and which), and its data.
  input  logic [NWB-1:0]         wpo_cc05h,
  input  logic [NWB*WP-1:0]      wpi_cc05h,
  input  logic [NWB*WD-1:0]      wd_cc05h,
  // ccv_dcu_mlc_probe_ack: its credit back, the valid, the payload a cycle
  // on, and the buffer it frees (for dcu_wb, under pcr).
  input  logic                   acr_cc04h,
  output logic                   av_cc05h,
  output logic [WP-1:0]          arid_cc06h,
  output logic                   aack_cc06h,
  output logic [WD-1:0]          adata_cc06h,
  output logic [WP-1:0]          apb_cc06h,
  // dcu_wake: a probe buffer held.
  output logic                   pr_cc05h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

`ifdef CCV_CTL_PRB_NOFW
  localparam bit NOFW = 1'b1;           // the control: a write in the look's own cycle lost
`else
  localparam bit NOFW = 1'b0;
`endif
  if (NP != (1 << WP)) begin : g_np
    $error("dcu_prb: NP is not a power of two; the round robin wraps by width");
  end
  localparam logic [2:0] S_FREE = 3'd0, S_LOOK = 3'd1, S_LKG = 3'd2, S_WAIT = 3'd3,
                         S_QUE  = 3'd4, S_INB  = 3'd5, S_DONE = 3'd6, S_ACK = 3'd7;

  // ---- The inputs' pulses, captured (written every cycle) ----------------
  logic pv_q_cc04h;                     // the probe's valid: its payload lands now
  logic tk_q_cc05h;                     // the offer's bank took it
  logic fw_q_cc05h;                     // a fill write
  logic dl_q_cc05h;                     // a bank's done lead: its buffer lands now
  logic acq_q_cc05h;                    // an ack credit back
  // The offer's bank and the look's cycle each drive an output and the
  // state: one copy for each (NGD-7).
  (* keep *) logic [NBK-1:0] qo_q_cc05h, qoi_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    pv_q_cc04h  <= !rst_r01h && pv_cc03h;
    tk_q_cc05h  <= !rst_r01h && |(qtk_cc04h & qoi_q_cc05h);
    fw_q_cc05h  <= !rst_r01h && |fwd_cc04h;
    dl_q_cc05h  <= !rst_r01h && |dl_cc04h;
    acq_q_cc05h <= !rst_r01h && acr_cc04h;
  end

  // ---- The state ----------------------------------------------------------
  (* fsm_encoding = "none" *) logic [2:0] st_q_cc05h [NP];
  logic [NP-1:0]  old_q_cc05h [NP];     // old[i][j]: j finished before i
  (* keep *) logic lv_q_cc05h, lvi_q_cc05h;   // the look's cycle
  logic           lr_q_cc05h;           // its answer's
  // The last look's and offer's buffers: each drives an output and the
  // pointers, one copy for each (NGD-7).
  (* keep *) logic [WP-1:0] lid_q_cc05h, lidi_q_cc05h, qid_q_cc05h, qidi_q_cc05h;
  logic [NP-1:0]  jf_q_cc05h;           // the buffers that finished last cycle
  logic           av_q_cc05h;
  logic [WCR-1:0] cr_q_cc05h;
  logic           pr_q_cc05h;
  logic [WP-1:0] rid_q_cc05h [NP];
  logic [WL-1:0] ln_q_cc05h  [NP];
  logic          inv_q_cc05h [NP];

  logic [NP-1:0] fr_cc05h, lk_cc05h, kg_cc05h, wt_cc05h, qu_cc05h, ib_cc05h, dn_cc05h, ak_cc05h;
  always_comb begin
    for (int i = 0; i < NP; i++) begin
      fr_cc05h[i] = st_q_cc05h[i] == S_FREE;
      lk_cc05h[i] = st_q_cc05h[i] == S_LOOK;
      kg_cc05h[i] = st_q_cc05h[i] == S_LKG;
      wt_cc05h[i] = st_q_cc05h[i] == S_WAIT;
      qu_cc05h[i] = st_q_cc05h[i] == S_QUE;
      ib_cc05h[i] = st_q_cc05h[i] == S_INB;
      dn_cc05h[i] = st_q_cc05h[i] == S_DONE;
      ak_cc05h[i] = st_q_cc05h[i] == S_ACK;
    end
  end

  // The buffer a landing probe takes: the lowest free (its credit came back
  // a cycle or more after the buffer freed, so one is free when it lands).
  logic [NP-1:0] cap_cc05h;
  always_comb begin
    cap_cc05h = '0;
    for (int i = NP - 1; i >= 0; i--)
      if (fr_cc05h[i] && pv_q_cc04h) cap_cc05h = NP'(1) << i;
  end

  // Round robin over the buffers from a pointer, the one after the last
  // picked: no buffer waits behind another twice (a lowest-first pick
  // starves the highest buffer while the others recycle).
  function automatic logic [NP-1:0] rr(input logic [NP-1:0] x, input logic [WP-1:0] p);
    logic [NP-1:0] r;
    logic [WP-1:0] ix;
    logic          seen;
    r    = '0;
    seen = 1'b0;
    for (int k = 0; k < NP; k++) begin
      ix = p + WP'(k);                  // NP is a power of two: wraps
      if (x[ix] && !seen) begin
        r[ix] = 1'b1;
        seen  = 1'b1;
      end
    end
    rr = r;
  endfunction
  // The pointers: the buffer after the last look's and the last offer's.
  logic [WP-1:0] lpt_cc05h, qpt_cc05h;
  assign lpt_cc05h = lidi_q_cc05h + WP'(1);
  assign qpt_cc05h = qidi_q_cc05h + WP'(1);

  // The look's pick, while no look is at its first cycle (a new look may
  // start in the cycle the last one's answer lands).
  logic [NP-1:0] lp_cc05h;
  assign lp_cc05h = lvi_q_cc05h ? '0 : rr(lk_cc05h, lpt_cc05h);
  // Whether it picks, from the states alone: the round robin picks one
  // whenever any is LOOK, so the pick's rotation stays off the enables
  // (CG-2's 8 NGD: st_en's and lpa_en's cones).
  logic lpk_cc05h;
  assign lpk_cc05h = !lvi_q_cc05h && |lk_cc05h;

  // The offer's pick, while no offer is out.
  logic [NP-1:0] qp_cc05h;
  assign qp_cc05h = |qoi_q_cc05h ? '0 : rr(qu_cc05h, qpt_cc05h);
  logic qpk_cc05h;   // (as lpk: any QUE picks one)
  assign qpk_cc05h = !(|qoi_q_cc05h) && |qu_cc05h;
  // The offer's bank: PA[9:7] of the picked buffer's line.
  logic [WNB-1:0] qbk_cc05h;
  always_comb begin
    qbk_cc05h = '0;
    for (int i = 0; i < NP; i++)
      if (qp_cc05h[i]) qbk_cc05h = qbk_cc05h | ln_q_cc05h[i][WNB-1:0];
  end

  // The ack's pick: the DONE with no older DONE (CCV_CTL_PRB_FIXED: the
  // lowest DONE), while a credit is left; not in the cycle after it
  // finished, while its row of the age matrix is written.
  logic [NP-1:0] ap_cc05h;
  always_comb begin
    ap_cc05h = '0;
    for (int i = 0; i < NP; i++)
`ifdef CCV_CTL_PRB_FIXED
      ap_cc05h[i] = dn_cc05h[i] && !jf_q_cc05h[i] && !(|(dn_cc05h & ((NP'(1) << i) - NP'(1))));
`else
      ap_cc05h[i] = dn_cc05h[i] && !jf_q_cc05h[i] && !(|(dn_cc05h & old_q_cc05h[i]));
`endif
    ap_cc05h = cr_q_cc05h != '0 ? ap_cc05h : '0;
  end
  logic apk_cc05h;
  assign apk_cc05h = |ap_cc05h;
  // For the enable alone, a superset of apk off the age matrix's compare:
  // a DONE not finishing now while a credit is left (the oldest such is
  // picked, but under CCV_CTL_PRB_FIXED a lower finishing one may block it).
  logic ape_cc05h;
  assign ape_cc05h = cr_q_cc05h != '0 && |(dn_cc05h & ~jf_q_cc05h);

  // The look's answer, at L + 1: the banks' answers ORed (only the line's
  // bank's is not zero).
  logic lmm_cc04h, lmev_cc04h, lmwt_cc04h;
  assign lmm_cc04h = |mm_cc04h;
  assign lmev_cc04h = |mev_cc04h;
  assign lmwt_cc04h = |mwt_cc04h;
  // The bank's done: the buffer it names.
  logic [NP-1:0] qd_cc05h;
  always_comb begin
    qd_cc05h = '0;
    for (int b = 0; b < NBK; b++)
      if (qdv_cc04h[b] && dl_q_cc05h) qd_cc05h = qd_cc05h | (NP'(1) << qdid_cc04h[b*WP +: WP]);
  end

  // Each buffer's next state, every arm a constant (no hold of the state
  // itself, so the state's flops share the one enable below), and the
  // buffers entering DONE now: a look's answer (a writeback, or an entry
  // that is neither a writeback nor waited for) or a bank's done.
  logic ldn_cc05h;
  assign ldn_cc05h = lr_q_cc05h && (lmev_cc04h || (lmm_cc04h && !lmwt_cc04h));
  logic [2:0]    stn_cc05h [NP];
  logic [NP-1:0] fin_cc05h;
  always_comb begin
    for (int i = 0; i < NP; i++) begin
      unique case (st_q_cc05h[i])
        S_FREE: stn_cc05h[i] = cap_cc05h[i] ? S_LOOK : S_FREE;
        S_LOOK: stn_cc05h[i] = lp_cc05h[i] ? S_LKG : S_LOOK;
        S_LKG:  stn_cc05h[i] = !lr_q_cc05h ? S_LKG :
                               lmev_cc04h ? S_DONE :
                               lmwt_cc04h ? (fw_q_cc05h && !NOFW ? S_LOOK : S_WAIT) :
                               lmm_cc04h  ? S_DONE : S_QUE;
        S_WAIT: stn_cc05h[i] = fw_q_cc05h ? S_LOOK : S_WAIT;
        S_QUE:  stn_cc05h[i] = qp_cc05h[i] ? S_INB : S_QUE;
        S_INB:  stn_cc05h[i] = qd_cc05h[i] ? S_DONE : S_INB;
        S_DONE: stn_cc05h[i] = ap_cc05h[i] ? S_ACK : S_DONE;
        default: stn_cc05h[i] = S_FREE;   // S_ACK
      endcase
      fin_cc05h[i] = (kg_cc05h[i] && ldn_cc05h) || qd_cc05h[i];
    end
  end

  // The one enable: every event that changes the state, from flops.
  logic st_en_cc05h;
  assign st_en_cc05h = rst_r01h || pv_q_cc04h || lpk_cc05h || lvi_q_cc05h || lr_q_cc05h ||
                       qpk_cc05h || tk_q_cc05h || dl_q_cc05h || (fw_q_cc05h && |wt_cc05h) ||
                       ape_cc05h || av_q_cc05h || acq_q_cc05h || |jf_q_cc05h;
  // The age matrix's next value, holds as AND and OR terms: a row is
  // written the cycle after its buffer finished (older: the DONE ones that
  // finished before, and those that finished with it from a lower buffer),
  // and a column clears as its buffer's ack leaves. A cycle on, so the
  // inputs that finish a probe reach only its state and jf.
  logic [NP-1:0] oldn_cc05h [NP];
  always_comb begin
    for (int i = 0; i < NP; i++)
      for (int j = 0; j < NP; j++)
        oldn_cc05h[i][j] = j != i &&
                           ((jf_q_cc05h[i] && ((dn_cc05h[j] && !jf_q_cc05h[j]) || (jf_q_cc05h[j] && j < i))) ||
                            (!jf_q_cc05h[i] && old_q_cc05h[i][j] && !ak_cc05h[j]));
  end
  // The offer's bank: set at its pick, cleared at its take.
  logic [NBK-1:0] qon_cc05h;
  assign qon_cc05h = (qoi_q_cc05h & {NBK{!tk_q_cc05h}}) | ({NBK{qpk_cc05h}} & (NBK'(1) << qbk_cc05h));
  always_ff @(posedge dcu_core_clk) begin
    if (st_en_cc05h) begin
      for (int i = 0; i < NP; i++) begin
        st_q_cc05h[i]  <= rst_r01h ? S_FREE : stn_cc05h[i];
        old_q_cc05h[i] <= rst_r01h ? '0 : oldn_cc05h[i];
      end
      jf_q_cc05h  <= rst_r01h ? '0 : fin_cc05h;
      lv_q_cc05h  <= !rst_r01h && lpk_cc05h;
      lvi_q_cc05h <= !rst_r01h && lpk_cc05h;
      lr_q_cc05h  <= !rst_r01h && lvi_q_cc05h;
      av_q_cc05h  <= !rst_r01h && apk_cc05h;
      cr_q_cc05h  <= rst_r01h ? WCR'(NCR) : cr_q_cc05h - WCR'(apk_cc05h) + WCR'(acq_q_cc05h);
      qo_q_cc05h  <= rst_r01h ? '0 : qon_cc05h;
      qoi_q_cc05h <= rst_r01h ? '0 : qon_cc05h;
      // A buffer leaves FREE only at its capture and returns only from ACK,
      // so busy next is read from the state and the capture alone, never
      // through the answer and done decode.
      pr_q_cc05h  <= !rst_r01h && |(cap_cc05h | (~fr_cc05h & ~ak_cc05h));
    end
  end

  // ---- Each buffer: the probe, behind its own capture --------------------
  for (genvar i = 0; i < NP; i++) begin : g_buf
    logic cap_en_cc05h;
    assign cap_en_cc05h = cap_cc05h[i];
    always_ff @(posedge dcu_core_clk) begin
      if (cap_en_cc05h) begin
        rid_q_cc05h[i] <= prid_cc04h;
        ln_q_cc05h[i]  <= pl_cc04h;
        inv_q_cc05h[i] <= pinv_cc04h;
      end
    end
  end

  // ---- The look's line and buffer, behind its pick -----------------------
  logic [WL-1:0] lpa_q_cc05h;
  logic          lpa_en_cc05h;
  assign lpa_en_cc05h = lpk_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (lpa_en_cc05h) begin
      for (int i = 0; i < NP; i++)
        if (lp_cc05h[i]) begin
          lpa_q_cc05h  <= ln_q_cc05h[i];
          lid_q_cc05h  <= WP'(i);
          lidi_q_cc05h <= WP'(i);
        end
    end
  end

  // ---- The offer's buffer, line and kind, behind its pick ----------------
  logic [WL-1:0] qpa_q_cc05h;
  logic          qinv_q_cc05h;
  logic          qpa_en_cc05h;
  assign qpa_en_cc05h = qpk_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (qpa_en_cc05h) begin
      for (int i = 0; i < NP; i++)
        if (qp_cc05h[i]) begin
          qid_q_cc05h  <= WP'(i);
          qidi_q_cc05h <= WP'(i);
          qpa_q_cc05h  <= ln_q_cc05h[i];
          qinv_q_cc05h <= inv_q_cc05h[i];
        end
    end
  end

  // ---- The ack's payload, behind its valid -------------------------------
  // The ACK buffer (one hot while av is high): its req_id, and the dcu_wb
  // buffer marked as its own, if any.
  logic [WP-1:0] aid_cc05h, arn_cc05h;
  always_comb begin
    aid_cc05h = '0;
    arn_cc05h = '0;
    for (int i = 0; i < NP; i++)
      if (ak_cc05h[i]) begin
        aid_cc05h = aid_cc05h | WP'(i);
        arn_cc05h = arn_cc05h | rid_q_cc05h[i];
      end
  end
  logic [NWB-1:0] aw_cc05h;
  always_comb begin
    for (int k = 0; k < NWB; k++)
      aw_cc05h[k] = wpo_cc05h[k] && wpi_cc05h[k*WP +: WP] == aid_cc05h;
  end
  logic [WD-1:0] ad_cc05h;
  always_comb begin
    ad_cc05h = '0;
    for (int k = 0; k < NWB; k++)
      ad_cc05h = ad_cc05h | (wd_cc05h[k*WD +: WD] & {WD{aw_cc05h[k]}});
  end
`ifdef CCV_CTL_PRB_NODIRTY
  logic aak_cc05h;                // the control: the line's data dropped
  assign aak_cc05h = 1'b0;
`else
  logic aak_cc05h;
  assign aak_cc05h = |aw_cc05h;
`endif
  logic [WP-1:0] arid_q_cc06h, apb_q_cc06h;
  logic          aack_q_cc06h;
  logic [WD-1:0] adata_q_cc06h;
  logic          pl_en_cc05h;
  assign pl_en_cc05h = av_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (pl_en_cc05h) begin
      arid_q_cc06h  <= arn_cc05h;
      apb_q_cc06h   <= aid_cc05h;
      aack_q_cc06h  <= aak_cc05h;
      adata_q_cc06h <= aak_cc05h ? ad_cc05h : '0;
    end
  end
  // The payload's launch: the probe's credit back (written every cycle).
  logic pcr_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    pcr_q_cc06h <= !rst_r01h && av_q_cc05h;
  end

  assign pcr_cc06h   = pcr_q_cc06h;
  assign lv_cc05h    = lv_q_cc05h;
  assign lpa_cc05h   = lpa_q_cc05h;
  assign lid_cc05h   = lid_q_cc05h;
  assign qo_cc05h    = qo_q_cc05h;
  assign qid_cc05h   = qid_q_cc05h;
  assign qpa_cc05h   = qpa_q_cc05h;
  assign qinv_cc05h  = qinv_q_cc05h;
  assign av_cc05h    = av_q_cc05h;
  assign arid_cc06h  = arid_q_cc06h;
  assign aack_cc06h  = aack_q_cc06h;
  assign adata_cc06h = adata_q_cc06h;
  assign apb_cc06h   = apb_q_cc06h;
  assign pr_cc05h    = pr_q_cc05h;

  // ---- Assertions ---------------------------------------------------------
  // A probe lands into a free buffer, under a req_id no buffer holds.
  logic rid_dup_cc05h;
  always_comb begin
    rid_dup_cc05h = 1'b0;
    for (int i = 0; i < NP; i++)
      if (!fr_cc05h[i] && rid_q_cc05h[i] == prid_cc04h) rid_dup_cc05h = 1'b1;
  end
  `CCV_ASSERT(prb_land_free, !pv_q_cc04h || |fr_cc05h)
  `CCV_ASSERT(prb_rid_unique, !pv_q_cc04h || !rid_dup_cc05h)
  // One look at a time; an answer only to a look.
  `CCV_ASSERT(prb_one_look, $countones(kg_cc05h) <= 1)
  `CCV_ASSERT(prb_lpk_pick, lpk_cc05h == |lp_cc05h)
  `CCV_ASSERT(prb_qpk_pick, qpk_cc05h == |qp_cc05h)
  `CCV_ASSERT(prb_ape_cover, !apk_cc05h || ape_cc05h)
  `CCV_ASSERT(prb_answer_looked, lr_q_cc05h || !(|mm_cc04h || |mev_cc04h || |mwt_cc04h))
  // A bank takes only the offer, and names only a probe in a bank.
  `CCV_ASSERT(prb_take_offered, (qtk_cc04h & ~qoi_q_cc05h) == '0)
  `CCV_ASSERT(prb_done_in_bank, (qd_cc05h & ~ib_cc05h) == '0)
  // The ack's credits: never more than the channel's, never spent unheld.
  `CCV_ASSERT(prb_ack_credit, cr_q_cc05h <= WCR'(NCR))
  // At most one ACK, and only under the ack's valid.
  `CCV_ASSERT(prb_one_ack, $countones(ak_cc05h) == (av_q_cc05h ? 1 : 0))
  // At most one dcu_wb buffer is a probe's.
  `CCV_ASSERT(prb_one_wb, $countones(aw_cc05h) <= 1)
endmodule
`undef CCV_CLK
`undef CCV_RST
