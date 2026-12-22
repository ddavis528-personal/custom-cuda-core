//===-- syu_front.sv - SYU: the receiving ends, D, the op pipe, the kill ---===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 120): S14 (partition and timing, P1, P4), S17
//       (syu_front, SI-15's and SI-16's ruling: P6 and P7).
// Model: sim/syu/syu_core.cpp: stageD() and dIssue()'s take (the drop and
//       the reservation), checkHold() (P7), cruNeeds(), stageOp() (O1, O2),
//       kill()'s purge of the bar queue, holdsCtx() (fhold), and the
//       queues' credits (bar_taken_, op_taken_).
//
// One instance. The receiving ends of ccv_ooe_syu_bar and ccv_rau_syu_alloc
// are flopped: the wrapper's boundary flop is R, and each channel's valid
// leads its payload by a cycle (S17 (2)). front flops each valid (vb, vo:
// a message lands this cycle) and D takes a message in the cycle it lands
// (P6) when nothing is ahead of it; otherwise it is written to a free
// entry of its queue (kBarQueue, kOpQueue: the credit depth).
//
// D (stageD), from the flops as the cycle starts: the eligible messages
// are both queues' entries and the two ports, in landing order (one age
// relation, an age matrix over the eight entries; the ports are the
// youngest, a report ahead of an op at a tie). The oldest goes first; a
// report then the op behind it may both go, and an op ends the take. A
// report goes only if the cru test (a nanowait with a count, or an mwait,
// needs cfree - frsv >= 1) and the check hold (P7: bar's check set as the
// cycle starts, or an exit or an n = 0 init in fr, fx or bar's M for the
// same slot) let it; a blocked report blocks the ops behind it. A report
// of a killed context (the slices' flop, unless an op 1 for it is in O1 or
// O2) is taken and dropped; the rest load fr, R's register (P10, re:SI-22:
// pipe reads the arrays at D and flops their data at R), and fr moves to
// fx, X's register, as X moves on. X holds while bar's xhold says so (M
// busy with a counted report, or M's count-rule phase writing X's warp's
// row); R holds while X holds, and D takes no report while R holds.
//
// The op pipe (P1): O1 holds the op D took, O2 the op that applies at M.
// O1 moves to O2 as X moves to M and holds while X holds. An op goes with
// X, not R: D takes none while X holds, and none behind a report (P10;
// taken with one, it would reach M a cycle ahead of it). Each stage's
// contexts are decoded at source (R1): o1hit is syu_ctx's lead (op 1 its
// warp mask, op 0 its slot's contexts and an op 1 to the slot in O2, ops 2
// and 3 the warp), o2hit the contexts O2's op applies to. The slot table
// (8 x 44: valid, base, count, contexts) is written from O2: op 1 sets a
// slot, op 0 clears it. D reads base + id into fx's entry.
//
// The kill (P4): kv and kmask are ccv_syu's core_clk capture flops (S19:
// kill_valid's, and the mask it loads; front keeps no kill flop of its
// own, so a kill landing on a sleeping SYU is not lost), and the kill acts
// the cycle after kv, from front's kact: it voids the bar queue's and the
// port's reports of masked contexts (never an op) and a masked fr or fx.
// The raw mask, which lands beside kv (a cycle behind kill_valid), is read
// as kv's (kmn, kxx, kxr). fhold: fr or fx holds a context of the kill's
// mask.
//
// busy (S19, the clock gate's quiesced): a keep flop to ans, set the cycle
// after front holds anything (a landing, a queued message, fr, fx, O1, O2,
// a kill acting or landing, a credit owed or leaving) or a valid arrives.
// front's state changes only from those or from an input that is one, so
// front is empty the cycle after busy is low (syu_front_busy).
//
// The credits: each a ccv_common_cr_dst (FLOPPED 1, PULSE 0, RET_MAX 1):
// land_rel a message taken (or voided) at landing, land_hold one queued,
// rel_n the queue's takes and voids; the credit leaves as logic into the
// wrapper's credit flop (NGD-5's receiving twin, AR 434 (1)).
//
// Stage tags (CCV-L23): front's state is one stage, cb01h; every input,
// the boundary flops' and the other modules' flops, is tagged cb00h. S17
// numbers R (vb, vo, the queues), D and X (fx) apart; one tag keeps D's
// take, which reads and writes the queues, fx and O1 in one cycle, free of
// feedback declarations (SI's row to SA).
//
// Gates: each queue entry (vb/vo and its free entry), the queues' valid
// bits, the age matrix (vb, vo), fr's data (vb, a queued report), fx's
// data (fr valid), their control (and fr or fx valid), O1 (vo, a queued op, O1 valid), O2, each slot
// row (O2's write). Ungated: vb, vo, the kill's act, busy, the reset, and
// the ends' owed counts.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_front #(
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,    // 32
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID,        // 5
  localparam int SW  = ccv_prov_pkg::CCV_P_W_CTA_SLOT,       // 3
  localparam int NS  = 1 << SW,                              // 8 CTA slots
  localparam int IW  = ccv_params_pkg::CCV_W_BAR_ID,         // 4
  localparam int NI  = 1 << IW,                              // 16 barrier ids
  localparam int LM  = ccv_params_pkg::CCV_W_LANE_MASK,      // 32
  localparam int EW  = ccv_params_pkg::CCV_W_BAR_ENTRY,      // 6
  localparam int NBE = 1 << EW,                             // 64 barrier entries
  localparam int BCW = ccv_params_pkg::CCV_L_W_BAR_COUNT,    // 5
  localparam int LIW = ccv_params_pkg::CCV_W_LANE_IDX,       // 5
  localparam int ICW = ccv_params_pkg::CCV_W_BAR_INIT_COUNT, // 10
  localparam int CD  = ccv_params_pkg::CCV_CREDIT_DEPTH,     // 4: each queue's entries
  localparam int FW  = 6,                                    // ans's cfree, signed
  // ccv_ooe_syu_bar_t, LSB first: held, phase_mask (aux), guard_mask,
  // issue_mask, bar_kind, barrier_id, cta_slot, warp_id.
  localparam int B_PH = 1, B_GU = B_PH + LM, B_IS = B_GU + LM, B_KD = B_IS + LM,
  localparam int B_ID = B_KD + 3, B_SL = B_ID + IW, B_WP = B_SL + SW, BPW = B_WP + WW,   // 112
  // ccv_rau_syu_alloc_t, LSB first: last_lanes, warp_id, warp_mask,
  // syu_alloc_op, barrier_count, barrier_base, cta_slot.
  localparam int O_WP = LIW, O_MK = O_WP + WW, O_OP = O_MK + NW, O_CT = O_OP + 2,
  localparam int O_BS = O_CT + BCW, O_SL = O_BS + EW, OPW = O_SL + SW                     // 58
) (
  input  logic                  syu_core_clk,
  input  logic                  rst_n,
  // The wrapper's boundary flops (R): each valid a cycle ahead of its payload.
  input  logic                  bar_valid_cb00h,
  input  logic [BPW-1:0]        bar_payload_cb00h,   // ccv_ooe_syu_bar_t
  input  logic                  op_valid_cb00h,
  input  logic [OPW-1:0]        op_payload_cb00h,    // ccv_rau_syu_alloc_t
  // The kill: ccv_syu's capture flops (S19) and SYU's mask input.
  input  logic                  kv_cb00h,            // kill_valid's flop: a kill landed; it acts next cycle
  input  logic [NW-1:0]         kmask_cb00h,         // the mask it loads: the last kill's
  input  logic [NW-1:0]         kill_warp_mask_cb00h,   // the mask, landing beside kv
  // bar's flops, as the cycle starts.
  input  logic [NS-1:0]         chk_cb00h,           // a slot's check bits: any set
  input  logic                  mla_cb00h,           // M holds an exit or an n = 0 init
  input  logic [SW-1:0]         mlsl_cb00h,          //   its slot
  input  logic                  xhold_cb00h,         // M is busy next cycle: fx, fr and O1 hold
  input  logic                  mcwa_cb00h,          // M holds a count-rule arrive phase (cnt's; P10)
  input  logic [WW-1:0]         mw_cb00h,            //   M's warp (pipe's): X holds when it is X's
  // ans's flop and the slices'.
  input  logic signed [FW-1:0]  cfree_cb00h,         // cru_wait credits less queued and reserved, but:
  input  logic                  cfcr_cb00h,          //   the cru_wait credit landed last cycle (ans's crq, P15)
  input  logic [NW-1:0]         killed_cb00h,        // each context's killed flop
  // fx, the D/X register (bar's X, the slices' lead).
  output logic                  fxv_o_cb01h,
  output logic                  fxa_o_cb01h,         //   fx valid after the kill that acts this cycle (cnt's, row's)
  output logic [WW-1:0]         fxw_o_cb01h,
  output logic [WW-1:0]         fxwr_o_cb01h,          //   row's copy
  output logic [SW-1:0]         fxsl_o_cb01h,
  output logic [SW-1:0]         fxslr_o_cb01h,         //   row's copy
  output logic [IW-1:0]         fxid_o_cb01h,
  output logic [IW-1:0]         fxidr_o_cb01h,         //   row's copy
  output logic [IW-1:0]         fxidc_o_cb01h,         //   cnt's copy
  output logic [NI-1:0]         fxio_o_cb01h,        //   fx's id one-hot, decoded as it moves (row's: no decode, no compare at X)
  output logic [2:0]            fxkd_o_cb01h,
  output logic [LM-1:0]         fxis_o_cb01h,
  output logic [LM-1:0]         fxgu_o_cb01h,
  output logic [LM-1:0]         fxax_o_cb01h,
  output logic [5:0]            fxp_o_cb01h,         // fx's p, pop(issue & guard): cnt's (re:SI-22, SA-30 withdrawn)
  output logic [15:0]           fxc_o_cb01h,         // fx's four 8-lane counts: pipe's count-rule rank
  output logic                  fxhd_o_cb01h,
  output logic [EW-1:0]         fxent_o_cb01h,       // base[slot] + id
  output logic [NBE-1:0]    fxoh_o_cb01h,        // the entry, one-hot (cnt's select)
  output logic [NW-1:0]         xhit_o_cb01h,        // fx's context, when its kind changes one
  output logic [NW-1:0]         xr_o_cb01h,          // fx's context, when it reserves a cru credit (ans; S18)
  // fr, R's register (P10): pipe's array address while R holds, and its
  // R-stage compares.
  output logic                  frv_o_cb01h,
  output logic [WW-1:0]         frw_o_cb01h,
  output logic [SW-1:0]         frsl_o_cb01h,
  output logic                  frc_o_cb01h,         // fr's kind is one cnt counts (arrive, exit, init): its M lead
  // bar's array read: the queue's head and the landing flop.
  output logic                  qne_o_cb01h,
  output logic [WW-1:0]         qhw_o_cb01h,
  output logic                  vb_o_cb01h,
  // The op pipe.
  output logic [NW-1:0]         o1hit_o_cb01h,
  output logic [1:0]            o1k_o_cb01h,         // O1 holds an op 0 [0] or op 1 [1] (bar_row's lead, S18)
  output logic [SW-1:0]         o1sl_o_cb01h,        // O1's slot, base and count (bar_cnt's leads, S18)
  output logic [EW-1:0]         o1bs_o_cb01h,
  output logic [BCW-1:0]        o1ct_o_cb01h,
  output logic                  o2v_o_cb01h,
  output logic [3:0]            o2op_o_cb01h,        // one-hot: [0] free [1] alloc [2] demote [3] restore
  output logic [NW-1:0]         o2hit_o_cb01h,
  output logic [SW-1:0]         o2sl_o_cb01h,
  output logic [WW-1:0]         o2w_o_cb01h,
  output logic [NW-1:0]         o2mk_o_cb01h,
  output logic [EW-1:0]         o2bs_o_cb01h,
  output logic [BCW-1:0]        o2ct_o_cb01h,
  output logic [LIW-1:0]        o2ll_o_cb01h,
  // D's reservation, the kill's hold, and busy (ans's quiesced, S19).
  output logic                  frsv_o_cb01h,
  output logic                  fhold_o_cb01h,
  output logic                  busy_o_cb01h,
  // The credits, into the wrapper's credit flops.
  output logic                  bar_credit_o_cb01h,
  output logic                  op_credit_o_cb01h
);

  localparam int NB = CD + 1;        // a channel's candidates: the entries, and the port at CD
  localparam int NE = 2 * CD;        // the age matrix's entries: bar 0..CD-1, op CD..NE-1
  localparam int NP = NE * (NE - 1) / 2;

  // The bench's mutants (test/syu/run-rtl.sh), each a model behaviour the
  // bench must catch.
