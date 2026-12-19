//===-- dec_slot.sv - one tier-1 slot of DEC: receive, decode, queue -------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-70):
//       items 1, 3, 4, 5, 6, 8, 9 and 12 (X split into X1 and X2) for this module; D10 (5) the kill; D11
//       (7) the credit is the queue entry.
// Model: sim/dec/dec_core.cpp, receive(), decode(), clearKilled(), emit()'s
//       free and cycle()'s kill and ack; sim/dec/dec_block.cpp decode().
//
// D13 ITEM 11, STEPS 1-3. The receivers, both decoders, the queue write,
// and the selection copy (D13 (6)): dec_sel (dec_sel.svh) on dec_emit's
// pointer, credit view and flags (kept copies), every slot's head state
// (qs) and x_new (xn), and this slot's kill (kx), of which this module
// takes its own pop (one-hot 0, 1 or 2 instructions), next cursor and the
// head that stays. A tier-1 slot offers its first DEC_NHS (2) unselected
// heads a cycle (the model's Config::heads; EI-23). The ports' qs, xn and
// kx come from kept copies of the registers they read (NGD-7).
//
// What it holds, for ccv_fet_dec_instr's channel slots 2s and 2s+1:
//   - each slot's lead capture (lv, the valid a cycle before its payload)
//     and its receiver flop (rp, rv), the instruction landed at t;
//   - two decoders, X1 (t+1): ccv_op_dec and ccv_op_slots on rp's word,
//     flopped with the word in X1's register (x1d, x1s, x1f, x1v); and X2
//     (t+2): dec_fn.svh's dec_x on X1's register to the entry (D13 (12));
//     the entry's index list made across them (D15 (2)): X1 registers the
//     raw mask fields and their nibble popcounts (6.2 NGD), X2 finishes
//     the list beside dec_x (14.5 NGD; dec_x 14.2), 64 bits an entry;
//   - the queue: 2d entries written once at X2's end, freed by the read
//     pointer, never moved (D13 (4)); the entry's channel slot (qch) and
//     the queue's warp (qw) beside it;
//   - the kill: kill_valid's capture (kl), the mask a cycle later (km), the
//     clear a cycle after that (kc, t+2 from kill_valid), the warps it
//     tests (kr for rp, kx for X1, kq for the queue), the held mask
//     (hm) and this module's copy of the ack-time counter (ka);
//   - each channel slot's credit return (ccv_common_cr_dst).
//
// TIMING (dec_core.h). An arrival's valid is on the wire at t-1 and its
// payload at t (CCV_LAT_HOP's landing); it is taken at t's edge into rp. A
// warp in the held mask at t (hm, or km in the clear's own cycle) is
// dropped instead, its credit returned as it lands. At t+1 X1 decodes rp
// into its register; at t+2 X2 builds the entry from it and writes it at
// t+2's edge, unless the clear takes it in either cycle; the selection
// made at t+2 counts it (D10 (1), D13 (4), (12)). The receiver slot
// frees at X1's take, and X1 holds the entry's credit, so the credit
// still comes home only from the queue or the clear (D11 (7)). The
// selection at t+2 pops the entries it finishes (rdi), and the offered
// heads' entries go to dec_emit's flops at t+2's edge (hd: the queue's at
// rdi, or X1's from dec_x; D15 (1)); E (t+3) frees the popped entries
// (rdo), returning their credits. The clear at
// kv+2 empties the queue if its warp is killed and drops rp's and X1's
// killed instructions, returning every credit at once; the held mask then
// drops the warp's arrivals through the ack, kv+3+lat(fet_dec), the cycle
// ka reaches 1. X1 does not move the ack: it is the clear's, as before.
//
// A tier-1 slot holds one warp's instructions (D10, the model's assertion),
// so the clear takes the whole queue or none of it.
//
// Clock gating (D13 (8)): each queue entry is a gate, enabled by X2's
// write to it (x1v x write pointer); X1's register by rv; each receiver
// flop by its lead; the slot's warp (sw) by rv; the kill mask by kl; the held mask by the clear or the ack. The leads,
// rv, x1v, the pointers, the count, the pop flop, kc and ka are ungated
// control within the 2%.
//
// Reset: rst_n is flopped twice (RST-1). Not reset: the receiver payloads,
// X1's register, the entries, qch, qw and the kill mask, read only under
// their valids.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "dec_types.svh"
`include "ccv_ops_pkg.sv"
`include "dec_sel.svh"
`define CCV_CLK dec_core_clk
`define CCV_RST rst_r02h
module dec_slot
  import ccv_ops_pkg::*;
