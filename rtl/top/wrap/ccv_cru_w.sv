// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// HARDENING WRAPPER ccv_cru_w: ccv_cru and the sequential repeaters of its
// channel ends -- the physical hierarchy (docs/physical.md, "Wrappers
// and links"). Nothing but instances and nets, like the top. Each end's
// repeater holds the block's boundary flop (BOUNDARY 1) and its link's
// stages; a no-flop end (params/links.json no_flop) whose link has no
// stages here is connected straight through.
// Each end's stages are a parameter the top sets from params/links.json;
// at 0 a no-flop end is wired straight through, with no repeater.
`include "ccv_interfaces.svh"

module ccv_cru_w #(
  parameter int RPT_SYU_CRU_WAIT = 0,
  parameter int RPT_OOE_CRU_FAULT = 0,
  parameter int RPT_DCU_CRU_ERR = 0,
  parameter int RPT_CRU_DCU_CFG = 0,
  parameter int RPT_DCU_CRU_CFG_RSP = 0,
  parameter int RPT_PCA_CRU_ERR = 0,
  parameter int RPT_CRU_RAU_CFG = 0,
  parameter int RPT_CRU_RAU_GRID = 0,
  parameter int RPT_RAU_CRU_GRID_EVT = 0,
  parameter int RPT_CRU_FET_INVAL = 0,
  parameter int RPT_FET_CRU_INVAL_DONE = 0,
  parameter int RPT_CRU_MIU_INVAL = 0,
  parameter int RPT_MIU_CRU_INVAL_DONE = 0
) (
  `include "ccv_cru_ports.svh"
);

  // Between the block and its repeaters: b_<port>, one net per port.
  logic b_syu_cru_wait_valid;
  ccv_syu_cru_wait_t b_syu_cru_wait_payload;
  logic b_syu_cru_wait_credit;
  logic b_syu_cru_wait_stall;
  logic b_syu_cru_wait_wake;
  logic b_ooe_cru_fault_valid;
  ccv_ooe_cru_fault_t b_ooe_cru_fault_payload;
  logic b_ooe_cru_fault_credit;
  logic b_ooe_cru_fault_stall;
  logic b_ooe_cru_fault_wake;
  logic b_dcu_cru_err_valid;
  ccv_dcu_cru_err_t b_dcu_cru_err_payload;
  logic b_dcu_cru_err_credit;
  logic b_dcu_cru_err_stall;
  logic b_dcu_cru_err_wake;
  logic b_cru_dcu_cfg_valid;
  ccv_cru_dcu_cfg_t b_cru_dcu_cfg_payload;
  logic b_cru_dcu_cfg_credit;
  logic b_cru_dcu_cfg_stall;
  logic b_cru_dcu_cfg_wake;
  logic b_dcu_cru_cfg_rsp_valid;
  ccv_dcu_cru_cfg_rsp_t b_dcu_cru_cfg_rsp_payload;
  logic b_dcu_cru_cfg_rsp_credit;
  logic b_dcu_cru_cfg_rsp_stall;
  logic b_dcu_cru_cfg_rsp_wake;
  logic b_pca_cru_err_valid;
  ccv_pca_cru_err_t b_pca_cru_err_payload;
  logic b_pca_cru_err_credit;
  logic b_pca_cru_err_stall;
  logic b_pca_cru_err_wake;
  logic b_cru_rau_cfg_valid;
  ccv_cru_rau_cfg_t b_cru_rau_cfg_payload;
  logic b_cru_rau_cfg_credit;
  logic b_cru_rau_cfg_stall;
  logic b_cru_rau_cfg_wake;
  logic b_cru_rau_grid_valid;
  ccv_cru_rau_grid_t b_cru_rau_grid_payload;
  logic b_cru_rau_grid_credit;
  logic b_cru_rau_grid_stall;
  logic b_cru_rau_grid_wake;
  logic b_rau_cru_grid_evt_valid;
  ccv_rau_cru_grid_evt_t b_rau_cru_grid_evt_payload;
  logic b_rau_cru_grid_evt_credit;
  logic b_rau_cru_grid_evt_stall;
  logic b_rau_cru_grid_evt_wake;
  logic b_cru_fet_inval_valid;
  ccv_cru_fet_inval_t b_cru_fet_inval_payload;
  logic b_cru_fet_inval_credit;
  logic b_cru_fet_inval_stall;
  logic b_cru_fet_inval_wake;
  logic b_fet_cru_inval_done_valid;
  ccv_fet_cru_inval_done_t b_fet_cru_inval_done_payload;
  logic b_fet_cru_inval_done_credit;
  logic b_fet_cru_inval_done_stall;
  logic b_fet_cru_inval_done_wake;
  logic b_cru_miu_inval_valid;
  ccv_cru_miu_inval_t b_cru_miu_inval_payload;
  logic b_cru_miu_inval_credit;
  logic b_cru_miu_inval_stall;
  logic b_cru_miu_inval_wake;
  logic b_miu_cru_inval_done_valid;
  ccv_miu_cru_inval_done_t b_miu_cru_inval_done_payload;
  logic b_miu_cru_inval_done_credit;
  logic b_miu_cru_inval_done_stall;
  logic b_miu_cru_inval_done_wake;