`ifdef CCV_MUT_FRONT_KILLKEEP
  localparam bit M_KILLKEEP = 1'b1;   // the kill keeps a queued report
`else
  localparam bit M_KILLKEEP = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_LATE
  localparam bit M_LATE = 1'b1;       // P6 off: D takes a message a cycle after it lands
`else
  localparam bit M_LATE = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_NOFRSV
  localparam bit M_NOFRSV = 1'b1;     // the cru test without frsv
`else
  localparam bit M_NOFRSV = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_NOLA
  localparam bit M_NOLA = 1'b1;       // the check hold without the look-ahead
`else
  localparam bit M_NOLA = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_NODROP
  localparam bit M_NODROP = 1'b1;     // a killed context's report is issued, not dropped
`else
  localparam bit M_NODROP = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_PGRP
  localparam bit M_PGRP = 1'b1;       // p's top 8-lane group not counted
`else
  localparam bit M_PGRP = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_NOAGE
  localparam bit M_NOAGE = 1'b1;      // P11 off: a passed-over op keeps landing order
`else
  localparam bit M_NOAGE = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_OPFIRST
  localparam bit M_OPFIRST = 1'b1;    // an op overtakes an older report
`else
  localparam bit M_OPFIRST = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_BUSYLATE
  localparam bit M_BUSYLATE = 1'b1;   // busy without the arriving valids
`else
  localparam bit M_BUSYLATE = 1'b0;
`endif
`ifdef CCV_MUT_FRONT_FXARAW
  localparam bit M_FXARAW = 1'b1;     // fxa without the kill that acts next cycle
