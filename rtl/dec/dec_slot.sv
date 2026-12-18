//===-- dec_slot.sv - one tier-1 slot of DEC: receive, decode, queue -------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-66):
//       items 1, 3, 4, 5, 8 and 9 for this module; D10 (5) the kill; D11
//       (7) the credit is the queue entry.
// Model: sim/dec/dec_core.cpp, receive(), decode(), clearKilled(), emit()'s
//       free and cycle()'s kill and ack; sim/dec/dec_block.cpp decode().
//
// D13 ITEM 11, STEP 1. The receivers, both decoders and the queue write.
// The selection copy (sel_fn, step 2) is not here yet: pop_i stands for
// it, a count of the entries E frees, which this module flops (pop_cd01h)
// as it will flop sel_fn's own result, and acts on a cycle later (D13 (6)).
// The crack cursor and the head counts come with sel_fn.
//
// What it holds, for ccv_fet_dec_instr's channel slots 2s and 2s+1:
//   - each slot's lead capture (lv, the valid a cycle before its payload)
//     and its receiver flop (rp, rv), the instruction landed at t;
//   - two decoders (X, t+1): ccv_op_dec and ccv_op_slots on rp's word, and
//     dec_fn.svh's dec_x to the entry;
//   - the queue: 2d entries written once at X's end, freed by the read
//     pointer, never moved (D13 (4)); the entry's channel slot (qch) and
//     the queue's warp (qw) beside it;
//   - the kill: kill_valid's capture (kl), the mask a cycle later (km), the
//     clear a cycle after that (kc, t+2 from kill_valid), the held mask
//     (hm) and this module's copy of the ack-time counter (ka);
//   - each channel slot's credit return (ccv_common_cr_dst).
//
// TIMING (dec_core.h). An arrival's valid is on the wire at t-1 and its
// payload at t (CCV_LAT_HOP's landing); it is taken at t's edge into rp. A
// warp in the held mask at t (hm, or km in the clear's own cycle) is
// dropped instead, its credit returned as it lands. At t+1 X decodes rp
// and writes the entry at t+1's edge, unless the clear takes it then; the
// selection made at t+1 counts it (D10 (1), D13 (4)). E frees entries at
// t+2 from pop_cd01h and returns their credits. The clear at kv+2 empties
// the queue if its warp is killed and drops rp's killed instructions,
// returning every credit at once; the held mask then drops the warp's
// arrivals through the ack, kv+3+lat(fet_dec), the cycle ka reaches 1.
//
// A tier-1 slot holds one warp's instructions (D10, the model's assertion),
// so the clear takes the whole queue or none of it.
//
// Clock gating (D13 (8)): each queue entry is a gate, enabled by X's write
// to it (rv x write pointer x not cleared); each receiver flop by its lead;
// the kill mask by kl; the held mask by the clear or the ack. The leads,
// rv, the pointers, the count, the pop flop, kc and ka are ungated
// control within the 2%.
//
// Reset: rst_n is flopped twice (RST-1). Not reset: the receiver payloads,
// the entries, qch, qw and the kill mask, read only under their valids.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "dec_types.svh"
`define CCV_CLK dec_core_clk
`define CCV_RST rst_r02h
module dec_slot
  import ccv_ops_pkg::*;
