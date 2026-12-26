//===-- ccv_common_rpt.sv - sequential repeater for one channel instance -----===//
//
// Spec: docs/physical.md, "Sequential repeaters"
// One instance per channel end in every hardening wrapper; clk is
// whatever that link is clocked by (core_clk today), so clk/rst_n
// are generic formals.
//
// STAGES + BOUNDARY flops in every direction of one credited channel
// instance -- its SLOTS slots and its one wake: STAGES so a link can span
// more distance than one cycle allows (params/links.json), BOUNDARY the
// block's own boundary register (below). Forward: valid, payload (with its
// lead slice) and trace id per slot, and wake. Backward: credit and stall per
// slot. An end with neither is wired straight through by its wrapper, never
// through this module (a feedthrough module, NGD-5).
//
// THE ENABLES, which are the point of the widget beyond "some flops". A
// clock enable comes only from this module's own flops (CG-5, Daniel,
// 2026-10-18), which is why valid leads the payload by a cycle:
//
//   - payload (and trace id): enabled by the PREVIOUS cycle's valid. The
//     payload follows valid by one cycle, so the cycle it is on this stage's
//     input is exactly the cycle this stage's own valid flop is high. That
//     flop is the enable: the payload register loads once per message and
//     holds otherwise, a clock-gating candidate with one shared enable per
//     stage -- no toggling on a link carrying nothing.
//   - lead slice (schema lead_fields): it travels WITH valid, a cycle ahead
//     of the rest (Q-40), so it is taken in valid's cycle. At the first
//     stage that valid is the input, so the lead is written every cycle like
//     valid itself, with no enable, and counts against the module's ungated
//     allowance (Daniel, 2026-10-18: that is what limits leads). At a later
//     stage it is the previous stage's valid flop, a clock enable. Taken a
//     cycle late it would be the late-lead failure the skeleton's --break
//     late-lead demonstrates. Channels without lead fields have no such
//     register.
//   - valid, wake, credit, stall: pulses, registered every cycle, reset low.
//   - the reset: flopped before any use (RST-1), CCV_RST_LAT stages deep less
//     the reset tree's (none until block z exists), so a repeater's flops leave
//     reset the same cycle as every block's (RST-2 across blocks; AR 597 (1),
//     AR 598 (a), AR 600: here, at both BOUNDARY settings, never a stage per
//     wrapper, which would put logic between a wrapper's children).
//   The pulses and the flopped reset are the channel's own control, captured
//   every cycle as any receiver's: they count against the hardening
//   wrapper's ungated budget, not this module's (Daniel, 2026-10-19); the
//   first stage's lead counts against this module's.
//
// THE BOUNDARY FLOP (Daniel, 2026-11-05; AR 285/287, re:RI-11): BOUNDARY
// more stages, default 1, at the block's side of the end -- the block's
// boundary register, built here instead of in the block: at a source end the
// sender's last flop, at a destination end the receiver's first, for every
// signal of the end (valid, payload, lead, wake forward; credit and stall
// back), never in series with a block's own: the block drives and takes
// these ports with logic, not registers. A flopped receiving end adds a
// cycle to its crossing, bnd_rx (AR's revs 300, 301); a flopped sending end
// adds none, replacing the sender's output register (AR's rev 285).
// CCV_RT_ABUT counts both for such a block; in front of a block that still
// registers its inputs and credit (a DPI host), a flopped receiving end is a
// stage each way in the round trip and credit depth (docs/physical.md). A stage
// is a stage, so the boundary is built exactly as a link stage is.
// BOUNDARY = 0 is the zero-cycle option, for an end whose block registers the
// port itself with 0 NGD (checked at the wrapper by check-ngd) or a DPI host
// (params/links.json "no_flop"). STAGES + BOUNDARY = 0 is wires.
//
// CREDIT ON RECEIPT (CREDIT_ON_RECEIPT 1; AR's rev 322, RA-41): at a
// flopped destination end (DST_END, BOUNDARY 1) whose block promises to take
// every message the cycle it is presented from the boundary flop, under
// kill, flush and reset included, with no skid of its own (the schema's
// credit_on_receipt contract; params/links.json credit_on_receipt), the
// boundary stage's credit flop loads from that stage's own valid flop, flop
// to flop: the credit leaves the cycle after the message is presented, the
// cycle a block taking it then would return it, with no second register in
// series behind the boundary for a derive not to count. dst_credit is then
// unused: the block has no credit port on that end (tools/gen-top.py). Only
// this flop's input changes; every other stage, and the rest of this stage,
// is built as above.
//
// What a repeated link changes, which the widget itself cannot: the round
// trip grows by 2 * STAGES, and credit depth, drain wait and every checker's
// ROUND_TRIP grow with it (docs/physical.md). Every slot of a channel
// instance moves together because they share this module; every copy of a
// lockstep channel takes the same total, which params/links.json enforces.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"