`else
  localparam bit M_FXARAW = 1'b0;
`endif

  // The pair (a, b), a < b, in the age matrix: set when a is the older.
  function automatic int pix(input int a, input int b);
    return a * (2 * NE - a - 1) / 2 + (b - a - 1);
  endfunction

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The landing flops and the kill's act (ungated) ----
  (* keep *) logic vb_q_cb01h;                   // D's, with an output copy (NGD-7)
  (* keep *) logic kact_q_cb01h, kact_h_cb01h;   // kact_h: hold_d's copy
  logic vo_q_cb01h;
  (* keep *) logic vb_k_cb01h;                   // vb_o's copy
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      vb_q_cb01h   <= 1'b0;
      vb_k_cb01h   <= 1'b0;
      vo_q_cb01h   <= 1'b0;
      kact_q_cb01h <= 1'b0;
      kact_h_cb01h <= 1'b0;
    end else begin
      vb_q_cb01h   <= bar_valid_cb00h;
      vb_k_cb01h   <= bar_valid_cb00h;
      vo_q_cb01h   <= op_valid_cb00h;
      kact_q_cb01h <= kv_cb00h;
      kact_h_cb01h <= kv_cb00h;
    end
  end

  // ---- The queues ----
  // Flat vectors (CCV-L26): entry e's payload at [BPW*e +: BPW].
  logic [CD*BPW-1:0] bq_q_cb01h;     // the bar queue's entries
  // p, the popcount of issue & guard, split across landing and R (SA,
  // re:SI-22, SYU tab rev 135; a whole count at R had no margin): a
  // report's four 8-lane counts as it lands, into its entry (pq), D's take
  // moves them to fr (frp) with its fields, and R adds the four into fx
  // (fxp). The mutant PGRP drops the top group.
  logic [CD*16-1:0]  pq_q_cb01h;     // each entry's four 8-lane counts
  logic [15:0]       pl_cb00h;       // the landing report's
  always_comb
    for (int g = 0; g < 4; g++)
      pl_cb00h[4*g +: 4] = (M_PGRP && g == 3) ? 4'd0 :
                           4'($countones(bar_payload_cb00h[B_IS + 8*g +: 8] & bar_payload_cb00h[B_GU + 8*g +: 8]));
  logic [CD*OPW-1:0] oq_q_cb01h;     // the op queue's
  logic [CD-1:0]     bv_q_cb01h, ov_q_cb01h;   // their valid bits
  logic [CD-1:0]     kq_q_cb01h;               // each entry's bit of the kill's mask
  (* keep *) logic   qne_k_cb01h;              // qne_o: a queued report (NGD-7)
  logic              opd_q_cb01h;              // P11: the oldest op was passed over for a report
  logic [NP-1:0]     ag_q_cb01h;     // the age matrix

  // The lowest free entry, written by the message landing this cycle
  // whether or not D takes it (its valid bit says which).
  logic [CD-1:0] bfr_cb01h, ofr_cb01h, wb_cb01h, wo_cb01h;
  assign bfr_cb01h = ~bv_q_cb01h & (bv_q_cb01h + CD'(1));
  assign ofr_cb01h = ~ov_q_cb01h & (ov_q_cb01h + CD'(1));
  assign wb_cb01h  = bfr_cb01h & {CD{vb_q_cb01h}};
  assign wo_cb01h  = ofr_cb01h & {CD{vo_q_cb01h}};

  for (genvar e = 0; e < CD; e++) begin : g_q
    logic           bq_en_cb01h, oq_en_cb01h;
    logic [BPW-1:0] bq_cb01h;
    logic [15:0]    pq_cb01h;
    logic [OPW-1:0] oq_cb01h;
    assign bq_en_cb01h = wb_cb01h[e];
    assign oq_en_cb01h = wo_cb01h[e];
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h)         bq_cb01h <= '0;
      else if (bq_en_cb01h) bq_cb01h <= bar_payload_cb00h;
    end
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h)         pq_cb01h <= '0;
      else if (bq_en_cb01h) pq_cb01h <= pl_cb00h;
    end
    assign pq_q_cb01h[16*e +: 16] = pq_cb01h;
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h)         oq_cb01h <= '0;
      else if (oq_en_cb01h) oq_cb01h <= op_payload_cb00h;
    end
    assign bq_q_cb01h[BPW*e +: BPW] = bq_cb01h;
    assign oq_q_cb01h[OPW*e +: OPW] = oq_cb01h;
  end

  // The age matrix: an entry written this cycle is younger than every
  // other; of the two written together, the report is the older.
  logic [NE-1:0] w8_cb01h;
  logic [NP-1:0] ag_n_cb01h;
  logic          ag_en_cb01h;
  assign w8_cb01h = {wo_cb01h, wb_cb01h};
  for (genvar a = 0; a < NE; a++) begin : g_aga
    for (genvar b = a + 1; b < NE; b++) begin : g_agb
      assign ag_n_cb01h[pix(a, b)] = w8_cb01h[b] || (!w8_cb01h[a] && ag_q_cb01h[pix(a, b)]);
    end
  end
  // Clocked only when the order changes (CG-3): a lone write to the entry
  // that is already the youngest (light traffic writes entry 0 again and
  // again) leaves the matrix as it is. yq, one-hot, is the youngest entry,
  // a flop in the matrix's own gate, so the test is not the matrix's AND
  // across a row (CG-2); yg, that AND, is only the assertion's. Reset makes
  // entry 0 the youngest, as the cleared matrix says.
  logic [NE-1:0] yg_cb01h, yq_q_cb01h, yq_n_cb01h;
  logic          bst_cb01h, ost_cb01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      yg_cb01h[e] = 1'b1;
      for (int a = 0; a < NE; a++)
        if (a < e && !ag_q_cb01h[pix(a, e)]) yg_cb01h[e] = 1'b0;
        else if (a > e && ag_q_cb01h[pix(e, a)]) yg_cb01h[e] = 1'b0;
    end
  // A landing never meets a full queue (syu_front_bar_room, _op_room).
  assign bst_cb01h = |(bfr_cb01h & yq_q_cb01h[CD-1:0]);
  assign ost_cb01h = |(ofr_cb01h & yq_q_cb01h[NE-1:CD]);
  assign ag_en_cb01h = (vb_q_cb01h && (vo_q_cb01h || !bst_cb01h)) ||
                       (vo_q_cb01h && (vb_q_cb01h || !ost_cb01h));
  assign yq_n_cb01h = vo_q_cb01h ? {ofr_cb01h, {CD{1'b0}}} : {{CD{1'b0}}, bfr_cb01h};
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      ag_q_cb01h <= '0;
      yq_q_cb01h <= NBE'(1);
    end else if (ag_en_cb01h) begin
      ag_q_cb01h <= ag_n_cb01h;
      yq_q_cb01h <= yq_n_cb01h;
    end
  end

  // ---- The candidates: the entries, and the port's message at CD ----
  logic [NB*BPW-1:0] bp_cb01h;
  logic [NB*OPW-1:0] op_cb01h;
  assign bp_cb01h = {bar_payload_cb00h, bq_q_cb01h};
  assign op_cb01h = {op_payload_cb00h, oq_q_cb01h};
  logic [NB*WW-1:0] bw_cb01h;      // each report's warp, slot, id, kind, aux
  logic [NB*SW-1:0] bs_cb01h;
  logic [NB*IW-1:0] bi_cb01h;
  logic [NB*3-1:0]  bk_cb01h;
  logic [NB*LM-1:0] bx_cb01h;
  always_comb
    for (int i = 0; i < NB; i++) begin
      bw_cb01h[WW*i +: WW] = bp_cb01h[BPW*i + B_WP +: WW];
      bs_cb01h[SW*i +: SW] = bp_cb01h[BPW*i + B_SL +: SW];
      bi_cb01h[IW*i +: IW] = bp_cb01h[BPW*i + B_ID +: IW];
      bk_cb01h[3*i +: 3]   = bp_cb01h[BPW*i + B_KD +: 3];
      bx_cb01h[LM*i +: LM] = bp_cb01h[BPW*i + B_PH +: LM];
    end

  // Landing order. bo(k, i): bar candidate k is older than bar candidate
  // i; oo(k, j) the same for ops; bop(i, j): report i is older than op j.
  function automatic logic eold(input logic [NP-1:0] ag, input int a, input int b);
    return (a < b) ? ag[pix(a, b)] : !ag[pix(b, a)];
  endfunction
  function automatic logic bo(input logic [NP-1:0] ag, input int k, input int i);
    return (k == CD) ? 1'b0 : (i == CD) ? 1'b1 : eold(ag, k, i);
  endfunction
  function automatic logic oo(input logic [NP-1:0] ag, input int k, input int j);
    return (k == CD) ? 1'b0 : (j == CD) ? 1'b1 : eold(ag, CD + k, CD + j);
  endfunction
  function automatic logic bop(input logic [NP-1:0] ag, input int i, input int j);
    return (j == CD) ? 1'b1 : (i == CD) ? 1'b0 : eold(ag, i, CD + j);
  endfunction

  // The fx and O1/O2 registers D reads (declared ahead).
  (* keep *) logic fxv_q_cb01h, frsv_q_cb01h;   // D's, each with an output copy (NGD-7)
  logic          fla_q_cb01h;
  (* keep *) logic [WW-1:0] fxw_i_cb01h;    // fx's warp and slot, D's copies (NGD-7)
  (* keep *) logic [SW-1:0] fxsl_i_cb01h;
  (* keep *) logic          frv_q_cb01h;    // fr's valid, D's
  logic          frla_q_cb01h;
  (* keep *) logic [WW-1:0] frw_i_cb01h;    // fr's warp and slot, D's copies (NGD-7)
  (* keep *) logic [SW-1:0] frsl_i_cb01h;
  logic          o1v_q_cb01h;
  logic [3:0]    o1oh_q_cb01h;
  logic [SW-1:0] o1sl_q_cb01h;
  // O2's valid, op, slot and mask: the outputs' registers and front's own
  // copies (NGD-7), each (* keep *).
  (* keep *) logic          o2v_q_cb01h, o2v_i_cb01h;
  (* keep *) logic [3:0]    o2oh_q_cb01h, o2oh_i_cb01h;
  (* keep *) logic [SW-1:0] o2sl_q_cb01h, o2sl_i_cb01h;
  (* keep *) logic [NW-1:0] o2mk_q_cb01h, o2mk_i_cb01h;
  logic [WW-1:0] o1w_q_cb01h, o2w_q_cb01h;
  logic [NW-1:0] o1mk_q_cb01h;
  logic [EW-1:0] o1bs_q_cb01h, o2bs_q_cb01h;
  logic [BCW-1:0] o1ct_q_cb01h, o2ct_q_cb01h;
  logic [LIW-1:0] o1ll_q_cb01h, o2ll_q_cb01h;
  logic [NS-1:0]     sv_q_cb01h;       // the slot table, slot s at [W*s +: W]
  logic [NS*EW-1:0]  sb_q_cb01h;
  logic [NS*BCW-1:0] sc_q_cb01h;
  logic [NS*NW-1:0]  sm_q_cb01h;

  // ---- The kill's voids (P4): the queue's and the port's reports ----
  // An entry's place in the mask is its kq flop; the port's report reads
  // the mask by its warp, on its own path only (it is the youngest, so no
  // entry's order waits on it).
  logic [NB-1:0] kvd_cb01h, km_cb01h;   // a candidate the acting kill voids; in the mask
  assign km_cb01h = {kmask_cb00h[bw_cb01h[WW*CD +: WW]], kq_q_cb01h};
  always_comb
    for (int i = 0; i < NB; i++)
      kvd_cb01h[i] = kact_q_cb01h && km_cb01h[i] && (i == CD || !M_KILLKEEP);

  // ---- D's eligibility ----
  logic [NB-1:0] bc_cb01h, oc_cb01h;   // eligible: valid and not voided
  assign bc_cb01h = {vb_q_cb01h && !M_LATE, bv_q_cb01h} & ~kvd_cb01h;
  assign oc_cb01h = {vo_q_cb01h && !M_LATE, ov_q_cb01h};

  // rb: the oldest report; ob: the oldest op. nb (op j at [NB*j +: NB]):
  // the reports older than op j. The oldest op goes only with no report
  // older (opf; P10: never behind a report D takes), or (P11, re:SI-23)
  // when D passed it over for a report at the last take (opd), unless X
  // holds: then a report may still go, and the op waits for X.
  logic [NB-1:0]    rb_cb01h, ob_cb01h, z_cb01h;
  logic [NB*NB-1:0] nb_cb01h;
  always_comb
    for (int i = 0; i < NB; i++) begin
      rb_cb01h[i] = bc_cb01h[i];
      ob_cb01h[i] = oc_cb01h[i];
      for (int k = 0; k < NB; k++)
        if (k != i) begin
          if (bc_cb01h[k] && bo(ag_q_cb01h, k, i)) rb_cb01h[i] = 1'b0;
          if (oc_cb01h[k] && oo(ag_q_cb01h, k, i)) ob_cb01h[i] = 1'b0;
        end
      for (int k = 0; k < NB; k++) nb_cb01h[NB*i + k] = bc_cb01h[k] && bop(ag_q_cb01h, k, i);
      z_cb01h[i]   = !(|nb_cb01h[NB*i +: NB]);
    end
  logic opf_cb01h, rf_cb01h;
  assign opf_cb01h = |(ob_cb01h & z_cb01h);

  // The cru test: cfree and the credit landed (cfcr) less D's reservation
  // last cycle (frsv), >= 1: cfree >= 1 + frsv - cfcr.
  logic cfok_cb01h, cfr_cb01h;
  assign cfr_cb01h  = frsv_q_cb01h && !M_NOFRSV;
`ifdef CCV_MUT_FRONT_NOCFCR
  logic m_cfcr_cb00h;
  assign m_cfcr_cb00h = 1'b0;   // mutant: the landed credit left out
`else
  logic m_cfcr_cb00h;
  assign m_cfcr_cb00h = cfcr_cb00h;
`endif
`ifdef CCV_MUT_FRONT_CFCRHOLD
  // mutant: the landed credit held a cycle too long, so the cycle after it
  // lands it is counted again on top of cfree's own count, an over-count
  // (the cfcr loop's control; SA, re:SI-35)
  logic m_cfcrd_cb01h, m_cfcrd_en_cb00h;
  assign m_cfcrd_en_cb00h = 1'b1;
  always_ff @(posedge syu_core_clk) if (m_cfcrd_en_cb00h) m_cfcrd_cb01h <= cfcr_cb00h;
  assign cfok_cb01h = !cfree_cb00h[FW-1] &&
                      (((m_cfcr_cb00h || m_cfcrd_cb01h) && !cfr_cb01h) ||
                       ((cfr_cb01h && !(m_cfcr_cb00h || m_cfcrd_cb01h)) ? (|cfree_cb00h[FW-2:1]) : (|cfree_cb00h[FW-2:0])));
