// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// HARDENING WRAPPER ccv_syu_w: ccv_syu and the sequential repeaters of its
// channel ends -- the physical hierarchy (docs/physical.md, "Wrappers
// and links"). Nothing but instances and nets, like the top. Each end's
// repeater holds the block's boundary flop (BOUNDARY 1) and its link's
// stages; a no-flop end (params/links.json no_flop) whose link has no
// stages here is connected straight through.
// Each end's stages are a parameter the top sets from params/links.json;
// at 0 a no-flop end is wired straight through, with no repeater.
`include "ccv_interfaces.svh"

module ccv_syu_w #(
  parameter int RPT_OOE_SYU_BAR = 0,
  parameter int RPT_SYU_OOE_REL = 0,
  parameter int RPT_SYU_FET_REL = 0,
  parameter int RPT_SYU_RAU_READY = 0,
  parameter int RPT_SYU_CRU_WAIT = 0,
  parameter int RPT_RAU_SYU_ALLOC = 0
) (
  `include "ccv_syu_ports.svh"
);

  // Between the block and its repeaters: b_<port>, one net per port.
  logic b_ooe_syu_bar_valid;
  ccv_ooe_syu_bar_t b_ooe_syu_bar_payload;
  logic b_ooe_syu_bar_credit;
  logic b_ooe_syu_bar_stall;
  logic b_ooe_syu_bar_wake;
  logic b_syu_ooe_rel_valid;
  ccv_syu_ooe_rel_t b_syu_ooe_rel_payload;
  logic b_syu_ooe_rel_credit;
  logic b_syu_ooe_rel_stall;
  logic b_syu_ooe_rel_wake;
  logic b_syu_fet_rel_valid;
  ccv_syu_fet_rel_t b_syu_fet_rel_payload;
  logic b_syu_fet_rel_credit;
  logic b_syu_fet_rel_stall;
  logic b_syu_fet_rel_wake;
  logic b_syu_rau_ready_valid;
  ccv_syu_rau_ready_t b_syu_rau_ready_payload;
  logic b_syu_rau_ready_credit;
  logic b_syu_rau_ready_stall;
  logic b_syu_rau_ready_wake;
  logic b_syu_cru_wait_valid;
  ccv_syu_cru_wait_t b_syu_cru_wait_payload;
  logic b_syu_cru_wait_credit;
  logic b_syu_cru_wait_stall;
  logic b_syu_cru_wait_wake;
  logic b_rau_syu_alloc_valid;
  ccv_rau_syu_alloc_t b_rau_syu_alloc_payload;
  logic b_rau_syu_alloc_credit;
  logic b_rau_syu_alloc_stall;
  logic b_rau_syu_alloc_wake;
