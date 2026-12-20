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
  // and every tier-1 slot's four candidate maps, its none and its busy
  // term (each dec_slot's ports; this slot's own are read from its own
  // flops instead). The receiver selects each slot's map (DEC rev 77
  // (i), EI-33): slot k's candidate c at [(k*4 + c)*DEC_W_SM +: DEC_W_SM].
  input  logic [1:0]               sl_ptr_cd02h,
  input  logic [NO-1:0]            sl_cc_cd01h,
  input  logic [NT-1:0]            sl_flag_cd02h,
  input  logic [NT*NT-1:0]         sl_older_cd02h,
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [NT*4*DEC_W_SM-1:0] sl_sm_cd02h,
  input  logic [NT*DEC_NSN-1:0]    sl_smn_cd02h,
  input  logic [NT-1:0]            sl_bz_cd02h,
  /* verilator lint_on UNUSEDSIGNAL */
  // Each channel slot's credit return.
  output logic [1:0]               fcr,
  // To dec_emit and the other dec_slots: this slot's four candidate maps
  // (candidate c at [c*DEC_W_SM +: DEC_W_SM], straight from their flops),
  // whether it offers none (smn: a part placement's first cycle or the
  // clear) and its busy term (bz: the next selection may offer of it); to
  // dec_emit, its clear, head state and x_new (its busy and arrival terms).
  output logic [4*DEC_W_SM-1:0]    sm_cd02h,
  output logic [DEC_NSN-1:0]       smn_cd02h,
  output logic                     bz_cd02h,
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
  (* keep *) logic [1:0] lv_cd00h;   // kept, so it is not merged with its port copy (NGD-7)
  (* keep *) logic [1:0] lvp_cd00h;  // its copy for the ports (bz)
  (* keep *) logic kl_cd00h;
  (* keep *) logic kc_cd00h;      // the clear: kill_valid two cycles ago
  (* keep *) logic kcp_cd00h;   // its copy for the ports (NGD-7)
  (* keep *) logic kln_cd00h;   // kl's copies for nnf's kill term (its fanout apart from smf's):
  (* keep *) logic klm_cd00h;   // nnf 0-8 and 9-16
  always_ff @(posedge dec_core_clk) begin
    if (rst_r02h) begin
      lv_cd00h <= '0;
      lvp_cd00h <= '0;
      kl_cd00h <= 1'b0;
      kc_cd00h <= 1'b0;
      kcp_cd00h <= 1'b0;
      kln_cd00h <= 1'b0;
      klm_cd00h <= 1'b0;
    end else begin
      lv_cd00h <= fv;
      lvp_cd00h <= fv;
      kl_cd00h <= kill_valid;
      kln_cd00h <= kill_valid;
      klm_cd00h <= kill_valid;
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
  logic kws_cd01h;                   // kill_warp_mask[swd] (below)
  logic km_en_cd00h;
  assign km_en_cd00h = kl_cd00h;
  always_ff @(posedge dec_core_clk) begin
    if (km_en_cd00h) begin
      km_cd00h <= kill_warp_mask;
      kq_cd02h <= kws_cd01h;
      kr_cd00h <= {kill_warp_mask[lw_cd00h[WW +: WW]], kill_warp_mask[lw_cd00h[0 +: WW]]};
      kx_cd01h <= {kill_warp_mask[rw_cd00h[WW +: WW]], kill_warp_mask[rw_cd00h[0 +: WW]]};
      kqp_cd02h <= kws_cd01h;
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
  logic [2*24-1:0] rqv_cd00h;      // each receiver's word [23:0], its own copy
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
    // The payload; the word's bits ccv_op_slots reads ([23:0]) in two kept
    // registers of their own: rl, the register's, and rq, for the uops'
    // one-hot length (xhl) alone, so the decoders' fan is not on its path
    // (in one register with the payload, synthesis merges rq into it).
    ccv_fet_dec_instr_t r_cd00h;     // the word's [23:0] zero (rl holds them)
    (* keep *) logic [23:0] rl_cd00h;
    (* keep *) logic [23:0] rq_cd00h;
    ccv_fet_dec_instr_t fz_cd00h;
    always_comb begin
      fz_cd00h = fl_cd00h;
      fz_cd00h.instr[23:0] = '0;
    end
    always_ff @(posedge dec_core_clk) begin
      if (rp_en_cd00h) begin
        r_cd00h  <= fz_cd00h;
        rl_cd00h <= fl_cd00h.instr[23:0];
        rq_cd00h <= fl_cd00h.instr[23:0];
      end
    end
    ccv_fet_dec_instr_t rr_cd00h;
    always_comb begin
      rr_cd00h = r_cd00h;
      rr_cd00h.instr[23:0] = rl_cd00h;
    end
    assign rp_cd00h[j*WF +: WF] = rr_cd00h;
    assign rqv_cd00h[j*24 +: 24] = rq_cd00h;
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
  // The kill names the slot's warp: kill_warp_mask (late, at 13) through
  // swd's one-hot (early, from flops) as an and-or, not a mux on swd.
  logic [NW-1:0] swo_cd01h;
  assign swo_cd01h = NW'(1) << swd_cd01h;
  assign kws_cd01h = (swo_cd01h & kill_warp_mask) != '0;
  `CCV_ASSERT(dec_slot_kws, kws_cd01h == kill_warp_mask[swd_cd01h])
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
  (* keep *) logic [1:0] x1vh_cd01h;  // and for the head state's rows (pn)
  (* keep *) logic [1:0] x1r_cd01h;   // and for the candidates' offered rows
  (* keep *) logic [1:0] x1q_cd01h;   // (candidate 1's: x1r for 0)
  (* keep *) logic [1:0] x1y_cd01h;   // the rows' flops' (crw): no map's
  (* keep *) logic [1:0] x1t_cd01h;   // (candidate 2's)
  (* keep *) logic [1:0] x1u_cd01h;   // (candidate 3's)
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
    // The slots from the receiver's copy of the word (rq; ccv_op_slots
    // reads [23:0] alone), so the word's own flops (rl) drive the decode
    // alone (both from rl: its predecode drove 21, and X1's slots 25.0).
    ccv_op_slots_t slq_cd00h;
    assign slq_cd00h = ccv_op_slots($bits(f_cd00h.instr)'(rqv_cd00h[j*24 +: 24]));
    assign sl_cd00h = slq_cd00h;
    `CCV_ASSERT(dec_slot_slq, !rv_cd00h[j] || (rqv_cd00h[j*24 +: 24] == f_cd00h.instr[23:0] &&
                                               slq_cd00h == ccv_op_slots(f_cd00h.instr)))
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
    (* keep *) logic [$bits(sl_cd00h.slots)-1:0] xis_cd01h;
    (* keep *) logic xif_cd01h;
    // The uops' one-hot length as the selection's candidates read it
    // (dec_hd_of's l: 1 if a fault, else the slots), made at X0: X1's
    // rows go straight into the step maps (EI-27).
    (* keep *) logic [DEC_NL-1:0] xhl_cd01h;
    (* keep *) logic xhp_cd01h;          // the pair bit (xpn's): its length's match,
    (* keep *) logic xhg_cd01h;          // and the rest with legal (the decode's latest
                                         // fields, each its own flop: X1 ANDs them)
    (* keep *) logic xpa_cd01h;          // xhp's copies, one per group of the maps'
    (* keep *) logic xpb_cd01h;          // lanes past the first (NPG, below)
    (* keep *) logic xpc_cd01h;
    logic [4:0] xhn_cd00h;
    assign xhn_cd00h = f_cd00h.fetch_fault ? 5'd1 : 5'(slq_cd00h.slots);
    // xhl per slot kind (FA rev 171 (1), DEC rev 88): a word's slots are
    // its predecode entry's rule, one of 1, 2 or a mask field's popcount
    // (pmask4's [14:11] or the regmask's [23:8], 1 when empty; gen-ops'
    // ccv_op_slots). Each popcount goes to its one-hot straight away, and
    // the kind picks among the one-hots, so no OR over the entries sits
    // between a popcount and its compare. The kind is ccv_op_slots itself on
    // the word's predecode bits [10:0] with every mask bit above them set
    // (synthesis folds the rest): a const rule gives 1 or 2, pmask4's
    // popcount 4, the regmask's 13 or more. The cone is gen-ops' own
    // (params/ops.json), so an ops append needs no edit here;
    // dec_slot_xhk holds the result to xhn every cycle.
    localparam logic [23:0] DEC_PM0 = 24'h007800;   // pmask4, [14:11]
    localparam logic [23:0] DEC_PM1 = 24'hffff00;   // the regmask, [23:8]
    logic [23:0] xkw_cd00h;
    ccv_op_slots_t xks_cd00h;
    logic xk1_cd00h, xk0_cd00h, xk2_cd00h;
    logic [DEC_NL-1:0] xo1_cd00h, xo0_cd00h, xhk_cd00h;
    assign xkw_cd00h = {13'h1fff, rqv_cd00h[j*24 +: 11]};
    assign xks_cd00h = ccv_op_slots($bits(f_cd00h.instr)'(xkw_cd00h));
    assign xk1_cd00h = xks_cd00h.slots >= 5'd13;
    assign xk0_cd00h = xks_cd00h.slots == 5'd4;
    assign xk2_cd00h = xks_cd00h.slots == 5'd2;
    assign xo1_cd00h = dec_ohc(5'($countones(rqv_cd00h[j*24 +: 24] & DEC_PM1)));
    assign xo0_cd00h = dec_ohc(5'($countones(rqv_cd00h[j*24 +: 24] & DEC_PM0)));
    always_comb begin
      xhk_cd00h = DEC_NL'(1);
      if (f_cd00h.fetch_fault) xhk_cd00h = DEC_NL'(1);
      else if (xk1_cd00h)      xhk_cd00h = xo1_cd00h;
      else if (xk0_cd00h)      xhk_cd00h = xo0_cd00h;
      else if (xk2_cd00h)      xhk_cd00h = DEC_NL'(2);
    end
    `CCV_ASSERT(dec_slot_xhk, !rv_cd00h[j] || xhk_cd00h == dec_ohc(xhn_cd00h))
    logic xhpn_cd00h, xhgn_cd00h;
    // The length's match as one OR per length of the hits of the
    // encodings whose bytes are that length's, the length choosing. Only
    // the opcodes xhg admits (class atomic, chw not 2) are in it: X1 ANDs
    // the two, so every other opcode's pair bit is zero either way, and the
    // OR reads a few hits, not the decoded bytes (dec_slot_xhp holds it to
    // the decode's own bytes).
    localparam int NLEN = 1 << $bits(f_cd00h.length);
    localparam int WBY = $bits(d_cd00h.bytes) + 1;
    logic [NLEN-1:0] xbm_cd00h;
    always_comb begin
      xbm_cd00h = '0;
      for (int l = 0; l < NLEN; l++)
        for (int o = 1; o < N_OPS + 1; o++)
          if (ccv_op_attr(W_OPCODE'(o)).cls == CLS_ATOMIC &&
              ccv_op_attr(W_OPCODE'(o)).chw != 2'd2 &&
              {1'b0, ccv_op_enc(W_OPCODE'(o)).bytes} == WBY'(2*l + 2))
            xbm_cd00h[l] = xbm_cd00h[l] ||
                ((f_cd00h.instr & ccv_op_enc(W_OPCODE'(o)).mask) == ccv_op_enc(W_OPCODE'(o)).value);
    end
    assign xhpn_cd00h = xbm_cd00h[f_cd00h.length];
    // The rest: the hit's operand ranges and no fault. xhp's OR reads only
    // the encodings of class atomic with chw not 2, so with it the hit
    // (one at most: hit_multi is never set, by gen-ops) is one of those.
    assign xhgn_cd00h = d_cd00h.range_ok && !f_cd00h.fetch_fault;
    `CCV_ASSERT(dec_slot_xhp, !rv_cd00h[j] || (xhpn_cd00h && xhgn_cd00h) ==
                ({1'b0, d_cd00h.bytes} == WBY'(2 * f_cd00h.length + 2) &&
                 d_cd00h.legal && !f_cd00h.fetch_fault &&
                 d_cd00h.attr.chw != 2'd2 && d_cd00h.attr.cls == CLS_ATOMIC))
    (* keep *) logic xdg_cd01h;
    (* keep *) logic [2:0] xdb_cd01h;
    (* keep *) logic [1:0] xdc_cd01h;
    (* keep *) logic [3:0] xda_cd01h;
    (* keep *) logic [$bits(sl_cd00h.slots)-1:0] xds_cd01h;
    (* keep *) logic xdf_cd01h;
    (* keep *) logic [$bits(f_cd00h.length)-1:0] xdl_cd01h;
    // The index list's X1 half (D15 (2)): the raw mask fields, CHWIDTH_MULTI's
    // instr[23:8] and a predicate transfer's instr[14:11], and the former's
    // nibbles' prefix popcounts, beside ccv_op_dec.
    logic [15:0] xlm_cd01h;
    logic [3:0] xlp_cd01h;
    logic [10:0] xlc_cd01h;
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
        xis_cd01h <= sl_cd00h.slots;
        xif_cd01h <= f_cd00h.fetch_fault;
        xhl_cd01h <= xhk_cd00h;
        xhp_cd01h <= xhpn_cd00h;
        xpa_cd01h <= xhpn_cd00h;
        xpb_cd01h <= xhpn_cd00h;
        xpc_cd01h <= xhpn_cd00h;
        xhg_cd01h <= xhgn_cd00h;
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
    if (rst_r02h) x1vh_cd01h <= '0;
    else          x1vh_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1r_cd01h <= '0;
    else          x1r_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1q_cd01h <= '0;
    else          x1q_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1y_cd01h <= '0;
    else          x1y_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1t_cd01h <= '0;
    else          x1t_cd01h <= rv_cd00h & ~xk_cd00h;
    if (rst_r02h) x1u_cd01h <= '0;
    else          x1u_cd01h <= rv_cd00h & ~xk_cd00h;
  end

  logic [QW-1:0] wp_cd02h;             // the write pointer
  (* keep *) logic [NQ-1:0] wph_cd02h; // its one-hot copy, for the head state's rows (pn)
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
  // kc && kq as flops, from kl's cycle (both load there): three copies,
  // for the step maps' select, the head state and the rest, and two for
  // the selection's no-offer, this module's and the ports' (the clear's
  // fanout off the maps' path; EI-27).
  // Each its own register: the bits of one vector merge into one flop.
  (* keep *) logic kal0_cd02h, kal1_cd02h, kal2_cd02h, kal3_cd02h, kal4_cd02h;
  always_ff @(posedge dec_core_clk) begin
    kal0_cd02h <= !rst_r02h && kl_cd00h && kws_cd01h;
    kal1_cd02h <= !rst_r02h && kl_cd00h && kws_cd01h;
    kal2_cd02h <= !rst_r02h && kl_cd00h && kws_cd01h;
    kal3_cd02h <= !rst_r02h && kl_cd00h && kws_cd01h;
    kal4_cd02h <= !rst_r02h && kl_cd00h && kws_cd01h;
  end
  logic [4:0] kal_cd02h;
  assign kal_cd02h = {kal4_cd02h, kal3_cd02h, kal2_cd02h, kal1_cd02h, kal0_cd02h};
  `CCV_ASSERT(dec_slot_kal, kal_cd02h == {5{kc_cd00h && kq_cd02h}})
  logic kall_cd02h;
  assign kall_cd02h = kal_cd02h[2];

  // Where each write goes: slot 2s first (the stream's program order),
  // from a decode of the write pointer. An entry is written on the
  // receiver's valid alone, kill or not: both receivers hold the slot's one
  // warp, so the clear takes both or neither, and a cleared write lands
  // past the write pointer, which does not move for it (CG-2: the enable
  // stays clear of the kill mask's warp select).
  logic [NQ-1:0] wpe_cd02h;          // wp == k
  `CCV_ASSERT(dec_slot_wph, wph_cd02h == NQ'(1) << wp_cd02h)
  for (genvar k = 0; k < NQ; k++) begin : g_wpe
    assign wpe_cd02h[k] = wp_cd02h == QW'(k);
  end

  logic [NQ*WE-1:0] q_cd02h;           // entry k at [k*WE +: WE]
  logic [NQ*6-1:0] qpv_cd02h;          // entry k's {pair, uops}, its own register, at [6*k +: 6]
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
    assign qpv_cd02h[k*6 +: 6] = qp_cd02h;
  end

  // ---- x_new (D13 (6), (12)): X1's instructions, for the selection ----
  // From X1's registers: the uops FET charged (dec_x's n) and the pair bit
  // (dec_x's ATOM or CAS kind: a legal atomic that is no chwidth.multi).
  logic [1:0] nw_cd01h;
  assign nw_cd01h = 2'(xw_cd01h[0]) + 2'(xw_cd01h[1]);
  dec_xn_t xnp_cd01h;
  for (genvar j = 0; j < 2; j++) begin : g_xn
    assign xpn_cd01h[6*j +: 5] = g_x[j].xif_cd01h ? 5'd1 : 5'(g_x[j].xis_cd01h);
    assign xpn_cd01h[6*j + 5]  = g_x[j].xhp_cd01h && g_x[j].xhg_cd01h;
    // pn's registers hold dec_x's kind and n (qp, g_q).
    dec_entry_t xd_cd01h;
    assign xd_cd01h = xe_cd01h[j*WE +: WE];
    `CCV_ASSERT(dec_slot_xpn, !x1v_cd01h[j] || xpn_cd01h[6*j +: 6] ==
                {xd_cd01h.kind == DEC_DK_ATOM || xd_cd01h.kind == DEC_DK_CAS, xd_cd01h.n})
  end
  // The selection copy's own x_new, from the registers inside.
  dec_xn_t xni_cd01h;
  assign xni_cd01h.x0 = '{pr: g_x[0].xhp_cd01h && g_x[0].xhg_cd01h, lb: xpn_cd01h[4:0], l: g_x[0].xhl_cd01h};
  assign xni_cd01h.x1 = '{pr: g_x[1].xhp_cd01h && g_x[1].xhg_cd01h, lb: xpn_cd01h[10:6], l: g_x[1].xhl_cd01h};
  localparam int NPG = 4;          // groups of the maps' lanes (their pair bits' copies)
  // X1's pair bits per group of the maps' lanes (dec_crpr's xp): group 0's
  // xni's, the rest from xhp's copies.
  logic [2*NPG-1:0] xpv_cd01h;
  assign xpv_cd01h = {g_x[1].xpc_cd01h && g_x[1].xhg_cd01h, g_x[0].xpc_cd01h && g_x[0].xhg_cd01h,
                      g_x[1].xpb_cd01h && g_x[1].xhg_cd01h, g_x[0].xpb_cd01h && g_x[0].xhg_cd01h,
                      g_x[1].xpa_cd01h && g_x[1].xhg_cd01h, g_x[0].xpa_cd01h && g_x[0].xhg_cd01h,
                      xni_cd01h.x1.pr, xni_cd01h.x0.pr};
  `CCV_ASSERT(dec_slot_xpv, g_x[0].xpa_cd01h == g_x[0].xhp_cd01h && g_x[0].xpb_cd01h == g_x[0].xhp_cd01h &&
                            g_x[0].xpc_cd01h == g_x[0].xhp_cd01h && g_x[1].xpa_cd01h == g_x[1].xhp_cd01h &&
                            g_x[1].xpb_cd01h == g_x[1].xhp_cd01h && g_x[1].xpc_cd01h == g_x[1].xhp_cd01h)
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

  // ---- The selection copy (D13 (6), D14 (3) (c1), EI-27 (2)) ----------
  // The head state, two copies, each (* keep *): one this module's, one
  // the ports'. It is a cycle late (EI-27 (2), FA's D15 rev 75): at a
  // selection's cycle it holds the selection's view after the pop of the
  // cycle before last, the first six unselected entries (rows) from rdi,
  // their pair bits and uops, and row 0's cursor. The last pop (pso, a
  // flop) shifts it for the maps, and the cycle after a selection applies
  // that selection's pop (the head state's update, below).
  (* keep *) dec_qh_t qsi_cd02h;
  (* keep *) dec_qh_t qso_cd02h;
  (* keep *) logic [5:0] qsc_cd02h;   // qsi.c's copy for the candidates' offered rows
  (* keep *) logic [5:0] qsd_cd02h;   // (candidate 1's: qsc for 0)
  (* keep *) logic [5:0] qse_cd02h;   // (candidate 2's)
  (* keep *) logic [5:0] qsf_cd02h;   // (candidate 3's)
  (* keep *) logic [5:0] qsw_cd02h;   // the rows' flops' (crw), so no map's row
                                      // bit drives them too (fo17)
  // The rows' pair bits again, a copy per group of the maps' lanes past the
  // first (qsi's own): each group's row pair bits, made from its own flops
  // (these, and X1's xpa to xpc), drive its lanes' steps alone (DEC rev 83:
  // each pair bit drives 16 or fewer; the one bit drove 56).
  (* keep *) logic [5:0] hpa_cd02h;
  (* keep *) logic [5:0] hpb_cd02h;
  (* keep *) logic [5:0] hpc_cd02h;
  // The selection's outcome for this slot, flopped at its edge (each
  // select's copies, this module's and the ports'): its pop (pso,
  // one-hot; psc, the maps' copy; pss, the cursors'), whether it placed a
  // crack in part (pti: the slot offers nothing the cycle after, and its
  // maps then are none, so nothing the cycle after that either), its start
  // (stf) and its map's next cursor and head that stays from each start
  // (sof, read only after a part placement).
  (* keep *) logic [2:0] pso_cd02h;
  (* keep *) logic [2:0] psp_cd02h;
  (* keep *) logic [2:0] psc_cd02h;
  (* keep *) logic [2:0] psd_cd02h;  // psc's for candidate 1 (psc: 0)
  (* keep *) logic [2:0] pse_cd02h;  // for candidate 2
  (* keep *) logic [2:0] psf_cd02h;  // for candidate 3
  (* keep *) logic [2:0] psw_cd02h;  // for the rows' flops (crw)
  (* keep *) logic [2:0] pss_cd02h;
  (* keep *) logic pti_cd02h;
  (* keep *) logic ptp_cd02h;
  (* keep *) logic ptz_cd02h;          // pti's copy for the maps' none-load
  logic [DEC_NP-1:0] stf_cd02h;
  logic [DEC_NP*4-1:0] scp_cd02h;    // sof's cursors
  logic [DEC_NP*6-1:0] slp_cd02h;    // and heads that stay
  // The ports' view of the head state past the last pop: dec_emit reads
  // its counts (c) alone.
  dec_qs_t qsv_cd02h;
  always_comb begin
    qsv_cd02h = '0;
    for (int p = 0; p < 3; p++)
      qsv_cd02h.c = qsv_cd02h.c | ({4{psp_cd02h[p]}} & qso_cd02h.c[p +: 4]);
  end
  assign qs_cd02h = qsv_cd02h;
  // The busy term dec_emit ORs over the slots (its bz), this slot's alone,
  // with its leads (lv): for the receivers' copies of this slot's pop and
  // flag (DEC rev 77 (i)), the next selection may offer of this slot only
  // if it is set; and for their tables, the selection after it may offer
  // of any slot only if some slot's is set (a lead lands, then X1 writes).
  assign bz_cd02h = qsv_cd02h.c[0] | (xwp_cd01h != '0) | (rvp_cd00h != '0) | (lvp_cd00h != '0);

  // The maps, a cycle early (X1's cycle for the selection at X2). The rows
  // the next selection may offer: the head state's past the last pop,
  // then x_new's, which X2 writes at this cycle's end ((c1): offered the
  // cycle after). Each candidate of this cycle's pop p offers rows p and
  // p + 1: row 0 with its cursor (p = 0), else whole. The clear this cycle
  // offers nothing. The credit tables are the conservative view's for the
  // next cycle (dec_emit's cc), flopped for the composition then.
  dec_ct_t ctn_cd01h;
  assign ctn_cd01h = dec_ct(sl_cc_cd01h);
  // The head state past the last pop (psc), as the maps read it: four
  // rows, their counts, row 0's cursor (a row past a pop is whole).
  function automatic dec_qs_t dec_qview(input dec_qh_t q, input logic [2:0] ps);
    dec_qs_t v;
    logic [6*DEC_W_HD-1:0] qh;
    logic [4*DEC_W_HD-1:0] vh;
    qh = {q.h5, q.h4, q.h3, q.h2, q.h1, q.h0};
    v = '0;
    vh = '0;
    for (int p = 0; p < 3; p++) begin
      v.c = v.c | ({4{ps[p]}} & q.c[p +: 4]);
      vh = vh | ({4*DEC_W_HD{ps[p]}} & qh[p*DEC_W_HD +: 4*DEC_W_HD]);
    end
    v.cur = {4{ps[0]}} & q.cur;
    {v.h3, v.h2, v.h1, v.h0} = vh;
    return v;
  endfunction
  function automatic logic [5:0] dec_qpr(input dec_qh_t q);
    return {q.h5.pr, q.h4.pr, q.h3.pr, q.h2.pr, q.h1.pr, q.h0.pr};
  endfunction
  // The candidates' rows: rows 0 to 3 (the head state's, then x_new's:
  // decoder 0's first, of those written), each offered or not, and row
  // 0's cursor. The four candidates read them: 0 (pop 0), 1 (pop 0, its
  // pair flagged), 2 (pop 1), 3 (pop 2). Functions, so the candidates and
  // their flops, read only by flops, read the head state as the state
  // they update (CCV-L23's D side).
  localparam int W_CR = 4*DEC_W_HD + 8;
  // Rows 0 to 3 offered: held, or X1's that X2 writes this cycle (xw).
  function automatic logic [3:0] dec_rv(input dec_qs_t qs, input logic [1:0] xw);
    logic [4:0] ce;                  // ce[r]: r or more rows held
    logic [5:0] ce2;                 // ce2[r]: r - 1 or more
    logic [3:0] rv;
    ce = {qs.c, 1'b1};
    ce2 = {qs.c, 2'b11};
    for (int r = 0; r < 4; r++)
      rv[r] = qs.c[r] || (ce[r] && xw != '0) || (ce2[r] && xw == 2'b11);
    return rv;
  endfunction
  // The rows past each pop at once: each row an and-or of its five
  // sources (rows r to r + 2 of the head state, X1's two), its selects
  // from the pop (ps), the counts (qc) and X1's valids (xw), apart from
  // the data; the offered rows (rvs) apart, from their own flops' copies.
  function automatic logic [W_CR-1:0] dec_crows(input dec_qh_t q, input logic [2:0] ps,
                                                input logic kall, input logic [3:0] rvs,
                                                input logic [5:0] qc, input logic [1:0] xw,
                                                input dec_hd_t x0, input dec_hd_t x1);
    logic [6*DEC_W_HD-1:0] qh;
    dec_hd_t rw [4];
    logic [2:0] sq;                  // row r takes head-state row p + r
    logic sxa, sxb;                  // it takes X1's x0, X1's x1
    logic ce;
    qh = {q.h5, q.h4, q.h3, q.h2, q.h1, q.h0};
    for (int r = 0; r < 4; r++) begin
      sxa = 1'b0;
      sxb = 1'b0;
      for (int p = 0; p < 3; p++) begin
        ce = (r == 0) ? 1'b1 : qc[(p + r == 0) ? 0 : p + r - 1];
        sq[p] = ps[p] && qc[p + r];
        sxa = sxa | (ps[p] && !qc[p + r] && ce && xw[0]);
        sxb = sxb | (ps[p] && !qc[p + r] && !(ce && xw[0]));
      end
      rw[r] = ({DEC_W_HD{sxa}} & x0) | ({DEC_W_HD{sxb}} & x1);
      for (int p = 0; p < 3; p++)
        rw[r] = rw[r] | ({DEC_W_HD{sq[p]}} & qh[(p + r)*DEC_W_HD +: DEC_W_HD]);
    end
    return {{4{ps[0] && qc[0]}} & q.cur, {4{!kall}} & rvs, rw[3], rw[2], rw[1], rw[0]};
  endfunction
  // The rows' pair bits per group of the maps' lanes: row r's for group g
  // at [g*4 + r], from the rows as dec_crows makes them with group g's
  // pair bits (qp: the six rows', xp: X1's two, each group's at [g*6],
  // [g*2]). The selects are the rows' own; only the pair bits differ.
  function automatic logic [4*NPG-1:0] dec_crpr(input dec_qh_t q, input logic [6*NPG-1:0] qp,
                                               input logic [2*NPG-1:0] xp, input logic [2:0] ps,
                                               input logic [3:0] rvs, input logic [5:0] qc,
                                               input logic [1:0] xw, input dec_hd_t x0,
                                               input dec_hd_t x1);
    logic [4*NPG-1:0] r;
    logic [W_CR-1:0] cr;
    dec_qh_t qg;
    dec_hd_t x0g, x1g, hr;
    for (int g = 0; g < NPG; g++) begin
      qg = q;
      {qg.h5.pr, qg.h4.pr, qg.h3.pr, qg.h2.pr, qg.h1.pr, qg.h0.pr} = qp[g*6 +: 6];
      x0g = x0;
      x0g.pr = xp[g*2];
      x1g = x1;
      x1g.pr = xp[g*2 + 1];
      cr = dec_crows(qg, ps, 1'b0, rvs, qc, xw, x0g, x1g);
      for (int rr = 0; rr < 4; rr++) begin
        hr = cr[rr*DEC_W_HD +: DEC_W_HD];
        r[g*4 + rr] = hr.pr;
      end
    end
    return r;
  endfunction
  // Candidate c's map inputs from the rows.
  typedef struct packed {
    dec_hd_t    h0;
    dec_hd_t    h1;
    logic       v0;
    logic       v1;
    logic [3:0] cu;
    logic       f;
  } dec_cin_t;
  // The rows' pair bits, row r's at [r].
  function automatic logic [3:0] dec_crp4(input logic [W_CR-1:0] cr);
    logic [3:0] r;
    for (int rr = 0; rr < 4; rr++) r[rr] = cr[rr*DEC_W_HD + DEC_W_HD - 1];
    return r;
  endfunction
  function automatic dec_cin_t dec_cin(input logic [W_CR-1:0] cr, input int c);
    dec_cin_t r;
    logic [3:0] rv;
    rv = cr[4*DEC_W_HD +: 4];
    r.h0 = cr[(c < 2 ? 0 : c - 1)*DEC_W_HD +: DEC_W_HD];
    r.h1 = cr[(c < 2 ? 1 : c)*DEC_W_HD +: DEC_W_HD];
    r.v0 = rv[c < 2 ? 0 : c - 1];
    r.v1 = rv[c < 2 ? 1 : c];
    r.cu = (c < 2) ? cr[4*DEC_W_HD + 4 +: 4] : '0;
    r.f = c == 1;
    return r;
  endfunction
  // A candidate's step map and its part bits (the map's pt; the rest of
  // its o, the cycle after, from the rows' flops).
  localparam int W_CM = DEC_W_SM + DEC_NP;
  // Each lane q's steps read its group's pair bits (rp: row r's for
  // group g at [g*4 + r], dec_crpr).
  function automatic logic [4*W_CM-1:0] dec_cands(input dec_ct_t ct, input logic [W_CR-1:0] cr,
                                                  input logic [4*NPG-1:0] rp);
    logic [4*W_CM-1:0] r;
    dec_cin_t ci;
    dec_smo_t mo;
    logic [DEC_NP-1:0] p0v, p1v;
    for (int c = 0; c < 4; c++) begin
      ci = dec_cin(cr, c);
      for (int q = 0; q < DEC_NP; q++) begin
        p0v[q] = rp[(q*NPG/DEC_NP)*4 + (c < 2 ? 0 : c - 1)];
        p1v[q] = rp[(q*NPG/DEC_NP)*4 + (c < 2 ? 1 : c)];
      end
      mo = dec_map_g(ct, ci.h0, ci.h1, p0v, p1v, ci.v0, {DEC_NP{ci.v0}}, ci.v1, ci.cu, ci.f);
      r[c*W_CM +: W_CM] = {mo.o.pt, mo.m};
    end
    return r;
  endfunction
  // The four candidates from four sets of rows, equal but for their
  // copies' flops: candidate c from the c-th (each set's fan its map's).
  function automatic logic [4*W_CM-1:0] dec_cands4(input dec_ct_t ct, input logic [W_CR-1:0] a,
                                                   input logic [W_CR-1:0] b, input logic [W_CR-1:0] c,
                                                   input logic [W_CR-1:0] d,
                                                   input logic [4*NPG-1:0] ra, input logic [4*NPG-1:0] rb,
                                                   input logic [4*NPG-1:0] rc, input logic [4*NPG-1:0] rd);
    logic [4*W_CM-1:0] ca, cb, cc, cd;
    ca = dec_cands(ct, a, ra);
    cb = dec_cands(ct, b, rb);
    cc = dec_cands(ct, c, rc);
    cd = dec_cands(ct, d, rd);
    return {cd[4*W_CM-1:3*W_CM], cc[3*W_CM-1:2*W_CM], cb[2*W_CM-1:W_CM], ca[W_CM-1:0]};
  endfunction
  // The clear selects the cleared rows and maps at the end, off the maps'
  // path: under kall every row goes (X1's rows too, dec_slot_kxq), and
  // without it X1's kept rows are its valid ones (xw is x1v, dec_slot_xwv).
  logic [W_CR-1:0] crn_cd01h;
  logic [4*W_CM-1:0] cmn_cd01h;
  // The offered rows past the pop: the rows' valids are the maps' widest
  // fan, so they come from their own copies of the counts (qsc), X1's
  // valids (x1r), each kept, and the pop (psc), for candidate 0; and
  // again from a set per candidate (1: qsd, x1q, psd; 2: qse, x1t, pse;
  // 3: qsf, x1u, psf), each set's fan its candidate's map alone.
  function automatic logic [3:0] dec_rvp(input logic [5:0] qcv, input logic [2:0] ps,
                                         input logic [1:0] xr);
    dec_qh_t qc;
    logic [3:0] r;
    qc = '0;
    qc.c = qcv;
    r = '0;
    for (int p = 0; p < 3; p++)
      r = r | ({4{ps[p]}} & dec_rv(dec_qview(qc, 3'b001 << p), xr));
    return r;
  endfunction
  logic [3:0] rvs_cd02h, rvt_cd02h, rvu_cd02h, rvw_cd02h, rvx_cd02h;
  assign rvx_cd02h = dec_rvp(qsw_cd02h, psw_cd02h, x1y_cd01h);
  `CCV_ASSERT(dec_slot_rvx, qsw_cd02h == qsc_cd02h && psw_cd02h == psc_cd02h && x1y_cd01h == x1r_cd01h)
  assign rvs_cd02h = dec_rvp(qsc_cd02h, psc_cd02h, x1r_cd01h);
  assign rvt_cd02h = dec_rvp(qsd_cd02h, psd_cd02h, x1q_cd01h);
  assign rvu_cd02h = dec_rvp(qse_cd02h, pse_cd02h, x1t_cd01h);
  assign rvw_cd02h = dec_rvp(qsf_cd02h, psf_cd02h, x1u_cd01h);
  `CCV_ASSERT(dec_slot_rvs, qsc_cd02h == qsi_cd02h.c && x1r_cd01h == x1v_cd01h &&
                             ptz_cd02h == pti_cd02h && qsd_cd02h == qsc_cd02h &&
                             x1q_cd01h == x1r_cd01h && psd_cd02h == psc_cd02h &&
                             qse_cd02h == qsc_cd02h && qsf_cd02h == qsc_cd02h &&
                             x1t_cd01h == x1r_cd01h && x1u_cd01h == x1r_cd01h &&
                             pse_cd02h == psc_cd02h && psf_cd02h == psc_cd02h)
  `CCV_ASSERT(dec_slot_xwv, kall_cd02h || xw_cd01h == x1v_cd01h)
  // The rows for the rows' flops (crw), from their own set of copies
  // (psw, qsw, x1w): no candidate's map reads them, so a map's row bit
  // drives its map alone (16; with crw0 it drove 17), and each row bit
  // here drives the four crw copies and the pair-bit copies (cwp).
  always_comb begin
    crn_cd01h = kal_cd02h[0] ? dec_crows(qsi_cd02h, psw_cd02h, 1'b1, rvx_cd02h, qsw_cd02h, x1y_cd01h, xni_cd01h.x0, xni_cd01h.x1)
                             : dec_crows(qsi_cd02h, psw_cd02h, 1'b0, rvx_cd02h, qsw_cd02h, x1y_cd01h, xni_cd01h.x0, xni_cd01h.x1);
  end
  // The head state's pair bits per group (dec_crpr's qp): group 0's qsi's.
  logic [6*NPG-1:0] hpv_cd02h;
  assign hpv_cd02h = {hpc_cd02h, hpb_cd02h, hpa_cd02h, dec_qpr(qsi_cd02h)};
  `CCV_ASSERT(dec_slot_hpv, hpv_cd02h == {NPG{dec_qpr(qsi_cd02h)}})
  always_comb begin
    cmn_cd01h = kal_cd02h[0] ?
        dec_cands4(ctn_cd01h,
                   dec_crows(qsi_cd02h, psc_cd02h, 1'b1, rvs_cd02h, qsc_cd02h, x1r_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, psd_cd02h, 1'b1, rvt_cd02h, qsd_cd02h, x1q_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, pse_cd02h, 1'b1, rvu_cd02h, qse_cd02h, x1t_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, psf_cd02h, 1'b1, rvw_cd02h, qsf_cd02h, x1u_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psc_cd02h, rvs_cd02h, qsc_cd02h, x1r_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psd_cd02h, rvt_cd02h, qsd_cd02h, x1q_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, pse_cd02h, rvu_cd02h, qse_cd02h, x1t_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psf_cd02h, rvw_cd02h, qsf_cd02h, x1u_cd01h, xni_cd01h.x0, xni_cd01h.x1)) :
        dec_cands4(ctn_cd01h,
                   dec_crows(qsi_cd02h, psc_cd02h, 1'b0, rvs_cd02h, qsc_cd02h, x1r_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, psd_cd02h, 1'b0, rvt_cd02h, qsd_cd02h, x1q_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, pse_cd02h, 1'b0, rvu_cd02h, qse_cd02h, x1t_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crows(qsi_cd02h, psf_cd02h, 1'b0, rvw_cd02h, qsf_cd02h, x1u_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psc_cd02h, rvs_cd02h, qsc_cd02h, x1r_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psd_cd02h, rvt_cd02h, qsd_cd02h, x1q_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, pse_cd02h, rvu_cd02h, qse_cd02h, x1t_cd01h, xni_cd01h.x0, xni_cd01h.x1),
                   dec_crpr(qsi_cd02h, hpv_cd02h, xpv_cd01h, psf_cd02h, rvw_cd02h, qsf_cd02h, x1u_cd01h, xni_cd01h.x0, xni_cd01h.x1));
  end
  // Their flops, two copies of the maps: this module's (the map and its
  // part bits) and the ports' (the map); and the rows, for the chosen
  // candidate's cursors and heads that stay at the selection's cycle. One
  // gate, enabled while the slot offers anything or may, and a cycle
  // after (the maps of an empty slot).
  (* keep *) logic [W_CM-1:0] cmi_cd02h [4];
  (* keep *) dec_sm_t cmp_cd02h [4];
  // The rows, a kept copy per candidate (separate registers: a kept
  // vector's bits with one D merge), each read by its candidate's map alone.
  (* keep *) logic [W_CR-1:0] crw0_cd02h;
  (* keep *) logic [W_CR-1:0] crw1_cd02h;
  (* keep *) logic [W_CR-1:0] crw2_cd02h;
  (* keep *) logic [W_CR-1:0] crw3_cd02h;
  // Each candidate's offer of head 0 (its rows' v0) again, for X2's o: the
  // rows' bit for starts 0 to 2, cva's for 3 and 4, cvb's for 5 and 6 (the
  // one bit drove 33).
  // Each candidate's rows' pair bits again, per group of X2's map lanes
  // past the first (crw's own): row r's for group g at [(g - 1)*4 + r]
  // (DEC rev 84: crw0's row pair bit drove 58, and 53 through its
  // inverter, into X2's o).
  (* keep *) logic [4*(NPG-1)-1:0] cwp0_cd02h;
  (* keep *) logic [4*(NPG-1)-1:0] cwp1_cd02h;
  (* keep *) logic [4*(NPG-1)-1:0] cwp2_cd02h;
  (* keep *) logic [4*(NPG-1)-1:0] cwp3_cd02h;
  (* keep *) logic [3:0] cva_cd02h;
  (* keep *) logic [3:0] cvb_cd02h;
  dec_ct_t ctq_cd02h;                // the composition's tables
  // sl_en: the head state's gate (below); sle, it a cycle late, but not
  // the reset's (the reset loads the maps none: an idle slot's gate stays
  // shut from the cycle after it, CG-3).
  logic sl_en_cd02h;
  assign sl_en_cd02h = rst_r02h | kc_cd00h | (scnt_cd02h != '0) | (x1v_cd01h != '0);
  logic sle_cd02h;
  logic ebz_cd02h;
  always_ff @(posedge dec_core_clk) begin
    ebz_cd02h <= !rst_r02h && (sl_bz_cd02h != '0);
  end
  logic [NT-1:0] cqz_cd02h;          // each receiver copy is at pop 0 without a flag (own: 1)
  logic ct_en_cd01h;
  assign ct_en_cd01h = sl_en_cd02h | sle_cd02h | ebz_cd02h | !(&cqz_cd02h);
  // The maps are none the cycle after a part placement (pti, its copy ptz: its
  // remainder's second cycle of waiting, EI-27 (2)). The selection offers
  // nothing at pti itself and at the clear (kal), each a flop into the
  // candidate bits alone: the clear never reaches the maps' load (the
  // kill's lookup reached every map flop that way).
  always_ff @(posedge dec_core_clk) begin
    if (ct_en_cd01h) begin
      for (int c = 0; c < 4; c++) begin
        cmi_cd02h[c] <= (ptz_cd02h || rst_r02h) ? {DEC_NP'(0), dec_sm_none('0)} : cmn_cd01h[c*W_CM +: W_CM];
        cmp_cd02h[c] <= (ptz_cd02h || rst_r02h) ? dec_sm_none('0) : cmn_cd01h[c*W_CM +: DEC_W_SM];
      end
      crw0_cd02h <= crn_cd01h;
      crw1_cd02h <= crn_cd01h;
      crw2_cd02h <= crn_cd01h;
      crw3_cd02h <= crn_cd01h;
      cwp0_cd02h <= {(NPG-1){dec_crp4(crn_cd01h)}};
      cwp1_cd02h <= {(NPG-1){dec_crp4(crn_cd01h)}};
      cwp2_cd02h <= {(NPG-1){dec_crp4(crn_cd01h)}};
      cwp3_cd02h <= {(NPG-1){dec_crp4(crn_cd01h)}};
      cva_cd02h  <= {crn_cd01h[4*DEC_W_HD + 2], crn_cd01h[4*DEC_W_HD + 1],
                     crn_cd01h[4*DEC_W_HD], crn_cd01h[4*DEC_W_HD]};
      cvb_cd02h  <= {crn_cd01h[4*DEC_W_HD + 2], crn_cd01h[4*DEC_W_HD + 1],
                     crn_cd01h[4*DEC_W_HD], crn_cd01h[4*DEC_W_HD]};
    end
  end
  `CCV_ASSERT(dec_slot_crq, crw1_cd02h == crw0_cd02h && crw2_cd02h == crw0_cd02h && crw3_cd02h == crw0_cd02h)
  `CCV_ASSERT(dec_slot_cwp, cwp0_cd02h == {(NPG-1){dec_crp4(crw0_cd02h)}} && cwp1_cd02h == cwp0_cd02h &&
                            cwp2_cd02h == cwp0_cd02h && cwp3_cd02h == cwp0_cd02h)
  `CCV_ASSERT(dec_slot_cva, cva_cd02h == {crw0_cd02h[4*DEC_W_HD + 2], crw0_cd02h[4*DEC_W_HD + 1],
                                          crw0_cd02h[4*DEC_W_HD], crw0_cd02h[4*DEC_W_HD]} &&
                            cvb_cd02h == cva_cd02h)
  // The tables load with the maps, under one gate (ct_en): a slot idle
  // two cycles holds empty maps (nothing offered: pop 0, no part
  // placement, whatever the tables). Each receiver's copies of the other
  // slots' pops read this module's selection (DEC rev 77 (i)), so the
  // tables load too while any slot's busy term was set the cycle before
  // (ebz): the next selection may then offer of some slot. The maps and
  // the flag's copies load with them (an idle slot's maps are empty and
  // its flag clear, so the extra loads change nothing): apart, the tables
  // alone changed on 58% of their enabled cycles in medium, the flag's
  // copies on 5%.
  always_ff @(posedge dec_core_clk) begin
    if (ct_en_cd01h) ctq_cd02h <= ctn_cd01h;
  end
  // dec_map's head-1 select is an and-or: each candidate's a, per lane,
  // is one-hot or empty (the maps as flopped, every candidate's).
  for (genvar c = 0; c < 4; c++) begin : g_am1
    dec_sm_t mm_cd02h;
    assign mm_cd02h = cmi_cd02h[c][DEC_W_SM-1:0];
    for (genvar p = 0; p < DEC_NP; p++) begin : g_p
      `CCV_ASSERT(dec_slot_am1, (mm_cd02h.am[p*DEC_NP +: DEC_NP] &
                                 (mm_cd02h.am[p*DEC_NP +: DEC_NP] - DEC_NP'(1))) == '0)
    end
  end

  // ---- X2: this slot's map, selected by its own flops ------------------
  // The pop the last selection made (pso), the part bits (a crack placed
  // in part: offered nothing for two cycles), the clear (kall) and its
  // flag (a standing flag's pair: candidate 1).
  // The selection (below), its pop and this slot's flag: the candidates'
  // copies load from them.
  /* verilator lint_off UNUSEDSIGNAL */
  dec_sel_t sel_cd02h;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [2:0] po_cd02h;              // the instructions this slot finishes, one-hot (0, 1, 2)
  // The pops again in NV versions, each from its own copy of the own map's
  // v0 (a nnf copy's none over the selected v0), so each version's last
  // gate is its own and a pop's fanout to its copies splits (DEC rev 81
  // (gamma)); each copy loads from one version.
  localparam int NV = 3;
  logic [NT*3-1:0] pov_cd02h [NV];
  logic [NT-1:0] flv_cd02h [NV];
  (* keep *) logic fss_cd02h;        // the flag's copy for the cursor's candidate (cs)
  logic nn_cd02h, nnp_cd02h;
  assign nn_cd02h = pti_cd02h | kal_cd02h[3];
  assign nnp_cd02h = ptp_cd02h | kal_cd02h[4];
  // The candidate, one-hot (none: offers nothing), selects this module's
  // map ({pt, m}) in NG groups of its bits, each group from its own copies
  // of the pop and the flag: each copy's fanout is a group's bits, not the
  // map's. (The ports send the four candidates; each receiver selects.)
  localparam int GI = DEC_GR;
  localparam int NG = (W_CM + GI - 1) / GI;
  // The candidate selected, before the none, kept: the none applies after
  // it (its fanout beside the select's, not into every candidate's bits).
  (* keep *) logic [W_CM-1:0] smx_cd02h;  // this module's {pt, m}, before the none
  for (genvar g = 0; g < NG; g++) begin : g_cn
    localparam int LI = g*GI;
    localparam int HI = (g + 1)*GI > W_CM ? W_CM : (g + 1)*GI;
    (* keep *) logic [2:0] psg_cd02h;
    (* keep *) logic fsg_cd02h;
    always_ff @(posedge dec_core_clk) begin
      if (sl_en_cd02h) psg_cd02h <= rst_r02h ? 3'b001 : pov_cd02h[g % NV][S*3 +: 3];
    end
    always_ff @(posedge dec_core_clk) begin
      if (ct_en_cd01h) fsg_cd02h <= !rst_r02h && flv_cd02h[g % NV][S];
    end
    `CCV_ASSERT(dec_slot_cng, psg_cd02h == pso_cd02h && fsg_cd02h == fss_cd02h)
    logic [3:0] cn_cd02h;
    assign cn_cd02h = {psg_cd02h[2], psg_cd02h[1], psg_cd02h[0] && fsg_cd02h, psg_cd02h[0] && !fsg_cd02h};
    assign smx_cd02h[HI-1:LI] = ({(HI-LI){cn_cd02h[0]}} & cmi_cd02h[0][HI-1:LI]) |
                                ({(HI-LI){cn_cd02h[1]}} & cmi_cd02h[1][HI-1:LI]) |
                                ({(HI-LI){cn_cd02h[2]}} & cmi_cd02h[2][HI-1:LI]) |
                                ({(HI-LI){cn_cd02h[3]}} & cmi_cd02h[3][HI-1:LI]);
  end
  dec_sm_t smi_cd02h;                // this module's
  logic [DEC_NP-1:0] spt_cd02h;      // its part bits
  // The none, as the receivers apply it: each of DEC_NSN copies (nnf, own
  // flops, below) over its own share of the bits, one more for the part
  // bits (one flop, pti | kal3, drove every bit: 27 then 51 loads).
  logic [DEC_NSN:0] nnf_cd02h;
  logic [DEC_W_SM-1:0] snz_cd02h, smo_cd02h;
  assign snz_cd02h = dec_sm_none('0);
  for (genvar q = 0; q < DEC_NSN; q++) begin : g_nno
    localparam int LQ = q*DEC_W_SN;
    localparam int HQ = (q + 1)*DEC_W_SN > DEC_W_SM ? DEC_W_SM : (q + 1)*DEC_W_SN;
    assign smo_cd02h[HQ-1:LQ] = nnf_cd02h[q] ? snz_cd02h[HQ-1:LQ] : smx_cd02h[HQ-1:LQ];
  end
  assign smi_cd02h = smo_cd02h;
  assign spt_cd02h = {DEC_NP{!nnf_cd02h[DEC_NSN]}} & smx_cd02h[DEC_W_SM +: DEC_NP];
  // The ports: the four candidates' own flops (cmp), and the none (nnp)
  // each receiver applies to the map it selects (DEC rev 77 (i)).
  for (genvar c = 0; c < 4; c++) begin : g_smo
    assign sm_cd02h[c*DEC_W_SM +: DEC_W_SM] = cmp_cd02h[c];
  end

  // ---- The other slots' maps, selected here (DEC rev 77 (i), EI-33) -----
  // Each other slot sends its four candidates from their flops; this
  // module selects one with its own copies of that slot's pop and flag,
  // loaded from its own selection (the copies' checker in ccv_dec holds
  // each to its source, dec_slot's pso and dec_emit's flag). A copy is
  // one-hot over the candidates, {pop 2, pop 1, pop 0 with the flag, pop
  // 0 without}, one per group of the map's bits (each its own register:
  // the fanout of a select is its group's bits). Its gate: the reset, the
  // slot's busy term a cycle late (the selection may offer of it, so may
  // pop it or set its flag), or a copy not yet back at none (the cycle
  // after a pop or while a flag stands, which needs the slot offered the
  // cycle before). Closed, the selection neither pops the slot nor sets
  // its flag, and the copy holds pop 0 without a flag: equal to its source.
  localparam int NRG = DEC_NRG;
  localparam int GR = DEC_GR;
  dec_sm_t smr_cd02h [NT];
  for (genvar k = 0; k < NT; k++) begin : g_rs
    if (k == S) begin : g_own
      assign smr_cd02h[k] = '0;
      assign cqz_cd02h[k] = 1'b1;
    end else begin : g_oth
      logic cq0_cd02h;                 // group 0's copy is pop 0 without a flag
      (* keep *) dec_sm_t sms_cd02h;   // the candidate selected, the none in it
      for (genvar g = 0; g < NRG; g++) begin : g_gr
        localparam int LR = g*GR;
        localparam int HR = (g + 1)*GR > DEC_W_SM ? DEC_W_SM : (g + 1)*GR;
        // The copy: the pop and the flag apart (their AND here, beside the
        // none's fanout, not on the selection's path into the flops).
        (* keep *) logic [2:0] cp_cd02h;
        (* keep *) logic cf_cd02h;
        always_ff @(posedge dec_core_clk) begin
          if (ct_en_cd01h) begin
            cp_cd02h <= rst_r02h ? 3'b001 : pov_cd02h[g % NV][k*3 +: 3];
            cf_cd02h <= !rst_r02h && flv_cd02h[g % NV][k];
          end
        end
        logic [3:0] cq_cd02h;
        assign cq_cd02h = {cp_cd02h[2], cp_cd02h[1], cp_cd02h[0] && cf_cd02h, cp_cd02h[0] && !cf_cd02h};
        if (g == 0) begin : g_z
          assign cq0_cd02h = cp_cd02h[0] && !cf_cd02h;
        end
`ifdef CCV_CTL_DEC_COPYX
        // The copies' checker's control: slot 2's copy of slot 1's flag,
        // group 0, inverted (candidates 0 and 1 swapped).
        logic [3:0] cqx_cd02h;
        assign cqx_cd02h = (S == 2 && k == 1 && g == 0) ? {cq_cd02h[3:2], cq_cd02h[0], cq_cd02h[1]} : cq_cd02h;
`else
        logic [3:0] cqx_cd02h;
        assign cqx_cd02h = cq_cd02h;
`endif
        // The none (the group's sixteenth's smn copy) in the select: each
        // candidate's term off under it, the none map's ones on. The copy
        // drives the group's four terms, not every reader of its bits (into
        // which it went after the select: fo50).
        logic nz_cd02h;
        assign nz_cd02h = sl_smn_cd02h[k*DEC_NSN + LR/DEC_W_SN];
        logic [3:0] cn_cd02h;
        assign cn_cd02h = cqx_cd02h & {4{!nz_cd02h}};
        logic [DEC_W_SM-1:0] smz_cd02h;
        assign smz_cd02h = dec_sm_none('0);
        assign sms_cd02h[HR-1:LR] =
          ({(HR-LR){cn_cd02h[0]}} & sl_sm_cd02h[(k*4 + 0)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cn_cd02h[1]}} & sl_sm_cd02h[(k*4 + 1)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cn_cd02h[2]}} & sl_sm_cd02h[(k*4 + 2)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cn_cd02h[3]}} & sl_sm_cd02h[(k*4 + 3)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){nz_cd02h}} & smz_cd02h[HR-1:LR]);
        // The same as the select then the none.
        logic [HR-LR-1:0] smq_cd02h;
        assign smq_cd02h =
          ({(HR-LR){cqx_cd02h[0]}} & sl_sm_cd02h[(k*4 + 0)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cqx_cd02h[1]}} & sl_sm_cd02h[(k*4 + 1)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cqx_cd02h[2]}} & sl_sm_cd02h[(k*4 + 2)*DEC_W_SM + LR +: HR - LR]) |
          ({(HR-LR){cqx_cd02h[3]}} & sl_sm_cd02h[(k*4 + 3)*DEC_W_SM + LR +: HR - LR]);
        `CCV_ASSERT(dec_slot_nz, sms_cd02h[HR-1:LR] == (nz_cd02h ? smz_cd02h[HR-1:LR] : smq_cd02h))
      end
      // The copies load under the tables' gate (ct_en): it covers this
      // sender's busy term a cycle before (ebz) and a copy not yet back at
      // none (cqz), and alone (its own enable, rst | bz | !cq0) the copies
      // changed on 39% of their enabled cycles in medium: a steady stream
      // pops the same each cycle.
      assign cqz_cd02h[k] = cq0_cd02h;
      // The none is in the select (each group's from its sixteenth's copy).
      assign smr_cd02h[k] = sms_cd02h;
    end
  end
  // The selection twice, this module's map offering head 0 (v0) and not,
  // its v0 choosing last: v0 is the late input (the candidates' select),
  // and the selection reads it first, through the flags' count, then the
  // hold, then the pop; past it, the pop reads this map only for pp.
  dec_sm_t smi1_cd02h, smi0_cd02h;
  logic [NT*DEC_W_SM-1:0] smv1_cd02h, smv0_cd02h;
  always_comb begin
    smi1_cd02h = smi_cd02h;
    smi1_cd02h.v0 = 1'b1;
    smi0_cd02h = smi_cd02h;
    smi0_cd02h.v0 = 1'b0;
    for (int k = 0; k < NT; k++) begin
      smv1_cd02h[k*DEC_W_SM +: DEC_W_SM] = (k == S) ? smi1_cd02h : smr_cd02h[k];
      smv0_cd02h[k*DEC_W_SM +: DEC_W_SM] = (k == S) ? smi0_cd02h : smr_cd02h[k];
    end
  end
  // fv: a standing flag with its head 0 still there (dec_sel). Another
  // slot's from the flag and its candidate 1's v0 (a standing flag pops
  // nothing, so the copies select candidate 1), not through the select;
  // this module's from its v0 as the two selections take it.
  // fvw1/fvw0: a copy of each for each slot's start terms (dec_sel), each
  // from another of the none's copies (1 to NT), so each is its own logic.
  logic [NT-1:0] fv1_cd02h, fv0_cd02h;
  logic [NT*NT-1:0] fvw1_cd02h, fvw0_cd02h;
  for (genvar k = 0; k < NT; k++) begin : g_fv
    if (k == S) begin : g_own
      assign fv1_cd02h[k] = sl_flag_cd02h[k];
      assign fv0_cd02h[k] = 1'b0;
      for (genvar w = 0; w < NT; w++) begin : g_fvw
        assign fvw1_cd02h[w*NT + k] = sl_flag_cd02h[k];
        assign fvw0_cd02h[w*NT + k] = 1'b0;
      end
    end else begin : g_oth
      dec_sm_t c1_cd02h;
      assign c1_cd02h = sl_sm_cd02h[(k*4 + 1)*DEC_W_SM +: DEC_W_SM];
      assign fv1_cd02h[k] = sl_flag_cd02h[k] && !sl_smn_cd02h[k*DEC_NSN] && c1_cd02h.v0;
      assign fv0_cd02h[k] = fv1_cd02h[k];
      for (genvar w = 0; w < NT; w++) begin : g_fvw
        assign fvw1_cd02h[w*NT + k] = sl_flag_cd02h[k] && !sl_smn_cd02h[k*DEC_NSN + 1 + w] && c1_cd02h.v0;
        assign fvw0_cd02h[w*NT + k] = fvw1_cd02h[w*NT + k];
      end
      `CCV_ASSERT(dec_slot_fv, fv1_cd02h[k] == (sl_flag_cd02h[k] && smr_cd02h[k].v0))
    end
  end
  dec_sel_t sel1_cd02h, sel0_cd02h;
  `CCV_ASSERT(dec_slot_fvw, fvw1_cd02h == {NT{fv1_cd02h}} && fvw0_cd02h == {NT{fv0_cd02h}})
  assign sel1_cd02h = dec_sel(sl_ptr_cd02h, ctq_cd02h, fv1_cd02h, {3{fvw1_cd02h}}, sl_older_cd02h, smv1_cd02h,
                       dec_w1(ctq_cd02h, smv1_cd02h));
  assign sel0_cd02h = dec_sel(sl_ptr_cd02h, ctq_cd02h, fv0_cd02h, {3{fvw0_cd02h}}, sl_older_cd02h, smv0_cd02h,
                       dec_w1(ctq_cd02h, smv0_cd02h));
  assign sel_cd02h = smi_cd02h.v0 ? sel1_cd02h : sel0_cd02h;
  dec_sm_t smxs_cd02h, snzs_cd02h;
  assign smxs_cd02h = smx_cd02h[DEC_W_SM-1:0];
  assign snzs_cd02h = snz_cd02h;
  for (genvar v = 0; v < NV; v++) begin : g_pov
    logic v0v_cd02h;
    // nnf copies 1 to NV: copy 0 covers the sixteenth holding v0 (smi's
    // own v0), which a version from it would be, merged.
    assign v0v_cd02h = nnf_cd02h[v + 1] ? snzs_cd02h.v0 : smxs_cd02h.v0;
    assign pov_cd02h[v] = v0v_cd02h ? sel1_cd02h.pop : sel0_cd02h.pop;
    assign flv_cd02h[v] = v0v_cd02h ? sel1_cd02h.flag : sel0_cd02h.flag;
    `CCV_ASSERT(dec_slot_pov, pov_cd02h[v] == sel_cd02h.pop && flv_cd02h[v] == sel_cd02h.flag)
  end
  logic [1:0] ps_cd02h;              // the same, a count
  logic [DEC_NP-1:0] st_cd02h;       // its start
  logic pt_cd02h;                    // it placed a crack in part (not under a hold)
  assign po_cd02h = sel_cd02h.pop[S*3 +: 3];
  assign ps_cd02h = {po_cd02h[2], po_cd02h[1]};
  assign st_cd02h = sel_cd02h.st[S*DEC_NP +: DEC_NP];
  // From its own tables (DEC rev 81 (gamma)): spt through the maps before
  // this slot, then each pointer case's first step; v0 choosing last.
  // Three copies, each from its own copy of the part bits (spt through
  // none copies 16, 15, 14), so each is its own logic and pt's fanout to
  // the none's copies splits: ptg[0] the receivers' (smf, 16), ptg[1] pti,
  // ptp, ptz and own copies 0-12, ptg[2] own copies 13-16.
  logic [2:0] ptg_cd02h;
  for (genvar g = 0; g < 3; g++) begin : g_ptg
    logic [DEC_NP-1:0] sptg_cd02h;
    logic pt1_cd02h, pt0_cd02h;
    assign sptg_cd02h = {DEC_NP{!nnf_cd02h[DEC_NSN - g]}} & smx_cd02h[DEC_W_SM +: DEC_NP];
    assign pt1_cd02h = dec_sel_hit(sl_ptr_cd02h, ctq_cd02h, fv1_cd02h, fvw1_cd02h, smv1_cd02h, sptg_cd02h, S);
    assign pt0_cd02h = dec_sel_hit(sl_ptr_cd02h, ctq_cd02h, fv0_cd02h, fvw0_cd02h, smv0_cd02h, sptg_cd02h, S);
    assign ptg_cd02h[g] = smi_cd02h.v0 ? pt1_cd02h : pt0_cd02h;
  end
  assign pt_cd02h = ptg_cd02h[1];
  `CCV_ASSERT(dec_slot_ptg, ptg_cd02h == {3{pt_cd02h}})
  `CCV_ASSERT(dec_slot_pt, pt_cd02h == (!sel_cd02h.hold && (st_cd02h & spt_cd02h) != '0))
  // The chosen candidate's next cursor and head that stays from each start,
  // from its rows' flops (its map's o, beside the selection): each
  // candidate's map from its own copy of the rows, its pop and flag (pss,
  // fss) selecting last (read only after a part placement, so never under
  // no-offer).
  logic [3:0] cs_cd02h;
  assign cs_cd02h = {pss_cd02h[2], pss_cd02h[1], pss_cd02h[0] && fss_cd02h, pss_cd02h[0] && !fss_cd02h};
  // Lane q's steps read its group's copy of the rows' pair bits (group
  // 0: the rows' own; rp, row r's for group g at [(g - 1)*4 + r]).
  function automatic dec_so_t dec_cso1(input dec_ct_t ct, input logic [W_CR-1:0] cr, input int c,
                                       input logic [4*(NPG-1)-1:0] rp, input logic va, input logic vb);
    dec_cin_t ci;
    logic [4*NPG-1:0] rpa;
    logic [DEC_NP-1:0] p0v, p1v;
    ci = dec_cin(cr, c);
    rpa = {rp, dec_crp4(cr)};
    for (int q = 0; q < DEC_NP; q++) begin
      p0v[q] = rpa[(q*NPG/DEC_NP)*4 + (c < 2 ? 0 : c - 1)];
      p1v[q] = rpa[(q*NPG/DEC_NP)*4 + (c < 2 ? 1 : c)];
    end
    return dec_map_g(ct, ci.h0, ci.h1, p0v, p1v, ci.v0,
                     {vb, vb, va, va, ci.v0, ci.v0, ci.v0}, ci.v1, ci.cu, ci.f).o;
  endfunction
  dec_so_t sos_cd02h;
  assign sos_cd02h = ({$bits(dec_so_t){cs_cd02h[0]}} & dec_cso1(ctq_cd02h, crw0_cd02h, 0, cwp0_cd02h, cva_cd02h[0], cvb_cd02h[0])) |
                     ({$bits(dec_so_t){cs_cd02h[1]}} & dec_cso1(ctq_cd02h, crw1_cd02h, 1, cwp1_cd02h, cva_cd02h[1], cvb_cd02h[1])) |
                     ({$bits(dec_so_t){cs_cd02h[2]}} & dec_cso1(ctq_cd02h, crw2_cd02h, 2, cwp2_cd02h, cva_cd02h[2], cvb_cd02h[2])) |
                     ({$bits(dec_so_t){cs_cd02h[3]}} & dec_cso1(ctq_cd02h, crw3_cd02h, 3, cwp3_cd02h, cva_cd02h[3], cvb_cd02h[3]));
  always_ff @(posedge dec_core_clk) begin
    if (sl_en_cd02h) begin
      pso_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[0][S*3 +: 3];
      psp_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[1][S*3 +: 3];
      psc_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[2][S*3 +: 3];
      psd_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[0][S*3 +: 3];
      pse_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[1][S*3 +: 3];
      psf_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[2][S*3 +: 3];
      psw_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[1][S*3 +: 3];
      pss_cd02h  <= rst_r02h ? 3'b001 : pov_cd02h[0][S*3 +: 3];
      pti_cd02h  <= !rst_r02h && !kall_cd02h && pt_cd02h;
      ptp_cd02h  <= !rst_r02h && !kall_cd02h && pt_cd02h;
      ptz_cd02h  <= !rst_r02h && !kall_cd02h && pt_cd02h;
      stf_cd02h  <= st_cd02h;
      scp_cd02h  <= sos_cd02h.cp;
      slp_cd02h  <= sos_cd02h.lp;
    end
  end
  // The none to the receivers, each copy its own flop (arrival 0): the
  // part bit's next value as ptp takes it (held while the selection is
  // gated), or the clear's next (kal's D). Written every cycle, from the
  // module's allowance (16 flops): any enable shallower than pt's cone is
  // on almost every cycle the value holds (DCGE 0% in medium, 1% in high).
  logic [DEC_NSN-1:0] smf_cd02h;
  for (genvar q = 0; q < DEC_NSN; q++) begin : g_smf
    (* keep *) logic smq_cd02h;      // each copy its own register (merged, they'd be one)
    always_ff @(posedge dec_core_clk) begin
      smq_cd02h <= !rst_r02h && ((sl_en_cd02h ? !kall_cd02h && ptg_cd02h[0] : ptp_cd02h) ||
                                 (kl_cd00h && kws_cd01h));
    end
    assign smf_cd02h[q] = smq_cd02h;
  end
  `CCV_ASSERT(dec_slot_smf, smf_cd02h == {DEC_NSN{nnp_cd02h}})
  // The own map's none, the same next value, its own copies (17, from
  // the allowance as smf's are).
  for (genvar q = 0; q <= DEC_NSN; q++) begin : g_nnf
    (* keep *) logic nnq_cd02h;      // each copy its own register
    always_ff @(posedge dec_core_clk) begin
      nnq_cd02h <= !rst_r02h && ((sl_en_cd02h ? !kall_cd02h && ptg_cd02h[q < 13 ? 1 : 2] : ptp_cd02h) ||
                                 ((q < 9 ? kln_cd00h : klm_cd00h) && kws_cd01h));
    end
    assign nnf_cd02h[q] = nnq_cd02h;
  end
  `CCV_ASSERT(dec_slot_nnf, nnf_cd02h == {(DEC_NSN + 1){nn_cd02h}})
  `CCV_ASSERT(dec_slot_kln, kln_cd00h == kl_cd00h && klm_cd00h == kl_cd00h)
  assign smn_cd02h = smf_cd02h;
  always_ff @(posedge dec_core_clk) begin
    if (ct_en_cd01h) begin
      fss_cd02h <= !rst_r02h && sel_cd02h.flag[S];
    end
  end

  // ---- The head state's update: the last selection's pop ---------------
  // rdi and the head state move the cycle after a selection: past its pop
  // (pso), or at the clear to the write pointer (nothing of X1 is written
  // then: the slot's one warp). One clock gate, enabled while the slot
  // offers anything or may (scnt, X1), and at the clear and the reset.
  logic [NQ-1:0] rdin_cd02h;         // rdi after this cycle
  // AND-OR on D (the group's enable stays the if).
  always_comb begin
    rdin_cd02h = {NQ{kall_cd02h}} & wpe_cd02h;
    for (int p = 0; p < NH + 1; p++)
      for (int k = 0; k < NQ; k++)
        rdin_cd02h[k] = rdin_cd02h[k] | (!kall_cd02h && pso_cd02h[p] && rdi_cd02h[(k + NQ - p) % NQ]);
  end
  logic [QW:0] scntn_cd02h;          // scnt after this cycle
  assign scntn_cd02h = kall_cd02h ? '0 :
      scnt_cd02h + (QW + 1)'(nw_cd01h) - (QW + 1)'({pso_cd02h[2], pso_cd02h[1]});
  // The entries from rdi, r = 0 .. NQ-1, after this cycle's writes; row i
  // past the pop p is the entry at rdi + p + i. The entries' registers
  // (qp) and the write pointer (its own copy, wph) each rotate by rdi,
  // flops alone, and X1's {pair, uops} land in the rows the rotated write
  // pointer names (word 0 at wp, word 1 past it, or at it alone), after
  // the rotation, not before it (dec_slot_prw holds them to the entries
  // after the writes).
  localparam int NR = NH + 6;        // the rows the head state reads: pop + six
  logic [NQ-1:0] rwh_cd02h;          // row r is the write pointer's entry
  for (genvar r = 0; r < NQ; r++) begin : g_rwh
    always_comb begin
      rwh_cd02h[r] = 1'b0;
      for (int k = 0; k < NQ; k++)
        rwh_cd02h[r] = rwh_cd02h[r] | (rdi_cd02h[k] & wph_cd02h[(k + r) % NQ]);
    end
  end
  logic [NR*6-1:0] pr_cd02h;         // the entry at rdi + r, at [6*r +: 6]
  for (genvar r = 0; r < NR; r++) begin : g_pr
    logic [5:0] qpr_cd02h;            // the entry's register, rotated
    logic rh0_cd02h, rh1_cd02h;      // X1's word 0 or 1 lands in the row
    always_comb begin
      qpr_cd02h = '0;
      for (int k = 0; k < NQ; k++)
        qpr_cd02h = qpr_cd02h | ({6{rdi_cd02h[k]}} & qpv_cd02h[6*((k + r) % NQ) +: 6]);
    end
    assign rh0_cd02h = x1vh_cd01h[0] && rwh_cd02h[r % NQ];
    assign rh1_cd02h = x1vh_cd01h[1] && (x1vh_cd01h[0] ? rwh_cd02h[(r + NQ - 1) % NQ] : rwh_cd02h[r % NQ]);
    assign pr_cd02h[6*r +: 6] = rh0_cd02h ? xpn_cd01h[0 +: 6] : rh1_cd02h ? xpn_cd01h[6 +: 6] : qpr_cd02h;
  end
  // The rows as the entries after this cycle's writes, rotated.
  logic [NR*6-1:0] prr_cd02h;
  always_comb begin
    logic [NQ*6-1:0] pn;
    logic wh0, wh1;
    for (int k = 0; k < NQ; k++) begin
      wh0 = x1vh_cd01h[0] && wph_cd02h[k];
      wh1 = x1vh_cd01h[1] && (x1vh_cd01h[0] ? wph_cd02h[(k + NQ - 1) % NQ] : wph_cd02h[k]);
      pn[6*k +: 6] = wh0 ? xpn_cd01h[0 +: 6] : wh1 ? xpn_cd01h[6 +: 6] : qpv_cd02h[6*k +: 6];
    end
    prr_cd02h = '0;
    for (int r = 0; r < NR; r++)
      for (int k = 0; k < NQ; k++)
        prr_cd02h[6*r +: 6] = prr_cd02h[6*r +: 6] | ({6{rdi_cd02h[k]}} & pn[6*((k + r) % NQ) +: 6]);
  end
  `CCV_ASSERT(dec_slot_prw, prr_cd02h == pr_cd02h)
  dec_hd_t rh_cd02h [NR];            // each row as a head, its uops whole
  for (genvar r = 0; r < NR; r++) begin : g_rh
    assign rh_cd02h[r] = dec_hd_of(pr_cd02h[6*r + 5], pr_cd02h[6*r +: 5]);
  end
  // A part placement's next cursor and head that stays, at its start.
  logic [3:0] cpf_cd02h;
  logic [5:0] lpf_cd02h;
  always_comb begin
    cpf_cd02h = '0;
    lpf_cd02h = '0;
    for (int p = 0; p < DEC_NP; p++) begin
      cpf_cd02h = cpf_cd02h | ({4{stf_cd02h[p]}} & scp_cd02h[p*4 +: 4]);
      lpf_cd02h = lpf_cd02h | ({6{stf_cd02h[p]}} & slp_cd02h[p*6 +: 6]);
    end
  end
  dec_hd_t nh_cd02h;                 // the head that stays, its uops left
  assign nh_cd02h = dec_hd_of(lpf_cd02h[5], lpf_cd02h[4:0]);
  // Past the pop p: rows 0 to 5 are rows p to p + 5; row 0 is the head
  // placed in part with its uops left (pti), or row 0 as it was when the
  // pop is 0 and it was held (its cursor kept), else whole.
  // The head state's valids (scntn's thermometer, its low six): scnt's
  // own at each move (the writes less the pop, -2 to 2), from the flops
  // alone, the move choosing last (not the sum, then the compares).
  logic [2:0] nwo_cd01h;             // the writes, one-hot
  assign nwo_cd01h = {xw_cd01h[0] && xw_cd01h[1], xw_cd01h[0] != xw_cd01h[1],
                      !(xw_cd01h[0] || xw_cd01h[1])};
  logic [4:0] dmv_cd02h;             // the move + 2, one-hot
  logic [5:0] qcn_cd02h;             // the valids after this cycle
  always_comb begin
    for (int d = 0; d < 5; d++) begin
      dmv_cd02h[d] = 1'b0;
      for (int a = 0; a < 3; a++)
        for (int b = 0; b < 3; b++)
          if (a - b == d - 2) dmv_cd02h[d] = dmv_cd02h[d] | (nwo_cd01h[a] && pso_cd02h[b]);
    end
    qcn_cd02h = '0;
    for (int r = 0; r < 6; r++)
      for (int d = 0; d < 5; d++)
        qcn_cd02h[r] = qcn_cd02h[r] |
            (dmv_cd02h[d] && {1'b0, scnt_cd02h} + (QW + 2)'(d) >= (QW + 2)'(r + 3));
    qcn_cd02h = {6{!kal_cd02h[1] && !kall_cd02h}} & qcn_cd02h;
  end
  `CCV_ASSERT(dec_slot_qcn, kal_cd02h[1] || (qcn_cd02h[0] == (scntn_cd02h >= (QW + 1)'(1)) &&
                            qcn_cd02h[1] == (scntn_cd02h >= (QW + 1)'(2)) &&
                            qcn_cd02h[2] == (scntn_cd02h >= (QW + 1)'(3)) &&
                            qcn_cd02h[3] == (scntn_cd02h >= (QW + 1)'(4)) &&
                            qcn_cd02h[4] == (scntn_cd02h >= (QW + 1)'(5)) &&
                            qcn_cd02h[5] == (scntn_cd02h >= (QW + 1)'(6))))
  dec_qh_t qsn_cd02h;                // the head state after this cycle
  always_comb begin
    logic [6*DEC_W_HD-1:0] h;
    h = '0;
    for (int p = 0; p < NH + 1; p++)
      for (int r = 0; r < 6; r++)
        h[r*DEC_W_HD +: DEC_W_HD] = h[r*DEC_W_HD +: DEC_W_HD] |
                                    ({DEC_W_HD{pso_cd02h[p]}} & rh_cd02h[p + r]);
    {qsn_cd02h.h5, qsn_cd02h.h4, qsn_cd02h.h3, qsn_cd02h.h2, qsn_cd02h.h1, qsn_cd02h.h0} = h;
    if (pti_cd02h)
      qsn_cd02h.h0 = {qsn_cd02h.h0.pr, nh_cd02h.lb, nh_cd02h.l};
    else if (pso_cd02h[0] && qsi_cd02h.c[0])
      qsn_cd02h.h0 = qsi_cd02h.h0;
    qsn_cd02h.c = qcn_cd02h;
    qsn_cd02h.cur = kal_cd02h[1] ? '0 : pti_cd02h ? cpf_cd02h : {4{pso_cd02h[0]}} & qsi_cd02h.cur;
  end
  `CCV_ASSERT(dec_slot_cur0, qsi_cd02h.c[0] || qsi_cd02h.cur == '0)
  always_ff @(posedge dec_core_clk) begin
    if (sl_en_cd02h) begin
      rdi_cd02h  <= rst_r02h ? NQ'(1) : rdin_cd02h;
      rdip_cd02h <= rst_r02h ? NQ'(1) : rdin_cd02h;
      scnt_cd02h <= rst_r02h ? '0 : scntn_cd02h;
      qsi_cd02h  <= rst_r02h ? '0 : qsn_cd02h;
      qso_cd02h  <= rst_r02h ? '0 : qsn_cd02h;
      qsc_cd02h  <= rst_r02h ? '0 : qsn_cd02h.c;
      qsd_cd02h  <= rst_r02h ? '0 : qsn_cd02h.c;
      qse_cd02h  <= rst_r02h ? '0 : qsn_cd02h.c;
      qsf_cd02h  <= rst_r02h ? '0 : qsn_cd02h.c;
      qsw_cd02h  <= rst_r02h ? '0 : qsn_cd02h.c;
      hpa_cd02h  <= rst_r02h ? '0 : dec_qpr(qsn_cd02h);
      hpb_cd02h  <= rst_r02h ? '0 : dec_qpr(qsn_cd02h);
      hpc_cd02h  <= rst_r02h ? '0 : dec_qpr(qsn_cd02h);
    end
  end
  always_ff @(posedge dec_core_clk) begin
    sle_cd02h <= sl_en_cd02h && !rst_r02h;
  end

  // ---- Count and the free (E, t+3) --------------------------------------
  // E frees pop_cd02h entries from rdo, the oldest held, or the clear frees
  // them all and rdo moves to the write pointer. rdo is rdi's copy (the
  // head state, a cycle late, moves rdi by the pop E frees: EI-27 (2)),
  // moving only on a pop or a clear (kc covers the clear); it is read only
  // for the heads' channel slots (hq).
  logic [QW:0] npop_cd02h;           // freed this cycle: E's pops, or the clear's all
  assign npop_cd02h = clr_cd02h ? cnt_cd02h : (QW + 1)'(pop_cd02h);
  logic [NQ-1:0] rdon_cd02h;         // rdo after this cycle
  assign rdon_cd02h = rdin_cd02h;     // rdi after this cycle: the head state is a cycle late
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
      for (int k = 0; k < NQ; k++)
        wph_cd02h[k] <= rst_r02h ? k == 0 : wph_cd02h[(k + NQ - 32'(nw_cd01h)) % NQ];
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
  // (D15 (1)): head i is the queue's entry rdi + p + i past the last pop p
  // (psp; the head state is a cycle late, EI-27 (2)) ((c1): an instruction
  // is offered only once written). Every select is a port copy: rdip, psp.
  localparam int NHR = NH + 2;         // the entries rdi + 0 .. 3
  logic [NHR*WE-1:0] qrr_cd02h;        // the queue's entry rdi + r, at [r*WE +: WE]
  for (genvar r = 0; r < NHR; r++) begin : g_hr
    always_comb begin
      qrr_cd02h[r*WE +: WE] = '0;
      for (int k = 0; k < NQ; k++)
        qrr_cd02h[r*WE +: WE] = qrr_cd02h[r*WE +: WE] |
                                ({WE{rdip_cd02h[k]}} & q_cd02h[((k + r) % NQ)*WE +: WE]);
    end
  end
  logic [NH*WE-1:0] qr_cd02h;          // head i's entry, at [i*WE +: WE]
  for (genvar i = 0; i < NH; i++) begin : g_hd
    always_comb begin
      qr_cd02h[i*WE +: WE] = '0;
      for (int p = 0; p < 3; p++)
        qr_cd02h[i*WE +: WE] = qr_cd02h[i*WE +: WE] | ({WE{psp_cd02h[p]}} & qrr_cd02h[(p + i)*WE +: WE]);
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