`ifdef CCV_TRACE
  logic [63:0] b_syu_cru_wait_tid;
  logic [63:0] b_ooe_cru_fault_tid;
  logic [63:0] b_dcu_cru_err_tid;
  logic [63:0] b_cru_dcu_cfg_tid;
  logic [63:0] b_dcu_cru_cfg_rsp_tid;
  logic [63:0] b_pca_cru_err_tid;
  logic [63:0] b_cru_rau_cfg_tid;
  logic [63:0] b_cru_rau_grid_tid;
  logic [63:0] b_rau_cru_grid_evt_tid;
  logic [63:0] b_cru_fet_inval_tid;
  logic [63:0] b_fet_cru_inval_done_tid;
  logic [63:0] b_cru_miu_inval_tid;
  logic [63:0] b_miu_cru_inval_done_tid;
`endif

  ccv_cru u_blk (
    .core_clk(core_clk),
    .rst_n(rst_n),
    .cru_twake_valid(cru_twake_valid),
    .cru_twake_id(cru_twake_id),
    .host_irq(host_irq),
    .csr_valid(csr_valid),
    .csr_valids(csr_valids),
    .csr_req(csr_req),
    .csr_reqs(csr_reqs),
    .csr_rsp(csr_rsp),
    .csr_rsps(csr_rsps),
    .csr_credit(csr_credit),
    .csr_credits(csr_credits),
    .syu_cru_wait_valid(b_syu_cru_wait_valid),
    .syu_cru_wait_payload(b_syu_cru_wait_payload),
    .syu_cru_wait_credit(b_syu_cru_wait_credit),
    .syu_cru_wait_stall(b_syu_cru_wait_stall),
    .syu_cru_wait_wake(b_syu_cru_wait_wake),
    .ooe_cru_fault_valid(b_ooe_cru_fault_valid),
    .ooe_cru_fault_payload(b_ooe_cru_fault_payload),
    .ooe_cru_fault_credit(b_ooe_cru_fault_credit),
    .ooe_cru_fault_stall(b_ooe_cru_fault_stall),
    .ooe_cru_fault_wake(b_ooe_cru_fault_wake),
    .dcu_cru_err_valid(b_dcu_cru_err_valid),
    .dcu_cru_err_payload(b_dcu_cru_err_payload),
    .dcu_cru_err_credit(b_dcu_cru_err_credit),
    .dcu_cru_err_stall(b_dcu_cru_err_stall),
    .dcu_cru_err_wake(b_dcu_cru_err_wake),
    .cru_dcu_cfg_valid(b_cru_dcu_cfg_valid),
    .cru_dcu_cfg_payload(b_cru_dcu_cfg_payload),
    .cru_dcu_cfg_credit(b_cru_dcu_cfg_credit),
    .cru_dcu_cfg_stall(b_cru_dcu_cfg_stall),
    .cru_dcu_cfg_wake(b_cru_dcu_cfg_wake),
    .dcu_cru_cfg_rsp_valid(b_dcu_cru_cfg_rsp_valid),
    .dcu_cru_cfg_rsp_payload(b_dcu_cru_cfg_rsp_payload),
    .dcu_cru_cfg_rsp_credit(b_dcu_cru_cfg_rsp_credit),
    .dcu_cru_cfg_rsp_stall(b_dcu_cru_cfg_rsp_stall),
    .dcu_cru_cfg_rsp_wake(b_dcu_cru_cfg_rsp_wake),
    .pca_cru_err_valid(b_pca_cru_err_valid),
    .pca_cru_err_payload(b_pca_cru_err_payload),
    .pca_cru_err_credit(b_pca_cru_err_credit),
    .pca_cru_err_stall(b_pca_cru_err_stall),
    .pca_cru_err_wake(b_pca_cru_err_wake),
    .cru_rau_cfg_valid(b_cru_rau_cfg_valid),
    .cru_rau_cfg_payload(b_cru_rau_cfg_payload),
    .cru_rau_cfg_credit(b_cru_rau_cfg_credit),
    .cru_rau_cfg_stall(b_cru_rau_cfg_stall),
    .cru_rau_cfg_wake(b_cru_rau_cfg_wake),
    .cru_rau_grid_valid(b_cru_rau_grid_valid),
    .cru_rau_grid_payload(b_cru_rau_grid_payload),
    .cru_rau_grid_credit(b_cru_rau_grid_credit),
    .cru_rau_grid_stall(b_cru_rau_grid_stall),
    .cru_rau_grid_wake(b_cru_rau_grid_wake),
    .rau_cru_grid_evt_valid(b_rau_cru_grid_evt_valid),
    .rau_cru_grid_evt_payload(b_rau_cru_grid_evt_payload),
    .rau_cru_grid_evt_credit(b_rau_cru_grid_evt_credit),
    .rau_cru_grid_evt_stall(b_rau_cru_grid_evt_stall),
    .rau_cru_grid_evt_wake(b_rau_cru_grid_evt_wake),
    .cru_fet_inval_valid(b_cru_fet_inval_valid),
    .cru_fet_inval_payload(b_cru_fet_inval_payload),
    .cru_fet_inval_credit(b_cru_fet_inval_credit),
    .cru_fet_inval_stall(b_cru_fet_inval_stall),
    .cru_fet_inval_wake(b_cru_fet_inval_wake),
    .fet_cru_inval_done_valid(b_fet_cru_inval_done_valid),
    .fet_cru_inval_done_payload(b_fet_cru_inval_done_payload),
    .fet_cru_inval_done_credit(b_fet_cru_inval_done_credit),
    .fet_cru_inval_done_stall(b_fet_cru_inval_done_stall),
    .fet_cru_inval_done_wake(b_fet_cru_inval_done_wake),
    .cru_miu_inval_valid(b_cru_miu_inval_valid),
    .cru_miu_inval_payload(b_cru_miu_inval_payload),
    .cru_miu_inval_credit(b_cru_miu_inval_credit),
    .cru_miu_inval_stall(b_cru_miu_inval_stall),
    .cru_miu_inval_wake(b_cru_miu_inval_wake),
    .miu_cru_inval_done_valid(b_miu_cru_inval_done_valid),
    .miu_cru_inval_done_payload(b_miu_cru_inval_done_payload),
    .miu_cru_inval_done_credit(b_miu_cru_inval_done_credit),
    .miu_cru_inval_done_stall(b_miu_cru_inval_done_stall),
    .miu_cru_inval_done_wake(b_miu_cru_inval_done_wake)
`ifdef CCV_CHECK
    , .clk_gated(clk_gated)
`endif
`ifdef CCV_TRACE
    , .syu_cru_wait_tid(b_syu_cru_wait_tid)
    , .ooe_cru_fault_tid(b_ooe_cru_fault_tid)
    , .dcu_cru_err_tid(b_dcu_cru_err_tid)
    , .cru_dcu_cfg_tid(b_cru_dcu_cfg_tid)
    , .dcu_cru_cfg_rsp_tid(b_dcu_cru_cfg_rsp_tid)
    , .pca_cru_err_tid(b_pca_cru_err_tid)
    , .cru_rau_cfg_tid(b_cru_rau_cfg_tid)
    , .cru_rau_grid_tid(b_cru_rau_grid_tid)
    , .rau_cru_grid_evt_tid(b_rau_cru_grid_evt_tid)
    , .cru_fet_inval_tid(b_cru_fet_inval_tid)
    , .fet_cru_inval_done_tid(b_fet_cru_inval_done_tid)
    , .cru_miu_inval_tid(b_cru_miu_inval_tid)
    , .miu_cru_inval_done_tid(b_miu_cru_inval_done_tid)
`endif
  );

  // ccv_syu_cru_wait, destination end, no-flop (params/links.json no_flop)
  if (RPT_SYU_CRU_WAIT > 0) begin : g_rpt_syu_cru_wait
    ccv_common_rpt #(.STAGES(RPT_SYU_CRU_WAIT), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(37)) u_rpt_syu_cru_wait (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({syu_cru_wait_valid}), .src_payload({syu_cru_wait_payload}),
      .src_wake(syu_cru_wait_wake), .src_credit({syu_cru_wait_credit}), .src_stall({syu_cru_wait_stall}),
      .dst_valid({b_syu_cru_wait_valid}), .dst_payload({b_syu_cru_wait_payload}),
      .dst_wake(b_syu_cru_wait_wake), .dst_credit({b_syu_cru_wait_credit}), .dst_stall({b_syu_cru_wait_stall})