`ifdef CCV_TRACE
  logic [63:0] b_ooe_syu_bar_tid;
  logic [63:0] b_syu_ooe_rel_tid;
  logic [63:0] b_syu_fet_rel_tid;
  logic [63:0] b_syu_rau_ready_tid;
  logic [63:0] b_syu_cru_wait_tid;
  logic [63:0] b_rau_syu_alloc_tid;
`endif

  ccv_syu u_blk (
    .core_clk(core_clk),
    .rst_n(rst_n),
    .kill_valid(kill_valid),
    .kill_warp_mask(kill_warp_mask),
    .kill_epoch(kill_epoch),
    .kill_ack(kill_ack),
    .kill_ack_epoch(kill_ack_epoch),
    .dcu_mwake_valid(dcu_mwake_valid),
    .dcu_mwake_id(dcu_mwake_id),
    .cru_twake_valid(cru_twake_valid),
    .cru_twake_id(cru_twake_id),
    .csr_valid(csr_valid),
    .csr_req(csr_req),
    .csr_rsp(csr_rsp),
    .csr_credit(csr_credit),
    .ooe_syu_bar_valid(b_ooe_syu_bar_valid),
    .ooe_syu_bar_payload(b_ooe_syu_bar_payload),
    .ooe_syu_bar_credit(b_ooe_syu_bar_credit),
    .ooe_syu_bar_stall(b_ooe_syu_bar_stall),
    .ooe_syu_bar_wake(b_ooe_syu_bar_wake),
    .syu_ooe_rel_valid(b_syu_ooe_rel_valid),
    .syu_ooe_rel_payload(b_syu_ooe_rel_payload),
    .syu_ooe_rel_credit(b_syu_ooe_rel_credit),
    .syu_ooe_rel_stall(b_syu_ooe_rel_stall),
    .syu_ooe_rel_wake(b_syu_ooe_rel_wake),
    .syu_fet_rel_valid(b_syu_fet_rel_valid),
    .syu_fet_rel_payload(b_syu_fet_rel_payload),
    .syu_fet_rel_credit(b_syu_fet_rel_credit),
    .syu_fet_rel_stall(b_syu_fet_rel_stall),
    .syu_fet_rel_wake(b_syu_fet_rel_wake),
    .syu_rau_ready_valid(b_syu_rau_ready_valid),
    .syu_rau_ready_payload(b_syu_rau_ready_payload),
    .syu_rau_ready_credit(b_syu_rau_ready_credit),
    .syu_rau_ready_stall(b_syu_rau_ready_stall),
    .syu_rau_ready_wake(b_syu_rau_ready_wake),
    .syu_cru_wait_valid(b_syu_cru_wait_valid),
    .syu_cru_wait_payload(b_syu_cru_wait_payload),
    .syu_cru_wait_credit(b_syu_cru_wait_credit),
    .syu_cru_wait_stall(b_syu_cru_wait_stall),
    .syu_cru_wait_wake(b_syu_cru_wait_wake),
    .rau_syu_alloc_valid(b_rau_syu_alloc_valid),
    .rau_syu_alloc_payload(b_rau_syu_alloc_payload),
    .rau_syu_alloc_credit(b_rau_syu_alloc_credit),
    .rau_syu_alloc_stall(b_rau_syu_alloc_stall),
    .rau_syu_alloc_wake(b_rau_syu_alloc_wake)
`ifdef CCV_CHECK
    , .clk_gated(clk_gated)
`endif
`ifdef CCV_TRACE
    , .ooe_syu_bar_tid(b_ooe_syu_bar_tid)
    , .syu_ooe_rel_tid(b_syu_ooe_rel_tid)
    , .syu_fet_rel_tid(b_syu_fet_rel_tid)
    , .syu_rau_ready_tid(b_syu_rau_ready_tid)
    , .syu_cru_wait_tid(b_syu_cru_wait_tid)
    , .rau_syu_alloc_tid(b_rau_syu_alloc_tid)
`endif
  );

  // ccv_ooe_syu_bar, destination end, no-flop (params/links.json no_flop)
  if (RPT_OOE_SYU_BAR > 0) begin : g_rpt_ooe_syu_bar
    ccv_common_rpt #(.STAGES(RPT_OOE_SYU_BAR), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(112)) u_rpt_ooe_syu_bar (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({ooe_syu_bar_valid}), .src_payload({ooe_syu_bar_payload}),
      .src_wake(ooe_syu_bar_wake), .src_credit({ooe_syu_bar_credit}), .src_stall({ooe_syu_bar_stall}),
      .dst_valid({b_ooe_syu_bar_valid}), .dst_payload({b_ooe_syu_bar_payload}),
      .dst_wake(b_ooe_syu_bar_wake), .dst_credit({b_ooe_syu_bar_credit}), .dst_stall({b_ooe_syu_bar_stall})
`ifdef CCV_TRACE
      , .src_tid({ooe_syu_bar_tid}), .dst_tid({b_ooe_syu_bar_tid})
`endif
    );
  end else begin : g_wire_ooe_syu_bar
    assign {b_ooe_syu_bar_valid} = {ooe_syu_bar_valid};
    assign {b_ooe_syu_bar_payload} = {ooe_syu_bar_payload};
    assign b_ooe_syu_bar_wake = ooe_syu_bar_wake;
    assign {ooe_syu_bar_credit} = {b_ooe_syu_bar_credit};
    assign {ooe_syu_bar_stall} = {b_ooe_syu_bar_stall};
