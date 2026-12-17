// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// HARDENING WRAPPER ccv_sfu_w: ccv_sfu and the sequential repeaters of its
// channel ends -- the physical hierarchy (docs/physical.md, "Wrappers
// and links"). Nothing but instances and nets, like the top. Each end's
// repeater holds the block's boundary flop (BOUNDARY 1) and its link's
// stages; a no-flop end (params/links.json no_flop) whose link has no
// stages here is connected straight through.
// Each end's stages are a parameter the top sets from params/links.json;
// at 0 a no-flop end is wired straight through, with no repeater.
`include "ccv_interfaces.svh"

module ccv_sfu_w #(
  parameter int RPT_RCU_SFU_OPS = 0,
  parameter int RPT_SFU_RCU_RES = 0
) (
  `include "ccv_sfu_ports.svh"
);

  // Between the block and its repeaters: b_<port>, one net per port.
  logic b_rcu_sfu_ops_valid;
  ccv_rcu_sfu_ops_t b_rcu_sfu_ops_payload;
  logic b_rcu_sfu_ops_credit;
  logic b_rcu_sfu_ops_stall;
  logic b_rcu_sfu_ops_wake;
  logic b_sfu_rcu_res_valid;
  ccv_sfu_rcu_res_t b_sfu_rcu_res_payload;
  logic b_sfu_rcu_res_credit;
  logic b_sfu_rcu_res_stall;
  logic b_sfu_rcu_res_wake;
`ifdef CCV_TRACE
  logic [63:0] b_rcu_sfu_ops_tid;
  logic [63:0] b_sfu_rcu_res_tid;
`endif

  ccv_sfu u_blk (
    .core_clk(core_clk),
    .rst_n(rst_n),
    .csr_valid(csr_valid),
    .csr_req(csr_req),
    .csr_rsp(csr_rsp),
    .csr_credit(csr_credit),
    .rcu_sfu_ops_valid(b_rcu_sfu_ops_valid),
    .rcu_sfu_ops_payload(b_rcu_sfu_ops_payload),
    .rcu_sfu_ops_credit(b_rcu_sfu_ops_credit),
    .rcu_sfu_ops_stall(b_rcu_sfu_ops_stall),
    .rcu_sfu_ops_wake(b_rcu_sfu_ops_wake),
    .sfu_rcu_res_valid(b_sfu_rcu_res_valid),
    .sfu_rcu_res_payload(b_sfu_rcu_res_payload),
    .sfu_rcu_res_credit(b_sfu_rcu_res_credit),
    .sfu_rcu_res_stall(b_sfu_rcu_res_stall),
    .sfu_rcu_res_wake(b_sfu_rcu_res_wake)
`ifdef CCV_CHECK
    , .clk_gated(clk_gated)
`endif
`ifdef CCV_TRACE
    , .rcu_sfu_ops_tid(b_rcu_sfu_ops_tid)
    , .sfu_rcu_res_tid(b_sfu_rcu_res_tid)
`endif
  );

  // ccv_rcu_sfu_ops, destination end, no-flop (params/links.json no_flop)
  if (RPT_RCU_SFU_OPS > 0) begin : g_rpt_rcu_sfu_ops
    ccv_common_rpt #(.STAGES(RPT_RCU_SFU_OPS), .BOUNDARY(0), .SLOTS(1), .PAYLOAD_W(139), .LEAD_MASK(139'h78000000000000000000000000000000000)) u_rpt_rcu_sfu_ops (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({rcu_sfu_ops_valid}), .src_payload({rcu_sfu_ops_payload}),
      .src_wake(rcu_sfu_ops_wake), .src_credit({rcu_sfu_ops_credit}), .src_stall({rcu_sfu_ops_stall}),
      .dst_valid({b_rcu_sfu_ops_valid}), .dst_payload({b_rcu_sfu_ops_payload}),
      .dst_wake(b_rcu_sfu_ops_wake), .dst_credit({b_rcu_sfu_ops_credit}), .dst_stall({b_rcu_sfu_ops_stall})
`ifdef CCV_TRACE
      , .src_tid({rcu_sfu_ops_tid}), .dst_tid({b_rcu_sfu_ops_tid})
`endif
    );
  end else begin : g_wire_rcu_sfu_ops
    assign {b_rcu_sfu_ops_valid} = {rcu_sfu_ops_valid};
    assign {b_rcu_sfu_ops_payload} = {rcu_sfu_ops_payload};
    assign b_rcu_sfu_ops_wake = rcu_sfu_ops_wake;
    assign {rcu_sfu_ops_credit} = {b_rcu_sfu_ops_credit};
    assign {rcu_sfu_ops_stall} = {b_rcu_sfu_ops_stall};
`ifdef CCV_TRACE
    assign {b_rcu_sfu_ops_tid} = {rcu_sfu_ops_tid};
`endif
  end
  // ccv_sfu_rcu_res, source end, no-flop (params/links.json no_flop)
  if (RPT_SFU_RCU_RES > 0) begin : g_rpt_sfu_rcu_res
    ccv_common_rpt #(.STAGES(RPT_SFU_RCU_RES), .BOUNDARY(0), .SLOTS(1), .PAYLOAD_W(32)) u_rpt_sfu_rcu_res (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_sfu_rcu_res_valid}), .src_payload({b_sfu_rcu_res_payload}),
      .src_wake(b_sfu_rcu_res_wake), .src_credit({b_sfu_rcu_res_credit}), .src_stall({b_sfu_rcu_res_stall}),
      .dst_valid({sfu_rcu_res_valid}), .dst_payload({sfu_rcu_res_payload}),
      .dst_wake(sfu_rcu_res_wake), .dst_credit({sfu_rcu_res_credit}), .dst_stall({sfu_rcu_res_stall})
`ifdef CCV_TRACE
      , .src_tid({b_sfu_rcu_res_tid}), .dst_tid({sfu_rcu_res_tid})
`endif
    );
  end else begin : g_wire_sfu_rcu_res
    assign {sfu_rcu_res_valid} = {b_sfu_rcu_res_valid};
    assign {sfu_rcu_res_payload} = {b_sfu_rcu_res_payload};
    assign sfu_rcu_res_wake = b_sfu_rcu_res_wake;
    assign {b_sfu_rcu_res_credit} = {sfu_rcu_res_credit};
    assign {b_sfu_rcu_res_stall} = {sfu_rcu_res_stall};
`ifdef CCV_TRACE
    assign {sfu_rcu_res_tid} = {b_sfu_rcu_res_tid};
`endif
  end
endmodule