`ifdef CCV_TRACE
      , .src_tid({syu_cru_wait_tid}), .dst_tid({b_syu_cru_wait_tid})
`endif
    );
  end else begin : g_wire_syu_cru_wait
    assign {b_syu_cru_wait_valid} = {syu_cru_wait_valid};
    assign {b_syu_cru_wait_payload} = {syu_cru_wait_payload};
    assign b_syu_cru_wait_wake = syu_cru_wait_wake;
    assign {syu_cru_wait_credit} = {b_syu_cru_wait_credit};
    assign {syu_cru_wait_stall} = {b_syu_cru_wait_stall};
`ifdef CCV_TRACE
    assign {b_syu_cru_wait_tid} = {syu_cru_wait_tid};
`endif
  end
  // ccv_ooe_cru_fault, destination end, no-flop (params/links.json no_flop)
  if (RPT_OOE_CRU_FAULT > 0) begin : g_rpt_ooe_cru_fault
    ccv_common_rpt #(.STAGES(RPT_OOE_CRU_FAULT), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(172)) u_rpt_ooe_cru_fault (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({ooe_cru_fault_valid}), .src_payload({ooe_cru_fault_payload}),
      .src_wake(ooe_cru_fault_wake), .src_credit({ooe_cru_fault_credit}), .src_stall({ooe_cru_fault_stall}),
      .dst_valid({b_ooe_cru_fault_valid}), .dst_payload({b_ooe_cru_fault_payload}),
      .dst_wake(b_ooe_cru_fault_wake), .dst_credit({b_ooe_cru_fault_credit}), .dst_stall({b_ooe_cru_fault_stall})