`ifdef CCV_TRACE
    assign {b_ooe_syu_bar_tid} = {ooe_syu_bar_tid};
`endif
  end
  // ccv_syu_ooe_rel, source end, no-flop (params/links.json no_flop)
  if (RPT_SYU_OOE_REL > 0) begin : g_rpt_syu_ooe_rel
    ccv_common_rpt #(.STAGES(RPT_SYU_OOE_REL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(5)) u_rpt_syu_ooe_rel (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_syu_ooe_rel_valid}), .src_payload({b_syu_ooe_rel_payload}),
      .src_wake(b_syu_ooe_rel_wake), .src_credit({b_syu_ooe_rel_credit}), .src_stall({b_syu_ooe_rel_stall}),
      .dst_valid({syu_ooe_rel_valid}), .dst_payload({syu_ooe_rel_payload}),
      .dst_wake(syu_ooe_rel_wake), .dst_credit({syu_ooe_rel_credit}), .dst_stall({syu_ooe_rel_stall})
`ifdef CCV_TRACE
      , .src_tid({b_syu_ooe_rel_tid}), .dst_tid({syu_ooe_rel_tid})
`endif
    );
  end else begin : g_wire_syu_ooe_rel
    assign {syu_ooe_rel_valid} = {b_syu_ooe_rel_valid};
    assign {syu_ooe_rel_payload} = {b_syu_ooe_rel_payload};
    assign syu_ooe_rel_wake = b_syu_ooe_rel_wake;
    assign {b_syu_ooe_rel_credit} = {syu_ooe_rel_credit};
    assign {b_syu_ooe_rel_stall} = {syu_ooe_rel_stall};
`ifdef CCV_TRACE
    assign {syu_ooe_rel_tid} = {b_syu_ooe_rel_tid};
`endif
  end
  // ccv_syu_fet_rel, source end, no-flop (params/links.json no_flop)
  if (RPT_SYU_FET_REL > 0) begin : g_rpt_syu_fet_rel
    ccv_common_rpt #(.STAGES(RPT_SYU_FET_REL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(37)) u_rpt_syu_fet_rel (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_syu_fet_rel_valid}), .src_payload({b_syu_fet_rel_payload}),
      .src_wake(b_syu_fet_rel_wake), .src_credit({b_syu_fet_rel_credit}), .src_stall({b_syu_fet_rel_stall}),
      .dst_valid({syu_fet_rel_valid}), .dst_payload({syu_fet_rel_payload}),
      .dst_wake(syu_fet_rel_wake), .dst_credit({syu_fet_rel_credit}), .dst_stall({syu_fet_rel_stall})
`ifdef CCV_TRACE
      , .src_tid({b_syu_fet_rel_tid}), .dst_tid({syu_fet_rel_tid})
`endif
    );
  end else begin : g_wire_syu_fet_rel
    assign {syu_fet_rel_valid} = {b_syu_fet_rel_valid};
    assign {syu_fet_rel_payload} = {b_syu_fet_rel_payload};
    assign syu_fet_rel_wake = b_syu_fet_rel_wake;
    assign {b_syu_fet_rel_credit} = {syu_fet_rel_credit};
    assign {b_syu_fet_rel_stall} = {syu_fet_rel_stall};
`ifdef CCV_TRACE
    assign {syu_fet_rel_tid} = {b_syu_fet_rel_tid};
`endif
  end
  // ccv_syu_rau_ready, source end, no-flop (params/links.json no_flop)
  if (RPT_SYU_RAU_READY > 0) begin : g_rpt_syu_rau_ready
    ccv_common_rpt #(.STAGES(RPT_SYU_RAU_READY), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(5)) u_rpt_syu_rau_ready (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_syu_rau_ready_valid}), .src_payload({b_syu_rau_ready_payload}),
      .src_wake(b_syu_rau_ready_wake), .src_credit({b_syu_rau_ready_credit}), .src_stall({b_syu_rau_ready_stall}),
      .dst_valid({syu_rau_ready_valid}), .dst_payload({syu_rau_ready_payload}),
      .dst_wake(syu_rau_ready_wake), .dst_credit({syu_rau_ready_credit}), .dst_stall({syu_rau_ready_stall})