`else
  assign cfok_cb01h = !cfree_cb00h[FW-1] &&
                      ((m_cfcr_cb00h && !cfr_cb01h) ||
                       ((cfr_cb01h && !m_cfcr_cb00h) ? (|cfree_cb00h[FW-2:1]) : (|cfree_cb00h[FW-2:0])));
`endif

  // Each report's tests: cruNeeds, the check hold (P7), the drop, the
  // look-ahead an exit or n = 0 init sets, the kinds that change a context,
  // and its entry.
  // The drop is the report's context killed. S17 had it also wait for an
  // op 1 in O1 or O2 to the context, which P1 makes unreachable (SA, re:SI-17,
  // SA tab rev 55): w1 is that window, the assertion's alone.
  logic o1p1_cb01h, o2p1_cb01h;
  assign o1p1_cb01h = o1v_q_cb01h && o1oh_q_cb01h[1];
  assign o2p1_cb01h = o2v_i_cb01h && o2oh_i_cb01h[1];
  logic [NB-1:0]    cru_cb01h, chk_cb01h, blk_cb01h, drop_cb01h, la_cb01h, chg_cb01h, w1_cb01h;
  logic [NB*EW-1:0] ent_cb01h;
  always_comb
    for (int i = 0; i < NB; i++) begin
      cru_cb01h[i] = (bk_cb01h[3*i +: 3] == 3'd4 && (|bx_cb01h[LM*i +: LM])) || bk_cb01h[3*i +: 3] == 3'd5;
      chk_cb01h[i] = chk_cb00h[bs_cb01h[SW*i +: SW]] ||
                     (!M_NOLA && fla_q_cb01h && fxsl_i_cb01h == bs_cb01h[SW*i +: SW]) ||
                     (!M_NOLA && frla_q_cb01h && frsl_i_cb01h == bs_cb01h[SW*i +: SW]) ||
                     (!M_NOLA && mla_cb00h && mlsl_cb00h == bs_cb01h[SW*i +: SW]);
      blk_cb01h[i]  = (cru_cb01h[i] && !cfok_cb01h) || chk_cb01h[i];
      drop_cb01h[i] = !M_NODROP && killed_cb00h[bw_cb01h[WW*i +: WW]];
      w1_cb01h[i]   = (o1p1_cb01h && o1mk_q_cb01h[bw_cb01h[WW*i +: WW]]) ||
                      (o2p1_cb01h && o2mk_i_cb01h[bw_cb01h[WW*i +: WW]]);
      la_cb01h[i]   = bk_cb01h[3*i +: 3] == 3'd3 ||
                      (bk_cb01h[3*i +: 3] == 3'd7 && bx_cb01h[LM*i +: ICW] == '0);
      chg_cb01h[i]  = bk_cb01h[3*i +: 3] == 3'd1 || bk_cb01h[3*i +: 3] == 3'd2 || bk_cb01h[3*i +: 3] == 3'd4 ||
                      bk_cb01h[3*i +: 3] == 3'd5 || bk_cb01h[3*i +: 3] == 3'd6;
      ent_cb01h[EW*i +: EW] = sb_q_cb01h[EW*bs_cb01h[SW*i +: SW] +: EW] + EW'(bi_cb01h[IW*i +: IW]);
    end

  // ---- The take ----
  // kfx, kfr: fx's and fr's bits of the kill's mask, flops kept as the
  // queue's kq are. hold (X holds) and rhold (R holds) drive the control;
  // hold_d and rhold_d are the same holds for the data registers' muxes
  // (fx's, fr's, O1's), from (* keep *) copies of their flops (depth).
  // frmv: fr moves to fx (valid, not killed, X not holding).
  logic hold_cb01h, hold_d_cb01h, rhold_cb01h, rhold_d_cb01h, frmv_cb01h, tkr_cb01h, tko_cb01h, iss_cb01h;
  (* keep *) logic kfx_q_cb01h, kfx_h_cb01h, fxv_h_cb01h;
  (* keep *) logic kfr_q_cb01h, kfr_h_cb01h, frv_h_cb01h;
  logic [NB-1:0] tr_cb01h, to_cb01h;
  // xh: X holds (if valid): M busy next cycle, or (P10) M's count-rule
  // arrive phase writes X's warp's row this cycle, which X then reads
  // from W.
  logic xh_cb01h;
  assign xh_cb01h      = xhold_cb00h || (mcwa_cb00h && mw_cb00h == fxw_i_cb01h);
  assign hold_cb01h    = fxv_q_cb01h && xh_cb01h && !(kact_q_cb01h && kfx_q_cb01h);
  assign hold_d_cb01h  = fxv_h_cb01h && xh_cb01h && !(kact_h_cb01h && kfx_h_cb01h);
  assign rhold_cb01h   = frv_q_cb01h && hold_cb01h && !(kact_q_cb01h && kfr_q_cb01h);
  assign rhold_d_cb01h = frv_h_cb01h && hold_d_cb01h && !(kact_h_cb01h && kfr_h_cb01h);
  assign frmv_cb01h    = frv_q_cb01h && !hold_cb01h && !(kact_q_cb01h && kfr_q_cb01h);
  // rf: a report goes next. opd implies a valid op (ops are never voided),
  // so opd alone stands for ob's; the deferred op goes ahead of any report
  // unless X holds (P11).
  assign rf_cb01h      = (|bc_cb01h) && !opf_cb01h && !(opd_q_cb01h && !M_NOAGE && !hold_cb01h);
  // tko: the oldest op goes first (opf), never behind a report (P10), and
  // not while X holds (O1 holds with it). The mutant OPFIRST lets any op
  // overtake.
  // sd: rb without the port report's void, for everything D reads only
  // with a take (a voided port report is never taken; with any report
  // taken, sd is rb): the port's kill lookup stays off the fields' select.
  logic [NB-1:0] sd_cb01h;
  assign sd_cb01h = {!(|bc_cb01h[CD-1:0]), rb_cb01h[CD-1:0]};
  logic rbk_cb01h;   // the oldest report is blocked
  assign rbk_cb01h  = |(sd_cb01h & blk_cb01h);
  assign tkr_cb01h  = !rhold_cb01h && rf_cb01h && !rbk_cb01h;
  assign tko_cb01h  = !hold_cb01h && (M_OPFIRST ? (|oc_cb01h) : (opf_cb01h || (opd_q_cb01h && !M_NOAGE)));
  assign tr_cb01h   = rb_cb01h & {NB{tkr_cb01h}};
  assign to_cb01h   = ob_cb01h & {NB{tko_cb01h}};
  assign iss_cb01h  = tkr_cb01h && !(|(sd_cb01h & drop_cb01h));

  // The oldest report's fields (AND-OR on sd).
  logic [BPW-1:0] sb_cb01h;
  logic [15:0]    sp_cb01h;
  logic [NB*16-1:0] pp_cb01h;
  assign pp_cb01h = {pl_cb00h, pq_q_cb01h};
  logic [EW-1:0]  se_cb01h;
  logic [NBE-1:0] seoh_cb01h;   // se one-hot: each candidate's decoded, then sd
  logic           scru_cb01h, sla_cb01h, schg_cb01h, skm_cb01h;
  always_comb begin
    sb_cb01h = '0;
    sp_cb01h = '0;
    se_cb01h = '0;
    seoh_cb01h = {{(NBE-1){1'b0}}, !(|sd_cb01h)};   // none: se's 0
    for (int i = 0; i < NB; i++) begin
      seoh_cb01h |= (NBE'(1) << ent_cb01h[EW*i +: EW]) & {NBE{sd_cb01h[i]}};
      sb_cb01h |= bp_cb01h[BPW*i +: BPW] & {BPW{sd_cb01h[i]}};
      sp_cb01h |= pp_cb01h[16*i +: 16] & {16{sd_cb01h[i]}};
      se_cb01h |= ent_cb01h[EW*i +: EW] & {EW{sd_cb01h[i]}};
    end
  end
  assign scru_cb01h = |(sd_cb01h & cru_cb01h);
  assign sla_cb01h  = |(sd_cb01h & la_cb01h);
  assign schg_cb01h = |(sd_cb01h & chg_cb01h);
  assign skm_cb01h  = |(sd_cb01h & km_cb01h);

  // ---- The queues' valid bits ----
  logic [CD-1:0] bv_n_cb01h, ov_n_cb01h, kq_n_cb01h;
  logic          qv_en_cb01h;
  // kq[e] = kmask[entry e's warp] for each valid entry, with the mask after
  // the cycle: loaded with the entry, and again under each kill's mask.
  logic [NW-1:0] kmn_cb00h;
  // AND-OR: kv picks the landing mask, else the last kill's.
  assign kmn_cb00h = (kill_warp_mask_cb00h & {NW{kv_cb00h}}) |
                     (kmask_cb00h & {NW{!kv_cb00h}});
  always_comb
    for (int e = 0; e < CD; e++)
      kq_n_cb01h[e] = kmn_cb00h[wb_cb01h[e] ? bw_cb01h[WW*CD +: WW] : bw_cb01h[WW*e +: WW]];
  logic [NB-1:0] kmc_cb01h;   // each candidate's bit of the mask after the cycle (fx's kfx)
  always_comb
    for (int i = 0; i < NB; i++) kmc_cb01h[i] = kmn_cb00h[bw_cb01h[WW*i +: WW]];
  assign bv_n_cb01h = (bv_q_cb01h & ~tr_cb01h[CD-1:0] & ~kvd_cb01h[CD-1:0]) |
                      (wb_cb01h & {CD{!(tr_cb01h[CD] || kvd_cb01h[CD])}});
  assign ov_n_cb01h = (ov_q_cb01h & ~to_cb01h[CD-1:0]) | (wo_cb01h & {CD{!to_cb01h[CD]}});
  assign qv_en_cb01h = vb_q_cb01h || vo_q_cb01h || (|bv_q_cb01h) || (|ov_q_cb01h);
  // P11: set when D takes a report with an eligible op waiting (P10 takes
  // one message a cycle); cleared when the op goes.
  logic opd_n_cb01h;
  assign opd_n_cb01h = (tkr_cb01h && (|oc_cb01h)) || (opd_q_cb01h && !tko_cb01h);
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      bv_q_cb01h <= '0;
      ov_q_cb01h <= '0;
      kq_q_cb01h <= '0;
      qne_k_cb01h <= 1'b0;
      opd_q_cb01h <= 1'b0;
    end else if (qv_en_cb01h) begin
      bv_q_cb01h <= bv_n_cb01h;
      ov_q_cb01h <= ov_n_cb01h;
      kq_q_cb01h <= kq_n_cb01h;
      qne_k_cb01h <= |bv_n_cb01h;
      opd_q_cb01h <= opd_n_cb01h;
    end
  end

  // The bar queue's head after the cycle (bar's array address): the oldest
  // entry left, else the port's message, queued.
  // Reports leave in order, so the head after the cycle is the oldest entry
  // the kill leaves (rb's entries) or, when D takes it, the next oldest
  // (h2), both ready before the take, which only picks between them; with
  // none left, the port's message, queued.
  logic [CD-1:0] h2_cb01h;
  logic [WW-1:0] qw1_cb01h, qw2_cb01h, qhw_n_cb01h;
  always_comb begin
    qw1_cb01h = bw_cb01h[WW*CD +: WW] & {WW{!(|rb_cb01h[CD-1:0])}};
    qw2_cb01h = bw_cb01h[WW*CD +: WW];
    for (int e = 0; e < CD; e++) begin
      h2_cb01h[e] = bc_cb01h[e] && !rb_cb01h[e];
      for (int k = 0; k < CD; k++)
        if (k != e && bc_cb01h[k] && !rb_cb01h[k] && eold(ag_q_cb01h, k, e)) h2_cb01h[e] = 1'b0;
      qw1_cb01h |= bw_cb01h[WW*e +: WW] & {WW{rb_cb01h[e]}};
    end
    qw2_cb01h &= {WW{!(|h2_cb01h)}};
    for (int e = 0; e < CD; e++) qw2_cb01h |= bw_cb01h[WW*e +: WW] & {WW{h2_cb01h[e]}};
    qhw_n_cb01h = (tkr_cb01h && (|rb_cb01h[CD-1:0])) ? qw2_cb01h : qw1_cb01h;
  end

  // ---- fr, R's register, and fx, X's (P10) ----
  // fr's data loads the oldest report under vb or a queued one and keeps
  // its own value while R holds; fx's loads fr's under fr valid and keeps
  // its own while X holds. Their control (valid, the slices' leads, the
  // look-ahead, frsv, fhold, the queue's head) under any of these.
  logic [WW-1:0]  frw_q_cb01h;
  logic [SW-1:0]  frsl_q_cb01h;
  logic [IW-1:0]  frid_q_cb01h;
  logic [2:0]     frkd_q_cb01h;
  (* keep *) logic frc_k_cb01h;   // frc_o's: fr's kind is an arrive (0), exit (3) or init (7)
  logic [LM-1:0]  fris_q_cb01h, frgu_q_cb01h, frax_q_cb01h;
  logic [15:0]    frp_q_cb01h;
  logic           frhd_q_cb01h;
  logic [EW-1:0]  frent_q_cb01h;
  logic           frd_en_cb01h;
  assign frd_en_cb01h = vb_q_cb01h || (|bv_q_cb01h);
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      frw_q_cb01h   <= '0;
      frw_i_cb01h   <= '0;
      frsl_q_cb01h  <= '0;
      frsl_i_cb01h  <= '0;
      frid_q_cb01h  <= '0;
      frkd_q_cb01h  <= '0;
      frc_k_cb01h   <= 1'b0;
      fris_q_cb01h  <= '0;
      frgu_q_cb01h  <= '0;
      frax_q_cb01h  <= '0;
      frp_q_cb01h   <= '0;
      frhd_q_cb01h  <= 1'b0;
      frent_q_cb01h <= '0;
    end else if (frd_en_cb01h) begin
      // A held fr takes its own value back (AND-OR).
      frw_q_cb01h   <= (frw_q_cb01h & {WW{rhold_d_cb01h}})   | (sb_cb01h[B_WP +: WW] & {WW{!rhold_d_cb01h}});
      frw_i_cb01h   <= (frw_i_cb01h & {WW{rhold_d_cb01h}})   | (sb_cb01h[B_WP +: WW] & {WW{!rhold_d_cb01h}});
      frsl_q_cb01h  <= (frsl_q_cb01h & {SW{rhold_d_cb01h}})  | (sb_cb01h[B_SL +: SW] & {SW{!rhold_d_cb01h}});
      frsl_i_cb01h  <= (frsl_i_cb01h & {SW{rhold_d_cb01h}})  | (sb_cb01h[B_SL +: SW] & {SW{!rhold_d_cb01h}});
      frid_q_cb01h  <= (frid_q_cb01h & {IW{rhold_d_cb01h}})  | (sb_cb01h[B_ID +: IW] & {IW{!rhold_d_cb01h}});
      frkd_q_cb01h  <= (frkd_q_cb01h & {3{rhold_d_cb01h}})   | (sb_cb01h[B_KD +: 3] & {3{!rhold_d_cb01h}});
      frc_k_cb01h   <= (frc_k_cb01h && rhold_d_cb01h) ||
                       (!rhold_d_cb01h && (sb_cb01h[B_KD +: 3] == 3'd0 || sb_cb01h[B_KD +: 3] == 3'd3 ||
                                           sb_cb01h[B_KD +: 3] == 3'd7));
      fris_q_cb01h  <= (fris_q_cb01h & {LM{rhold_d_cb01h}})  | (sb_cb01h[B_IS +: LM] & {LM{!rhold_d_cb01h}});
      frgu_q_cb01h  <= (frgu_q_cb01h & {LM{rhold_d_cb01h}})  | (sb_cb01h[B_GU +: LM] & {LM{!rhold_d_cb01h}});
      frax_q_cb01h  <= (frax_q_cb01h & {LM{rhold_d_cb01h}})  | (sb_cb01h[B_PH +: LM] & {LM{!rhold_d_cb01h}});
      frp_q_cb01h   <= (frp_q_cb01h & {16{rhold_d_cb01h}})   | (sp_cb01h & {16{!rhold_d_cb01h}});
      frhd_q_cb01h  <= (frhd_q_cb01h && rhold_d_cb01h)        || (sb_cb01h[0] && !rhold_d_cb01h);
      frent_q_cb01h <= (frent_q_cb01h & {EW{rhold_d_cb01h}}) | (se_cb01h & {EW{!rhold_d_cb01h}});
    end
  end

  // fxw, fxsl, fxid: bar's (pipe's and cnt's); the _r copies are row's alone, so
  // its X paths (cov_pre, rv_other) carry only its own loads (syu_bar's unit).
  // fxid's _c copy is cnt's alone (its one-hot decode), so pipe's wide reads
  // by fxid do not share a fanout tree with it (TI-958, syu_bar's unit).
  (* keep *) logic [WW-1:0] fxw_q_cb01h, fxw_r_cb01h;
  (* keep *) logic [SW-1:0] fxsl_q_cb01h, fxsl_r_cb01h;
  (* keep *) logic [IW-1:0] fxid_q_cb01h, fxid_r_cb01h, fxid_c_cb01h;
  (* keep *) logic [NI-1:0] fxio_q_cb01h;
  logic [NI-1:0]  frio_cb01h;
  assign frio_cb01h = NI'(1) << frid_q_cb01h;   // fr's id, decoded as it moves
  logic [2:0]     fxkd_q_cb01h;
  logic [LM-1:0]  fxis_q_cb01h, fxgu_q_cb01h, fxax_q_cb01h;
  (* keep *) logic [5:0] fxp_q_cb01h;
  (* keep *) logic [15:0] fxc_q_cb01h;
  logic [5:0]     frps_cb01h;
  assign frps_cb01h = 6'(frp_q_cb01h[3:0]) + 6'(frp_q_cb01h[7:4]) + 6'(frp_q_cb01h[11:8]) + 6'(frp_q_cb01h[15:12]);
  logic           fxhd_q_cb01h;
  logic [EW-1:0]  fxent_q_cb01h;
  logic [NBE-1:0] fxoh_q_cb01h, froh_cb01h;
  logic           fxd_en_cb01h;
  assign froh_cb01h   = NBE'(1) << frent_q_cb01h;   // fr's entry, decoded as it moves
  assign fxd_en_cb01h = frv_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      fxw_q_cb01h   <= '0;
      fxw_r_cb01h   <= '0;
      fxw_i_cb01h   <= '0;
      fxsl_q_cb01h  <= '0;
      fxsl_r_cb01h  <= '0;
      fxsl_i_cb01h  <= '0;
      fxid_q_cb01h  <= '0;
      fxid_r_cb01h  <= '0;
      fxid_c_cb01h  <= '0;
      fxio_q_cb01h  <= NI'(1);
      fxkd_q_cb01h  <= '0;
      fxis_q_cb01h  <= '0;
      fxgu_q_cb01h  <= '0;
      fxax_q_cb01h  <= '0;
      fxp_q_cb01h   <= '0;
      fxc_q_cb01h   <= '0;
      fxhd_q_cb01h  <= 1'b0;
      fxent_q_cb01h <= '0;
      fxoh_q_cb01h  <= NBE'(1);
    end else if (fxd_en_cb01h) begin
      // A held fx takes its own value back (AND-OR).
      fxw_q_cb01h   <= (fxw_q_cb01h & {WW{hold_d_cb01h}})   | (frw_q_cb01h & {WW{!hold_d_cb01h}});
      fxw_r_cb01h   <= (fxw_r_cb01h & {WW{hold_d_cb01h}})   | (frw_q_cb01h & {WW{!hold_d_cb01h}});
      fxw_i_cb01h   <= (fxw_i_cb01h & {WW{hold_d_cb01h}})   | (frw_q_cb01h & {WW{!hold_d_cb01h}});
      fxsl_q_cb01h  <= (fxsl_q_cb01h & {SW{hold_d_cb01h}})  | (frsl_q_cb01h & {SW{!hold_d_cb01h}});
      fxsl_r_cb01h  <= (fxsl_r_cb01h & {SW{hold_d_cb01h}})  | (frsl_q_cb01h & {SW{!hold_d_cb01h}});
      fxsl_i_cb01h  <= (fxsl_i_cb01h & {SW{hold_d_cb01h}})  | (frsl_q_cb01h & {SW{!hold_d_cb01h}});
      fxid_q_cb01h  <= (fxid_q_cb01h & {IW{hold_d_cb01h}})  | (frid_q_cb01h & {IW{!hold_d_cb01h}});
      fxid_r_cb01h  <= (fxid_r_cb01h & {IW{hold_d_cb01h}})  | (frid_q_cb01h & {IW{!hold_d_cb01h}});
      fxid_c_cb01h  <= (fxid_c_cb01h & {IW{hold_d_cb01h}})  | (frid_q_cb01h & {IW{!hold_d_cb01h}});
      fxio_q_cb01h  <= (fxio_q_cb01h & {NI{hold_d_cb01h}})  | (frio_cb01h & {NI{!hold_d_cb01h}});
      fxkd_q_cb01h  <= (fxkd_q_cb01h & {3{hold_d_cb01h}})   | (frkd_q_cb01h & {3{!hold_d_cb01h}});
      fxis_q_cb01h  <= (fxis_q_cb01h & {LM{hold_d_cb01h}})  | (fris_q_cb01h & {LM{!hold_d_cb01h}});
      fxgu_q_cb01h  <= (fxgu_q_cb01h & {LM{hold_d_cb01h}})  | (frgu_q_cb01h & {LM{!hold_d_cb01h}});
      fxax_q_cb01h  <= (fxax_q_cb01h & {LM{hold_d_cb01h}})  | (frax_q_cb01h & {LM{!hold_d_cb01h}});
      fxp_q_cb01h   <= (fxp_q_cb01h & {6{hold_d_cb01h}})    | (frps_cb01h & {6{!hold_d_cb01h}});
      fxc_q_cb01h   <= (fxc_q_cb01h & {16{hold_d_cb01h}})   | (frp_q_cb01h & {16{!hold_d_cb01h}});
      fxhd_q_cb01h  <= (fxhd_q_cb01h && hold_d_cb01h)        || (frhd_q_cb01h && !hold_d_cb01h);
      fxent_q_cb01h <= (fxent_q_cb01h & {EW{hold_d_cb01h}}) | (frent_q_cb01h & {EW{!hold_d_cb01h}});
      fxoh_q_cb01h  <= (fxoh_q_cb01h & {NBE{hold_d_cb01h}}) | (froh_cb01h & {NBE{!hold_d_cb01h}});
    end
  end

  (* keep *) logic fxv_k_cb01h, frsv_k_cb01h, frv_k_cb01h;   // fxv_o's, frsv_o's and frv_o's copies (NGD-7)
  // fxa: fx valid with the kill that acts next cycle applied (kv now, kfx's
  // next value), so it reads as the model's X after the kill: cnt's and
  // row's fx valid. fxv stays front's own (the kill acts on it from kact).
  // Built from the data side's copies (hold_d, frv_h, kact_h, kfr_h) and
  // the kill's mask input, so the control hold's fanout stays as it was.
  (* keep *) logic fxa_k_cb01h;
  logic          kfxn_cb01h, fxa_n_cb01h, kxx_cb01h, kxr_cb01h;
  logic [NW-1:0] xhit_q_cb01h, xdec_cb01h, frhit_q_cb01h;
  // xr: X holds a reserving report (nanowait aux != 0, mwait), its context
  // one-hot, for ans's reservation (S16). Front drives it, since X's
  // register is fx (S18, re:SI-18 (5)). frhit and frr are R's, moving
  // with fr.
  logic [NW-1:0] xr_q_cb01h, xrd_cb01h, frr_q_cb01h;
  logic          fhold_q_cb01h;
  logic [WW-1:0] qhw_q_cb01h;
  logic          fxc_en_cb01h;
  always_comb begin
    xdec_cb01h = '0;
    xdec_cb01h[sb_cb01h[B_WP +: WW]] = schg_cb01h;
    xrd_cb01h = '0;
    xrd_cb01h[sb_cb01h[B_WP +: WW]] = scru_cb01h;
  end
  assign kfxn_cb01h   = hold_cb01h ? kmn_cb00h[fxw_i_cb01h] : kmn_cb00h[frw_i_cb01h];
  // fxa's next: hold or frmv (fr moves), less the kill that lands now.
  assign kxx_cb01h   = kv_cb00h && kill_warp_mask_cb00h[fxw_i_cb01h] && !M_FXARAW;
  assign kxr_cb01h   = kv_cb00h && kill_warp_mask_cb00h[frw_i_cb01h] && !M_FXARAW;
  assign fxa_n_cb01h = (hold_d_cb01h && !kxx_cb01h) ||
                       (!hold_d_cb01h && frv_h_cb01h && !(kact_h_cb01h && kfr_h_cb01h) && !kxr_cb01h);
  assign fxc_en_cb01h = vb_q_cb01h || (|bv_q_cb01h) || fxv_q_cb01h || frv_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      frv_q_cb01h   <= 1'b0;
      frv_k_cb01h   <= 1'b0;
      frv_h_cb01h   <= 1'b0;
      frhit_q_cb01h <= '0;
      frr_q_cb01h   <= '0;
      frla_q_cb01h  <= 1'b0;
      kfr_q_cb01h   <= 1'b0;
      kfr_h_cb01h   <= 1'b0;
      fxv_q_cb01h   <= 1'b0;
      fxv_k_cb01h   <= 1'b0;
      fxa_k_cb01h   <= 1'b0;
      xhit_q_cb01h  <= '0;
      xr_q_cb01h    <= '0;
      fla_q_cb01h   <= 1'b0;
      frsv_q_cb01h  <= 1'b0;
      frsv_k_cb01h  <= 1'b0;
      fhold_q_cb01h <= 1'b0;
      kfx_q_cb01h   <= 1'b0;
      kfx_h_cb01h   <= 1'b0;
      fxv_h_cb01h   <= 1'b0;
      qhw_q_cb01h   <= '0;
    end else if (fxc_en_cb01h) begin
      frv_q_cb01h   <= iss_cb01h || rhold_cb01h;
      frv_k_cb01h   <= iss_cb01h || rhold_cb01h;
      frv_h_cb01h   <= iss_cb01h || rhold_cb01h;
      frhit_q_cb01h <= (xdec_cb01h & {NW{iss_cb01h}}) | (frhit_q_cb01h & {NW{rhold_d_cb01h}});
      frr_q_cb01h   <= (xrd_cb01h & {NW{iss_cb01h}}) | (frr_q_cb01h & {NW{rhold_d_cb01h}});
      frla_q_cb01h  <= (iss_cb01h && sla_cb01h) || (rhold_cb01h && frla_q_cb01h);
      kfr_q_cb01h   <= rhold_cb01h ? kmn_cb00h[frw_i_cb01h] : (|(sd_cb01h & kmc_cb01h));
      kfr_h_cb01h   <= rhold_cb01h ? kmn_cb00h[frw_i_cb01h] : (|(sd_cb01h & kmc_cb01h));
      fxv_q_cb01h   <= frmv_cb01h || hold_cb01h;
      fxv_k_cb01h   <= frmv_cb01h || hold_cb01h;
      fxa_k_cb01h   <= fxa_n_cb01h;
      fxv_h_cb01h   <= frmv_cb01h || hold_cb01h;
      xhit_q_cb01h  <= (frhit_q_cb01h & {NW{frmv_cb01h}}) | (xhit_q_cb01h & {NW{hold_d_cb01h}});
      xr_q_cb01h    <= (frr_q_cb01h & {NW{frmv_cb01h}}) | (xr_q_cb01h & {NW{hold_d_cb01h}});
      fla_q_cb01h   <= (frmv_cb01h && frla_q_cb01h) || (hold_cb01h && fla_q_cb01h);
      frsv_q_cb01h  <= iss_cb01h && scru_cb01h;
      frsv_k_cb01h  <= iss_cb01h && scru_cb01h;
      // fr or fx holds a context of the kill's mask after the cycle.
      fhold_q_cb01h <= (iss_cb01h && skm_cb01h) || (hold_cb01h && kfx_q_cb01h) ||
                       (frv_q_cb01h && kfr_q_cb01h && !kact_q_cb01h);
      kfx_q_cb01h   <= kfxn_cb01h;
      kfx_h_cb01h   <= kfxn_cb01h;
      qhw_q_cb01h   <= qhw_n_cb01h;
    end
  end

  // ---- The slot table's next contents (O2's write at M) ----
  logic [NS-1:0]    swr_cb01h;   // O2 writes the slot: an op 1 or an op 0
  logic [NS*NW-1:0] sm_n_cb01h;
  always_comb
    for (int s = 0; s < NS; s++) begin
      // An op 0 to an empty slot changes nothing, so it does not clock the
      // row (CG-3).
      swr_cb01h[s] = o2v_i_cb01h && (o2oh_i_cb01h[1] || (o2oh_i_cb01h[0] && sv_q_cb01h[s])) &&
                     o2sl_i_cb01h == SW'(s);
      // AND-OR for the same reason as kmn: the slot's row keeps sl_en.
      sm_n_cb01h[NW*s +: NW] = (o2mk_i_cb01h & {NW{o2oh_i_cb01h[1] && swr_cb01h[s]}}) |
                               (sm_q_cb01h[NW*s +: NW] & {NW{!swr_cb01h[s]}});
    end
  for (genvar s = 0; s < NS; s++) begin : g_slot
    logic           sl_en_cb01h, svr_cb01h;
    logic [EW-1:0]  sbr_cb01h;
    logic [BCW-1:0] scr_cb01h;
    logic [NW-1:0]  smr_cb01h;
    assign sl_en_cb01h = swr_cb01h[s];
    always_ff @(posedge syu_core_clk) begin
      if (rst_r01h) begin
        svr_cb01h <= 1'b0;
        sbr_cb01h <= '0;
        scr_cb01h <= '0;
        smr_cb01h <= '0;
      end else if (sl_en_cb01h) begin
        svr_cb01h <= o2oh_i_cb01h[1];
        sbr_cb01h <= o2bs_q_cb01h & {EW{o2oh_i_cb01h[1]}};
        scr_cb01h <= o2ct_q_cb01h & {BCW{o2oh_i_cb01h[1]}};
        smr_cb01h <= o2mk_i_cb01h & {NW{o2oh_i_cb01h[1]}};
      end
    end
    assign sv_q_cb01h[s]           = svr_cb01h;
    assign sb_q_cb01h[EW*s +: EW]   = sbr_cb01h;
    assign sc_q_cb01h[BCW*s +: BCW] = scr_cb01h;
    assign sm_q_cb01h[NW*s +: NW]   = smr_cb01h;
  end

  // ---- O1 ----
  // Each op candidate's lead, decoded at source, as O1's after D takes it:
  // op 1 its warp mask, op 0 its slot's contexts and an op 1 to the slot
  // in O2 (O1's op now), ops 2 and 3 the warp. While O1 holds, its own
  // (O2 empties).
  logic [NB*4-1:0]  ooh_cb01h;
  logic [NB*NW-1:0] hc_cb01h;
  logic [NW-1:0]    hh_cb01h;
  always_comb begin
    for (int j = 0; j < NB; j++) begin
      ooh_cb01h[4*j +: 4] = 4'b0001 << op_cb01h[OPW*j + O_OP +: 2];
      hc_cb01h[NW*j +: NW] = '0;
      if (ooh_cb01h[4*j + 1]) hc_cb01h[NW*j +: NW] = op_cb01h[OPW*j + O_MK +: NW];
      else if (ooh_cb01h[4*j])
        hc_cb01h[NW*j +: NW] = sm_n_cb01h[NW*op_cb01h[OPW*j + O_SL +: SW] +: NW] |
                               (o1mk_q_cb01h & {NW{o1v_q_cb01h && o1oh_q_cb01h[1] &&
                                                   o1sl_q_cb01h == op_cb01h[OPW*j + O_SL +: SW]}});
      else hc_cb01h[NW*j +: NW] = NW'(1) << op_cb01h[OPW*j + O_WP +: WW];
    end
    hh_cb01h = '0;
    if (o1oh_q_cb01h[1]) hh_cb01h = o1mk_q_cb01h;
    else if (o1oh_q_cb01h[0]) hh_cb01h = sm_n_cb01h[NW*o1sl_q_cb01h +: NW];
    else hh_cb01h[o1w_q_cb01h] = 1'b1;
  end

  logic [OPW-1:0] so_cb01h;
  logic [3:0]     soh_cb01h;
  logic [NW-1:0]  o1hit_n_cb01h, hcs_cb01h;
  always_comb begin
    so_cb01h = '0;
    soh_cb01h = '0;
    hcs_cb01h = '0;
    for (int j = 0; j < NB; j++) begin
      so_cb01h  |= op_cb01h[OPW*j +: OPW] & {OPW{ob_cb01h[j]}};
      soh_cb01h |= ooh_cb01h[4*j +: 4] & {4{ob_cb01h[j]}};
      hcs_cb01h |= hc_cb01h[NW*j +: NW] & {NW{ob_cb01h[j]}};
    end
    // the take qualifies the oldest op's contexts last (depth)
    o1hit_n_cb01h = (hh_cb01h & {NW{hold_cb01h && o1v_q_cb01h}}) | (hcs_cb01h & {NW{tko_cb01h}});
  end

  logic o1d_en_cb01h, o1c_en_cb01h;
  logic [NW-1:0] o1hit_q_cb01h;
  logic [1:0]    o1k_q_cb01h;    // the output's alone (NGD-7)
  (* keep *) logic [SW-1:0]  o1sl_k_cb01h;   // the outputs' copies (NGD-7)
  (* keep *) logic [EW-1:0]  o1bs_k_cb01h;
  (* keep *) logic [BCW-1:0] o1ct_k_cb01h;
  assign o1d_en_cb01h = vo_q_cb01h || (|ov_q_cb01h);
  assign o1c_en_cb01h = o1d_en_cb01h || o1v_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      o1oh_q_cb01h <= '0;
      o1sl_q_cb01h <= '0;
      o1w_q_cb01h  <= '0;
      o1mk_q_cb01h <= '0;
      o1bs_q_cb01h <= '0;
      o1ct_q_cb01h <= '0;
      o1ll_q_cb01h <= '0;
      o1sl_k_cb01h <= '0;
      o1bs_k_cb01h <= '0;
      o1ct_k_cb01h <= '0;
    end else if (o1d_en_cb01h) begin
      o1oh_q_cb01h <= (o1oh_q_cb01h & {4{hold_d_cb01h}})   | (soh_cb01h & {4{!hold_d_cb01h}});
      o1sl_q_cb01h <= (o1sl_q_cb01h & {SW{hold_d_cb01h}})  | (so_cb01h[O_SL +: SW] & {SW{!hold_d_cb01h}});
      o1w_q_cb01h  <= (o1w_q_cb01h & {WW{hold_d_cb01h}})   | (so_cb01h[O_WP +: WW] & {WW{!hold_d_cb01h}});
      o1mk_q_cb01h <= (o1mk_q_cb01h & {NW{hold_d_cb01h}})  | (so_cb01h[O_MK +: NW] & {NW{!hold_d_cb01h}});
      o1bs_q_cb01h <= (o1bs_q_cb01h & {EW{hold_d_cb01h}})  | (so_cb01h[O_BS +: EW] & {EW{!hold_d_cb01h}});
      o1ct_q_cb01h <= (o1ct_q_cb01h & {BCW{hold_d_cb01h}}) | (so_cb01h[O_CT +: BCW] & {BCW{!hold_d_cb01h}});
      o1ll_q_cb01h <= (o1ll_q_cb01h & {LIW{hold_d_cb01h}}) | (so_cb01h[0 +: LIW] & {LIW{!hold_d_cb01h}});
      o1sl_k_cb01h <= (o1sl_k_cb01h & {SW{hold_d_cb01h}})  | (so_cb01h[O_SL +: SW] & {SW{!hold_d_cb01h}});
      o1bs_k_cb01h <= (o1bs_k_cb01h & {EW{hold_d_cb01h}})  | (so_cb01h[O_BS +: EW] & {EW{!hold_d_cb01h}});
      o1ct_k_cb01h <= (o1ct_k_cb01h & {BCW{hold_d_cb01h}}) | (so_cb01h[O_CT +: BCW] & {BCW{!hold_d_cb01h}});
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      o1v_q_cb01h   <= 1'b0;
      o1hit_q_cb01h <= '0;
      o1k_q_cb01h   <= '0;
    end else if (o1c_en_cb01h) begin
      o1v_q_cb01h   <= (hold_cb01h && o1v_q_cb01h) || tko_cb01h;
      o1hit_q_cb01h <= o1hit_n_cb01h;
      o1k_q_cb01h   <= (o1k_q_cb01h & {2{hold_cb01h}}) | (soh_cb01h[1:0] & {2{tko_cb01h}});
    end
  end

  // ---- O2: O1 moves on unless X holds; O2's op applies at M ----
  logic          mv_cb01h;
  logic [NW-1:0] o2hit_q_cb01h, o2hit_n_cb01h;
  assign mv_cb01h = o1v_q_cb01h && !hold_cb01h;
  always_comb begin
    o2hit_n_cb01h = '0;
    if (o1oh_q_cb01h[1]) o2hit_n_cb01h = o1mk_q_cb01h;
    else if (o1oh_q_cb01h[0]) o2hit_n_cb01h = sm_n_cb01h[NW*o1sl_q_cb01h +: NW];
    else o2hit_n_cb01h[o1w_q_cb01h] = 1'b1;
    o2hit_n_cb01h &= {NW{mv_cb01h}};
  end
  logic o2d_en_cb01h, o2c_en_cb01h;
  assign o2d_en_cb01h = o1v_q_cb01h;
  assign o2c_en_cb01h = o1v_q_cb01h || o2v_i_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      o2oh_q_cb01h <= '0;
      o2oh_i_cb01h <= '0;
      o2sl_q_cb01h <= '0;
      o2sl_i_cb01h <= '0;
      o2w_q_cb01h  <= '0;
      o2mk_q_cb01h <= '0;
      o2mk_i_cb01h <= '0;
      o2bs_q_cb01h <= '0;
      o2ct_q_cb01h <= '0;
      o2ll_q_cb01h <= '0;
    end else if (o2d_en_cb01h) begin
      o2oh_q_cb01h <= o1oh_q_cb01h;
      o2oh_i_cb01h <= o1oh_q_cb01h;
      o2sl_q_cb01h <= o1sl_q_cb01h;
      o2sl_i_cb01h <= o1sl_q_cb01h;
      o2w_q_cb01h  <= o1w_q_cb01h;
      o2mk_q_cb01h <= o1mk_q_cb01h;
      o2mk_i_cb01h <= o1mk_q_cb01h;
      o2bs_q_cb01h <= o1bs_q_cb01h;
      o2ct_q_cb01h <= o1ct_q_cb01h;
      o2ll_q_cb01h <= o1ll_q_cb01h;
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      o2v_q_cb01h   <= 1'b0;
      o2v_i_cb01h   <= 1'b0;
      o2hit_q_cb01h <= '0;
    end else if (o2c_en_cb01h) begin
      o2v_q_cb01h   <= mv_cb01h;
      o2v_i_cb01h   <= mv_cb01h;
      o2hit_q_cb01h <= o2hit_n_cb01h;
    end
  end

  // ---- The credits ----
  // Every landing is held, and released the cycle after D takes or the
  // kill voids it, from a flop of the count: cr_dst's release pins arrive
  // by 8 (ccv_common_cr_dst.ngd.json), and the take cannot (SI-17).
  localparam int RLW = $clog2(CD + 1);
  logic [RLW-1:0] brel_n_cb01h, brel_q_cb01h;
  logic           orel_q_cb01h;
  // A take never meets a void (bc), so the count is the voids, plus one
  // when D takes a report: both sums ready, the take picks (depth).
  logic [RLW-1:0] bvd_cb01h, bvd1_cb01h;
  always_comb begin
    bvd_cb01h = RLW'(vb_q_cb01h && kvd_cb01h[CD]);
    for (int e = 0; e < CD; e++) bvd_cb01h += RLW'(bv_q_cb01h[e] && kvd_cb01h[e]);
  end
  assign bvd1_cb01h   = bvd_cb01h + RLW'(1);
  assign brel_n_cb01h = tkr_cb01h ? bvd1_cb01h : bvd_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      brel_q_cb01h <= '0;
      orel_q_cb01h <= 1'b0;
    end else begin
      brel_q_cb01h <= brel_n_cb01h;
      orel_q_cb01h <= tko_cb01h;
    end
  end
  /* verilator lint_off PINCONNECTEMPTY */
  ccv_common_cr_dst #(.FLOPPED(1'b1), .PULSE(1'b0), .DEPTH(CD), .WIDTH(1), .REL_MAX(CD), .RET_MAX(1)) u_bcr (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .valid_in(vb_q_cb01h),
    .land_rel(1'b0), .land_hold(vb_q_cb01h), .rel_n(brel_q_cb01h),
    .credit_o(bar_credit_o_cb01h), .credit_n());
  ccv_common_cr_dst #(.FLOPPED(1'b1), .PULSE(1'b0), .DEPTH(CD), .WIDTH(1), .REL_MAX(1), .RET_MAX(1)) u_ocr (
    .clk(syu_core_clk), .rst_n(rst_cb01h_n), .valid_in(vo_q_cb01h),
    .land_rel(1'b0), .land_hold(vo_q_cb01h), .rel_n(orel_q_cb01h),
    .credit_o(op_credit_o_cb01h), .credit_n());
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- busy (S19): ans's quiesced, a cycle behind front's state ----
  (* keep *) logic busy_q_cb01h;   // to ans (NGD-7: the flop is the output's own)
  logic busy_n_cb01h;
  assign busy_n_cb01h = (!M_BUSYLATE && (bar_valid_cb00h || op_valid_cb00h)) ||
                        vb_q_cb01h || vo_q_cb01h || (|bv_q_cb01h) || (|ov_q_cb01h) ||
                        frv_q_cb01h || fxv_q_cb01h || o1v_q_cb01h || o2v_i_cb01h ||
                        kv_cb00h || kact_q_cb01h || bar_credit_o_cb01h || op_credit_o_cb01h ||
                        (|brel_q_cb01h) || orel_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) busy_q_cb01h <= 1'b1;
    else          busy_q_cb01h <= busy_n_cb01h;
  end

  // ---- The outputs ----
  assign fxv_o_cb01h   = fxv_k_cb01h;
  assign fxa_o_cb01h   = fxa_k_cb01h;
  assign fxw_o_cb01h   = fxw_q_cb01h;
  assign fxwr_o_cb01h = fxw_r_cb01h;
  assign fxsl_o_cb01h  = fxsl_q_cb01h;
  assign fxslr_o_cb01h = fxsl_r_cb01h;
  assign fxid_o_cb01h  = fxid_q_cb01h;
  assign fxidr_o_cb01h = fxid_r_cb01h;
  assign fxidc_o_cb01h = fxid_c_cb01h;
  assign fxio_o_cb01h  = fxio_q_cb01h;
  assign fxkd_o_cb01h  = fxkd_q_cb01h;
  assign fxis_o_cb01h  = fxis_q_cb01h;
  assign fxgu_o_cb01h  = fxgu_q_cb01h;
  assign fxax_o_cb01h  = fxax_q_cb01h;
  assign fxhd_o_cb01h  = fxhd_q_cb01h;
  assign fxent_o_cb01h = fxent_q_cb01h;
  assign fxoh_o_cb01h  = fxoh_q_cb01h;
  assign xhit_o_cb01h  = xhit_q_cb01h;
  assign xr_o_cb01h    = xr_q_cb01h;
  assign frv_o_cb01h   = frv_k_cb01h;
  assign frw_o_cb01h   = frw_q_cb01h;
  assign frsl_o_cb01h  = frsl_q_cb01h;
  assign frc_o_cb01h   = frc_k_cb01h;
  assign qne_o_cb01h   = qne_k_cb01h;
  assign qhw_o_cb01h   = qhw_q_cb01h;
  assign vb_o_cb01h    = vb_k_cb01h;
  assign o1hit_o_cb01h = o1hit_q_cb01h;
  assign o1k_o_cb01h   = o1k_q_cb01h;
  assign o1sl_o_cb01h  = o1sl_k_cb01h;
  assign o1bs_o_cb01h  = o1bs_k_cb01h;
  assign o1ct_o_cb01h  = o1ct_k_cb01h;
  assign o2v_o_cb01h   = o2v_q_cb01h;
  assign o2op_o_cb01h  = o2oh_q_cb01h;
  assign o2hit_o_cb01h = o2hit_q_cb01h;
  assign o2sl_o_cb01h  = o2sl_q_cb01h;
  assign o2w_o_cb01h   = o2w_q_cb01h;
  assign o2mk_o_cb01h  = o2mk_q_cb01h;
  assign o2bs_o_cb01h  = o2bs_q_cb01h;
  assign o2ct_o_cb01h  = o2ct_q_cb01h;
  assign o2ll_o_cb01h  = o2ll_q_cb01h;
  assign frsv_o_cb01h  = frsv_k_cb01h;
  assign fhold_o_cb01h = fhold_q_cb01h;
  assign busy_o_cb01h  = busy_q_cb01h;

  // ---- Assertions (S12's, at D) ----
  // busy low: front held nothing last cycle and no valid arrived, so it
  // holds nothing now (S19: the clock gate may close on it).
  `CCV_ASSERT(syu_front_busy, busy_q_cb01h || !(vb_q_cb01h || vo_q_cb01h || (|bv_q_cb01h) ||
              (|ov_q_cb01h) || frv_q_cb01h || fxv_q_cb01h || o1v_q_cb01h || o2v_q_cb01h ||
              kact_q_cb01h || bar_credit_o_cb01h || op_credit_o_cb01h || (|brel_q_cb01h) || orel_q_cb01h))
  // A landing message always finds a free entry (the credits).
  `CCV_ASSERT(syu_front_fxio, fxio_q_cb01h == NI'(1) << fxid_q_cb01h)
  `CCV_ASSERT(syu_front_fx_rcopy, fxw_r_cb01h == fxw_q_cb01h && fxsl_r_cb01h == fxsl_q_cb01h &&
                                  fxid_r_cb01h == fxid_q_cb01h && fxid_c_cb01h == fxid_q_cb01h)
  `CCV_ASSERT(syu_front_o1_copy, o1sl_k_cb01h == o1sl_q_cb01h && o1bs_k_cb01h == o1bs_q_cb01h &&
                                 o1ct_k_cb01h == o1ct_q_cb01h)
  `CCV_ASSERT(syu_front_fxoh, fxoh_q_cb01h == NBE'(1) << fxent_q_cb01h)
  // frc_o's copy is a valid fr's kind, counted.
  `CCV_ASSERT(syu_front_frc, !frv_q_cb01h || frc_k_cb01h == (frkd_q_cb01h == 3'd0 || frkd_q_cb01h == 3'd3 || frkd_q_cb01h == 3'd7))
  `CCV_ASSERT(syu_front_bar_room, !vb_q_cb01h || !(&bv_q_cb01h))
  `CCV_ASSERT(syu_front_youngest, yq_q_cb01h == yg_cb01h)
  `CCV_ASSERT(syu_front_op_room, !vo_q_cb01h || !(&ov_q_cb01h))
  // No report for a dead slot; an arrive, wait, waitPhase or init names an
  // id below its CTA's count (F-BARRIER at dispatch).
  `CCV_ASSERT(syu_front_dead_slot, !iss_cb01h || sv_q_cb01h[sb_cb01h[B_SL +: SW]])
  `CCV_ASSERT(syu_front_id_count, !iss_cb01h ||
              !(sb_cb01h[B_KD +: 3] <= 3'd2 || sb_cb01h[B_KD +: 3] == 3'd7) ||
              BCW'(sb_cb01h[B_ID +: IW]) < sc_q_cb01h[BCW*sb_cb01h[B_SL +: SW] +: BCW])
  // P11: a deferred op is never passed over again unless X holds, and
  // stands for a valid op.
  `CCV_ASSERT(syu_front_p11_first, !opd_q_cb01h || M_NOAGE || hold_cb01h || !tkr_cb01h)
  `CCV_ASSERT(syu_front_p11_valid, !opd_q_cb01h || (|oc_cb01h))
  `CCV_ASSERT(syu_front_take_onehot, $onehot0(tr_cb01h) && $onehot0(to_cb01h))
  // P1's op-1 window: no report reaches D within two cycles of an op 1 for
  // its context (O1, O2), so the drop needs no op-1 term (re:SI-17).
  `CCV_ASSERT(syu_front_op1_window, !tkr_cb01h || !(|(sd_cb01h & w1_cb01h)))
  assign fxp_o_cb01h = fxp_q_cb01h;
  assign fxc_o_cb01h = fxc_q_cb01h;
endmodule

`undef CCV_CLK
`undef CCV_RST