`ifdef CCV_TRACE
      , .src_tid({ooe_cru_fault_tid}), .dst_tid({b_ooe_cru_fault_tid})
`endif
    );
  end else begin : g_wire_ooe_cru_fault
    assign {b_ooe_cru_fault_valid} = {ooe_cru_fault_valid};
    assign {b_ooe_cru_fault_payload} = {ooe_cru_fault_payload};
    assign b_ooe_cru_fault_wake = ooe_cru_fault_wake;
    assign {ooe_cru_fault_credit} = {b_ooe_cru_fault_credit};
    assign {ooe_cru_fault_stall} = {b_ooe_cru_fault_stall};
`ifdef CCV_TRACE
    assign {b_ooe_cru_fault_tid} = {ooe_cru_fault_tid};
`endif
  end
  // ccv_dcu_cru_err, destination end, no-flop (params/links.json no_flop)
  if (RPT_DCU_CRU_ERR > 0) begin : g_rpt_dcu_cru_err
    ccv_common_rpt #(.STAGES(RPT_DCU_CRU_ERR), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(2)) u_rpt_dcu_cru_err (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({dcu_cru_err_valid}), .src_payload({dcu_cru_err_payload}),
      .src_wake(dcu_cru_err_wake), .src_credit({dcu_cru_err_credit}), .src_stall({dcu_cru_err_stall}),
      .dst_valid({b_dcu_cru_err_valid}), .dst_payload({b_dcu_cru_err_payload}),
      .dst_wake(b_dcu_cru_err_wake), .dst_credit({b_dcu_cru_err_credit}), .dst_stall({b_dcu_cru_err_stall})
`ifdef CCV_TRACE
      , .src_tid({dcu_cru_err_tid}), .dst_tid({b_dcu_cru_err_tid})
`endif
    );
  end else begin : g_wire_dcu_cru_err
    assign {b_dcu_cru_err_valid} = {dcu_cru_err_valid};
    assign {b_dcu_cru_err_payload} = {dcu_cru_err_payload};
    assign b_dcu_cru_err_wake = dcu_cru_err_wake;
    assign {dcu_cru_err_credit} = {b_dcu_cru_err_credit};
    assign {dcu_cru_err_stall} = {b_dcu_cru_err_stall};