#(
  parameter int S = 0,                                      // the tier-1 slot this instance is
  parameter int D = ccv_params_pkg::CCV_CREDIT_DEPTH,       // each channel slot's credit depth
  localparam int NQ = 2 * D,                                // entries (D11 (7))
  localparam int QW = $clog2(NQ),                           // pointer bits
  localparam int NH = DEC_NHS,                              // heads offered, and to dec_emit
  localparam int NW = 32,                                   // kill_warp_mask's warps
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,
  localparam int LAT = ccv_params_pkg::CCV_LAT_HOP,         // lat(ccv_fet_dec_instr)
  localparam int WF = $bits(ccv_fet_dec_instr_t),
  localparam int WE = $bits(dec_entry_t),
  localparam int NT = DEC_NT,
  localparam int NO = DEC_NO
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
  // The selection's inputs (D13 (6), D14 (3) (c1)): dec_emit's kept copies
  // of the pointer, the flags and the conservative credit view for the
  // next cycle's selection (cc, a cycle early: the maps are made from it),
  // and every tier-1 slot's selected map (each dec_slot's port; this
  // slot's own is read from its own flops instead).
  input  logic [1:0]               sl_ptr_cd02h,
  input  logic [NO-1:0]            sl_cc_cd01h,
  input  logic [NT-1:0]            sl_flag_cd02h,
  input  logic [NT*NT-1:0]         sl_older_cd02h,
  input  logic [NT*DEC_W_SM-1:0]   sl_sm_cd02h,
  // Each channel slot's credit return.
  output logic [1:0]               fcr,
  // To dec_emit and the other dec_slots: this slot's selected map; to
  // dec_emit, its clear, head state and x_new (its busy and arrival terms).
  output dec_sm_t                  sm_cd02h,
  output logic                     kx_cd02h,
  output dec_qs_t                  qs_cd02h,
  output dec_xn_t                  xn_cd01h,
  // To dec_emit, at X2: the entries of the heads the selection is
  // offered (queue heads or x_new; D15 (1)), each a dec_entry_t.
  output logic [NH*WE-1:0]         hd_cd02h,     // head i at [i*WE +: WE]
  // And their warps alone (hd's warp_id fields), early for dec_emit's
  // kill marking (D15 (3)), apart from hd's budget.
  output logic [NH*WW-1:0]         hw_cd02h,     // head i at [i*WW +: WW]
  output logic [QW:0]              hcnt_cd02h,
  // To dec_ctl: the queue holds an instruction.
  output logic                     ne_cd02h
);

  `include "dec_fn.svh"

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
  logic [2*WW-1:0] fwv_cd00h;      // the leads' warps: warp_id leads (FA-35 (1)), with fv
  assign fwv_cd00h = {fp1.warp_id, fp0.warp_id};
  logic [2*WW-1:0] rw_cd00h;       // the receivers' warps
  logic [2*WW-1:0] lw_cd00h;       // the leads' warps, flopped: the landing payloads'

  // ---- Leads: each slot's valid and kill_valid (ungated) -----------------
  logic [1:0] lv_cd00h;
  logic kl_cd00h;
  (* keep *) logic kc_cd00h;      // the clear: kill_valid two cycles ago
  (* keep *) logic kcp_cd00h;   // its copy for the ports (NGD-7)
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) begin
      lv_cd00h <= '0;
      kl_cd00h <= 1'b0;
      kc_cd00h <= 1'b0;
      kcp_cd00h <= 1'b0;
    end else begin
      lv_cd00h <= fv;
      kl_cd00h <= kill_valid;
      kc_cd00h <= kl_cd00h;
      kcp_cd00h <= kl_cd00h;
    end
  end

  // ---- The kill mask (kl's cycle + 1), the held mask and the ack copy ---
  logic [NW-1:0] km_cd00h;
  // kq: the kill names the queue's warp, taken with the mask. The slot
  // holds one warp (D10), its last arrival's, so the slot's warp after this
  // cycle (swd) is the queue's at the clear, a cycle on (the clear reads a
  // flop).
  (* keep *) logic kq_cd02h;
  // kr: the kill names each slot's landing warp, taken with the mask: the
  // receiver holds that instruction at the clear, if it landed.
  logic [1:0] kr_cd00h;
  // kx: the kill names each receiver's warp, taken with the mask: X1's
  // register holds that instruction at the clear, if the receiver held one.
  (* keep *) logic [1:0] kx_cd01h;
  (* keep *) logic kqp_cd02h;          // kq's and kx's copies for the ports (NGD-7)
  (* keep *) logic [1:0] kxp_cd01h;
  logic [WW-1:0] qwd_cd02h;
  logic [WW-1:0] swd_cd01h;
  logic km_en_cd00h;
  assign km_en_cd00h = kl_cd00h;
  always_ff @(posedge dec_core_clk) begin
    if (km_en_cd00h) begin
      km_cd00h <= kill_warp_mask;
      kq_cd02h <= kill_warp_mask[swd_cd01h];
      kr_cd00h <= {kill_warp_mask[lw_cd00h[WW +: WW]], kill_warp_mask[lw_cd00h[0 +: WW]]};
      kx_cd01h <= {kill_warp_mask[rw_cd00h[WW +: WW]], kill_warp_mask[rw_cd00h[0 +: WW]]};
      kqp_cd02h <= kill_warp_mask[swd_cd01h];
      kxp_cd01h <= {kill_warp_mask[rw_cd00h[WW +: WW]], kill_warp_mask[rw_cd00h[0 +: WW]]};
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
  logic [NW-1:0] hmd_cd00h;        // hm's next value
  assign hmd_cd00h = !hm_en_cd00h ? hm_cd00h : (kc_cd00h && !rst_r02h) ? km_cd00h : '0;
  always_ff @(posedge dec_core_clk) begin
    if (hm_en_cd00h) hm_cd00h <= hmd_cd00h;
  end
  // The held mask an arrival meets as it lands: the new mask in the clear's
  // own cycle (kc, a cycle after kl, when km takes kill_warp_mask), else
  // hm. A lead looks it up a cycle ahead, for its own landing: kl's mask
  // now, else hm's next value (D13 (12), FA-35 (1)).
  logic [NW-1:0] hml_cd00h;
  assign hml_cd00h = kl_cd00h ? kill_warp_mask : hmd_cd00h;

  // ---- Receivers (R: landing at t) ---------------------------------------
  // At the lead (t-1): the warp (lw) and whether it is held as it lands
  // (dl), each slot's, enabled by its valid. At t: the drop is the lead's
  // decision, and the payload lands with the lead's warp (the field now
  // carries the next lead's).
  logic [1:0] dl_cd00h;
  logic [2*WF-1:0] rp_cd00h;
  (* keep *) logic [1:0] rv_cd00h;
  (* keep *) logic [1:0] rvp_cd00h;  // its copy for the ports (NGD-7)
  logic [1:0] drop_cd00h;          // a held warp's arrival: dropped as it lands
  for (genvar j = 0; j < 2; j++) begin : g_rx
    logic lw_en_cd00h;
    assign lw_en_cd00h = fv[j];
    always_ff @(posedge dec_core_clk) begin
      if (lw_en_cd00h) begin
        lw_cd00h[j*WW +: WW] <= fwv_cd00h[j*WW +: WW];
        dl_cd00h[j] <= hml_cd00h[fwv_cd00h[j*WW +: WW]];
      end
    end
    logic rp_en_cd00h;
    assign rp_en_cd00h = lv_cd00h[j];
    ccv_fet_dec_instr_t fl_cd00h;    // the landing payload, with the lead's warp
    always_comb begin
      fl_cd00h = fpl_cd00h[j*WF +: WF];
      fl_cd00h.warp_id = lw_cd00h[j*WW +: WW];
    end
    logic [WF-1:0] r_cd00h;
    always_ff @(posedge dec_core_clk) begin
      if (rp_en_cd00h) r_cd00h <= fl_cd00h;
    end
    assign rp_cd00h[j*WF +: WF] = r_cd00h;
    assign drop_cd00h[j] = lv_cd00h[j] && dl_cd00h[j];
  end
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) rv_cd00h <= '0;
    else          rv_cd00h <= lv_cd00h & ~drop_cd00h;
    if (rst_r02h) rvp_cd00h <= '0;
    else          rvp_cd00h <= lv_cd00h & ~drop_cd00h;
  end

  // The slot's warp: its last arrival's (the receivers', slot 2s+1's the
  // younger; both are the one warp).
  logic [WW-1:0] sw_cd01h;
  logic sw_en_cd00h;
  assign sw_en_cd00h = rv_cd00h[0] | rv_cd00h[1];
  assign swd_cd01h = !sw_en_cd00h ? sw_cd01h : rv_cd00h[1] ? rw_cd00h[WW +: WW] : rw_cd00h[0 +: WW];
  always_ff @(posedge dec_core_clk) begin
    if (sw_en_cd00h) sw_cd01h <= swd_cd01h;
  end

  // ---- X1 (t+1): decode into each decoder's register (D13 (12)) ---------
  // The register holds what dec_x reads of ccv_op_dec, ccv_op_slots and
  // FET's message (synthesis keeps only those bits), enabled by the
  // receiver's valid. A receiver's instruction the clear takes is not
  // taken (xk); X1's own the clear takes is not written (xq).
  logic [1:0] xk_cd00h;            // rp's instruction is the clear's
  (* keep *) logic [1:0] x1v_cd01h;           // X1's register holds an instruction
  (* keep *) logic [1:0] x1vp_cd01h;  // its copy for the ports (NGD-7)
  logic [2*WW-1:0] x1w_cd01h;      // and its warp
  logic [2*WE-1:0] xe_cd01h;       // X2's entries, slot j at [j*WE +: WE]
  logic [1:0] xq_cd01h;            // X1's instruction is the clear's
  logic [1:0] xw_cd01h;            // written to the queue and kept
  for (genvar j = 0; j < 2; j++) begin : g_x
    ccv_fet_dec_instr_t f_cd00h;
    ccv_op_dec_t d_cd00h;
    ccv_op_slots_t sl_cd00h;
    assign f_cd00h  = rp_cd00h[j*WF +: WF];
    assign d_cd00h  = ccv_op_dec(f_cd00h.instr);
    assign sl_cd00h = ccv_op_slots(f_cd00h.instr);
    assign rw_cd00h[j*WW +: WW] = f_cd00h.warp_id;
    assign xk_cd00h[j] = kc_cd00h && kr_cd00h[j];
    // FET sends an instruction's own bytes, zero past its length (the
    // host's fetch and fetchWrong, FET F15 (25)): the decoders read the word
    // unmasked.
    logic [W_INSN-1:0] past_cd00h;
    always_comb begin
      past_cd00h = '0;
      for (int b = 0; b < W_INSN / 8; b++)
        past_cd00h[8 * b +: 8] = {8{3'(b / 2) > {1'b0, f_cd00h.length}}};
    end
    `CCV_ASSERT(dec_slot_n, !x1v_cd01h[j] || dec_n_ok(xe_cd01h[j*WE +: WE]))
    `CCV_ASSERT(dec_slot_instr_len, !rv_cd00h[j] || f_cd00h.fetch_fault ||
                (f_cd00h.instr & past_cd00h) == '0)

    logic x1_en_cd00h;
    assign x1_en_cd00h = rv_cd00h[j];
    /* verilator lint_off UNUSEDSIGNAL */
    ccv_op_dec_t x1d_cd01h;
    ccv_op_slots_t x1s_cd01h;
    ccv_fet_dec_instr_t x1f_cd01h;
    /* verilator lint_on UNUSEDSIGNAL */
    // The fields x_new reads, for the selection's maps, and again for
    // dec_x's, whose entry also leaves by the port hd (the struct
    // registers' bits go unused, so only these hold them).
    (* keep *) logic xig_cd01h;
    (* keep *) logic [2:0] xib_cd01h;
    (* keep *) logic [1:0] xic_cd01h;
    (* keep *) logic [3:0] xia_cd01h;
    (* keep *) logic [$bits(sl_cd00h.slots)-1:0] xis_cd01h;
    (* keep *) logic xif_cd01h;
    // The uops' one-hot length as the selection's candidates read it
    // (dec_hd_of's l: 1 if a fault, else the slots), made at X0: X1's
    // rows go straight into the step maps (EI-27).
    (* keep *) logic [DEC_NL-1:0] xhl_cd01h;
    (* keep *) logic xhp_cd01h;          // the pair bit (xpn's), likewise
    logic [4:0] xhn_cd00h;
    assign xhn_cd00h = f_cd00h.fetch_fault ? 5'd1 : 5'(sl_cd00h.slots);
    logic xhpn_cd00h;
    assign xhpn_cd00h = !f_cd00h.fetch_fault && d_cd00h.legal &&
                        {1'b0, d_cd00h.bytes} == {1'b0, f_cd00h.length, 1'b0} + 4'd2 &&
                        d_cd00h.attr.chw != 2'd2 && d_cd00h.attr.cls == CLS_ATOMIC;
    (* keep *) logic [$bits(f_cd00h.length)-1:0] xil_cd01h;
    (* keep *) logic xdg_cd01h;
    (* keep *) logic [2:0] xdb_cd01h;
    (* keep *) logic [1:0] xdc_cd01h;
    (* keep *) logic [3:0] xda_cd01h;
    (* keep *) logic [$bits(sl_cd00h.slots)-1:0] xds_cd01h;
    (* keep *) logic xdf_cd01h;
    (* keep *) logic [$bits(f_cd00h.length)-1:0] xdl_cd01h;
    // The index list's X1 half (D15 (2)): the raw mask fields, CHWIDTH_MULTI's
    // instr[23:8] and a predicate transfer's instr[14:11], and the former's
    // nibble popcounts, beside ccv_op_dec.
    logic [15:0] xlm_cd01h;
    logic [3:0] xlp_cd01h;
    logic [8:0] xlc_cd01h;
    ccv_op_dec_t x1dm_cd01h;
    ccv_op_slots_t x1sm_cd01h;
    ccv_fet_dec_instr_t x1fm_cd01h;
    always_comb begin
      x1dm_cd01h = x1d_cd01h;
      x1dm_cd01h.legal = xdg_cd01h;
      x1dm_cd01h.bytes = xdb_cd01h;
      x1dm_cd01h.attr.chw = xdc_cd01h;
      x1dm_cd01h.attr.cls = xda_cd01h;
      x1sm_cd01h = x1s_cd01h;
      x1sm_cd01h.slots = xds_cd01h;
      x1fm_cd01h = x1f_cd01h;
      x1fm_cd01h.fetch_fault = xdf_cd01h;
      x1fm_cd01h.length = xdl_cd01h;
    end
    always_ff @(posedge dec_core_clk) begin
      if (x1_en_cd00h) begin
        x1d_cd01h <= d_cd00h;
        x1s_cd01h <= sl_cd00h;
        x1f_cd01h <= f_cd00h;
        xig_cd01h <= d_cd00h.legal;
        xib_cd01h <= d_cd00h.bytes;
        xic_cd01h <= d_cd00h.attr.chw;
        xia_cd01h <= d_cd00h.attr.cls;
        xis_cd01h <= sl_cd00h.slots;
        xif_cd01h <= f_cd00h.fetch_fault;
        for (int m = 0; m < DEC_NL - 1; m++) xhl_cd01h[m] <= xhn_cd00h == 5'(m + 1);
        xhl_cd01h[DEC_NL-1] <= xhn_cd00h >= 5'(DEC_NL);
        xhp_cd01h <= xhpn_cd00h;
        xil_cd01h <= f_cd00h.length;
        xdg_cd01h <= d_cd00h.legal;
        xdb_cd01h <= d_cd00h.bytes;
        xdc_cd01h <= d_cd00h.attr.chw;
        xda_cd01h <= d_cd00h.attr.cls;
        xds_cd01h <= sl_cd00h.slots;
        xdf_cd01h <= f_cd00h.fetch_fault;
        xdl_cd01h <= f_cd00h.length;
        xlm_cd01h <= f_cd00h.instr[23:8];
        xlp_cd01h <= f_cd00h.instr[14:11];
        xlc_cd01h <= dec_lst_c(f_cd00h.instr[23:8]);
      end
    end
    // ---- X2 (t+2): the entry, written at t+2's edge
    // The list's X2 half beside dec_x (dec_slot_lst holds it to the mask).
    dec_entry_t xen_cd01h;
    always_comb begin
      xen_cd01h = dec_x(x1dm_cd01h, x1sm_cd01h, x1fm_cd01h);
      xen_cd01h.lst = dec_lst(xlm_cd01h, xlp_cd01h, xlc_cd01h, xdc_cd01h == 2'd2);
    end
    assign xe_cd01h[j*WE +: WE] = xen_cd01h;
    `CCV_ASSERT(dec_slot_lst, !x1v_cd01h[j] || dec_lst_ok(xen_cd01h))
    assign x1w_cd01h[j*WW +: WW] = x1f_cd01h.warp_id;
    assign xq_cd01h[j] = kc_cd00h && kx_cd01h[j];
    assign xw_cd01h[j] = x1v_cd01h[j] && !xq_cd01h[j];
  end
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) x1v_cd01h <= '0;
    else          x1v_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1vp_cd01h <= '0;
    else          x1vp_cd01h <= rv_cd00h & ~xk_cd00h;
  end

  logic [QW-1:0] wp_cd02h;             // the write pointer
  (* keep *) logic [NQ-1:0] rdi_cd02h;  // the selection's read pointer, one-hot: the oldest unselected entry
  (* keep *) logic [NQ-1:0] rdip_cd02h;  // rdi's copy for the ports (NGD-7)
  logic [NQ-1:0] rdo_cd02h;            // E's: the oldest held entry (rdi a cycle late)
  (* keep *) logic [QW:0] cnt_cd02h;   // entries held (hc_cd02h, its copy for the ports)
  logic [QW:0] scnt_cd02h;             // entries unselected: rdi to the write pointer
  logic [WW-1:0] qw_cd02h;             // the queue's warp
  logic [NH-1:0] popt_cd02h;          // pop_cd02h's thermometer: head i is freed
  logic [2:0] pop_cd02h;               // the selection's pop, flopped: E frees them
  logic clr_cd02h;                     // the clear takes the queue
  assign clr_cd02h = kc_cd00h && cnt_cd02h != '0 && kq_cd02h;
  // The clear takes the slot's warp: its queue entries and X1's (kq is
  // X1's warp when X1 holds one, the slot's one warp; dec_slot_kxq).
  // kc && kq as flops, from kl's cycle (both load there): four copies,
  // for the step maps' select, the selection's no-offer, the head state
  // and the rest (the clear's fanout off the selection's path; EI-27).
  (* keep *) logic [3:0] kal_cd02h;
  always_ff @(posedge dec_core_clk) begin
    for (int i = 0; i < 4; i++) kal_cd02h[i] <= !rst_r02h && kl_cd00h && kill_warp_mask[swd_cd01h];
  end
  `CCV_ASSERT(dec_slot_kal, kal_cd02h == {4{kc_cd00h && kq_cd02h}})
  logic kall_cd02h;
  assign kall_cd02h = kal_cd02h[3];

  // Where each write goes: slot 2s first (the stream's program order),
  // from a decode of the write pointer. An entry is written on the
  // receiver's valid alone, kill or not: both receivers hold the slot's one
  // warp, so the clear takes both or neither, and a cleared write lands
  // past the write pointer, which does not move for it (CG-2: the enable
  // stays clear of the kill mask's warp select).
  logic [NQ-1:0] wpe_cd02h;          // wp == k
  for (genvar k = 0; k < NQ; k++) begin : g_wpe
    assign wpe_cd02h[k] = wp_cd02h == QW'(k);
  end

  logic [NQ*WE-1:0] q_cd02h;           // entry k at [k*WE +: WE]
  logic [NQ*6-1:0] pn_cd02h;           // entry k's {pair, uops} after this cycle, at [6*k +: 6]
  logic [11:0] xpn_cd01h;              // X1's {pair, uops}, decoder j at [6*j +: 6]
  logic [NQ-1:0] qch_cd02h;            // the entry's channel slot (0: 2s)
  logic [NQ-1:0] qchw_cd02h;           // the entry is written this cycle
  logic [NQ-1:0] qchd_cd02h;           // and its channel slot then
  for (genvar k = 0; k < NQ; k++) begin : g_q
    logic w0_cd02h, w1_cd02h, q_en_cd02h;
    assign w0_cd02h = x1v_cd01h[0] && wpe_cd02h[k];
    assign w1_cd02h = x1v_cd01h[1] && (x1v_cd01h[0] ? wpe_cd02h[(k + NQ - 1) % NQ] : wpe_cd02h[k]);
    assign q_en_cd02h = w0_cd02h | w1_cd02h;
    logic [WE-1:0] e_cd02h;
    logic ch_cd02h;
    // The entry's {pair, uops}, its own register for pn (dec_x's kind and
    // n, dec_slot_xpn), so the entry's register drives only the port hd.
    logic [5:0] qp_cd02h;
    always_ff @(posedge dec_core_clk) begin
      if (q_en_cd02h) begin
        e_cd02h  <= w0_cd02h ? xe_cd01h[0 +: WE] : xe_cd01h[WE +: WE];
        ch_cd02h <= !w0_cd02h;
        qp_cd02h <= w0_cd02h ? xpn_cd01h[0 +: 6] : xpn_cd01h[6 +: 6];
      end
    end
    assign q_cd02h[k*WE +: WE] = e_cd02h;
    assign qch_cd02h[k] = ch_cd02h;
    assign qchw_cd02h[k] = q_en_cd02h;
    assign qchd_cd02h[k] = !w0_cd02h;
    // The entry's pair bit and uops after this cycle's write (the
    // selection's head state reads them).
    // An XOR form, not the register's own hold mux, so synthesis keeps qp's
    // enable (the mux merged with the hold leaves qp ungated, CG-4).
    logic [5:0] nv_cd02h;
    assign nv_cd02h = w0_cd02h ? xpn_cd01h[0 +: 6] : xpn_cd01h[6 +: 6];
    assign pn_cd02h[k*6 +: 6] = qp_cd02h ^ ({6{q_en_cd02h}} & (nv_cd02h ^ qp_cd02h));
  end

  // ---- x_new (D13 (6), (12)): X1's instructions, for the selection ----
  // From X1's registers: the uops FET charged (dec_x's n) and the pair bit
  // (dec_x's ATOM or CAS kind: a legal atomic that is no chwidth.multi).
  logic [1:0] nw_cd01h;
  assign nw_cd01h = 2'(xw_cd01h[0]) + 2'(xw_cd01h[1]);
  dec_xn_t xnp_cd01h;
  for (genvar j = 0; j < 2; j++) begin : g_xn
    logic lg_cd01h;
    assign lg_cd01h = g_x[j].xig_cd01h &&
                      {1'b0, g_x[j].xib_cd01h} == {1'b0, g_x[j].xil_cd01h, 1'b0} + 4'd2;
    assign xpn_cd01h[6*j +: 5] = g_x[j].xif_cd01h ? 5'd1 : 5'(g_x[j].xis_cd01h);
    assign xpn_cd01h[6*j + 5]  = !g_x[j].xif_cd01h && lg_cd01h &&
                                 g_x[j].xic_cd01h != 2'd2 &&
                                 g_x[j].xia_cd01h == CLS_ATOMIC;
    // pn's registers hold dec_x's kind and n (qp, g_q).
    dec_entry_t xd_cd01h;
    assign xd_cd01h = xe_cd01h[j*WE +: WE];
    `CCV_ASSERT(dec_slot_xpn, !x1v_cd01h[j] || xpn_cd01h[6*j +: 6] ==
                {xd_cd01h.kind == DEC_DK_ATOM || xd_cd01h.kind == DEC_DK_CAS, xd_cd01h.n})
  end
  // The selection copy's own x_new, from the registers inside.
  dec_xn_t xni_cd01h;
  assign xni_cd01h.x0 = '{pr: g_x[0].xhp_cd01h, lb: xpn_cd01h[4:0], l: g_x[0].xhl_cd01h};
  assign xni_cd01h.x1 = '{pr: g_x[1].xhp_cd01h, lb: xpn_cd01h[10:6], l: g_x[1].xhl_cd01h};
  `CCV_ASSERT(dec_slot_xhl, (!x1v_cd01h[0] || xni_cd01h.x0 == dec_hd_of(xpn_cd01h[5], xpn_cd01h[4:0])) &&
                            (!x1v_cd01h[1] || xni_cd01h.x1 == dec_hd_of(xpn_cd01h[11], xpn_cd01h[10:6])))
  assign xni_cd01h.v = xw_cd01h;
  assign xni_cd01h.r = rv_cd00h != '0;
  // The ports' x_new: dec_emit reads only whether X1 writes and whether a
  // receiver holds an instruction (its busy and arrival terms), from the
  // copies.
  logic [1:0] xwp_cd01h;
  for (genvar j = 0; j < 2; j++) begin : g_xp
    assign xwp_cd01h[j] = x1vp_cd01h[j] && !(kcp_cd00h && kxp_cd01h[j]);
  end
  assign xnp_cd01h.x0 = '0;
  assign xnp_cd01h.x1 = '0;
  assign xnp_cd01h.v = xwp_cd01h;
  assign xnp_cd01h.r = rvp_cd00h != '0;
  assign xn_cd01h = xnp_cd01h;
  // The clear takes this slot this cycle (kall).
  assign kx_cd02h = kcp_cd00h && kqp_cd02h;

  // ---- The selection copy (D13 (6), D14 (3) (c1)) ----------------------
  // The head state, two copies, each (* keep *): one this module's, one
  // the ports'. Each is the selection's view after its own pop: the first
  // four unselected entries (rows) from rdi, their pair bits and uops, and
  // row 0's cursor.
  (* keep *) dec_qs_t qsi_cd02h;
  (* keep *) dec_qs_t qso_cd02h;
  assign qs_cd02h = qso_cd02h;

  // The maps, a cycle early (X1's cycle for the selection at X2). The rows
  // the next selection may offer: the head state's, then x_new's, which
  // X2 writes at this cycle's end ((c1): offered the cycle after). Each
  // candidate of this cycle's pop p offers rows p and p + 1: row 0 with
  // its cursor (p = 0), else whole. The clear this cycle offers nothing.
  // The credit tables are the conservative view's for the next cycle
  // (dec_emit's cc), flopped for the composition then.
  dec_ct_t ctn_cd01h;
  assign ctn_cd01h = dec_ct(sl_cc_cd01h);
  // The rows the next selection may offer (the head state's, then x_new's:
  // decoder 0's first, of those written) and the four candidates: 0 (pop
  // 0), 1 (pop 0, its pair flagged), 2 (pop 1), 3 (pop 2). One function,
  // so the candidates, read only by their flops, read the head state as
  // the state they update (CCV-L23's D side).
  function automatic logic [4*DEC_W_SMO-1:0] dec_cands(
      input dec_ct_t ct, input dec_qs_t qs, input logic kall, input logic [1:0] xw,
      input dec_hd_t x0, input dec_hd_t x1);
    logic [4*DEC_W_HD-1:0] qh;
    logic [4:0] ce;                  // ce[r]: r or more rows held
    logic [5:0] ce2;                 // ce2[r]: r - 1 or more
    dec_hd_t xr0;
    dec_hd_t rw [4];
    logic [3:0] rv;
    logic [3:0] cu0;
    dec_smo_t c0, c1, c2, c3;
    qh = {qs.h3, qs.h2, qs.h1, qs.h0};
    ce = {qs.c, 1'b1};
    ce2 = {qs.c, 2'b11};
    xr0 = xw[0] ? x0 : x1;
    for (int r = 0; r < 4; r++) begin
      rw[r] = qs.c[r] ? qh[r*DEC_W_HD +: DEC_W_HD] : ce[r] ? xr0 : x1;
      rv[r] = !kall && (qs.c[r] || (ce[r] && xw != '0) || (ce2[r] && xw == 2'b11));
    end
    cu0 = qs.c[0] ? qs.cur : '0;
    c0 = dec_map(ct, rw[0], rw[1], rv[0], rv[1], cu0, 1'b0);
    c1 = dec_map(ct, rw[0], rw[1], rv[0], rv[1], cu0, 1'b1);
    c2 = dec_map(ct, rw[1], rw[2], rv[1], rv[2], '0, 1'b0);
    c3 = dec_map(ct, rw[2], rw[3], rv[2], rv[3], '0, 1'b0);
    return {c3, c2, c1, c0};
  endfunction
  logic [4*DEC_W_SMO-1:0] cmn_cd01h;
  `CCV_ASSERT(dec_slot_xwv, kall_cd02h || xw_cd01h == x1v_cd01h)
  always_comb begin
    // The clear selects the cleared maps at the end, off the maps' path:
    // under kall every row goes (X1's rows too, dec_slot_kxq), and without
    // it X1's kept rows are its valid ones (xw is x1v, dec_slot_xwv).
    cmn_cd01h = kal_cd02h[0] ? dec_cands(ctn_cd01h, qsi_cd02h, 1'b1, x1v_cd01h, xni_cd01h.x0, xni_cd01h.x1)
                           : dec_cands(ctn_cd01h, qsi_cd02h, 1'b0, x1v_cd01h, xni_cd01h.x0, xni_cd01h.x1);
  end
  // Their flops, two copies: this module's (the map and its own part) and
  // the ports' (the map). One gate, enabled while the slot offers
  // anything or may, and a cycle after (the maps of an empty slot).
  (* keep *) dec_smo_t cmi_cd02h [4];
  (* keep *) dec_sm_t cmp_cd02h [4];
  dec_ct_t ctq_cd02h;                // the composition's tables
  // sl_en: the head state's gate (below); sle, it a cycle late.
  logic sl_en_cd02h;
  assign sl_en_cd02h = rst_r02h | kc_cd00h | (scnt_cd02h != '0) | (x1v_cd01h != '0);
  logic sle_cd02h;
  logic cm_en_cd01h;
  assign cm_en_cd01h = sl_en_cd02h | sle_cd02h;
  always_ff @(posedge dec_core_clk) begin
    if (cm_en_cd01h) begin
      for (int c = 0; c < 4; c++) begin
        cmi_cd02h[c] <= cmn_cd01h[c*DEC_W_SMO +: DEC_W_SMO];
        cmp_cd02h[c] <= cmn_cd01h[c*DEC_W_SMO + DEC_W_SO +: DEC_W_SM];
      end
    end
  end
  always_ff @(posedge dec_core_clk) begin
    ctq_cd02h <= ctn_cd01h;
  end

  // ---- X2: this slot's map, selected by its own flops ------------------
  // The pop the last selection made (pso, one-hot), the part bit (a crack
  // placed in part waits a cycle: offered nothing), the clear (kall) and
  // its flag (a standing flag's pair: candidate 1). Two copies of each
  // select, this module's and the ports'.
  (* keep *) logic [2:0] pso_cd02h;
  (* keep *) logic [2:0] psp_cd02h;
  (* keep *) logic pti_cd02h;
  (* keep *) logic ptp_cd02h;
  dec_own_t own_cd02h;
  logic [3:0] cn_cd02h;              // the candidate, one-hot; none: offers nothing
  logic [3:0] cnp_cd02h;
  logic nn_cd02h, nnp_cd02h;
  assign nn_cd02h = pti_cd02h | kal_cd02h[1];
  assign nnp_cd02h = ptp_cd02h | (kcp_cd00h && kqp_cd02h);
  // This slot's flag, its own copies of the selection's (dec_emit's
  // fl[S], which the composition reads with the others): one this
  // module's, one the ports'.
  (* keep *) logic fso_cd02h;
  (* keep *) logic fsp_cd02h;
  assign cn_cd02h = {4{!nn_cd02h}} & {pso_cd02h[2], pso_cd02h[1],
                                      pso_cd02h[0] && fso_cd02h, pso_cd02h[0] && !fso_cd02h};
  assign cnp_cd02h = {4{!nnp_cd02h}} & {psp_cd02h[2], psp_cd02h[1],
                                        psp_cd02h[0] && fsp_cd02h, psp_cd02h[0] && !fsp_cd02h};
  dec_sm_t smi_cd02h;                // this module's
  dec_so_t soi_cd02h;
  dec_sm_t smp_cd02h;                // the ports'
  always_comb begin
    smi_cd02h = nn_cd02h ? dec_sm_none(qsi_cd02h.cur) : '0;
    smp_cd02h = nnp_cd02h ? dec_sm_none(qso_cd02h.cur) : '0;
    soi_cd02h = '0;
    if (nn_cd02h)
      for (int p = 0; p < DEC_NP; p++) begin
        soi_cd02h.cp[p*4 +: 4] = qsi_cd02h.cur;
        soi_cd02h.lp[p*6 +: 6] = {qsi_cd02h.h0.pr, qsi_cd02h.h0.lb};
        soi_cd02h.lv[p] = qsi_cd02h.c[0];
      end
    for (int c = 0; c < 4; c++) begin
      smi_cd02h = smi_cd02h | ({DEC_W_SM{cn_cd02h[c]}} & cmi_cd02h[c].m);
      soi_cd02h = soi_cd02h | ({DEC_W_SO{cn_cd02h[c]}} & cmi_cd02h[c].o);
      smp_cd02h = smp_cd02h | ({DEC_W_SM{cnp_cd02h[c]}} & cmp_cd02h[c]);
    end
  end
  assign sm_cd02h = smp_cd02h;
  logic [NT*DEC_W_SM-1:0] smv_cd02h;
  always_comb begin
    smv_cd02h = sl_sm_cd02h;
    smv_cd02h[S*DEC_W_SM +: DEC_W_SM] = smi_cd02h;
  end
  /* verilator lint_off UNUSEDSIGNAL */
  dec_sel_t sel_cd02h;
  /* verilator lint_on UNUSEDSIGNAL */
  assign sel_cd02h = dec_sel(sl_ptr_cd02h, ctq_cd02h, sl_flag_cd02h, sl_older_cd02h, smv_cd02h);
  assign own_cd02h = dec_own(sel_cd02h, S, soi_cd02h, qsi_cd02h.cur,
                             {qsi_cd02h.h0.pr, qsi_cd02h.h0.lb}, qsi_cd02h.c[0]);
  logic [2:0] po_cd02h;              // the instructions this slot finishes, one-hot (0, 1, 2)
  logic [1:0] ps_cd02h;              // the same, a count
  logic [3:0] cs_cd02h;              // and row 0's cursor after
  dec_hd_t nh_cd02h;                 // and the head that stays, its uops left
  assign po_cd02h = sel_cd02h.pop[S*3 +: 3];
  assign ps_cd02h = {po_cd02h[2], po_cd02h[1]};
  assign cs_cd02h = own_cd02h.cur;
  assign nh_cd02h = dec_hd_of(own_cd02h.nh[5], own_cd02h.nh[4:0]);

  // rdi and the head state move at the selection: past the pop, or at the
  // clear to the write pointer (nothing of X1 is written then: the slot's
  // one warp). One clock gate, enabled while the slot offers anything or
  // may (scnt, X1), and at the clear and the reset.
  logic [NQ-1:0] rdin_cd02h;         // rdi after this cycle
  // AND-OR on D (the group's enable stays the if; the pop, from the
  // selection's inputs, only chooses what it writes).
  always_comb begin
    rdin_cd02h = {NQ{kall_cd02h}} & wpe_cd02h;
    for (int p = 0; p < NH + 1; p++)
      for (int k = 0; k < NQ; k++)
        rdin_cd02h[k] = rdin_cd02h[k] | (!kall_cd02h && po_cd02h[p] && rdi_cd02h[(k + NQ - p) % NQ]);
  end
  logic [QW:0] scntn_cd02h;          // scnt after this cycle
  assign scntn_cd02h = kall_cd02h ? '0 : scnt_cd02h + (QW + 1)'(nw_cd01h) - (QW + 1)'(ps_cd02h);
  // The entries from rdi, r = 0 .. NQ-1, after this cycle's writes; row i
  // after the pop p is the entry at rdi + p + i.
  localparam int NR = NH + 4;        // the rows the head state reads: pop + four
  logic [NR*6-1:0] pr_cd02h;         // the entry at rdi + r, at [6*r +: 6]
  for (genvar r = 0; r < NR; r++) begin : g_pr
    always_comb begin
      pr_cd02h[6*r +: 6] = '0;
      for (int k = 0; k < NQ; k++)
        pr_cd02h[6*r +: 6] = pr_cd02h[6*r +: 6] | ({6{rdi_cd02h[k]}} & pn_cd02h[6*((k + r) % NQ) +: 6]);
    end
  end
  dec_hd_t rh_cd02h [NR];            // each row as a head, its uops whole
  for (genvar r = 0; r < NR; r++) begin : g_rh
    assign rh_cd02h[r] = dec_hd_of(pr_cd02h[6*r + 5], pr_cd02h[6*r +: 5]);
  end
  // After the pop p: row 0 is row p, with the selection's uops left if it
  // was offered (p = 2: a head not offered; or a row written this cycle,
  // offered first next cycle, whole); rows 1 to 3 follow.
  dec_qs_t qsn_cd02h;                // the head state after this cycle
  always_comb begin
    qsn_cd02h = '0;
    for (int p = 0; p < NH + 1; p++)
      if (po_cd02h[p]) begin
        qsn_cd02h.h0 = (p == NH || !own_cd02h.nv) ? rh_cd02h[p] : {rh_cd02h[p].pr, nh_cd02h.lb, nh_cd02h.l};
        qsn_cd02h.h1 = rh_cd02h[p + 1];
        qsn_cd02h.h2 = rh_cd02h[p + 2];
        qsn_cd02h.h3 = rh_cd02h[p + 3];
      end
    for (int r = 0; r < 4; r++)
      qsn_cd02h.c[r] = !kal_cd02h[2] && scntn_cd02h >= (QW + 1)'(r + 1);
    qsn_cd02h.cur = kal_cd02h[2] ? '0 : cs_cd02h;
  end
  always_ff @(posedge dec_core_clk) begin
    if (sl_en_cd02h) begin
      rdi_cd02h  <= rst_r02h ? NQ'(1) : rdin_cd02h;
      rdip_cd02h <= rst_r02h ? NQ'(1) : rdin_cd02h;
      scnt_cd02h <= rst_r02h ? '0 : scntn_cd02h;
      qsi_cd02h  <= rst_r02h ? '0 : qsn_cd02h;
      qso_cd02h  <= rst_r02h ? '0 : qsn_cd02h;
      pso_cd02h  <= rst_r02h ? 3'b001 : po_cd02h;
      psp_cd02h  <= rst_r02h ? 3'b001 : po_cd02h;
      pti_cd02h  <= !rst_r02h && !kall_cd02h && own_cd02h.pt;
      ptp_cd02h  <= !rst_r02h && !kall_cd02h && own_cd02h.pt;
    end
  end
  always_ff @(posedge dec_core_clk) begin
    sle_cd02h <= sl_en_cd02h;
  end
  always_ff @(posedge dec_core_clk) begin
    if (cm_en_cd01h) begin
      fso_cd02h <= !rst_r02h && sel_cd02h.flag[S];
      fsp_cd02h <= !rst_r02h && sel_cd02h.flag[S];
    end
  end

  // ---- Count and the free (E, t+3) --------------------------------------
  // E frees pop_cd02h entries from rdo, the oldest held, or the clear frees
  // them all and rdo moves to the write pointer. rdo is rdi a cycle late
  // (rdi = rdo + pop_cd02h), moving only on a pop or a clear (kc covers the
  // clear); it is read only for the heads' channel slots (hq).
  logic [QW:0] npop_cd02h;           // freed this cycle: E's pops, or the clear's all
  assign npop_cd02h = clr_cd02h ? cnt_cd02h : (QW + 1)'(pop_cd02h);
  logic [NQ-1:0] rdon_cd02h;         // rdo after this cycle
  assign rdon_cd02h = kall_cd02h ? wpe_cd02h : rdi_cd02h;
  logic rd_en_cd02h;
  assign rd_en_cd02h = rst_r02h | kc_cd00h | (pop_cd02h != '0);
  always_ff @(posedge dec_core_clk) begin
    if (rd_en_cd02h) rdo_cd02h <= rst_r02h ? NQ'(1) : rdon_cd02h;
  end
  // The queue's counts, one clock gate (CG-4): the write pointer, the count
  // and its copy, each channel slot's occupancy (g_cr) and the heads'
  // channel slots (hq) move only on a write, E's free, the clear or the
  // reset (qa_en, below hq_en), and on nearly each of those one of them
  // moves (its DCGE). Each takes its next value under any of them.
  logic qa_en_cd02h;
  always_ff @(posedge dec_core_clk) begin
    if (qa_en_cd02h) begin
      wp_cd02h  <= rst_r02h ? '0 : wp_cd02h + QW'(nw_cd01h);
      cnt_cd02h <= rst_r02h ? '0 : cnt_cd02h + (QW + 1)'(nw_cd01h) - npop_cd02h;
    end
  end
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) begin
      pop_cd02h <= '0;
      popt_cd02h <= '0;
    end else begin
      pop_cd02h <= {1'b0, ps_cd02h};
      for (int i = 0; i < NH; i++) popt_cd02h[i] <= 2'(i) < ps_cd02h;
    end
  end
  // The queue's warp: an arrival's, taken as it is written (a cleared
  // arrival's too: the slot's one warp either way).
  logic qw_en_cd01h;
  assign qw_en_cd01h = x1v_cd01h[0] | x1v_cd01h[1];
  assign qwd_cd02h = !qw_en_cd01h ? qw_cd02h : x1v_cd01h[0] ? x1w_cd01h[0 +: WW] : x1w_cd01h[WW +: WW];
  always_ff @(posedge dec_core_clk) begin
    if (qw_en_cd01h) qw_cd02h <= qwd_cd02h;
  end

  // ---- Credits (D11 (7)): each channel slot's frees and drops -----------
  // E's frees are the first pop_cd02h of the six heads. The heads'
  // channel slots are flops, hq (NGD-1: cr_dst's rel_n by 15.5), from the
  // read pointer after this cycle over the channel slots after its writes;
  // pop's thermometer, popt, is a flop beside pop.
  // The clear frees every entry: each channel slot's count of them, occ,
  // is a flop. A cleared receiver's instruction is released beside either.
  logic [NQ-1:0] qchn_cd02h;         // the entries' channel slots after this cycle
  for (genvar k = 0; k < NQ; k++) begin : g_qchn
    assign qchn_cd02h[k] = qch_cd02h[k] ^ (qchw_cd02h[k] & (qchd_cd02h[k] ^ qch_cd02h[k]));
  end
  logic [NH-1:0] hqn_cd02h;          // next cycle's head i's channel slot
  for (genvar i = 0; i < NH; i++) begin : g_hqn
    always_comb begin
      hqn_cd02h[i] = 1'b0;
      for (int k = 0; k < NQ; k++)
        hqn_cd02h[i] = hqn_cd02h[i] | (rdon_cd02h[k] & qchn_cd02h[(k + i) % NQ]);
    end
  end
  // The heads move (rd_en: the reset, the clear, a free), or a write lands
  // among them or past them (xw): hqn is the heads' value at any of them.
  assign qa_en_cd02h = rd_en_cd02h | (xw_cd01h != '0) |
                       (qw_en_cd01h && cnt_cd02h < (QW + 1)'(NH));
  logic [NH-1:0] hq_cd02h;           // head i's channel slot
  always_ff @(posedge dec_core_clk) begin
    if (qa_en_cd02h) hq_cd02h <= hqn_cd02h;
  end
  localparam int OW = $clog2(D + 1);
  for (genvar j = 0; j < 2; j++) begin : g_cr
    /* verilator lint_off UNUSEDSIGNAL */
    logic crn_cd02h;
    /* verilator lint_on UNUSEDSIGNAL */
    logic [OW-1:0] occ_cd02h;        // entries of channel slot j held in the queue
    // E's frees of channel slot j (at most NH); the clear's count, occ
    // or occ plus one, beside it.
    logic [NH-1:0] pt_cd02h;         // head i is freed, and of slot j
    assign pt_cd02h = popt_cd02h & ((j == 1) ? hq_cd02h : ~hq_cd02h);
    logic xr_cd00h;                  // the clear takes this slot's receiver
    assign xr_cd00h = rv_cd00h[j] && xk_cd00h[j];
    logic [OW-1:0] ox_cd02h;         // slot j's credits held in X1 and the queue
    assign ox_cd02h = occ_cd02h + OW'(x1v_cd01h[j]);
    logic [2:0] pf_cd02h;            // E's frees
    always_comb begin
      pf_cd02h = '0;
      for (int i = 0; i < NH; i++) pf_cd02h = pf_cd02h + 3'(pt_cd02h[i]);
    end
    // The clear's release: slot j's credits in X1 and the queue, if it
    // takes the slot's warp, and its receiver's. ox sums X1's (D13 (12))
    // from flops beside the clear's test, so its sum stays two terms. The
    // slot's one warp: when the clear takes the receiver and not the
    // warp's held entries, none is held and E frees nothing.
    logic [OW-1:0] relk_cd02h;
    assign relk_cd02h = (kall_cd02h ? ox_cd02h : '0) + OW'(xr_cd00h);
    logic [OW-1:0] rel_cd02h;        // released this cycle
    assign rel_cd02h = (kall_cd02h | xr_cd00h) ? relk_cd02h : OW'(pf_cd02h);
    always_ff @(posedge dec_core_clk) begin
      if (qa_en_cd02h)
        occ_cd02h <= rst_r02h  ? '0 :
                     clr_cd02h ? OW'(xw_cd01h[j]) :
                                 occ_cd02h + OW'(xw_cd01h[j]) - OW'(pf_cd02h);
    end
    ccv_common_cr_dst #(
      .FLOPPED(1'b0), .PULSE(1'b0), .DEPTH(D), .WIDTH(1), .REL_MAX(D), .RET_MAX(1)
    ) u_cr (
      .clk(dec_core_clk), .rst_n(!rst_r02h),
      .valid_in(1'b0),
      .land_rel(drop_cd00h[j]),
      .land_hold(lv_cd00h[j] && !drop_cd00h[j]),
      .rel_n(rel_cd02h),
      .credit_o(fcr[j]),
      .credit_n(crn_cd02h)
    );
  end

  // ---- To dec_emit and dec_ctl ------------------------------------------
  // The selection's heads, their entries for dec_emit's flops at X2's edge
  // (D15 (1)): head i is the queue's entry rdi + i ((c1): an instruction
  // is offered only once written). Every select is a port copy: rdip.
  logic [NH*WE-1:0] qr_cd02h;          // the queue's entry rdi + i, at [i*WE +: WE]
  for (genvar i = 0; i < NH; i++) begin : g_hd
    always_comb begin
      qr_cd02h[i*WE +: WE] = '0;
      for (int k = 0; k < NQ; k++)
        qr_cd02h[i*WE +: WE] = qr_cd02h[i*WE +: WE] |
                               ({WE{rdip_cd02h[k]}} & q_cd02h[((k + i) % NQ)*WE +: WE]);
    end
    dec_entry_t qri_cd02h;
    assign qri_cd02h = qr_cd02h[i*WE +: WE];
    assign hd_cd02h[i*WE +: WE] = qr_cd02h[i*WE +: WE];
    assign hw_cd02h[i*WW +: WW] = qri_cd02h.u.warp_id;
  end
  if (NH != 2) begin : g_nh
    $error("dec_slot: the heads' entries follow dec_sel's h0 and h1 (DEC_NHS = 2)");
  end
  (* keep *) logic [QW:0] hc_cd02h;  // cnt's copy for the ports
  always_ff @(posedge dec_core_clk) begin
    if (qa_en_cd02h) hc_cd02h <= rst_r02h ? '0 : cnt_cd02h + (QW + 1)'(nw_cd01h) - npop_cd02h;
  end
  assign hcnt_cd02h = hc_cd02h;
  assign ne_cd02h = hc_cd02h != '0;

  // ---- Assertions ---------------------------------------------------------
  `CCV_ASSERT(dec_slot_pop_held, clr_cd02h || (QW + 1)'(pop_cd02h) <= cnt_cd02h)
  `CCV_ASSERT(dec_slot_depth, cnt_cd02h + (QW + 1)'(nw_cd01h) - npop_cd02h <= (QW + 1)'(NQ))
  `CCV_ASSERT(dec_slot_one_warp, !(qw_en_cd01h && cnt_cd02h != '0 && !clr_cd02h &&
              qw_cd02h != (x1v_cd01h[0] ? x1w_cd01h[0 +: WW] : x1w_cd01h[WW +: WW])))
  `CCV_ASSERT(dec_slot_x1_one_warp, !(x1v_cd01h[0] && x1v_cd01h[1] &&
              x1w_cd01h[0 +: WW] != x1w_cd01h[WW +: WW]))
  // Nothing E frees beside the clear's release of a receiver or X1 register.
  `CCV_ASSERT(dec_slot_rel_one, !((xk_cd00h & rv_cd00h) != '0 || (xq_cd01h & x1v_cd01h) != '0) ||
              clr_cd02h || pop_cd02h == '0)
  // Both receivers hold the slot's one warp, so the clear takes both or
  // neither (the queue write's enable relies on it).
  `CCV_ASSERT(dec_slot_rx_one_warp, !(rv_cd00h[0] && rv_cd00h[1] &&
              rw_cd00h[0 +: WW] != rw_cd00h[WW +: WW]))
  `CCV_ASSERT(dec_slot_copy, hc_cd02h == cnt_cd02h && qsi_cd02h == qso_cd02h)
  `CCV_ASSERT(dec_slot_scnt, scnt_cd02h <= cnt_cd02h)
  `CCV_ASSERT(dec_slot_kr, !kc_cd00h || (rv_cd00h & kr_cd00h) ==
              (rv_cd00h & {km_cd00h[rw_cd00h[WW +: WW]], km_cd00h[rw_cd00h[0 +: WW]]}))
  `CCV_ASSERT(dec_slot_kx, !kc_cd00h || (x1v_cd01h & kx_cd01h) ==
              (x1v_cd01h & {km_cd00h[x1w_cd01h[WW +: WW]], km_cd00h[x1w_cd01h[0 +: WW]]}))
  `CCV_ASSERT(dec_slot_kq, !kc_cd00h || cnt_cd02h == '0 || kq_cd02h == km_cd00h[qw_cd02h])
  `CCV_ASSERT(dec_slot_kxq, !kc_cd00h || (x1v_cd01h & kx_cd01h) == (x1v_cd01h & {2{kq_cd02h}}))
  `CCV_ASSERT(dec_slot_occ, !rstd_cr02h_n ||
              (QW + 1)'(g_cr[0].occ_cd02h) + (QW + 1)'(g_cr[1].occ_cd02h) == cnt_cd02h)

endmodule

`undef CCV_CLK
`undef CCV_RST