#(
  parameter int D = ccv_params_pkg::CCV_CREDIT_DEPTH,       // each channel slot's credit depth
  localparam int NQ = 2 * D,                                // entries (D11 (7))
  localparam int QW = $clog2(NQ),                           // pointer bits
  localparam int NH = ccv_prov_pkg::CCV_DECODE_WIDTH,     // heads to dec_emit
  localparam int NW = 32,                                   // kill_warp_mask's warps
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,
  localparam int LAT = ccv_params_pkg::CCV_LAT_HOP,         // lat(ccv_fet_dec_instr)
  localparam int WF = $bits(ccv_fet_dec_instr_t),
  localparam int WE = $bits(dec_entry_t)
) (
  input  logic                     dec_core_clk,
  input  logic                     rst_n,
  // The kill by wire: kill_valid, then the mask a cycle after.
  input  logic                     kill_valid,
  input  logic [NW-1:0]            kill_warp_mask,
  // ccv_fet_dec_instr slots 2s and 2s+1: the valid at t-1, the payload at t.
  input  logic [1:0]               fv,
  input  ccv_fet_dec_instr_t       fp0,
  input  ccv_fet_dec_instr_t       fp1,
  // STEP 1's stand-in for this module's selection copy: entries E frees.
  input  logic [2:0]               pop_i,
  // Each channel slot's credit return.
  output logic [1:0]               fcr,
  // To dec_emit: the six oldest entries (each a dec_entry_t) in order,
  // and how many are held.
  output logic [NH*WE-1:0]         head_cd01h,   // head i at [i*WE +: WE]
  output logic [QW:0]              hcnt_cd01h,
  // To dec_ctl: the queue holds an instruction.
  output logic                     ne_cd01h
);

  `include "dec_fn.svh"

  // A count of seven bits: three levels of full adders.
  function automatic logic [2:0] dec_pop7(input logic [6:0] t);
    logic s1, c1, s2, c2, s3, c3;
    s1 = t[0] ^ t[1] ^ t[2];  c1 = (t[0] & t[1]) | (t[2] & (t[0] ^ t[1]));
    s2 = t[3] ^ t[4] ^ t[5];  c2 = (t[3] & t[4]) | (t[5] & (t[3] ^ t[4]));
    s3 = s1 ^ s2 ^ t[6];      c3 = (s1 & s2) | (t[6] & (s1 ^ s2));
    return {(c1 & c2) | (c3 & (c1 ^ c2)), c1 ^ c2 ^ c3, s3};
  endfunction

  // ---- Reset (RST-1: two stages) ----------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rstd_cr02h_n;
  always_ff @(posedge dec_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstd_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstd_cr02h_n;

  // ---- The landing payloads (CCV-L26: an array of a struct type is one
  // vector here, each element a part-select read through a struct-typed net)
  logic [2*WF-1:0] fpl_cd00h;      // the landing payloads, slot j at [j*WF +: WF]
  assign fpl_cd00h = {fp1, fp0};
  logic [2*WW-1:0] fwl_cd00h;      // their warps
  assign fwl_cd00h = {fp1.warp_id, fp0.warp_id};

  // ---- Leads: each slot's valid and kill_valid (ungated) -----------------
  logic [1:0] lv_cd00h;
  logic kl_cd00h;
  logic kc_cd00h;      // the clear: kill_valid two cycles ago
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) begin
      lv_cd00h <= '0;
      kl_cd00h <= 1'b0;
      kc_cd00h <= 1'b0;
    end else begin
      lv_cd00h <= fv;
      kl_cd00h <= kill_valid;
      kc_cd00h <= kl_cd00h;
    end
  end

  // ---- The kill mask (kl's cycle + 1), the held mask and the ack copy ---
  logic [NW-1:0] km_cd00h;
  // kq: the kill names the queue's warp, taken with the mask: qw's D now is
  // the queue's warp at the clear, a cycle on (the clear reads a flop).
  logic kq_cd01h;
  // kr: the kill names each slot's landing warp, taken with the mask: the
  // receiver holds that instruction at the clear, if it landed.
  logic [1:0] kr_cd00h;
  logic [WW-1:0] qwd_cd01h;
  logic km_en_cd00h;
  assign km_en_cd00h = kl_cd00h;
  always_ff @(posedge dec_core_clk) begin
    if (km_en_cd00h) begin
      km_cd00h <= kill_warp_mask;
      kq_cd01h <= kill_warp_mask[qwd_cd01h];
      kr_cd00h <= {kill_warp_mask[fwl_cd00h[WW +: WW]], kill_warp_mask[fwl_cd00h[0 +: WW]]};
    end
  end
  // ka: the cycles to the ack, loaded at the clear with 1 + lat and
  // counted down; the held mask goes at the end of the cycle ka is 1.
  localparam int KAW = $clog2(LAT + 2);
  logic [KAW-1:0] ka_cd00h;
  logic ka_en_cd00h;
  assign ka_en_cd00h = rst_r02h | kc_cd00h | (ka_cd00h != '0);
  always_ff @(posedge dec_core_clk) begin
    if (ka_en_cd00h)
      ka_cd00h <= rst_r02h ? '0 : kc_cd00h ? KAW'(LAT + 1) : ka_cd00h - KAW'(1);
  end
  logic ack_cd00h;
  assign ack_cd00h = !kc_cd00h && ka_cd00h == KAW'(1);
  logic [NW-1:0] hm_cd00h;
  logic hm_en_cd00h;
  assign hm_en_cd00h = kc_cd00h | ack_cd00h | rst_r02h;
  always_ff @(posedge dec_core_clk) begin
    if (hm_en_cd00h) hm_cd00h <= (kc_cd00h && !rst_r02h) ? km_cd00h : '0;
  end
  // The held mask an arrival meets: the new mask in the clear's own cycle.
  logic [NW-1:0] hme_cd00h;
  assign hme_cd00h = kc_cd00h ? km_cd00h : hm_cd00h;

  // ---- Receivers (R: landing at t) ---------------------------------------
  logic [2*WF-1:0] rp_cd00h;
  logic [1:0] rv_cd00h;
  logic [1:0] drop_cd00h;          // a held warp's arrival: dropped as it lands
  for (genvar j = 0; j < 2; j++) begin : g_rx
    logic rp_en_cd00h;
    assign rp_en_cd00h = lv_cd00h[j];
    logic [WF-1:0] r_cd00h;
    always_ff @(posedge dec_core_clk) begin
      if (rp_en_cd00h) r_cd00h <= fpl_cd00h[j*WF +: WF];
    end
    assign rp_cd00h[j*WF +: WF] = r_cd00h;
    assign drop_cd00h[j] = lv_cd00h[j] && hme_cd00h[fwl_cd00h[j*WW +: WW]];
  end
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) rv_cd00h <= '0;
    else          rv_cd00h <= lv_cd00h & ~drop_cd00h;
  end

  // ---- X (t+1): decode, the clear, the queue write -----------------------
  logic [2*WE-1:0] xe_cd00h;       // X's entries, slot j at [j*WE +: WE]
  logic [2*WW-1:0] rw_cd00h;       // the receivers' warps
  logic [1:0] xk_cd00h;            // rp's instruction is the clear's
  logic [1:0] xw_cd00h;            // written to the queue
  for (genvar j = 0; j < 2; j++) begin : g_x
    ccv_fet_dec_instr_t f_cd00h;
    ccv_op_dec_t d_cd00h;
    ccv_op_slots_t sl_cd00h;
    assign f_cd00h  = rp_cd00h[j*WF +: WF];
    assign d_cd00h  = ccv_op_dec(f_cd00h.instr);
    assign sl_cd00h = ccv_op_slots(f_cd00h.instr);
    assign xe_cd00h[j*WE +: WE] = dec_x(d_cd00h, sl_cd00h, f_cd00h, dec_standin_opfacts(d_cd00h.opcode));
    assign rw_cd00h[j*WW +: WW] = f_cd00h.warp_id;
    assign xk_cd00h[j] = kc_cd00h && kr_cd00h[j];
    assign xw_cd00h[j] = rv_cd00h[j] && !xk_cd00h[j];
    // FET sends an instruction's own bytes, zero past its length (the
    // host's fetch and fetchWrong): the decoders read the word unmasked.
    logic [W_INSN-1:0] past_cd00h;
    always_comb begin
      past_cd00h = '0;
      for (int b = 0; b < W_INSN / 8; b++)
        past_cd00h[8 * b +: 8] = {8{3'(b / 2) > {1'b0, f_cd00h.length}}};
    end
    `CCV_ASSERT(dec_slot_instr_len, !rv_cd00h[j] || f_cd00h.fetch_fault ||
                (f_cd00h.instr & past_cd00h) == '0)
  end

  logic [QW-1:0] wp_cd01h;             // the write pointer
  (* keep *) logic [NQ-1:0] rdi_cd01h; // the read pointer, one-hot: this module's copy
  (* keep *) logic [NQ-1:0] rdo_cd01h; // and the heads' (NGD-7)
  (* keep *) logic [QW:0] cnt_cd01h;   // entries held (hc_cd01h, its copy for the ports)
  logic [WW-1:0] qw_cd01h;             // the queue's warp
  logic [NH-1:0] popt_cd01h;          // pop_cd01h's thermometer: head i is freed
  logic [2:0] pop_cd01h;               // STEP 1: sel_fn's stand-in, its flop
  logic clr_cd01h;                     // the clear takes the queue
  assign clr_cd01h = kc_cd00h && cnt_cd01h != '0 && kq_cd01h;

  // Where each write goes: slot 2s first (the stream's program order),
  // from a decode of the write pointer. An entry is written on the
  // receiver's valid alone, kill or not: both receivers hold the slot's one
  // warp, so the clear takes both or neither, and a cleared write lands
  // past the write pointer, which does not move for it (CG-2: the enable
  // stays clear of the kill mask's warp select).
  logic [NQ-1:0] wpe_cd01h;          // wp == k
  for (genvar k = 0; k < NQ; k++) begin : g_wpe
    assign wpe_cd01h[k] = wp_cd01h == QW'(k);
  end

  logic [NQ*WE-1:0] q_cd01h;           // entry k at [k*WE +: WE]
  logic [NQ-1:0] qch_cd01h;            // the entry's channel slot (0: 2s)
  logic [NQ-1:0] qchw_cd01h;           // the entry is written this cycle
  logic [NQ-1:0] qchd_cd01h;           // and its channel slot then
  for (genvar k = 0; k < NQ; k++) begin : g_q
    logic w0_cd01h, w1_cd01h, q_en_cd01h;
    assign w0_cd01h = rv_cd00h[0] && wpe_cd01h[k];
    assign w1_cd01h = rv_cd00h[1] && (rv_cd00h[0] ? wpe_cd01h[(k + NQ - 1) % NQ] : wpe_cd01h[k]);
    assign q_en_cd01h = w0_cd01h | w1_cd01h;
    logic [WE-1:0] e_cd01h;
    logic ch_cd01h;
    always_ff @(posedge dec_core_clk) begin
      if (q_en_cd01h) begin
        e_cd01h  <= w0_cd01h ? xe_cd00h[0 +: WE] : xe_cd00h[WE +: WE];
        ch_cd01h <= !w0_cd01h;
      end
    end
    assign q_cd01h[k*WE +: WE] = e_cd01h;
    assign qch_cd01h[k] = ch_cd01h;
    assign qchw_cd01h[k] = q_en_cd01h;
    assign qchd_cd01h[k] = !w0_cd01h;
  end

  // ---- Pointers, count and the free (E, t+2) -----------------------------
  // The read pointer is one-hot, two copies, each (* keep *): rdo for the
  // heads' muxes to the ports, rdi for this module's own reads (NGD-7). E
  // frees pop_cd01h entries from the head, or the clear frees them all
  // and the head moves to the write pointer. Each copy is a clock gate:
  // it moves only on a pop or a clear (kc covers the clear).
  logic [1:0] nw_cd00h;
  assign nw_cd00h = 2'(xw_cd00h[0]) + 2'(xw_cd00h[1]);
  logic [QW:0] npop_cd01h;           // freed this cycle: E's pops, or the clear's all
  assign npop_cd01h = clr_cd01h ? cnt_cd01h : (QW + 1)'(pop_cd01h);
  logic [NQ-1:0] rdn_cd01h;          // the read pointer after this cycle
  always_comb begin
    rdn_cd01h = rdi_cd01h;
    for (int p = 1; p < NH + 1; p++)
      if (pop_cd01h == 3'(p))
        for (int k = 0; k < NQ; k++) rdn_cd01h[k] = rdi_cd01h[(k + NQ - p) % NQ];
    if (clr_cd01h) rdn_cd01h = wpe_cd01h;
  end
  logic rd_en_cd01h;
  assign rd_en_cd01h = rst_r02h | kc_cd00h | (pop_cd01h != '0);
  always_ff @(posedge dec_core_clk) begin
    if (rd_en_cd01h) begin
      rdi_cd01h <= rst_r02h ? NQ'(1) : rdn_cd01h;
      rdo_cd01h <= rst_r02h ? NQ'(1) : rdn_cd01h;
    end
  end
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) begin
      wp_cd01h  <= '0;
      cnt_cd01h <= '0;
      pop_cd01h <= '0;
      popt_cd01h <= '0;
    end else begin
      wp_cd01h  <= wp_cd01h + QW'(nw_cd00h);
      cnt_cd01h <= cnt_cd01h + (QW + 1)'(nw_cd00h) - npop_cd01h;
      pop_cd01h <= pop_i;
      for (int i = 0; i < NH; i++) popt_cd01h[i] <= 3'(i) < pop_i;
    end
  end
  // The queue's warp: an arrival's, taken as it is written (a cleared
  // arrival's too: the slot's one warp either way).
  logic qw_en_cd00h;
  assign qw_en_cd00h = rv_cd00h[0] | rv_cd00h[1];
  assign qwd_cd01h = !qw_en_cd00h ? qw_cd01h : rv_cd00h[0] ? rw_cd00h[0 +: WW] : rw_cd00h[WW +: WW];
  always_ff @(posedge dec_core_clk) begin
    if (qw_en_cd00h) qw_cd01h <= qwd_cd01h;
  end

  // ---- Credits (D11 (7)): each channel slot's frees and drops -----------
  // E's frees are the first pop_cd01h of the six heads. The heads'
  // channel slots are flops, hq (NGD-1: cr_dst's rel_n by 15.5), from the
  // read pointer after this cycle over the channel slots after its writes;
  // pop's thermometer, popt, is a flop beside pop.
  // The clear frees every entry: each channel slot's count of them, occ,
  // is a flop. A cleared receiver's instruction is released beside either.
  logic [NQ-1:0] qchn_cd01h;         // the entries' channel slots after this cycle
  for (genvar k = 0; k < NQ; k++) begin : g_qchn
    assign qchn_cd01h[k] = qchw_cd01h[k] ? qchd_cd01h[k] : qch_cd01h[k];
  end
  logic [NH-1:0] hqn_cd01h;          // next cycle's head i's channel slot
  for (genvar i = 0; i < NH; i++) begin : g_hqn
    always_comb begin
      hqn_cd01h[i] = 1'b0;
      for (int k = 0; k < NQ; k++)
        hqn_cd01h[i] = hqn_cd01h[i] | (rdn_cd01h[k] & qchn_cd01h[(k + i) % NQ]);
    end
  end
  logic hq_en_cd01h;                 // the heads move, or a write lands among them
  assign hq_en_cd01h = rd_en_cd01h | (qw_en_cd00h && cnt_cd01h < (QW + 1)'(NH));
  logic [NH-1:0] hq_cd01h;           // head i's channel slot
  always_ff @(posedge dec_core_clk) begin
    if (hq_en_cd01h) hq_cd01h <= hqn_cd01h;
  end
  localparam int OW = $clog2(D + 1);
  for (genvar j = 0; j < 2; j++) begin : g_cr
    /* verilator lint_off UNUSEDSIGNAL */
    logic crn_cd01h;
    /* verilator lint_on UNUSEDSIGNAL */
    logic [OW-1:0] occ_cd01h;        // entries of channel slot j held
    // E's frees of channel slot j, and with them the cleared receiver's
    // instruction, a balanced sum of seven bits; the clear's count, occ
    // or occ plus one, beside it.
    logic [NH-1:0] pt_cd01h;         // head i is freed, and of slot j
    assign pt_cd01h = popt_cd01h & ((j == 1) ? hq_cd01h : ~hq_cd01h);
    logic xr_cd00h;                  // the clear takes this slot's receiver
    assign xr_cd00h = rv_cd00h[j] && xk_cd00h[j];
    logic [2:0] pf_cd01h, px_cd01h;  // E's frees; and the cleared receiver's
    assign pf_cd01h = dec_pop7({1'b0, pt_cd01h});
    assign px_cd01h = dec_pop7({xr_cd00h, pt_cd01h});
    logic [OW-1:0] rel_cd01h;        // released this cycle
    assign rel_cd01h = clr_cd01h ? occ_cd01h + OW'(xr_cd00h) : OW'(px_cd01h);
    always_ff @(posedge dec_core_clk) begin
      occ_cd01h <= rst_r02h  ? '0 :
                   clr_cd01h ? OW'(xw_cd00h[j]) :
                               occ_cd01h + OW'(xw_cd00h[j]) - OW'(pf_cd01h);
    end
    ccv_common_cr_dst #(
      .FLOPPED(1'b0), .PULSE(1'b0), .DEPTH(D), .WIDTH(1), .REL_MAX(D), .RET_MAX(1)
    ) u_cr (
      .clk(dec_core_clk), .rst_n(!rst_r02h),
      .valid_in(1'b0),
      .land_rel(drop_cd00h[j]),
      .land_hold(lv_cd00h[j] && !drop_cd00h[j]),
      .rel_n(rel_cd01h),
      .credit_o(fcr[j]),
      .credit_n(crn_cd01h)
    );
  end

  // ---- To dec_emit and dec_ctl ------------------------------------------
  // Head i is entry rdo + i, an AND-OR of the eight on rdo's one-hot.
  for (genvar i = 0; i < NH; i++) begin : g_head
    always_comb begin
      head_cd01h[i*WE +: WE] = '0;
      for (int k = 0; k < NQ; k++)
        head_cd01h[i*WE +: WE] = head_cd01h[i*WE +: WE] |
                                 ({WE{rdo_cd01h[k]}} & q_cd01h[((k + i) % NQ)*WE +: WE]);
    end
  end
  (* keep *) logic [QW:0] hc_cd01h;  // cnt's copy for the ports
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) hc_cd01h <= '0;
    else          hc_cd01h <= cnt_cd01h + (QW + 1)'(nw_cd00h) - npop_cd01h;
  end
  assign hcnt_cd01h = hc_cd01h;
  assign ne_cd01h = hc_cd01h != '0;

  // ---- Assertions ---------------------------------------------------------
  `CCV_ASSERT(dec_slot_pop_held, clr_cd01h || (QW + 1)'(pop_cd01h) <= cnt_cd01h)
  `CCV_ASSERT(dec_slot_depth, cnt_cd01h + (QW + 1)'(nw_cd00h) - npop_cd01h <= (QW + 1)'(NQ))
  `CCV_ASSERT(dec_slot_one_warp, !(qw_en_cd00h && cnt_cd01h != '0 && !clr_cd01h &&
              qw_cd01h != (rv_cd00h[0] ? rw_cd00h[0 +: WW] : rw_cd00h[WW +: WW])))
  // Both receivers hold the slot's one warp, so the clear takes both or
  // neither (the queue write's enable relies on it).
  `CCV_ASSERT(dec_slot_rx_one_warp, !(rv_cd00h[0] && rv_cd00h[1] &&
              rw_cd00h[0 +: WW] != rw_cd00h[WW +: WW]))
  `CCV_ASSERT(dec_slot_copy, hc_cd01h == cnt_cd01h && rdi_cd01h == rdo_cd01h)
  `CCV_ASSERT(dec_slot_kr, !kc_cd00h || (rv_cd00h & kr_cd00h) ==
              (rv_cd00h & {km_cd00h[rw_cd00h[WW +: WW]], km_cd00h[rw_cd00h[0 +: WW]]}))
  `CCV_ASSERT(dec_slot_kq, !kc_cd00h || cnt_cd01h == '0 || kq_cd01h == km_cd00h[qw_cd01h])
  `CCV_ASSERT(dec_slot_occ, !rstd_cr02h_n ||
              (QW + 1)'(g_cr[0].occ_cd01h) + (QW + 1)'(g_cr[1].occ_cd01h) == cnt_cd01h)

endmodule

`undef CCV_CLK
`undef CCV_RST