`ifdef CCV_TRACE
    assign {b_dcu_cru_err_tid} = {dcu_cru_err_tid};
`endif
  end
  // ccv_cru_dcu_cfg, source end, no-flop (params/links.json no_flop)
  if (RPT_CRU_DCU_CFG > 0) begin : g_rpt_cru_dcu_cfg
    ccv_common_rpt #(.STAGES(RPT_CRU_DCU_CFG), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(39)) u_rpt_cru_dcu_cfg (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_cru_dcu_cfg_valid}), .src_payload({b_cru_dcu_cfg_payload}),
      .src_wake(b_cru_dcu_cfg_wake), .src_credit({b_cru_dcu_cfg_credit}), .src_stall({b_cru_dcu_cfg_stall}),
      .dst_valid({cru_dcu_cfg_valid}), .dst_payload({cru_dcu_cfg_payload}),
      .dst_wake(cru_dcu_cfg_wake), .dst_credit({cru_dcu_cfg_credit}), .dst_stall({cru_dcu_cfg_stall})
`ifdef CCV_TRACE
      , .src_tid({b_cru_dcu_cfg_tid}), .dst_tid({cru_dcu_cfg_tid})
`endif
    );
  end else begin : g_wire_cru_dcu_cfg
    assign {cru_dcu_cfg_valid} = {b_cru_dcu_cfg_valid};
    assign {cru_dcu_cfg_payload} = {b_cru_dcu_cfg_payload};
    assign cru_dcu_cfg_wake = b_cru_dcu_cfg_wake;
    assign {b_cru_dcu_cfg_credit} = {cru_dcu_cfg_credit};
    assign {b_cru_dcu_cfg_stall} = {cru_dcu_cfg_stall};
`ifdef CCV_TRACE
    assign {cru_dcu_cfg_tid} = {b_cru_dcu_cfg_tid};
`endif
  end
  // ccv_dcu_cru_cfg_rsp, destination end, no-flop (params/links.json no_flop)
  if (RPT_DCU_CRU_CFG_RSP > 0) begin : g_rpt_dcu_cru_cfg_rsp
    ccv_common_rpt #(.STAGES(RPT_DCU_CRU_CFG_RSP), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(32)) u_rpt_dcu_cru_cfg_rsp (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({dcu_cru_cfg_rsp_valid}), .src_payload({dcu_cru_cfg_rsp_payload}),
      .src_wake(dcu_cru_cfg_rsp_wake), .src_credit({dcu_cru_cfg_rsp_credit}), .src_stall({dcu_cru_cfg_rsp_stall}),
      .dst_valid({b_dcu_cru_cfg_rsp_valid}), .dst_payload({b_dcu_cru_cfg_rsp_payload}),
      .dst_wake(b_dcu_cru_cfg_rsp_wake), .dst_credit({b_dcu_cru_cfg_rsp_credit}), .dst_stall({b_dcu_cru_cfg_rsp_stall})
`ifdef CCV_TRACE
      , .src_tid({dcu_cru_cfg_rsp_tid}), .dst_tid({b_dcu_cru_cfg_rsp_tid})
`endif
    );
  end else begin : g_wire_dcu_cru_cfg_rsp
    assign {b_dcu_cru_cfg_rsp_valid} = {dcu_cru_cfg_rsp_valid};
    assign {b_dcu_cru_cfg_rsp_payload} = {dcu_cru_cfg_rsp_payload};
    assign b_dcu_cru_cfg_rsp_wake = dcu_cru_cfg_rsp_wake;
    assign {dcu_cru_cfg_rsp_credit} = {b_dcu_cru_cfg_rsp_credit};
    assign {dcu_cru_cfg_rsp_stall} = {b_dcu_cru_cfg_rsp_stall};
