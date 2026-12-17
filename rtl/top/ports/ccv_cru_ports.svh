// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.

// Port list of ccv_cru. Included between the parentheses of the
// module header, in the stub and in the real RTL alike.
//
// Channel ports are named by channel, not stage-tagged: stage
// numbers are assigned at 4a, and the tag belongs on the internal
// flop that drives the port. One group per slot:
//   <chan>[_c<NN>][_s<K>]_{valid,payload,credit,stall}, and
//   <chan>[_c<NN>]_wake per channel instance; `_c` only where a
// block names one of several copies, `_s` only at rate > 1.
// `_payload` is typed ccv_<chan>_t. `_tid` is trace-only (CCV_TRACE);
// `clk_gated` is an observation for the checker bank (CCV_CHECK).
//
// One clock, core_clk, UNGATED: the block gates it as its first act,
// inside the block. The top holds only block instances and nets.
  input  logic core_clk,
  input  logic rst_n,
  output logic cru_twake_valid,
  output logic [4:0] cru_twake_id,
  output logic host_irq,
  input  logic csr_valid,
  // csr_valid of every other block instance, by instance index, cru's own omitted
  output logic [43:0] csr_valids,
  input  logic [48:0] csr_req,
  // csr_req of every other block instance, by instance index, cru's own omitted
  output logic [1715:0] csr_reqs,
  output logic [33:0] csr_rsp,
  // csr_rsp of every other block instance, by instance index, cru's own omitted
  input  logic [1495:0] csr_rsps,
  output logic csr_credit,
  // csr_credit of every other block instance, by instance index, cru's own omitted
  input  logic [43:0] csr_credits,
  // syu -> cru
  input  logic syu_cru_wait_valid,
  input  ccv_syu_cru_wait_t syu_cru_wait_payload,
  output logic syu_cru_wait_credit,
  output logic syu_cru_wait_stall,
  input  logic syu_cru_wait_wake,
  // ooe -> cru
  input  logic ooe_cru_fault_valid,
  input  ccv_ooe_cru_fault_t ooe_cru_fault_payload,
  output logic ooe_cru_fault_credit,
  output logic ooe_cru_fault_stall,
  input  logic ooe_cru_fault_wake,
  // dcu -> cru
  input  logic dcu_cru_err_valid,
  input  ccv_dcu_cru_err_t dcu_cru_err_payload,
  output logic dcu_cru_err_credit,
  output logic dcu_cru_err_stall,
  input  logic dcu_cru_err_wake,
  // cru -> dcu
  output logic cru_dcu_cfg_valid,
  output ccv_cru_dcu_cfg_t cru_dcu_cfg_payload,
  input  logic cru_dcu_cfg_credit,
  input  logic cru_dcu_cfg_stall,
  output logic cru_dcu_cfg_wake,
  // dcu -> cru
  input  logic dcu_cru_cfg_rsp_valid,
  input  ccv_dcu_cru_cfg_rsp_t dcu_cru_cfg_rsp_payload,
  output logic dcu_cru_cfg_rsp_credit,
  output logic dcu_cru_cfg_rsp_stall,
  input  logic dcu_cru_cfg_rsp_wake,
  // pca -> cru
  input  logic pca_cru_err_valid,
  input  ccv_pca_cru_err_t pca_cru_err_payload,
  output logic pca_cru_err_credit,
  output logic pca_cru_err_stall,
  input  logic pca_cru_err_wake,
  // cru -> rau
  output logic cru_rau_cfg_valid,
  output ccv_cru_rau_cfg_t cru_rau_cfg_payload,
  input  logic cru_rau_cfg_credit,
  input  logic cru_rau_cfg_stall,
  output logic cru_rau_cfg_wake,
  // cru -> rau
  output logic cru_rau_grid_valid,
  output ccv_cru_rau_grid_t cru_rau_grid_payload,
  input  logic cru_rau_grid_credit,
  input  logic cru_rau_grid_stall,
  output logic cru_rau_grid_wake,
  // rau -> cru
  input  logic rau_cru_grid_evt_valid,
  input  ccv_rau_cru_grid_evt_t rau_cru_grid_evt_payload,
  output logic rau_cru_grid_evt_credit,
  output logic rau_cru_grid_evt_stall,
  input  logic rau_cru_grid_evt_wake,
  // cru -> fet
  output logic cru_fet_inval_valid,
  output ccv_cru_fet_inval_t cru_fet_inval_payload,
  input  logic cru_fet_inval_credit,
  input  logic cru_fet_inval_stall,
  output logic cru_fet_inval_wake,
  // fet -> cru
  input  logic fet_cru_inval_done_valid,
  input  ccv_fet_cru_inval_done_t fet_cru_inval_done_payload,
  output logic fet_cru_inval_done_credit,
  output logic fet_cru_inval_done_stall,
  input  logic fet_cru_inval_done_wake,
  // cru -> miu
  output logic cru_miu_inval_valid,
  output ccv_cru_miu_inval_t cru_miu_inval_payload,
  input  logic cru_miu_inval_credit,
  input  logic cru_miu_inval_stall,
  output logic cru_miu_inval_wake,
  // miu -> cru
  input  logic miu_cru_inval_done_valid,
  input  ccv_miu_cru_inval_done_t miu_cru_inval_done_payload,
  output logic miu_cru_inval_done_credit,
  output logic miu_cru_inval_done_stall,
  input  logic miu_cru_inval_done_wake
`ifdef CCV_CHECK
  , output logic clk_gated
`endif
`ifdef CCV_TRACE
  , input  logic [63:0] syu_cru_wait_tid
  , input  logic [63:0] ooe_cru_fault_tid
  , input  logic [63:0] dcu_cru_err_tid
  , output logic [63:0] cru_dcu_cfg_tid
  , input  logic [63:0] dcu_cru_cfg_rsp_tid
  , input  logic [63:0] pca_cru_err_tid
  , output logic [63:0] cru_rau_cfg_tid
  , output logic [63:0] cru_rau_grid_tid
  , input  logic [63:0] rau_cru_grid_evt_tid
  , output logic [63:0] cru_fet_inval_tid
  , input  logic [63:0] fet_cru_inval_done_tid
  , output logic [63:0] cru_miu_inval_tid
  , input  logic [63:0] miu_cru_inval_done_tid
`endif
