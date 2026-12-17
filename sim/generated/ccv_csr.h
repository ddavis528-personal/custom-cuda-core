// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-csr.py from params/csr_map.json (Q-59).
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.
#pragma once
#include <cstdint>

namespace ccv_csr {

enum Access : uint8_t { kRo = 0, kRw = 1, kRwIdle = 2, kW1C = 3, kWo = 4, kWc = 5 };
struct Field { const char *name; uint8_t hi, lo; Access access; uint32_t reset; };
struct Word { const char *name; uint8_t offset; Access access; uint32_t reset;
              const Field *fields; uint8_t nfields; bool constant; };

constexpr unsigned kMapRevision = 3;
constexpr unsigned kInstances = 45;

constexpr unsigned kType_fet = 0, kInst_fet = 0;
constexpr unsigned kType_dec = 1, kInst_dec = 1;
constexpr unsigned kType_ooe = 2, kInst_ooe = 2;
constexpr unsigned kType_rcu = 3, kInst_rcu = 3;
constexpr unsigned kType_lane = 4, kInst_lane = 4;
constexpr unsigned kType_miu = 5, kInst_miu = 36;
constexpr unsigned kType_spm = 6, kInst_spm = 37;
constexpr unsigned kType_dcu = 7, kInst_dcu = 38;
constexpr unsigned kType_mlc = 8, kInst_mlc = 39;
constexpr unsigned kType_rau = 9, kInst_rau = 40;
constexpr unsigned kType_syu = 10, kInst_syu = 41;
constexpr unsigned kType_pca = 11, kInst_pca = 42;
constexpr unsigned kType_cru = 12, kInst_cru = 43;
constexpr unsigned kType_exb = 13, kInst_exb = 44;

constexpr Field kHeader_BLK_ID_f[] = {{"block_type", 7, 0, kRo, 0x0u}, {"instance", 15, 8, kRo, 0x0u}, {"revision", 31, 16, kRo, 0x0u}};
constexpr Field kHeader_CG_CTRL_f[] = {{"cg_override", 0, 0, kRw, 0x0u}, {"hyst_quiesce", 13, 8, kRw, 0x8u}, {"hyst_stall", 21, 16, kRw, 0x10u}};
constexpr Field kHeader_STATUS_f[] = {{"idle", 0, 0, kRo, 0x0u}};
constexpr Word kHeader[] = {
  {"BLK_ID", 0x00, kRo, 0x00000000u, kHeader_BLK_ID_f, 3, true},
  {"CG_CTRL", 0x04, kRw, 0x00100800u, kHeader_CG_CTRL_f, 3, false},
  {"STATUS", 0x08, kRo, 0x00000000u, kHeader_STATUS_f, 1, false},
};

constexpr Field kWindow_cru_CFG_MODE_f[] = {{"req", 0, 0, kRw, 0x0u}, {"quiesced", 1, 1, kRo, 0x0u}};
constexpr Field kWindow_cru_CG_BCAST_f[] = {{"cg_bcast", 31, 0, kWo, 0x0u}};
constexpr Field kWindow_cru_ERR_STATUS_f[] = {{"launch_refused_no_grid_entry", 0, 0, kW1C, 0x0u}, {"launch_refused_descriptor_in_flight", 1, 1, kW1C, 0x0u}, {"launch_refused_launch_closed", 2, 2, kW1C, 0x0u}, {"desc_write_while_staged", 3, 3, kW1C, 0x0u}, {"cold_write_outside_cfg_mode", 4, 4, kW1C, 0x0u}, {"write_to_an_ro_or_reserved_word", 5, 5, kW1C, 0x0u}, {"access_past_last_mapped_word", 6, 6, kW1C, 0x0u}, {"reset_prep_refused", 7, 7, kW1C, 0x0u}, {"grid_launch_error", 8, 8, kW1C, 0x0u}, {"launch_error_cause", 11, 9, kW1C, 0x0u}, {"launch_error_host_tag", 19, 12, kW1C, 0x0u}, {"error_instance", 27, 20, kW1C, 0x0u}};
constexpr Field kWindow_cru_RESET_PREP_f[] = {{"busy", 0, 0, kRw, 0x0u}, {"ready", 1, 1, kRo, 0x0u}};
constexpr Field kWindow_cru_LAUNCH_f[] = {{"launch", 31, 0, kWo, 0x0u}};
constexpr Field kWindow_cru_GRID_FREE_f[] = {{"grid_free", 31, 0, kRo, 0x8u}};
constexpr Field kWindow_cru_KILL_GRID_f[] = {{"tag", 7, 0, kWo, 0x0u}};
constexpr Field kWindow_cru_INVALIDATE_f[] = {{"busy", 0, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_0_f[] = {{"desc_0", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_1_f[] = {{"desc_1", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_2_f[] = {{"desc_2", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_3_f[] = {{"desc_3", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_4_f[] = {{"desc_4", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_5_f[] = {{"desc_5", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_6_f[] = {{"desc_6", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_7_f[] = {{"desc_7", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_8_f[] = {{"desc_8", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_9_f[] = {{"desc_9", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_10_f[] = {{"desc_10", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_11_f[] = {{"desc_11", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_12_f[] = {{"desc_12", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_13_f[] = {{"desc_13", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_14_f[] = {{"desc_14", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_15_f[] = {{"desc_15", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_16_f[] = {{"desc_16", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DESC_17_f[] = {{"desc_17", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_PT_BASE_LO_f[] = {{"pt_base_lo", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_PT_BASE_HI_f[] = {{"pt_base_hi", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_ASID_f[] = {{"asid", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_COUNTER_LO_f[] = {{"counter_lo", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_cru_COUNTER_HI_f[] = {{"counter_hi", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_cru_GLOBALTIMER_BASE_LO_f[] = {{"globaltimer_base_lo", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_GLOBALTIMER_BASE_HI_f[] = {{"globaltimer_base_hi", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_COUNTER_CLR_f[] = {{"counter_clr", 31, 0, kWo, 0x0u}};
constexpr Field kWindow_cru_TICK_LOG2_f[] = {{"tick_log2", 31, 0, kRwIdle, 0x0u}};
constexpr Field kWindow_cru_IRQ_PENDING_f[] = {{"grid_done", 0, 0, kW1C, 0x0u}, {"grid_killed", 1, 1, kW1C, 0x0u}, {"grid_launch_error", 2, 2, kW1C, 0x0u}, {"machine_check", 3, 3, kW1C, 0x0u}};
constexpr Field kWindow_cru_IRQ_MASK_f[] = {{"grid_done", 0, 0, kRw, 0x1u}, {"grid_killed", 1, 1, kRw, 0x1u}, {"grid_launch_error", 2, 2, kRw, 0x1u}, {"machine_check", 3, 3, kRw, 0x1u}};
constexpr Field kWindow_cru_DCU_PF_SEL_f[] = {{"dcu_pf_sel", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_DCU_PF_DATA_f[] = {{"dcu_pf_data", 31, 0, kRw, 0x0u}};
constexpr Field kWindow_cru_MACHINE_CHECK_f[] = {{"latched", 0, 0, kW1C, 0x0u}};
constexpr Field kWindow_cru_FAULT_STATUS_f[] = {{"record_valid", 0, 0, kW1C, 0x0u}, {"grid_killed", 1, 1, kW1C, 0x0u}, {"first_kill_cause", 3, 2, kW1C, 0x0u}};
constexpr Field kWindow_cru_FAULT_SEL_f[] = {{"record_word", 2, 0, kRw, 0x0u}, {"context", 15, 8, kRw, 0x0u}};
constexpr Field kWindow_cru_FAULT_DATA_f[] = {{"fault_data", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_cru_DEMOTION_THRESHOLD_f[] = {{"demotion_threshold", 15, 0, kRw, 0x32u}};
constexpr Field kWindow_cru_PROGRESS_THRESHOLD_f[] = {{"progress_threshold", 7, 0, kRw, 0x8u}};
constexpr Field kWindow_cru_DONE_TAG_f[] = {{"host_tag", 7, 0, kRo, 0x0u}, {"more", 8, 8, kRo, 0x0u}};
constexpr Word kWindow_cru[] = {
  {"CFG_MODE", 0x10, kRw, 0x00000000u, kWindow_cru_CFG_MODE_f, 2, false},
  {"CG_BCAST", 0x14, kWo, 0x00000000u, kWindow_cru_CG_BCAST_f, 1, false},
  {"ERR_STATUS", 0x18, kW1C, 0x00000000u, kWindow_cru_ERR_STATUS_f, 12, false},
  {"RESET_PREP", 0x1C, kRw, 0x00000000u, kWindow_cru_RESET_PREP_f, 2, false},
  {"LAUNCH", 0x20, kWo, 0x00000000u, kWindow_cru_LAUNCH_f, 1, false},
  {"GRID_FREE", 0x24, kRo, 0x00000008u, kWindow_cru_GRID_FREE_f, 1, false},
  {"KILL_GRID", 0x28, kWo, 0x00000000u, kWindow_cru_KILL_GRID_f, 1, false},
  {"INVALIDATE", 0x2C, kRw, 0x00000000u, kWindow_cru_INVALIDATE_f, 1, false},
  {"DESC_0", 0x30, kRw, 0x00000000u, kWindow_cru_DESC_0_f, 1, false},
  {"DESC_1", 0x34, kRw, 0x00000000u, kWindow_cru_DESC_1_f, 1, false},
  {"DESC_2", 0x38, kRw, 0x00000000u, kWindow_cru_DESC_2_f, 1, false},
  {"DESC_3", 0x3C, kRw, 0x00000000u, kWindow_cru_DESC_3_f, 1, false},
  {"DESC_4", 0x40, kRw, 0x00000000u, kWindow_cru_DESC_4_f, 1, false},
  {"DESC_5", 0x44, kRw, 0x00000000u, kWindow_cru_DESC_5_f, 1, false},
  {"DESC_6", 0x48, kRw, 0x00000000u, kWindow_cru_DESC_6_f, 1, false},
  {"DESC_7", 0x4C, kRw, 0x00000000u, kWindow_cru_DESC_7_f, 1, false},
  {"DESC_8", 0x50, kRw, 0x00000000u, kWindow_cru_DESC_8_f, 1, false},
  {"DESC_9", 0x54, kRw, 0x00000000u, kWindow_cru_DESC_9_f, 1, false},
  {"DESC_10", 0x58, kRw, 0x00000000u, kWindow_cru_DESC_10_f, 1, false},
  {"DESC_11", 0x5C, kRw, 0x00000000u, kWindow_cru_DESC_11_f, 1, false},
  {"DESC_12", 0x60, kRw, 0x00000000u, kWindow_cru_DESC_12_f, 1, false},
  {"DESC_13", 0x64, kRw, 0x00000000u, kWindow_cru_DESC_13_f, 1, false},
  {"DESC_14", 0x68, kRw, 0x00000000u, kWindow_cru_DESC_14_f, 1, false},
  {"DESC_15", 0x6C, kRw, 0x00000000u, kWindow_cru_DESC_15_f, 1, false},
  {"DESC_16", 0x70, kRw, 0x00000000u, kWindow_cru_DESC_16_f, 1, false},
  {"DESC_17", 0x74, kRw, 0x00000000u, kWindow_cru_DESC_17_f, 1, false},
  {"PT_BASE_LO", 0x78, kRwIdle, 0x00000000u, kWindow_cru_PT_BASE_LO_f, 1, false},
  {"PT_BASE_HI", 0x7C, kRwIdle, 0x00000000u, kWindow_cru_PT_BASE_HI_f, 1, false},
  {"ASID", 0x80, kRwIdle, 0x00000000u, kWindow_cru_ASID_f, 1, false},
  {"COUNTER_LO", 0x88, kRo, 0x00000000u, kWindow_cru_COUNTER_LO_f, 1, false},
  {"COUNTER_HI", 0x8C, kRo, 0x00000000u, kWindow_cru_COUNTER_HI_f, 1, false},
  {"GLOBALTIMER_BASE_LO", 0x90, kRwIdle, 0x00000000u, kWindow_cru_GLOBALTIMER_BASE_LO_f, 1, false},
  {"GLOBALTIMER_BASE_HI", 0x94, kRwIdle, 0x00000000u, kWindow_cru_GLOBALTIMER_BASE_HI_f, 1, false},
  {"COUNTER_CLR", 0x98, kWo, 0x00000000u, kWindow_cru_COUNTER_CLR_f, 1, false},
  {"TICK_LOG2", 0x9C, kRwIdle, 0x00000000u, kWindow_cru_TICK_LOG2_f, 1, false},
  {"IRQ_PENDING", 0xA0, kW1C, 0x00000000u, kWindow_cru_IRQ_PENDING_f, 4, false},
  {"IRQ_MASK", 0xA4, kRw, 0x0000000Fu, kWindow_cru_IRQ_MASK_f, 4, false},
  {"DCU_PF_SEL", 0xA8, kRw, 0x00000000u, kWindow_cru_DCU_PF_SEL_f, 1, false},
  {"DCU_PF_DATA", 0xAC, kRw, 0x00000000u, kWindow_cru_DCU_PF_DATA_f, 1, false},
  {"MACHINE_CHECK", 0xB0, kW1C, 0x00000000u, kWindow_cru_MACHINE_CHECK_f, 1, false},
  {"FAULT_STATUS", 0xB4, kW1C, 0x00000000u, kWindow_cru_FAULT_STATUS_f, 3, false},
  {"FAULT_SEL", 0xB8, kRw, 0x00000000u, kWindow_cru_FAULT_SEL_f, 2, false},
  {"FAULT_DATA", 0xBC, kRo, 0x00000000u, kWindow_cru_FAULT_DATA_f, 1, false},
  {"DEMOTION_THRESHOLD", 0xC0, kRw, 0x00000032u, kWindow_cru_DEMOTION_THRESHOLD_f, 1, false},
  {"PROGRESS_THRESHOLD", 0xC4, kRw, 0x00000008u, kWindow_cru_PROGRESS_THRESHOLD_f, 1, false},
  {"DONE_TAG", 0xC8, kRo, 0x00000000u, kWindow_cru_DONE_TAG_f, 2, false},
};

constexpr Field kWindow_pca_CE_COUNT_f[] = {{"ce_count", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_pca_UE_COUNT_f[] = {{"ue_count", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_pca_ERR_LOG_f[] = {{"syndrome", 8, 0, kWc, 0x0u}, {"array", 27, 24, kWc, 0x0u}, {"rt_hit", 28, 28, kWc, 0x0u}, {"ue", 29, 29, kWc, 0x0u}, {"overflow", 30, 30, kWc, 0x0u}, {"valid", 31, 31, kWc, 0x0u}};
constexpr Field kWindow_pca_ERR_ROW_f[] = {{"row", 8, 0, kRo, 0x0u}};
constexpr Field kWindow_pca_ERR_CTRL_f[] = {{"ce_threshold", 15, 0, kRw, 0x0u}, {"inject", 16, 16, kWo, 0x0u}, {"inject_two", 17, 17, kRw, 0x0u}, {"inject_array", 23, 20, kRw, 0x0u}};
constexpr Field kWindow_pca_CNT_SAVES_f[] = {{"cnt_saves", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_pca_CNT_RESTORES_f[] = {{"cnt_restores", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_pca_CNT_CE_f[] = {{"cnt_ce", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_pca_CNT_UE_f[] = {{"cnt_ue", 31, 0, kWc, 0x0u}};
constexpr Word kWindow_pca[] = {
  {"CE_COUNT", 0x10, kWc, 0x00000000u, kWindow_pca_CE_COUNT_f, 1, false},
  {"UE_COUNT", 0x14, kWc, 0x00000000u, kWindow_pca_UE_COUNT_f, 1, false},
  {"ERR_LOG", 0x18, kWc, 0x00000000u, kWindow_pca_ERR_LOG_f, 6, false},
  {"ERR_ROW", 0x1C, kRo, 0x00000000u, kWindow_pca_ERR_ROW_f, 1, false},
  {"ERR_CTRL", 0x20, kRw, 0x00000000u, kWindow_pca_ERR_CTRL_f, 4, false},
  {"CNT_SAVES", 0x24, kWc, 0x00000000u, kWindow_pca_CNT_SAVES_f, 1, false},
  {"CNT_RESTORES", 0x28, kWc, 0x00000000u, kWindow_pca_CNT_RESTORES_f, 1, false},
  {"CNT_CE", 0x2C, kWc, 0x00000000u, kWindow_pca_CNT_CE_f, 1, false},
  {"CNT_UE", 0x30, kWc, 0x00000000u, kWindow_pca_CNT_UE_f, 1, false},
};

constexpr Field kWindow_rau_KILL_LIMIT_f[] = {{"kill_limit", 15, 0, kRwIdle, 0x203Au}};
constexpr Field kWindow_rau_KILL_STATUS_f[] = {{"acks_out", 7, 0, kW1C, 0x0u}, {"origin", 9, 8, kW1C, 0x0u}};
constexpr Field kWindow_rau_FAULT_ID_f[] = {{"grid_tag", 7, 0, kRo, 0x0u}, {"warp_in_cta", 12, 8, kRo, 0x0u}, {"warp_id", 17, 13, kRo, 0x0u}, {"valid", 18, 18, kW1C, 0x0u}};
constexpr Field kWindow_rau_FAULT_CTAID_f[] = {{"fault_ctaid", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_rau_DEBUG_SEL_f[] = {{"table", 1, 0, kRwIdle, 0x0u}, {"row", 6, 2, kRwIdle, 0x0u}};
constexpr Field kWindow_rau_DEBUG_DATA_0_f[] = {{"debug_data_0", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_rau_DEBUG_DATA_1_f[] = {{"debug_data_1", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_rau_DEBUG_DATA_2_f[] = {{"debug_data_2", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_rau_DEBUG_DATA_3_f[] = {{"debug_data_3", 31, 0, kRo, 0x0u}};
constexpr Field kWindow_rau_BRINGUP_f[] = {{"demote_off", 0, 0, kRwIdle, 0x0u}, {"restore_off", 1, 1, kRwIdle, 0x0u}};
constexpr Field kWindow_rau_CNT_LAUNCHES_f[] = {{"cnt_launches", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSIONS_f[] = {{"cnt_admissions", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSION_WAITS_CONTEXTS_f[] = {{"cnt_admission_waits_contexts", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSION_WAITS_CTA_SLOT_f[] = {{"cnt_admission_waits_cta_slot", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSION_WAITS_SPM_f[] = {{"cnt_admission_waits_spm", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSION_WAITS_BARRIERS_f[] = {{"cnt_admission_waits_barriers", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_ADMISSION_WAITS_DIRTY_f[] = {{"cnt_admission_waits_dirty", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DEMOTIONS_f[] = {{"cnt_demotions", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_OCCMO3_f[] = {{"cnt_declines_occmo3", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_P_f[] = {{"cnt_declines_p", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_COMMAND_CREDIT_f[] = {{"cnt_declines_command_credit", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_PLACE_f[] = {{"cnt_declines_place", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_MIGRATION_CAP_f[] = {{"cnt_declines_migration_cap", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_DECLINES_KILL_f[] = {{"cnt_declines_kill", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_RESTORES_f[] = {{"cnt_restores", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_FALLBACKS_f[] = {{"cnt_fallbacks", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_KILLS_HOST_f[] = {{"cnt_kills_host", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_KILLS_FAULT_f[] = {{"cnt_kills_fault", 31, 0, kWc, 0x0u}};
constexpr Field kWindow_rau_CNT_KILLS_MACHINE_CHECK_f[] = {{"cnt_kills_machine_check", 31, 0, kWc, 0x0u}};
constexpr Word kWindow_rau[] = {
  {"KILL_LIMIT", 0x10, kRwIdle, 0x0000203Au, kWindow_rau_KILL_LIMIT_f, 1, false},
  {"KILL_STATUS", 0x14, kW1C, 0x00000000u, kWindow_rau_KILL_STATUS_f, 2, false},
  {"FAULT_ID", 0x18, kRo, 0x00000000u, kWindow_rau_FAULT_ID_f, 4, false},
  {"FAULT_CTAID", 0x1C, kRo, 0x00000000u, kWindow_rau_FAULT_CTAID_f, 1, false},
  {"DEBUG_SEL", 0x20, kRwIdle, 0x00000000u, kWindow_rau_DEBUG_SEL_f, 2, false},
  {"DEBUG_DATA_0", 0x24, kRo, 0x00000000u, kWindow_rau_DEBUG_DATA_0_f, 1, false},
  {"DEBUG_DATA_1", 0x28, kRo, 0x00000000u, kWindow_rau_DEBUG_DATA_1_f, 1, false},
  {"DEBUG_DATA_2", 0x2C, kRo, 0x00000000u, kWindow_rau_DEBUG_DATA_2_f, 1, false},
  {"DEBUG_DATA_3", 0x30, kRo, 0x00000000u, kWindow_rau_DEBUG_DATA_3_f, 1, false},
  {"BRINGUP", 0x34, kRwIdle, 0x00000000u, kWindow_rau_BRINGUP_f, 2, false},
  {"CNT_LAUNCHES", 0x40, kWc, 0x00000000u, kWindow_rau_CNT_LAUNCHES_f, 1, false},
  {"CNT_ADMISSIONS", 0x44, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSIONS_f, 1, false},
  {"CNT_ADMISSION_WAITS_CONTEXTS", 0x48, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSION_WAITS_CONTEXTS_f, 1, false},
  {"CNT_ADMISSION_WAITS_CTA_SLOT", 0x4C, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSION_WAITS_CTA_SLOT_f, 1, false},
  {"CNT_ADMISSION_WAITS_SPM", 0x50, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSION_WAITS_SPM_f, 1, false},
  {"CNT_ADMISSION_WAITS_BARRIERS", 0x54, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSION_WAITS_BARRIERS_f, 1, false},
  {"CNT_ADMISSION_WAITS_DIRTY", 0x58, kWc, 0x00000000u, kWindow_rau_CNT_ADMISSION_WAITS_DIRTY_f, 1, false},
  {"CNT_DEMOTIONS", 0x5C, kWc, 0x00000000u, kWindow_rau_CNT_DEMOTIONS_f, 1, false},
  {"CNT_DECLINES_OCCMO3", 0x60, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_OCCMO3_f, 1, false},
  {"CNT_DECLINES_P", 0x64, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_P_f, 1, false},
  {"CNT_DECLINES_COMMAND_CREDIT", 0x68, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_COMMAND_CREDIT_f, 1, false},
  {"CNT_DECLINES_PLACE", 0x6C, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_PLACE_f, 1, false},
  {"CNT_DECLINES_MIGRATION_CAP", 0x70, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_MIGRATION_CAP_f, 1, false},
  {"CNT_DECLINES_KILL", 0x74, kWc, 0x00000000u, kWindow_rau_CNT_DECLINES_KILL_f, 1, false},
  {"CNT_RESTORES", 0x78, kWc, 0x00000000u, kWindow_rau_CNT_RESTORES_f, 1, false},
  {"CNT_FALLBACKS", 0x7C, kWc, 0x00000000u, kWindow_rau_CNT_FALLBACKS_f, 1, false},
  {"CNT_KILLS_HOST", 0x80, kWc, 0x00000000u, kWindow_rau_CNT_KILLS_HOST_f, 1, false},
  {"CNT_KILLS_FAULT", 0x84, kWc, 0x00000000u, kWindow_rau_CNT_KILLS_FAULT_f, 1, false},
  {"CNT_KILLS_MACHINE_CHECK", 0x88, kWc, 0x00000000u, kWindow_rau_CNT_KILLS_MACHINE_CHECK_f, 1, false},
};

}  // namespace ccv_csr