`ifdef CCV_TRACE
    assign {b_dcu_cru_cfg_rsp_tid} = {dcu_cru_cfg_rsp_tid};
`endif
  end
  // ccv_pca_cru_err, destination end, no-flop (params/links.json no_flop)
  if (RPT_PCA_CRU_ERR > 0) begin : g_rpt_pca_cru_err
    ccv_common_rpt #(.STAGES(RPT_PCA_CRU_ERR), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(7)) u_rpt_pca_cru_err (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({pca_cru_err_valid}), .src_payload({pca_cru_err_payload}),
      .src_wake(pca_cru_err_wake), .src_credit({pca_cru_err_credit}), .src_stall({pca_cru_err_stall}),
      .dst_valid({b_pca_cru_err_valid}), .dst_payload({b_pca_cru_err_payload}),
      .dst_wake(b_pca_cru_err_wake), .dst_credit({b_pca_cru_err_credit}), .dst_stall({b_pca_cru_err_stall})
`ifdef CCV_TRACE
      , .src_tid({pca_cru_err_tid}), .dst_tid({b_pca_cru_err_tid})
`endif
    );
  end else begin : g_wire_pca_cru_err
    assign {b_pca_cru_err_valid} = {pca_cru_err_valid};
    assign {b_pca_cru_err_payload} = {pca_cru_err_payload};
    assign b_pca_cru_err_wake = pca_cru_err_wake;
    assign {pca_cru_err_credit} = {b_pca_cru_err_credit};
    assign {pca_cru_err_stall} = {b_pca_cru_err_stall};
`ifdef CCV_TRACE
    assign {b_pca_cru_err_tid} = {pca_cru_err_tid};
`endif
  end
  // ccv_cru_rau_cfg, source end, no-flop (params/links.json no_flop)
  if (RPT_CRU_RAU_CFG > 0) begin : g_rpt_cru_rau_cfg
    ccv_common_rpt #(.STAGES(RPT_CRU_RAU_CFG), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(42)) u_rpt_cru_rau_cfg (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_cru_rau_cfg_valid}), .src_payload({b_cru_rau_cfg_payload}),
      .src_wake(b_cru_rau_cfg_wake), .src_credit({b_cru_rau_cfg_credit}), .src_stall({b_cru_rau_cfg_stall}),
      .dst_valid({cru_rau_cfg_valid}), .dst_payload({cru_rau_cfg_payload}),
      .dst_wake(cru_rau_cfg_wake), .dst_credit({cru_rau_cfg_credit}), .dst_stall({cru_rau_cfg_stall})
`ifdef CCV_TRACE
      , .src_tid({b_cru_rau_cfg_tid}), .dst_tid({cru_rau_cfg_tid})
`endif
    );
  end else begin : g_wire_cru_rau_cfg
    assign {cru_rau_cfg_valid} = {b_cru_rau_cfg_valid};
    assign {cru_rau_cfg_payload} = {b_cru_rau_cfg_payload};
    assign cru_rau_cfg_wake = b_cru_rau_cfg_wake;
    assign {b_cru_rau_cfg_credit} = {cru_rau_cfg_credit};
    assign {b_cru_rau_cfg_stall} = {cru_rau_cfg_stall};
`ifdef CCV_TRACE
    assign {cru_rau_cfg_tid} = {b_cru_rau_cfg_tid};
`endif
  end
  // ccv_cru_rau_grid, source end, no-flop (params/links.json no_flop)
  if (RPT_CRU_RAU_GRID > 0) begin : g_rpt_cru_rau_grid
    ccv_common_rpt #(.STAGES(RPT_CRU_RAU_GRID), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(69)) u_rpt_cru_rau_grid (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_cru_rau_grid_valid}), .src_payload({b_cru_rau_grid_payload}),
      .src_wake(b_cru_rau_grid_wake), .src_credit({b_cru_rau_grid_credit}), .src_stall({b_cru_rau_grid_stall}),
      .dst_valid({cru_rau_grid_valid}), .dst_payload({cru_rau_grid_payload}),
      .dst_wake(cru_rau_grid_wake), .dst_credit({cru_rau_grid_credit}), .dst_stall({cru_rau_grid_stall})
`ifdef CCV_TRACE
      , .src_tid({b_cru_rau_grid_tid}), .dst_tid({cru_rau_grid_tid})
`endif
    );
  end else begin : g_wire_cru_rau_grid
    assign {cru_rau_grid_valid} = {b_cru_rau_grid_valid};
    assign {cru_rau_grid_payload} = {b_cru_rau_grid_payload};
    assign cru_rau_grid_wake = b_cru_rau_grid_wake;
    assign {b_cru_rau_grid_credit} = {cru_rau_grid_credit};
    assign {b_cru_rau_grid_stall} = {cru_rau_grid_stall};