`ifdef CCV_TRACE
      , .src_tid({b_syu_rau_ready_tid}), .dst_tid({syu_rau_ready_tid})
`endif
    );
  end else begin : g_wire_syu_rau_ready
    assign {syu_rau_ready_valid} = {b_syu_rau_ready_valid};
    assign {syu_rau_ready_payload} = {b_syu_rau_ready_payload};
    assign syu_rau_ready_wake = b_syu_rau_ready_wake;
    assign {b_syu_rau_ready_credit} = {syu_rau_ready_credit};
    assign {b_syu_rau_ready_stall} = {syu_rau_ready_stall};
`ifdef CCV_TRACE
    assign {syu_rau_ready_tid} = {b_syu_rau_ready_tid};
`endif
  end
  // ccv_syu_cru_wait, source end, no-flop (params/links.json no_flop)
  if (RPT_SYU_CRU_WAIT > 0) begin : g_rpt_syu_cru_wait
    ccv_common_rpt #(.STAGES(RPT_SYU_CRU_WAIT), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(37)) u_rpt_syu_cru_wait (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_syu_cru_wait_valid}), .src_payload({b_syu_cru_wait_payload}),
      .src_wake(b_syu_cru_wait_wake), .src_credit({b_syu_cru_wait_credit}), .src_stall({b_syu_cru_wait_stall}),
      .dst_valid({syu_cru_wait_valid}), .dst_payload({syu_cru_wait_payload}),
      .dst_wake(syu_cru_wait_wake), .dst_credit({syu_cru_wait_credit}), .dst_stall({syu_cru_wait_stall})
`ifdef CCV_TRACE
      , .src_tid({b_syu_cru_wait_tid}), .dst_tid({syu_cru_wait_tid})
`endif
    );
  end else begin : g_wire_syu_cru_wait
    assign {syu_cru_wait_valid} = {b_syu_cru_wait_valid};
    assign {syu_cru_wait_payload} = {b_syu_cru_wait_payload};
    assign syu_cru_wait_wake = b_syu_cru_wait_wake;
    assign {b_syu_cru_wait_credit} = {syu_cru_wait_credit};
    assign {b_syu_cru_wait_stall} = {syu_cru_wait_stall};
`ifdef CCV_TRACE
    assign {syu_cru_wait_tid} = {b_syu_cru_wait_tid};
`endif
  end
  // ccv_rau_syu_alloc, destination end, no-flop (params/links.json no_flop)
  if (RPT_RAU_SYU_ALLOC > 0) begin : g_rpt_rau_syu_alloc
    ccv_common_rpt #(.STAGES(RPT_RAU_SYU_ALLOC), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(58)) u_rpt_rau_syu_alloc (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({rau_syu_alloc_valid}), .src_payload({rau_syu_alloc_payload}),
      .src_wake(rau_syu_alloc_wake), .src_credit({rau_syu_alloc_credit}), .src_stall({rau_syu_alloc_stall}),
      .dst_valid({b_rau_syu_alloc_valid}), .dst_payload({b_rau_syu_alloc_payload}),
      .dst_wake(b_rau_syu_alloc_wake), .dst_credit({b_rau_syu_alloc_credit}), .dst_stall({b_rau_syu_alloc_stall})
`ifdef CCV_TRACE
      , .src_tid({rau_syu_alloc_tid}), .dst_tid({b_rau_syu_alloc_tid})
`endif
    );
  end else begin : g_wire_rau_syu_alloc
    assign {b_rau_syu_alloc_valid} = {rau_syu_alloc_valid};
    assign {b_rau_syu_alloc_payload} = {rau_syu_alloc_payload};
    assign b_rau_syu_alloc_wake = rau_syu_alloc_wake;
    assign {rau_syu_alloc_credit} = {b_rau_syu_alloc_credit};
    assign {rau_syu_alloc_stall} = {b_rau_syu_alloc_stall};
`ifdef CCV_TRACE
    assign {b_rau_syu_alloc_tid} = {rau_syu_alloc_tid};
`endif
  end
endmodule