`define CCV_CLK clk
`define CCV_RST !rst_n_r

module ccv_common_rpt #(
  parameter int STAGES    = 1,
  parameter int BOUNDARY  = 1,
  // A destination end: the block takes this module's output, so its boundary
  // stage is the last. With link stages the first is a link stage; without,
  // the first is the boundary, as at every source end.
  parameter bit DST_END   = 1'b0,
  // The boundary stage's credit is its own valid, a cycle on (above). Only
  // at a flopped destination end; refused anywhere else.
  parameter bit CREDIT_ON_RECEIPT = 1'b0,
  // The reset's own stages: CCV_RST_LAT less the reset tree's (below).
  parameter int RST_STAGES = 1,
  parameter int SLOTS     = 1,
  parameter int PAYLOAD_W = 32,
  parameter logic [PAYLOAD_W-1:0] LEAD_MASK = '0
) (
  input  logic                       clk,
  input  logic                       rst_n,
  // the sender's side; slot j is bits [j] and [j*PAYLOAD_W +: PAYLOAD_W]
  input  logic [SLOTS-1:0]           src_valid,
  input  logic [SLOTS*PAYLOAD_W-1:0] src_payload,
  input  logic                       src_wake,
  output logic [SLOTS-1:0]           src_credit,
  output logic [SLOTS-1:0]           src_stall,
  // the receiver's side
  output logic [SLOTS-1:0]           dst_valid,
  output logic [SLOTS*PAYLOAD_W-1:0] dst_payload,
  output logic                       dst_wake,
  input  logic [SLOTS-1:0]           dst_credit,
  input  logic [SLOTS-1:0]           dst_stall
`ifdef CCV_TRACE
  ,
  input  logic [SLOTS*64-1:0]        src_tid,
  output logic [SLOTS*64-1:0]        dst_tid
`endif
);

  localparam int W = PAYLOAD_W;
  localparam int S = SLOTS;
  localparam bit HAS_LEAD = (LEAD_MASK != '0);
  // Every stage this end holds: the link's and the block's boundary.
  localparam int NST = STAGES + BOUNDARY;
  // The first stage is the block's boundary stage. Its lead slice, written
  // every cycle (its valid is this module's input), is then the boundary
  // flop's, bnd_lead_q: it counts against the block's per-instance 2%, as
  // the block's own capture did (Daniel, 2026-11-05, DA tab rev 108; AR's rev
  // 289 (3)), where a link stage's lead_q counts against this module's own
  // allowance (tools/check-cg.py RPT_BOUNDARY).
  localparam bit BND_FIRST = (BOUNDARY != 0) && (!DST_END || STAGES == 0);

  // Credit on receipt loads the BOUNDARY stage, the last of a destination
  // end's: anywhere else there is no boundary flop to take it from.
  if (CREDIT_ON_RECEIPT && !(DST_END && BOUNDARY == 1)) begin : g_cor_refused
    $error("ccv_common_rpt: CREDIT_ON_RECEIPT needs a flopped destination end (DST_END, BOUNDARY 1)");
  end

  // The reset, flopped before any use (RST-1), RST_ST stages deep: every flop
  // below leaves reset CCV_RST_LAT cycles after the wrapper's rst_n does, the
  // cycle every block's own flops do (AR 598 (a), AR 600). The tree's stages
  // (block z) come off the count once it exists; none today. tools/gen-top.py
  // passes RST_STAGES to every instance and every rpt-units.json unit from
  // params/ccv_params.json, so the default (RST-1's one) holds only for a
  // repeater a unit flow builds alone. A repeater of no
  // stages has nothing to reset. rst_n_q is one register name, stage-major,
  // so check-cg's RPT_CONTROL counts every stage as the channel's control.
  localparam int RST_ST = RST_STAGES;
  if (RST_ST < 1) begin : g_rst_refused
    $error("ccv_common_rpt: RST_STAGES must be at least 1 (RST-1)");
  end
  logic [RST_ST-1:0] rst_n_q;
  logic              rst_n_r;
  if (NST > 0) begin : g_rst
    if (RST_ST == 1) begin : g_one
      always_ff @(posedge clk) rst_n_q <= rst_n;
    end else begin : g_pipe
      always_ff @(posedge clk) rst_n_q <= {rst_n_q[RST_ST-2:0], rst_n};
    end
    assign rst_n_r = rst_n_q[RST_ST-1];
  end else begin : g_norst
    assign rst_n_q = {RST_ST{rst_n}};
    assign rst_n_r = rst_n;
  end

  // Node k is the end after k stages: node 0 is the sender's side, node
  // NST the receiver's. Flat vectors with part-selects (CCV-L26), node
  // major, slot minor; each stage drives its own node by continuous assign.
  logic [(NST+1)*S-1:0]   v, cr, st;
  logic [NST:0]           wk;
  logic [(NST+1)*S*W-1:0] p;
`ifdef CCV_TRACE
  logic [(NST+1)*S*64-1:0] t;
`endif

  assign v[0 +: S]          = src_valid;
  assign wk[0]              = src_wake;
  assign p[0 +: S*W]        = src_payload;
  assign cr[NST*S +: S]  = dst_credit;
  assign st[NST*S +: S]  = dst_stall;
`ifdef CCV_TRACE
  assign t[0 +: S*64]       = src_tid;
`endif

  // Every enable below is src_valid, delayed: one known-check at the source
  // covers them all (the valid flops reset low). Here rather than per stage
  // because Yosys refuses the same assertion label once per generate scope.
  `CCV_ASSERT_KNOWN(valid_known, src_valid)

  for (genvar k = 0; k < NST; k++) begin : g_stage
    logic [S-1:0] valid_q, credit_q, stall_q;
    logic         wake_q;
    // The payload's clock enable, named as one (docs/rtl-coding-style.md,
    // "Local clock gating"): this stage's own valid flop.
    logic  [S-1:0] pay_en;
    assign pay_en = valid_q;
    // The credit this stage takes: the next node's, or, at the boundary stage
    // of a credit-on-receipt end, its own valid flop.
    localparam bit COR_HERE = CREDIT_ON_RECEIPT && (k == NST - 1);
    logic  [S-1:0] credit_d;
    assign credit_d = COR_HERE ? valid_q : cr[(k+1)*S +: S];

    always_ff @(posedge clk) begin
      if (!rst_n_r) begin
        valid_q  <= '0;
        wake_q   <= 1'b0;
        credit_q <= '0;
        stall_q  <= '0;
      end else begin
        valid_q  <= v[k*S +: S];
        wake_q   <= wk[k];
        credit_q <= credit_d;
        stall_q  <= st[(k+1)*S +: S];
      end
    end

    for (genvar j = 0; j < S; j++) begin : g_slot
      logic [W-1:0] pay_q;

      // The payload register, enabled by the previous cycle's valid -- this
      // stage's own valid flop. No reset: it is data, meaningful only when due.
      always_ff @(posedge clk) begin
        if (pay_en[j]) pay_q <= p[(k*S+j)*W +: W];
      end

      if (HAS_LEAD) begin : g_lead
        // The lead slice, taken in its valid's cycle: it rides with it.
        logic [W-1:0] lead_d;
        if (k == 0 && BND_FIRST) begin : g_bnd
          // The block's boundary flop: its valid is this module's input, so
          // written every cycle, as valid, and the block's to budget.
          logic [W-1:0] bnd_lead_q;
          always_ff @(posedge clk) begin
            bnd_lead_q <= p[(k*S+j)*W +: W] & LEAD_MASK;
          end
          assign lead_d = bnd_lead_q;
        end else if (k == 0) begin : g_in
          // Its valid is this module's input: written every cycle, as valid.
          logic [W-1:0] lead_q;
          always_ff @(posedge clk) begin
            lead_q <= p[(k*S+j)*W +: W] & LEAD_MASK;
          end
          assign lead_d = lead_q;
        end else begin : g_flop
          // Its valid is the previous stage's valid flop: a clock enable.
          logic [W-1:0] lead_q;
          logic lead_en;
          assign lead_en = v[k*S+j];
          always_ff @(posedge clk) begin
            if (lead_en) lead_q <= p[(k*S+j)*W +: W] & LEAD_MASK;
          end
          assign lead_d = lead_q;
        end
        assign p[((k+1)*S+j)*W +: W] = (pay_q & ~LEAD_MASK) | lead_d;
      end else begin : g_nolead
        assign p[((k+1)*S+j)*W +: W] = pay_q;
      end

`ifdef CCV_TRACE
      // The trace id rides beside the payload and lands with it.
      logic [63:0] tid_q;
      always_ff @(posedge clk) begin
        if (pay_en[j]) tid_q <= t[(k*S+j)*64 +: 64];
      end
      assign t[((k+1)*S+j)*64 +: 64] = tid_q;
`endif
    end

    assign v[(k+1)*S +: S] = valid_q;
    assign wk[k+1]         = wake_q;
    assign cr[k*S +: S]    = credit_q;
    assign st[k*S +: S]    = stall_q;
  end

  assign dst_valid   = v[NST*S +: S];
  assign dst_wake    = wk[NST];
  assign dst_payload = p[NST*S*W +: S*W];
  assign src_credit  = cr[0 +: S];
  assign src_stall   = st[0 +: S];
`ifdef CCV_TRACE
  assign dst_tid     = t[NST*S*64 +: S*64];
`endif

endmodule

`undef CCV_CLK
`undef CCV_RST