`ifdef CCV_TRACE
    assign {cru_rau_grid_tid} = {b_cru_rau_grid_tid};
`endif
  end
  // ccv_rau_cru_grid_evt, destination end, no-flop (params/links.json no_flop)
  if (RPT_RAU_CRU_GRID_EVT > 0) begin : g_rpt_rau_cru_grid_evt
    ccv_common_rpt #(.STAGES(RPT_RAU_CRU_GRID_EVT), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(13)) u_rpt_rau_cru_grid_evt (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({rau_cru_grid_evt_valid}), .src_payload({rau_cru_grid_evt_payload}),
      .src_wake(rau_cru_grid_evt_wake), .src_credit({rau_cru_grid_evt_credit}), .src_stall({rau_cru_grid_evt_stall}),
      .dst_valid({b_rau_cru_grid_evt_valid}), .dst_payload({b_rau_cru_grid_evt_payload}),
      .dst_wake(b_rau_cru_grid_evt_wake), .dst_credit({b_rau_cru_grid_evt_credit}), .dst_stall({b_rau_cru_grid_evt_stall})
`ifdef CCV_TRACE
      , .src_tid({rau_cru_grid_evt_tid}), .dst_tid({b_rau_cru_grid_evt_tid})
`endif
    );
  end else begin : g_wire_rau_cru_grid_evt
    assign {b_rau_cru_grid_evt_valid} = {rau_cru_grid_evt_valid};
    assign {b_rau_cru_grid_evt_payload} = {rau_cru_grid_evt_payload};
    assign b_rau_cru_grid_evt_wake = rau_cru_grid_evt_wake;
    assign {rau_cru_grid_evt_credit} = {b_rau_cru_grid_evt_credit};
    assign {rau_cru_grid_evt_stall} = {b_rau_cru_grid_evt_stall};
`ifdef CCV_TRACE
    assign {b_rau_cru_grid_evt_tid} = {rau_cru_grid_evt_tid};
`endif
  end
  // ccv_cru_fet_inval, source end, no-flop (params/links.json no_flop)
  if (RPT_CRU_FET_INVAL > 0) begin : g_rpt_cru_fet_inval
    ccv_common_rpt #(.STAGES(RPT_CRU_FET_INVAL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_cru_fet_inval (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_cru_fet_inval_valid}), .src_payload({b_cru_fet_inval_payload}),
      .src_wake(b_cru_fet_inval_wake), .src_credit({b_cru_fet_inval_credit}), .src_stall({b_cru_fet_inval_stall}),
      .dst_valid({cru_fet_inval_valid}), .dst_payload({cru_fet_inval_payload}),
      .dst_wake(cru_fet_inval_wake), .dst_credit({cru_fet_inval_credit}), .dst_stall({cru_fet_inval_stall})
`ifdef CCV_TRACE
      , .src_tid({b_cru_fet_inval_tid}), .dst_tid({cru_fet_inval_tid})
`endif
    );
  end else begin : g_wire_cru_fet_inval
    assign {cru_fet_inval_valid} = {b_cru_fet_inval_valid};
    assign {cru_fet_inval_payload} = {b_cru_fet_inval_payload};
    assign cru_fet_inval_wake = b_cru_fet_inval_wake;
    assign {b_cru_fet_inval_credit} = {cru_fet_inval_credit};
    assign {b_cru_fet_inval_stall} = {cru_fet_inval_stall};
`ifdef CCV_TRACE
    assign {cru_fet_inval_tid} = {b_cru_fet_inval_tid};
`endif
  end
  // ccv_fet_cru_inval_done, destination end, no-flop (params/links.json no_flop)
  if (RPT_FET_CRU_INVAL_DONE > 0) begin : g_rpt_fet_cru_inval_done
    ccv_common_rpt #(.STAGES(RPT_FET_CRU_INVAL_DONE), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_fet_cru_inval_done (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({fet_cru_inval_done_valid}), .src_payload({fet_cru_inval_done_payload}),
      .src_wake(fet_cru_inval_done_wake), .src_credit({fet_cru_inval_done_credit}), .src_stall({fet_cru_inval_done_stall}),
      .dst_valid({b_fet_cru_inval_done_valid}), .dst_payload({b_fet_cru_inval_done_payload}),
      .dst_wake(b_fet_cru_inval_done_wake), .dst_credit({b_fet_cru_inval_done_credit}), .dst_stall({b_fet_cru_inval_done_stall})
