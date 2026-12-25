// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-csr.py from params/csr_map.json (Q-59).
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.

`ifndef CCV_CSR_PKG_SV
`define CCV_CSR_PKG_SV

// Every user takes a few of these; the rest are unused by design.
/* verilator lint_off UNUSEDPARAM */
package ccv_csr_pkg;

  localparam int CSR_MAP_REVISION = 3;
  localparam int CSR_INSTANCES = 45;
  localparam int CSR_WORD_W = 6;   // [7:2], a slot's csr_req address (CCV_L_W_CSR_WORD)
  localparam int CSR_HOST_ADDR_W = 16;   // [15:8] instance, [7:2] word (CCV_L_W_CSR_ADDR)

  // Access types (params/csr_map.json's access).
  typedef enum logic [2:0] { CSR_RO = 3'd0, CSR_RW = 3'd1, CSR_RW_IDLE = 3'd2, CSR_W1C = 3'd3, CSR_WO = 3'd4, CSR_WC = 3'd5 } csr_access_e;

  // Each block's type (its position in params/blocks.json) and first instance.
  localparam int CSR_TYPE_FET = 0, CSR_INST_FET = 0;
  localparam int CSR_TYPE_DEC = 1, CSR_INST_DEC = 1;
  localparam int CSR_TYPE_OOE = 2, CSR_INST_OOE = 2;
  localparam int CSR_TYPE_RCU = 3, CSR_INST_RCU = 3;
  localparam int CSR_TYPE_LANE = 4, CSR_INST_LANE = 4;
  localparam int CSR_TYPE_MIU = 5, CSR_INST_MIU = 36;
  localparam int CSR_TYPE_SPM = 6, CSR_INST_SPM = 37;
  localparam int CSR_TYPE_DCU = 7, CSR_INST_DCU = 38;
  localparam int CSR_TYPE_MLC = 8, CSR_INST_MLC = 39;
  localparam int CSR_TYPE_RAU = 9, CSR_INST_RAU = 40;
  localparam int CSR_TYPE_SYU = 10, CSR_INST_SYU = 41;
  localparam int CSR_TYPE_PCA = 11, CSR_INST_PCA = 42;
  localparam int CSR_TYPE_CRU = 12, CSR_INST_CRU = 43;
  localparam int CSR_TYPE_EXB = 13, CSR_INST_EXB = 44;

  // The common header, in every window.
  localparam logic [5:0] CSR_HDR_BLK_ID = 6'd0;   // 0x00, ro
  localparam int CSR_HDR_BLK_ID_BLOCK_TYPE_LSB = 0, CSR_HDR_BLK_ID_BLOCK_TYPE_W = 8;
  localparam int CSR_HDR_BLK_ID_INSTANCE_LSB = 8, CSR_HDR_BLK_ID_INSTANCE_W = 8;
  localparam int CSR_HDR_BLK_ID_REVISION_LSB = 16, CSR_HDR_BLK_ID_REVISION_W = 16;
  localparam logic [5:0] CSR_HDR_CG_CTRL = 6'd1;   // 0x04, rw
  localparam logic [31:0] CSR_HDR_CG_CTRL_RESET = 32'h00100800;
  localparam int CSR_HDR_CG_CTRL_CG_OVERRIDE_LSB = 0, CSR_HDR_CG_CTRL_CG_OVERRIDE_W = 1;
  localparam int CSR_HDR_CG_CTRL_HYST_QUIESCE_LSB = 8, CSR_HDR_CG_CTRL_HYST_QUIESCE_W = 6;
  localparam int CSR_HDR_CG_CTRL_HYST_STALL_LSB = 16, CSR_HDR_CG_CTRL_HYST_STALL_W = 6;
  localparam logic [5:0] CSR_HDR_STATUS = 6'd2;   // 0x08, ro
  localparam logic [31:0] CSR_HDR_STATUS_RESET = 32'h00000000;
  localparam int CSR_HDR_STATUS_IDLE_LSB = 0, CSR_HDR_STATUS_IDLE_W = 1;

  // CRU's own words.
  localparam logic [5:0] CSR_CRU_CFG_MODE = 6'd4;   // 0x10, rw
  localparam logic [31:0] CSR_CRU_CFG_MODE_RESET = 32'h00000000;
  localparam int CSR_CRU_CFG_MODE_REQ_LSB = 0, CSR_CRU_CFG_MODE_REQ_W = 1;
  localparam int CSR_CRU_CFG_MODE_QUIESCED_LSB = 1, CSR_CRU_CFG_MODE_QUIESCED_W = 1;
  localparam logic [5:0] CSR_CRU_CG_BCAST = 6'd5;   // 0x14, wo
  localparam logic [31:0] CSR_CRU_CG_BCAST_RESET = 32'h00000000;
  localparam int CSR_CRU_CG_BCAST_CG_BCAST_LSB = 0, CSR_CRU_CG_BCAST_CG_BCAST_W = 32;
  localparam logic [5:0] CSR_CRU_ERR_STATUS = 6'd6;   // 0x18, w1c
  localparam logic [31:0] CSR_CRU_ERR_STATUS_RESET = 32'h00000000;
  localparam int CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_NO_GRID_ENTRY_LSB = 0, CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_NO_GRID_ENTRY_W = 1;
  localparam int CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_DESCRIPTOR_IN_FLIGHT_LSB = 1, CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_DESCRIPTOR_IN_FLIGHT_W = 1;
  localparam int CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_LAUNCH_CLOSED_LSB = 2, CSR_CRU_ERR_STATUS_LAUNCH_REFUSED_LAUNCH_CLOSED_W = 1;
  localparam int CSR_CRU_ERR_STATUS_DESC_WRITE_WHILE_STAGED_LSB = 3, CSR_CRU_ERR_STATUS_DESC_WRITE_WHILE_STAGED_W = 1;
  localparam int CSR_CRU_ERR_STATUS_COLD_WRITE_OUTSIDE_CFG_MODE_LSB = 4, CSR_CRU_ERR_STATUS_COLD_WRITE_OUTSIDE_CFG_MODE_W = 1;
  localparam int CSR_CRU_ERR_STATUS_WRITE_TO_AN_RO_OR_RESERVED_WORD_LSB = 5, CSR_CRU_ERR_STATUS_WRITE_TO_AN_RO_OR_RESERVED_WORD_W = 1;
  localparam int CSR_CRU_ERR_STATUS_ACCESS_PAST_LAST_MAPPED_WORD_LSB = 6, CSR_CRU_ERR_STATUS_ACCESS_PAST_LAST_MAPPED_WORD_W = 1;
  localparam int CSR_CRU_ERR_STATUS_RESET_PREP_REFUSED_LSB = 7, CSR_CRU_ERR_STATUS_RESET_PREP_REFUSED_W = 1;
  localparam int CSR_CRU_ERR_STATUS_GRID_LAUNCH_ERROR_LSB = 8, CSR_CRU_ERR_STATUS_GRID_LAUNCH_ERROR_W = 1;
  localparam int CSR_CRU_ERR_STATUS_LAUNCH_ERROR_CAUSE_LSB = 9, CSR_CRU_ERR_STATUS_LAUNCH_ERROR_CAUSE_W = 3;
  localparam int CSR_CRU_ERR_STATUS_LAUNCH_ERROR_HOST_TAG_LSB = 12, CSR_CRU_ERR_STATUS_LAUNCH_ERROR_HOST_TAG_W = 8;
  localparam int CSR_CRU_ERR_STATUS_ERROR_INSTANCE_LSB = 20, CSR_CRU_ERR_STATUS_ERROR_INSTANCE_W = 8;
  localparam logic [5:0] CSR_CRU_RESET_PREP = 6'd7;   // 0x1C, rw
  localparam logic [31:0] CSR_CRU_RESET_PREP_RESET = 32'h00000000;
  localparam int CSR_CRU_RESET_PREP_BUSY_LSB = 0, CSR_CRU_RESET_PREP_BUSY_W = 1;
  localparam int CSR_CRU_RESET_PREP_READY_LSB = 1, CSR_CRU_RESET_PREP_READY_W = 1;
  localparam logic [5:0] CSR_CRU_LAUNCH = 6'd8;   // 0x20, wo
  localparam logic [31:0] CSR_CRU_LAUNCH_RESET = 32'h00000000;
  localparam int CSR_CRU_LAUNCH_LAUNCH_LSB = 0, CSR_CRU_LAUNCH_LAUNCH_W = 32;
  localparam logic [5:0] CSR_CRU_GRID_FREE = 6'd9;   // 0x24, ro
  localparam logic [31:0] CSR_CRU_GRID_FREE_RESET = 32'h00000008;
  localparam int CSR_CRU_GRID_FREE_GRID_FREE_LSB = 0, CSR_CRU_GRID_FREE_GRID_FREE_W = 32;
  localparam logic [5:0] CSR_CRU_KILL_GRID = 6'd10;   // 0x28, wo
  localparam logic [31:0] CSR_CRU_KILL_GRID_RESET = 32'h00000000;
  localparam int CSR_CRU_KILL_GRID_TAG_LSB = 0, CSR_CRU_KILL_GRID_TAG_W = 8;
  localparam logic [5:0] CSR_CRU_INVALIDATE = 6'd11;   // 0x2C, rw
  localparam logic [31:0] CSR_CRU_INVALIDATE_RESET = 32'h00000000;
  localparam int CSR_CRU_INVALIDATE_BUSY_LSB = 0, CSR_CRU_INVALIDATE_BUSY_W = 1;
  localparam logic [5:0] CSR_CRU_DESC_0 = 6'd12;   // 0x30, rw
  localparam logic [31:0] CSR_CRU_DESC_0_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_0_DESC_0_LSB = 0, CSR_CRU_DESC_0_DESC_0_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_1 = 6'd13;   // 0x34, rw
  localparam logic [31:0] CSR_CRU_DESC_1_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_1_DESC_1_LSB = 0, CSR_CRU_DESC_1_DESC_1_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_2 = 6'd14;   // 0x38, rw
  localparam logic [31:0] CSR_CRU_DESC_2_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_2_DESC_2_LSB = 0, CSR_CRU_DESC_2_DESC_2_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_3 = 6'd15;   // 0x3C, rw
  localparam logic [31:0] CSR_CRU_DESC_3_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_3_DESC_3_LSB = 0, CSR_CRU_DESC_3_DESC_3_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_4 = 6'd16;   // 0x40, rw
  localparam logic [31:0] CSR_CRU_DESC_4_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_4_DESC_4_LSB = 0, CSR_CRU_DESC_4_DESC_4_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_5 = 6'd17;   // 0x44, rw
  localparam logic [31:0] CSR_CRU_DESC_5_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_5_DESC_5_LSB = 0, CSR_CRU_DESC_5_DESC_5_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_6 = 6'd18;   // 0x48, rw
  localparam logic [31:0] CSR_CRU_DESC_6_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_6_DESC_6_LSB = 0, CSR_CRU_DESC_6_DESC_6_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_7 = 6'd19;   // 0x4C, rw
  localparam logic [31:0] CSR_CRU_DESC_7_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_7_DESC_7_LSB = 0, CSR_CRU_DESC_7_DESC_7_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_8 = 6'd20;   // 0x50, rw
  localparam logic [31:0] CSR_CRU_DESC_8_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_8_DESC_8_LSB = 0, CSR_CRU_DESC_8_DESC_8_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_9 = 6'd21;   // 0x54, rw
  localparam logic [31:0] CSR_CRU_DESC_9_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_9_DESC_9_LSB = 0, CSR_CRU_DESC_9_DESC_9_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_10 = 6'd22;   // 0x58, rw
  localparam logic [31:0] CSR_CRU_DESC_10_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_10_DESC_10_LSB = 0, CSR_CRU_DESC_10_DESC_10_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_11 = 6'd23;   // 0x5C, rw
  localparam logic [31:0] CSR_CRU_DESC_11_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_11_DESC_11_LSB = 0, CSR_CRU_DESC_11_DESC_11_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_12 = 6'd24;   // 0x60, rw
  localparam logic [31:0] CSR_CRU_DESC_12_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_12_DESC_12_LSB = 0, CSR_CRU_DESC_12_DESC_12_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_13 = 6'd25;   // 0x64, rw
  localparam logic [31:0] CSR_CRU_DESC_13_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_13_DESC_13_LSB = 0, CSR_CRU_DESC_13_DESC_13_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_14 = 6'd26;   // 0x68, rw
  localparam logic [31:0] CSR_CRU_DESC_14_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_14_DESC_14_LSB = 0, CSR_CRU_DESC_14_DESC_14_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_15 = 6'd27;   // 0x6C, rw
  localparam logic [31:0] CSR_CRU_DESC_15_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_15_DESC_15_LSB = 0, CSR_CRU_DESC_15_DESC_15_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_16 = 6'd28;   // 0x70, rw
  localparam logic [31:0] CSR_CRU_DESC_16_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_16_DESC_16_LSB = 0, CSR_CRU_DESC_16_DESC_16_W = 32;
  localparam logic [5:0] CSR_CRU_DESC_17 = 6'd29;   // 0x74, rw
  localparam logic [31:0] CSR_CRU_DESC_17_RESET = 32'h00000000;
  localparam int CSR_CRU_DESC_17_DESC_17_LSB = 0, CSR_CRU_DESC_17_DESC_17_W = 32;
  localparam logic [5:0] CSR_CRU_PT_BASE_LO = 6'd30;   // 0x78, rw_idle
  localparam logic [31:0] CSR_CRU_PT_BASE_LO_RESET = 32'h00000000;
  localparam int CSR_CRU_PT_BASE_LO_PT_BASE_LO_LSB = 0, CSR_CRU_PT_BASE_LO_PT_BASE_LO_W = 32;
  localparam logic [5:0] CSR_CRU_PT_BASE_HI = 6'd31;   // 0x7C, rw_idle
  localparam logic [31:0] CSR_CRU_PT_BASE_HI_RESET = 32'h00000000;
  localparam int CSR_CRU_PT_BASE_HI_PT_BASE_HI_LSB = 0, CSR_CRU_PT_BASE_HI_PT_BASE_HI_W = 32;
  localparam logic [5:0] CSR_CRU_ASID = 6'd32;   // 0x80, rw_idle
  localparam logic [31:0] CSR_CRU_ASID_RESET = 32'h00000000;
  localparam int CSR_CRU_ASID_ASID_LSB = 0, CSR_CRU_ASID_ASID_W = 32;
  localparam logic [5:0] CSR_CRU_COUNTER_LO = 6'd34;   // 0x88, ro
  localparam logic [31:0] CSR_CRU_COUNTER_LO_RESET = 32'h00000000;
  localparam int CSR_CRU_COUNTER_LO_COUNTER_LO_LSB = 0, CSR_CRU_COUNTER_LO_COUNTER_LO_W = 32;
  localparam logic [5:0] CSR_CRU_COUNTER_HI = 6'd35;   // 0x8C, ro
  localparam logic [31:0] CSR_CRU_COUNTER_HI_RESET = 32'h00000000;
  localparam int CSR_CRU_COUNTER_HI_COUNTER_HI_LSB = 0, CSR_CRU_COUNTER_HI_COUNTER_HI_W = 32;
  localparam logic [5:0] CSR_CRU_GLOBALTIMER_BASE_LO = 6'd36;   // 0x90, rw_idle
  localparam logic [31:0] CSR_CRU_GLOBALTIMER_BASE_LO_RESET = 32'h00000000;
  localparam int CSR_CRU_GLOBALTIMER_BASE_LO_GLOBALTIMER_BASE_LO_LSB = 0, CSR_CRU_GLOBALTIMER_BASE_LO_GLOBALTIMER_BASE_LO_W = 32;
  localparam logic [5:0] CSR_CRU_GLOBALTIMER_BASE_HI = 6'd37;   // 0x94, rw_idle
  localparam logic [31:0] CSR_CRU_GLOBALTIMER_BASE_HI_RESET = 32'h00000000;
  localparam int CSR_CRU_GLOBALTIMER_BASE_HI_GLOBALTIMER_BASE_HI_LSB = 0, CSR_CRU_GLOBALTIMER_BASE_HI_GLOBALTIMER_BASE_HI_W = 32;
  localparam logic [5:0] CSR_CRU_COUNTER_CLR = 6'd38;   // 0x98, wo
  localparam logic [31:0] CSR_CRU_COUNTER_CLR_RESET = 32'h00000000;
  localparam int CSR_CRU_COUNTER_CLR_COUNTER_CLR_LSB = 0, CSR_CRU_COUNTER_CLR_COUNTER_CLR_W = 32;
  localparam logic [5:0] CSR_CRU_TICK_LOG2 = 6'd39;   // 0x9C, rw_idle
  localparam logic [31:0] CSR_CRU_TICK_LOG2_RESET = 32'h00000000;
  localparam int CSR_CRU_TICK_LOG2_TICK_LOG2_LSB = 0, CSR_CRU_TICK_LOG2_TICK_LOG2_W = 32;
  localparam logic [5:0] CSR_CRU_IRQ_PENDING = 6'd40;   // 0xA0, w1c
  localparam logic [31:0] CSR_CRU_IRQ_PENDING_RESET = 32'h00000000;
  localparam int CSR_CRU_IRQ_PENDING_GRID_DONE_LSB = 0, CSR_CRU_IRQ_PENDING_GRID_DONE_W = 1;
  localparam int CSR_CRU_IRQ_PENDING_GRID_KILLED_LSB = 1, CSR_CRU_IRQ_PENDING_GRID_KILLED_W = 1;
  localparam int CSR_CRU_IRQ_PENDING_GRID_LAUNCH_ERROR_LSB = 2, CSR_CRU_IRQ_PENDING_GRID_LAUNCH_ERROR_W = 1;
  localparam int CSR_CRU_IRQ_PENDING_MACHINE_CHECK_LSB = 3, CSR_CRU_IRQ_PENDING_MACHINE_CHECK_W = 1;
  localparam logic [5:0] CSR_CRU_IRQ_MASK = 6'd41;   // 0xA4, rw
  localparam logic [31:0] CSR_CRU_IRQ_MASK_RESET = 32'h0000000F;
  localparam int CSR_CRU_IRQ_MASK_GRID_DONE_LSB = 0, CSR_CRU_IRQ_MASK_GRID_DONE_W = 1;
  localparam int CSR_CRU_IRQ_MASK_GRID_KILLED_LSB = 1, CSR_CRU_IRQ_MASK_GRID_KILLED_W = 1;
  localparam int CSR_CRU_IRQ_MASK_GRID_LAUNCH_ERROR_LSB = 2, CSR_CRU_IRQ_MASK_GRID_LAUNCH_ERROR_W = 1;
  localparam int CSR_CRU_IRQ_MASK_MACHINE_CHECK_LSB = 3, CSR_CRU_IRQ_MASK_MACHINE_CHECK_W = 1;
  localparam logic [5:0] CSR_CRU_DCU_PF_SEL = 6'd42;   // 0xA8, rw
  localparam logic [31:0] CSR_CRU_DCU_PF_SEL_RESET = 32'h00000000;
  localparam int CSR_CRU_DCU_PF_SEL_DCU_PF_SEL_LSB = 0, CSR_CRU_DCU_PF_SEL_DCU_PF_SEL_W = 32;
  localparam logic [5:0] CSR_CRU_DCU_PF_DATA = 6'd43;   // 0xAC, rw
  localparam logic [31:0] CSR_CRU_DCU_PF_DATA_RESET = 32'h00000000;
  localparam int CSR_CRU_DCU_PF_DATA_DCU_PF_DATA_LSB = 0, CSR_CRU_DCU_PF_DATA_DCU_PF_DATA_W = 32;
  localparam logic [5:0] CSR_CRU_MACHINE_CHECK = 6'd44;   // 0xB0, w1c
  localparam logic [31:0] CSR_CRU_MACHINE_CHECK_RESET = 32'h00000000;
  localparam int CSR_CRU_MACHINE_CHECK_LATCHED_LSB = 0, CSR_CRU_MACHINE_CHECK_LATCHED_W = 1;
  localparam logic [5:0] CSR_CRU_FAULT_STATUS = 6'd45;   // 0xB4, w1c
  localparam logic [31:0] CSR_CRU_FAULT_STATUS_RESET = 32'h00000000;
  localparam int CSR_CRU_FAULT_STATUS_RECORD_VALID_LSB = 0, CSR_CRU_FAULT_STATUS_RECORD_VALID_W = 1;
  localparam int CSR_CRU_FAULT_STATUS_GRID_KILLED_LSB = 1, CSR_CRU_FAULT_STATUS_GRID_KILLED_W = 1;
  localparam int CSR_CRU_FAULT_STATUS_FIRST_KILL_CAUSE_LSB = 2, CSR_CRU_FAULT_STATUS_FIRST_KILL_CAUSE_W = 2;
  localparam logic [5:0] CSR_CRU_FAULT_SEL = 6'd46;   // 0xB8, rw
  localparam logic [31:0] CSR_CRU_FAULT_SEL_RESET = 32'h00000000;
  localparam int CSR_CRU_FAULT_SEL_RECORD_WORD_LSB = 0, CSR_CRU_FAULT_SEL_RECORD_WORD_W = 3;
  localparam int CSR_CRU_FAULT_SEL_CONTEXT_LSB = 8, CSR_CRU_FAULT_SEL_CONTEXT_W = 8;
  localparam logic [5:0] CSR_CRU_FAULT_DATA = 6'd47;   // 0xBC, ro
  localparam logic [31:0] CSR_CRU_FAULT_DATA_RESET = 32'h00000000;
  localparam int CSR_CRU_FAULT_DATA_FAULT_DATA_LSB = 0, CSR_CRU_FAULT_DATA_FAULT_DATA_W = 32;
  localparam logic [5:0] CSR_CRU_DEMOTION_THRESHOLD = 6'd48;   // 0xC0, rw
  localparam logic [31:0] CSR_CRU_DEMOTION_THRESHOLD_RESET = 32'h00000032;
  localparam int CSR_CRU_DEMOTION_THRESHOLD_DEMOTION_THRESHOLD_LSB = 0, CSR_CRU_DEMOTION_THRESHOLD_DEMOTION_THRESHOLD_W = 16;
  localparam logic [5:0] CSR_CRU_PROGRESS_THRESHOLD = 6'd49;   // 0xC4, rw
  localparam logic [31:0] CSR_CRU_PROGRESS_THRESHOLD_RESET = 32'h00000008;
  localparam int CSR_CRU_PROGRESS_THRESHOLD_PROGRESS_THRESHOLD_LSB = 0, CSR_CRU_PROGRESS_THRESHOLD_PROGRESS_THRESHOLD_W = 8;
  localparam logic [5:0] CSR_CRU_DONE_TAG = 6'd50;   // 0xC8, ro
  localparam logic [31:0] CSR_CRU_DONE_TAG_RESET = 32'h00000000;
  localparam int CSR_CRU_DONE_TAG_HOST_TAG_LSB = 0, CSR_CRU_DONE_TAG_HOST_TAG_W = 8;
  localparam int CSR_CRU_DONE_TAG_MORE_LSB = 8, CSR_CRU_DONE_TAG_MORE_W = 1;

  // PCA's own words.
  localparam logic [5:0] CSR_PCA_CE_COUNT = 6'd4;   // 0x10, wc
  localparam logic [31:0] CSR_PCA_CE_COUNT_RESET = 32'h00000000;
  localparam int CSR_PCA_CE_COUNT_CE_COUNT_LSB = 0, CSR_PCA_CE_COUNT_CE_COUNT_W = 32;
  localparam logic [5:0] CSR_PCA_UE_COUNT = 6'd5;   // 0x14, wc
  localparam logic [31:0] CSR_PCA_UE_COUNT_RESET = 32'h00000000;
  localparam int CSR_PCA_UE_COUNT_UE_COUNT_LSB = 0, CSR_PCA_UE_COUNT_UE_COUNT_W = 32;
  localparam logic [5:0] CSR_PCA_ERR_LOG = 6'd6;   // 0x18, wc
  localparam logic [31:0] CSR_PCA_ERR_LOG_RESET = 32'h00000000;
  localparam int CSR_PCA_ERR_LOG_SYNDROME_LSB = 0, CSR_PCA_ERR_LOG_SYNDROME_W = 9;
  localparam int CSR_PCA_ERR_LOG_ARRAY_LSB = 24, CSR_PCA_ERR_LOG_ARRAY_W = 4;
  localparam int CSR_PCA_ERR_LOG_RT_HIT_LSB = 28, CSR_PCA_ERR_LOG_RT_HIT_W = 1;
  localparam int CSR_PCA_ERR_LOG_UE_LSB = 29, CSR_PCA_ERR_LOG_UE_W = 1;
  localparam int CSR_PCA_ERR_LOG_OVERFLOW_LSB = 30, CSR_PCA_ERR_LOG_OVERFLOW_W = 1;
  localparam int CSR_PCA_ERR_LOG_VALID_LSB = 31, CSR_PCA_ERR_LOG_VALID_W = 1;
  localparam logic [5:0] CSR_PCA_ERR_ROW = 6'd7;   // 0x1C, ro
  localparam logic [31:0] CSR_PCA_ERR_ROW_RESET = 32'h00000000;
  localparam int CSR_PCA_ERR_ROW_ROW_LSB = 0, CSR_PCA_ERR_ROW_ROW_W = 9;
  localparam logic [5:0] CSR_PCA_ERR_CTRL = 6'd8;   // 0x20, rw
  localparam logic [31:0] CSR_PCA_ERR_CTRL_RESET = 32'h00000000;
  localparam int CSR_PCA_ERR_CTRL_CE_THRESHOLD_LSB = 0, CSR_PCA_ERR_CTRL_CE_THRESHOLD_W = 16;
  localparam int CSR_PCA_ERR_CTRL_INJECT_LSB = 16, CSR_PCA_ERR_CTRL_INJECT_W = 1;
  localparam int CSR_PCA_ERR_CTRL_INJECT_TWO_LSB = 17, CSR_PCA_ERR_CTRL_INJECT_TWO_W = 1;
  localparam int CSR_PCA_ERR_CTRL_INJECT_ARRAY_LSB = 20, CSR_PCA_ERR_CTRL_INJECT_ARRAY_W = 4;
  localparam logic [5:0] CSR_PCA_CNT_SAVES = 6'd9;   // 0x24, wc
  localparam logic [31:0] CSR_PCA_CNT_SAVES_RESET = 32'h00000000;
  localparam int CSR_PCA_CNT_SAVES_CNT_SAVES_LSB = 0, CSR_PCA_CNT_SAVES_CNT_SAVES_W = 32;
  localparam logic [5:0] CSR_PCA_CNT_RESTORES = 6'd10;   // 0x28, wc
  localparam logic [31:0] CSR_PCA_CNT_RESTORES_RESET = 32'h00000000;
  localparam int CSR_PCA_CNT_RESTORES_CNT_RESTORES_LSB = 0, CSR_PCA_CNT_RESTORES_CNT_RESTORES_W = 32;
  localparam logic [5:0] CSR_PCA_CNT_CE = 6'd11;   // 0x2C, wc
  localparam logic [31:0] CSR_PCA_CNT_CE_RESET = 32'h00000000;
  localparam int CSR_PCA_CNT_CE_CNT_CE_LSB = 0, CSR_PCA_CNT_CE_CNT_CE_W = 32;
  localparam logic [5:0] CSR_PCA_CNT_UE = 6'd12;   // 0x30, wc
  localparam logic [31:0] CSR_PCA_CNT_UE_RESET = 32'h00000000;
  localparam int CSR_PCA_CNT_UE_CNT_UE_LSB = 0, CSR_PCA_CNT_UE_CNT_UE_W = 32;

  // RAU's own words.
  localparam logic [5:0] CSR_RAU_KILL_LIMIT = 6'd4;   // 0x10, rw_idle
  localparam logic [31:0] CSR_RAU_KILL_LIMIT_RESET = 32'h00002082;
  localparam int CSR_RAU_KILL_LIMIT_KILL_LIMIT_LSB = 0, CSR_RAU_KILL_LIMIT_KILL_LIMIT_W = 16;
  localparam logic [5:0] CSR_RAU_KILL_STATUS = 6'd5;   // 0x14, w1c
  localparam logic [31:0] CSR_RAU_KILL_STATUS_RESET = 32'h00000000;
  localparam int CSR_RAU_KILL_STATUS_ACKS_OUT_LSB = 0, CSR_RAU_KILL_STATUS_ACKS_OUT_W = 8;
  localparam int CSR_RAU_KILL_STATUS_ORIGIN_LSB = 8, CSR_RAU_KILL_STATUS_ORIGIN_W = 2;
  localparam logic [5:0] CSR_RAU_FAULT_ID = 6'd6;   // 0x18, ro
  localparam logic [31:0] CSR_RAU_FAULT_ID_RESET = 32'h00000000;
  localparam int CSR_RAU_FAULT_ID_GRID_TAG_LSB = 0, CSR_RAU_FAULT_ID_GRID_TAG_W = 8;
  localparam int CSR_RAU_FAULT_ID_WARP_IN_CTA_LSB = 8, CSR_RAU_FAULT_ID_WARP_IN_CTA_W = 5;
  localparam int CSR_RAU_FAULT_ID_WARP_ID_LSB = 13, CSR_RAU_FAULT_ID_WARP_ID_W = 5;
  localparam int CSR_RAU_FAULT_ID_VALID_LSB = 18, CSR_RAU_FAULT_ID_VALID_W = 1;
  localparam logic [5:0] CSR_RAU_FAULT_CTAID = 6'd7;   // 0x1C, ro
  localparam logic [31:0] CSR_RAU_FAULT_CTAID_RESET = 32'h00000000;
  localparam int CSR_RAU_FAULT_CTAID_FAULT_CTAID_LSB = 0, CSR_RAU_FAULT_CTAID_FAULT_CTAID_W = 32;
  localparam logic [5:0] CSR_RAU_DEBUG_SEL = 6'd8;   // 0x20, rw_idle
  localparam logic [31:0] CSR_RAU_DEBUG_SEL_RESET = 32'h00000000;
  localparam int CSR_RAU_DEBUG_SEL_TABLE_LSB = 0, CSR_RAU_DEBUG_SEL_TABLE_W = 2;
  localparam int CSR_RAU_DEBUG_SEL_ROW_LSB = 2, CSR_RAU_DEBUG_SEL_ROW_W = 5;
  localparam logic [5:0] CSR_RAU_DEBUG_DATA_0 = 6'd9;   // 0x24, ro
  localparam logic [31:0] CSR_RAU_DEBUG_DATA_0_RESET = 32'h00000000;
  localparam int CSR_RAU_DEBUG_DATA_0_DEBUG_DATA_0_LSB = 0, CSR_RAU_DEBUG_DATA_0_DEBUG_DATA_0_W = 32;
  localparam logic [5:0] CSR_RAU_DEBUG_DATA_1 = 6'd10;   // 0x28, ro
  localparam logic [31:0] CSR_RAU_DEBUG_DATA_1_RESET = 32'h00000000;
  localparam int CSR_RAU_DEBUG_DATA_1_DEBUG_DATA_1_LSB = 0, CSR_RAU_DEBUG_DATA_1_DEBUG_DATA_1_W = 32;
  localparam logic [5:0] CSR_RAU_DEBUG_DATA_2 = 6'd11;   // 0x2C, ro
  localparam logic [31:0] CSR_RAU_DEBUG_DATA_2_RESET = 32'h00000000;
  localparam int CSR_RAU_DEBUG_DATA_2_DEBUG_DATA_2_LSB = 0, CSR_RAU_DEBUG_DATA_2_DEBUG_DATA_2_W = 32;
  localparam logic [5:0] CSR_RAU_DEBUG_DATA_3 = 6'd12;   // 0x30, ro
  localparam logic [31:0] CSR_RAU_DEBUG_DATA_3_RESET = 32'h00000000;
  localparam int CSR_RAU_DEBUG_DATA_3_DEBUG_DATA_3_LSB = 0, CSR_RAU_DEBUG_DATA_3_DEBUG_DATA_3_W = 32;
  localparam logic [5:0] CSR_RAU_BRINGUP = 6'd13;   // 0x34, rw_idle
  localparam logic [31:0] CSR_RAU_BRINGUP_RESET = 32'h00000000;
  localparam int CSR_RAU_BRINGUP_DEMOTE_OFF_LSB = 0, CSR_RAU_BRINGUP_DEMOTE_OFF_W = 1;
  localparam int CSR_RAU_BRINGUP_RESTORE_OFF_LSB = 1, CSR_RAU_BRINGUP_RESTORE_OFF_W = 1;
  localparam logic [5:0] CSR_RAU_CNT_LAUNCHES = 6'd16;   // 0x40, wc
  localparam logic [31:0] CSR_RAU_CNT_LAUNCHES_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_LAUNCHES_CNT_LAUNCHES_LSB = 0, CSR_RAU_CNT_LAUNCHES_CNT_LAUNCHES_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSIONS = 6'd17;   // 0x44, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSIONS_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSIONS_CNT_ADMISSIONS_LSB = 0, CSR_RAU_CNT_ADMISSIONS_CNT_ADMISSIONS_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSION_WAITS_CONTEXTS = 6'd18;   // 0x48, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSION_WAITS_CONTEXTS_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSION_WAITS_CONTEXTS_CNT_ADMISSION_WAITS_CONTEXTS_LSB = 0, CSR_RAU_CNT_ADMISSION_WAITS_CONTEXTS_CNT_ADMISSION_WAITS_CONTEXTS_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSION_WAITS_CTA_SLOT = 6'd19;   // 0x4C, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSION_WAITS_CTA_SLOT_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSION_WAITS_CTA_SLOT_CNT_ADMISSION_WAITS_CTA_SLOT_LSB = 0, CSR_RAU_CNT_ADMISSION_WAITS_CTA_SLOT_CNT_ADMISSION_WAITS_CTA_SLOT_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSION_WAITS_SPM = 6'd20;   // 0x50, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSION_WAITS_SPM_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSION_WAITS_SPM_CNT_ADMISSION_WAITS_SPM_LSB = 0, CSR_RAU_CNT_ADMISSION_WAITS_SPM_CNT_ADMISSION_WAITS_SPM_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSION_WAITS_BARRIERS = 6'd21;   // 0x54, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSION_WAITS_BARRIERS_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSION_WAITS_BARRIERS_CNT_ADMISSION_WAITS_BARRIERS_LSB = 0, CSR_RAU_CNT_ADMISSION_WAITS_BARRIERS_CNT_ADMISSION_WAITS_BARRIERS_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_ADMISSION_WAITS_DIRTY = 6'd22;   // 0x58, wc
  localparam logic [31:0] CSR_RAU_CNT_ADMISSION_WAITS_DIRTY_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_ADMISSION_WAITS_DIRTY_CNT_ADMISSION_WAITS_DIRTY_LSB = 0, CSR_RAU_CNT_ADMISSION_WAITS_DIRTY_CNT_ADMISSION_WAITS_DIRTY_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DEMOTIONS = 6'd23;   // 0x5C, wc
  localparam logic [31:0] CSR_RAU_CNT_DEMOTIONS_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DEMOTIONS_CNT_DEMOTIONS_LSB = 0, CSR_RAU_CNT_DEMOTIONS_CNT_DEMOTIONS_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_OCCMO3 = 6'd24;   // 0x60, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_OCCMO3_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_OCCMO3_CNT_DECLINES_OCCMO3_LSB = 0, CSR_RAU_CNT_DECLINES_OCCMO3_CNT_DECLINES_OCCMO3_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_P = 6'd25;   // 0x64, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_P_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_P_CNT_DECLINES_P_LSB = 0, CSR_RAU_CNT_DECLINES_P_CNT_DECLINES_P_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_COMMAND_CREDIT = 6'd26;   // 0x68, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_COMMAND_CREDIT_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_COMMAND_CREDIT_CNT_DECLINES_COMMAND_CREDIT_LSB = 0, CSR_RAU_CNT_DECLINES_COMMAND_CREDIT_CNT_DECLINES_COMMAND_CREDIT_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_PLACE = 6'd27;   // 0x6C, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_PLACE_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_PLACE_CNT_DECLINES_PLACE_LSB = 0, CSR_RAU_CNT_DECLINES_PLACE_CNT_DECLINES_PLACE_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_MIGRATION_CAP = 6'd28;   // 0x70, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_MIGRATION_CAP_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_MIGRATION_CAP_CNT_DECLINES_MIGRATION_CAP_LSB = 0, CSR_RAU_CNT_DECLINES_MIGRATION_CAP_CNT_DECLINES_MIGRATION_CAP_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_DECLINES_KILL = 6'd29;   // 0x74, wc
  localparam logic [31:0] CSR_RAU_CNT_DECLINES_KILL_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_DECLINES_KILL_CNT_DECLINES_KILL_LSB = 0, CSR_RAU_CNT_DECLINES_KILL_CNT_DECLINES_KILL_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_RESTORES = 6'd30;   // 0x78, wc
  localparam logic [31:0] CSR_RAU_CNT_RESTORES_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_RESTORES_CNT_RESTORES_LSB = 0, CSR_RAU_CNT_RESTORES_CNT_RESTORES_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_FALLBACKS = 6'd31;   // 0x7C, wc
  localparam logic [31:0] CSR_RAU_CNT_FALLBACKS_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_FALLBACKS_CNT_FALLBACKS_LSB = 0, CSR_RAU_CNT_FALLBACKS_CNT_FALLBACKS_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_KILLS_HOST = 6'd32;   // 0x80, wc
  localparam logic [31:0] CSR_RAU_CNT_KILLS_HOST_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_KILLS_HOST_CNT_KILLS_HOST_LSB = 0, CSR_RAU_CNT_KILLS_HOST_CNT_KILLS_HOST_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_KILLS_FAULT = 6'd33;   // 0x84, wc
  localparam logic [31:0] CSR_RAU_CNT_KILLS_FAULT_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_KILLS_FAULT_CNT_KILLS_FAULT_LSB = 0, CSR_RAU_CNT_KILLS_FAULT_CNT_KILLS_FAULT_W = 32;
  localparam logic [5:0] CSR_RAU_CNT_KILLS_MACHINE_CHECK = 6'd34;   // 0x88, wc
  localparam logic [31:0] CSR_RAU_CNT_KILLS_MACHINE_CHECK_RESET = 32'h00000000;
  localparam int CSR_RAU_CNT_KILLS_MACHINE_CHECK_CNT_KILLS_MACHINE_CHECK_LSB = 0, CSR_RAU_CNT_KILLS_MACHINE_CHECK_CNT_KILLS_MACHINE_CHECK_W = 32;

  // BLK_ID's value for an instance (block type, instance, revision).
  function automatic logic [31:0] csr_blk_id(input int block_type, input int inst);
    csr_blk_id = (CSR_MAP_REVISION % 65536) * 65536 + (inst % 256) * 256 + block_type % 256;
  endfunction

endpackage
/* verilator lint_on UNUSEDPARAM */

`endif  // CCV_CSR_PKG_SV