`ifdef CCV_TRACE
      , .src_tid({fet_cru_inval_done_tid}), .dst_tid({b_fet_cru_inval_done_tid})
`endif
    );
  end else begin : g_wire_fet_cru_inval_done
    assign {b_fet_cru_inval_done_valid} = {fet_cru_inval_done_valid};
    assign {b_fet_cru_inval_done_payload} = {fet_cru_inval_done_payload};
    assign b_fet_cru_inval_done_wake = fet_cru_inval_done_wake;
    assign {fet_cru_inval_done_credit} = {b_fet_cru_inval_done_credit};
    assign {fet_cru_inval_done_stall} = {b_fet_cru_inval_done_stall};
`ifdef CCV_TRACE
    assign {b_fet_cru_inval_done_tid} = {fet_cru_inval_done_tid};
`endif
  end
  // ccv_cru_miu_inval, source end, no-flop (params/links.json no_flop)
  if (RPT_CRU_MIU_INVAL > 0) begin : g_rpt_cru_miu_inval
    ccv_common_rpt #(.STAGES(RPT_CRU_MIU_INVAL), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_cru_miu_inval (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({b_cru_miu_inval_valid}), .src_payload({b_cru_miu_inval_payload}),
      .src_wake(b_cru_miu_inval_wake), .src_credit({b_cru_miu_inval_credit}), .src_stall({b_cru_miu_inval_stall}),
      .dst_valid({cru_miu_inval_valid}), .dst_payload({cru_miu_inval_payload}),
      .dst_wake(cru_miu_inval_wake), .dst_credit({cru_miu_inval_credit}), .dst_stall({cru_miu_inval_stall})
`ifdef CCV_TRACE
      , .src_tid({b_cru_miu_inval_tid}), .dst_tid({cru_miu_inval_tid})
`endif
    );
  end else begin : g_wire_cru_miu_inval
    assign {cru_miu_inval_valid} = {b_cru_miu_inval_valid};
    assign {cru_miu_inval_payload} = {b_cru_miu_inval_payload};
    assign cru_miu_inval_wake = b_cru_miu_inval_wake;
    assign {b_cru_miu_inval_credit} = {cru_miu_inval_credit};
    assign {b_cru_miu_inval_stall} = {cru_miu_inval_stall};
`ifdef CCV_TRACE
    assign {cru_miu_inval_tid} = {b_cru_miu_inval_tid};
`endif
  end
  // ccv_miu_cru_inval_done, destination end, no-flop (params/links.json no_flop)
  if (RPT_MIU_CRU_INVAL_DONE > 0) begin : g_rpt_miu_cru_inval_done
    ccv_common_rpt #(.STAGES(RPT_MIU_CRU_INVAL_DONE), .BOUNDARY(0), .RST_STAGES(ccv_params_pkg::CCV_RST_LAT), .SLOTS(1), .PAYLOAD_W(1)) u_rpt_miu_cru_inval_done (
      .clk(core_clk), .rst_n(rst_n),
      .src_valid({miu_cru_inval_done_valid}), .src_payload({miu_cru_inval_done_payload}),
      .src_wake(miu_cru_inval_done_wake), .src_credit({miu_cru_inval_done_credit}), .src_stall({miu_cru_inval_done_stall}),
      .dst_valid({b_miu_cru_inval_done_valid}), .dst_payload({b_miu_cru_inval_done_payload}),
      .dst_wake(b_miu_cru_inval_done_wake), .dst_credit({b_miu_cru_inval_done_credit}), .dst_stall({b_miu_cru_inval_done_stall})
`ifdef CCV_TRACE
      , .src_tid({miu_cru_inval_done_tid}), .dst_tid({b_miu_cru_inval_done_tid})
`endif
    );
  end else begin : g_wire_miu_cru_inval_done
    assign {b_miu_cru_inval_done_valid} = {miu_cru_inval_done_valid};
    assign {b_miu_cru_inval_done_payload} = {miu_cru_inval_done_payload};
    assign b_miu_cru_inval_done_wake = miu_cru_inval_done_wake;
    assign {miu_cru_inval_done_credit} = {b_miu_cru_inval_done_credit};
    assign {miu_cru_inval_done_stall} = {b_miu_cru_inval_done_stall};
`ifdef CCV_TRACE
    assign {b_miu_cru_inval_done_tid} = {miu_cru_inval_done_tid};
`endif
  end
endmodule
