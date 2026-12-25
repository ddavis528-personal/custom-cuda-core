// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-skel.py from schema/interfaces.json,
// params/blocks.json and params/ccv_params.json. Edit a source and
// regenerate; tools/verify.sh fails if this file is stale.

#ifndef CCV_SKEL_WIRING_H
#define CCV_SKEL_WIRING_H

#include <cstdint>

namespace ccv {
namespace skel {

/// Block TYPES, in partition order. EXTERNAL is the testbench end
/// of an outbound external channel, not a block.
enum class Blk : uint8_t {
  FET,
  DEC,
  OOE,
  RCU,
  LANE,
  MIU,
  SPM,
  DCU,
  MLC,
  RAU,
  SYU,
  PCA,
  CRU,
  EXB,
  EXTERNAL,
};
constexpr unsigned kNumBlockTypes = 14;

inline const char *blkName(Blk b) {
  switch (b) {
  case Blk::FET: return "fet";
  case Blk::DEC: return "dec";
  case Blk::OOE: return "ooe";
  case Blk::RCU: return "rcu";
  case Blk::LANE: return "lane";
  case Blk::MIU: return "miu";
  case Blk::SPM: return "spm";
  case Blk::DCU: return "dcu";
  case Blk::MLC: return "mlc";
  case Blk::RAU: return "rau";
  case Blk::SYU: return "syu";
  case Blk::PCA: return "pca";
  case Blk::CRU: return "cru";
  case Blk::EXB: return "exb";
  case Blk::EXTERNAL: return "EXTERNAL";
  }
  return "?";
}

/// One bit field of a payload. lsb/width are positions in the
/// SystemVerilog PACKED struct: the first declared field is the
/// most significant.
/// `lead`: driven with valid, one cycle ahead of the rest of the
/// payload, in the same register (schema lead_fields).
/// `slots`: bit s set when the field is defined on slot s (schema
/// slot_fields); on any other slot it is zero.
/// `copy_of`: a fanout copy (schema fanout_copies; MA 659, AR-591,
/// TI-948): the fields[] index of the field it repeats, kCopyOfValid
/// for a copy of the slot's valid (1 on every message), or -1.
enum : int16_t { kCopyNone = -1, kCopyOfValid = -2 };
struct FieldDesc { const char *name; uint32_t lsb; uint32_t width; bool lead;
                   uint32_t slots = ~0u; int16_t copy_of = kCopyNone; };

/// Ordering is a KEY: none; one order per binding group; or one
/// order per value of a payload field (e.g. warp_id).
enum class Order : uint8_t { kNone, kSlotGroup, kField };

struct ChanDesc {
  uint16_t id; const char *name; Blk src, dst;
  uint16_t rate;       ///< slots: independent credited channels
  uint32_t bits;       ///< payload width
  uint16_t nfields; const FieldDesc *fields;
  uint16_t ninst;      ///< copies, one per instance of a multi-instance end
  bool atomic;         ///< acceptance: a group moves together
  uint8_t bind_group;  ///< 0 = free; else slots per binding group
  Order order;         ///< ordering key kind
  int16_t order_field; ///< fields[] index when order == kField
  bool lockstep;       ///< all instances advance together
  uint8_t id_classes;  ///< bit (1 << IdClass) per class it may carry
  int16_t bind_key;    ///< fields[] index of the binding key, or -1:
                       ///< it must equal slot / bind_group
  bool fixed_lat;      ///< receiver never stalls, credits on landing (A-47)
  bool held;           ///< backpressured: its receiver may hold behind a stall (TI-22)
  uint16_t credits;    ///< a slot's credits abutted: CCV_CREDIT_DEPTH, or the
                       ///< schema's credits_param (MA-5, AR rev 345)
  uint32_t watchdog;   ///< a held or credits_param channel's response bound:
                       ///< the schema's timeout_param, else CCV_P_TIMEOUT_BP
  /// A declared credit exemption (schema credit_exempt; AR 436, TI-619): a
  /// message whose payload bits [exempt_lsb +: exempt_width] equal
  /// exempt_value may be sent without a credit and spends none.
  bool has_exempt = false;
  uint32_t exempt_lsb = 0, exempt_width = 0;
  uint64_t exempt_value = 0;
  /// Declared payload rules (schema payload_rules; MA rev 268, TI-629):
  /// on every message, bit rule_if[k] set requires bit rule_then[k] set.
  /// The checker bank's payload_rule holds them; the exerciser keeps them.
  uint8_t nrules = 0;
  uint32_t rule_if[4] = {}, rule_then[4] = {};
};

inline constexpr FieldDesc kF_ccv_fet_dec_instr[] = {
  {"warp_id", 157, 5, true},
  {"tier1_id", 155, 2, false},
  {"pc", 91, 64, false},
  {"group_mask", 59, 32, false},
  {"fetch_epoch", 56, 3, false},
  {"instr", 8, 48, false},
  {"length", 6, 2, false},
  {"checkpoint_id", 4, 2, false},
  {"pred_taken", 3, 1, false},
  {"fetch_fault", 2, 1, false},
  {"final_exit", 1, 1, false},
  {"all_waiting", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_fet_decq_credit[] = {
  {"tier1_id", 5, 2, false},
  {"credit_count", 1, 4, false},
  {"released", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_dec_ooe_uop[] = {
  {"warp_id", 232, 5, true},
  {"pc", 168, 64, false},
  {"group_mask", 136, 32, false},
  {"fetch_epoch", 133, 3, true},
  {"uop_class", 130, 3, false},
  {"sched_attr", 108, 22, false},
  {"mem_op", 104, 4, false},
  {"space", 103, 1, false},
  {"ordering", 98, 5, false},
  {"opcode", 89, 9, false},
  {"src_arch", 81, 8, false},
  {"src2_arch", 77, 4, false},
  {"dst_arch", 73, 4, false},
  {"pred_guard", 71, 2, false},
  {"pred_neg", 70, 1, false},
  {"pred_dst", 68, 2, false},
  {"pred_we", 67, 1, false},
  {"src_valid", 64, 3, false},
  {"pred_use", 62, 2, false},
  {"imm_kind", 59, 3, false},
  {"imm", 27, 32, false},
  {"ilen", 25, 2, false},
  {"checkpoint_id", 23, 2, false},
  {"pred_taken", 22, 1, false},
  {"scale_en", 21, 1, false},
  {"cause", 17, 4, false},
  {"fmt_rsv", 13, 4, false},
  {"fmt_opnd", 11, 2, false},
  {"final_exit", 10, 1, false},
  {"all_waiting", 9, 1, false},
  {"slot_form", 8, 1, false},
  {"arg_slot", 4, 4, false},
  {"local_form", 3, 1, false},
  {"xfer_size", 1, 2, false},
  {"xfer_signed", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_rcu_issue[] = {
  {"rob_tag", 283, 8, false},
  {"done_row", 281, 2, false},
  {"warp_id", 276, 5, false},
  {"issue_mask", 244, 32, false},
  {"phys_src", 228, 16, false, 0xffu},
  {"phys_src2", 220, 8, false, 0xffu},
  {"phys_dst", 212, 8, false},
  {"phys_old_dst", 204, 8, false},
  {"pred_neg", 203, 1, false},
  {"phys_pred_dst", 197, 6, false},
  {"phys_pred_old_dst", 191, 6, false},
  {"pred_we", 190, 1, false},
  {"merge_en", 189, 1, false},
  {"cont", 188, 1, false},
  {"footprint", 184, 4, false},
  {"bypass_group", 181, 3, false},
  {"src_pos", 175, 6, false},
  {"src_width", 169, 6, false},
  {"dst_pos", 167, 2, false},
  {"old_dst_pos", 165, 2, false},
  {"dst_width", 163, 2, false},
  {"opcode", 154, 9, false},
  {"imm", 122, 32, false, 0xffu},
  {"chwidth", 120, 2, false},
  {"lead_sec_mask", 116, 4, true},
  {"lead_src_used", 113, 3, true},
  {"lead_imm_used", 112, 1, true},
  {"lead_merge_used", 111, 1, true},
  {"lead_guard_used", 110, 1, true},
  {"lead_guard_pred", 104, 6, true},
  {"lead_opcode", 95, 9, true},
  {"lead_phys_dst", 87, 8, true},
  {"lead_dst_pos", 85, 2, true},
  {"lead_dst_width", 83, 2, true},
  {"lead_done_row", 81, 2, true},
  {"lead_pred_we", 80, 1, true},
  {"lead_phys_pred_dst", 74, 6, true},
  {"lead_cont", 73, 1, true},
  {"lead_pred_neg", 72, 1, true},
  {"lead_rpsrc", 40, 32, true, 0x100u},
  {"lead_phys_src", 24, 16, true, 0x10fu},
  {"lead_phys_src2", 16, 8, true, 0x10fu},
  {"lead_phys_old_dst", 8, 8, true, 0xfu},
  {"lead_old_dst_pos", 6, 2, true, 0xfu},
  {"lead_src_pos", 0, 6, true, 0xfu},
};
inline constexpr FieldDesc kF_ccv_rcu_lane_ops[] = {
  {"sec_opcode", 308, 36, false},
  {"operand", 212, 96, false},
  {"merge_data", 180, 32, false},
  {"section_en", 176, 4, true},
  {"sec_owner", 168, 8, false},
  {"sec_pred_bit", 164, 4, true},
  {"sec_pred_data", 160, 4, false},
  {"sec_opnd_pos", 128, 32, false},
  {"sec_opnd_width", 96, 32, false},
  {"sec_dst_pos", 88, 8, false},
  {"sec_dst_width", 80, 8, false},
  {"operand_byp", 0, 80, false},
};
inline constexpr FieldDesc kF_ccv_lane_rcu_res[] = {
  {"result", 41, 32, false},
  {"sec_valid", 37, 4, false},
  {"sec_pred_out", 33, 4, false},
  {"sfu_valid", 32, 1, false},
  {"sfu_result", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_rcu_ooe_done[] = {
  {"rob_tag", 100, 8, false},
  {"done_row", 98, 2, false},
  {"branch_taken", 97, 1, false, 0x20u},
  {"branch_mask", 65, 32, false, 0x20u},
  {"aux", 33, 32, false, 0x20u},
  {"lead_br_taken", 32, 1, true, 0x20u},
  {"lead_br_mask", 0, 32, true, 0x20u},
};
inline constexpr FieldDesc kF_ccv_rcu_miu_addr[] = {
  {"rob_tag", 3104, 8, false},
  {"active_mask", 3072, 32, false},
  {"base_per_lane", 2048, 1024, false},
  {"index_per_lane", 1024, 1024, false},
  {"store_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_miu_rcu_data[] = {
  {"rob_tag", 1107, 8, false},
  {"active_mask", 1075, 32, true},
  {"pred_result", 1043, 32, false},
  {"phys_dst", 1035, 8, true},
  {"dst_pos", 1033, 2, true},
  {"dst_width", 1031, 2, true},
  {"phys_pred", 1025, 6, true},
  {"pred_we", 1024, 1, true},
  {"load_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_ooe_miu_memop[] = {
  {"rob_tag", 119, 8, false},
  {"done_row", 117, 2, false},
  {"rs_idx", 111, 6, false},
  {"phys_dst", 103, 8, false},
  {"dst_pos", 101, 2, false},
  {"phys_pred", 95, 6, false},
  {"issue_mask", 63, 32, false},
  {"warp_id", 58, 5, false},
  {"cta_slot", 55, 3, false},
  {"mem_op", 51, 4, false},
  {"chwidth", 49, 2, false},
  {"pipes", 45, 4, false},
  {"disp", 16, 29, false},
  {"scale_en", 15, 1, false},
  {"space", 14, 1, false},
  {"ordering", 9, 5, false},
  {"slot_form", 8, 1, false},
  {"arg_slot", 4, 4, false},
  {"local_form", 3, 1, false},
  {"xfer_size", 1, 2, false},
  {"xfer_signed", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_miu_ooe_cmpl[] = {
  {"rob_tag", 113, 8, false},
  {"done_row", 111, 2, false},
  {"rs_idx", 105, 6, false},
  {"status", 103, 2, false},
  {"cause", 99, 4, false},
  {"lane_mask", 67, 32, false},
  {"address", 3, 64, false},
  {"mlc_miss", 2, 1, false},
  {"more", 1, 1, false},
  {"lead_fault", 0, 1, true},
};
inline constexpr FieldDesc kF_ccv_ooe_miu_retire[] = {
  {"rob_tag", 1, 8, false},
  {"commit_or_discard", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_fet_redirect[] = {
  {"warp_id", 109, 5, false},
  {"tier1_id", 107, 2, false},
  {"checkpoint_id", 105, 2, false},
  {"taken_mask", 73, 32, false},
  {"target_pc", 9, 64, false},
  {"fetch_epoch", 6, 3, false},
  {"epoch_only", 5, 1, false},
  {"rewind", 4, 1, false},
  {"rewind_held", 3, 1, false},
  {"held_long", 2, 1, false},
  {"own_pc", 1, 1, false},
  {"stay", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_fet_ckpt_free[] = {
  {"free_mask", 0, 16, false},
};
inline constexpr FieldDesc kF_ccv_fet_ooe_ptgt[] = {
  {"tier1_id", 39, 2, false},
  {"warp_id", 34, 5, false},
  {"checkpoint_id", 32, 2, false},
  {"target", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_miu_spm_req[] = {
  {"req_id", 1474, 5, false},
  {"bank_addr", 1154, 320, false},
  {"write_data", 130, 1024, false},
  {"byte_mask", 2, 128, false},
  {"spm_op", 0, 2, false},
};
inline constexpr FieldDesc kF_ccv_spm_miu_rsp[] = {
  {"req_id", 1030, 5, false},
  {"read_data", 6, 1024, false},
  {"conflict_serialization", 0, 6, false},
};
inline constexpr FieldDesc kF_ccv_miu_dcu_req[] = {
  {"req_id", 1326, 8, false},
  {"req_id_k1", 1318, 8, false, 0xffffffffu, 0},
  {"req_id_k2", 1310, 8, false, 0xffffffffu, 0},
  {"phys_addr", 1262, 48, false},
  {"size", 1259, 3, false},
  {"coh_op", 1255, 4, false},
  {"exclusive_req", 1254, 1, false},
  {"write_data", 230, 1024, false},
  {"byte_mask", 102, 128, false},
  {"lead_set_index", 93, 9, true},
  {"lead_set_index_k1", 84, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k2", 75, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k3", 66, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k4", 57, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k5", 48, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k6", 39, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k7", 30, 9, true, 0xffffffffu, 9},
  {"lead_set_index_k8", 21, 9, true, 0xffffffffu, 9},
  {"drop", 20, 1, false},
  {"drop_k1", 19, 1, false, 0xffffffffu, 18},
  {"drop_k2", 18, 1, false, 0xffffffffu, 18},
  {"pa_fold", 15, 3, false},
  {"pa_fold_k1", 12, 3, false, 0xffffffffu, 21},
  {"pa_fold_k2", 9, 3, false, 0xffffffffu, 21},
  {"arm", 8, 1, false},
  {"valid_k1", 7, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k2", 6, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k3", 5, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k4", 4, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k5", 3, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k6", 2, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k7", 1, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k8", 0, 1, true, 0xffffffffu, kCopyOfValid},
};
inline constexpr FieldDesc kF_ccv_dcu_miu_rsp[] = {
  {"req_id", 1107, 8, false},
  {"read_data", 83, 1024, false},
  {"hit", 82, 1, false},
  {"ownership_granted", 81, 1, false},
  {"mlc_miss", 80, 1, false},
  {"check_bits", 8, 72, false},
  {"lead_req_id", 0, 8, true},
};
inline constexpr FieldDesc kF_ccv_dcu_mlc_req[] = {
  {"req_id", 1078, 7, false},
  {"phys_addr", 1030, 48, false},
  {"coh_op", 1026, 4, false},
  {"core_id", 1024, 2, false},
  {"writeback_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_mlc_dcu_rsp[] = {
  {"req_id", 1042, 7, false},
  {"req_id_k1", 1035, 7, false, 0xffffffffu, 0},
  {"req_id_k2", 1028, 7, false, 0xffffffffu, 0},
  {"line_data", 4, 1024, false},
  {"ownership", 3, 1, false},
  {"miss", 2, 1, false},
  {"valid_k1", 1, 1, true, 0xffffffffu, kCopyOfValid},
  {"valid_k2", 0, 1, true, 0xffffffffu, kCopyOfValid},
};
inline constexpr FieldDesc kF_ccv_mlc_dcu_probe[] = {
  {"req_id", 49, 2, false},
  {"phys_addr", 1, 48, false},
  {"invalidate_or_downgrade", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_dcu_mlc_probe_ack[] = {
  {"req_id", 1025, 2, false},
  {"ack", 1024, 1, false},
  {"dirty_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_fet_mlc_ifill[] = {
  {"req_id", 48, 2, false},
  {"phys_addr", 0, 48, false},
};
inline constexpr FieldDesc kF_ccv_mlc_fet_ifill_rsp[] = {
  {"req_id", 1024, 2, false},
  {"line_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_miu_fet_itlb[] = {
  {"itlb_refill", 0, 64, false},
};
inline constexpr FieldDesc kF_ccv_fet_miu_itlb_req[] = {
  {"virtual_page", 8, 48, false},
  {"asid", 0, 8, false},
};
inline constexpr FieldDesc kF_ccv_mlc_exb_req[] = {
  {"req_id", 1084, 8, false},
  {"phys_addr", 1036, 48, false},
  {"size", 1033, 3, false},
  {"coh_op", 1029, 4, false},
  {"ownership_class", 1026, 3, false},
  {"core_id", 1024, 2, false},
  {"writeback_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_exb_mlc_rsp[] = {
  {"req_id", 1076, 8, false},
  {"probe_type", 1074, 2, false},
  {"phys_addr", 1026, 48, false},
  {"line_data", 2, 1024, false},
  {"ownership_grant", 1, 1, false},
  {"miss", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_exb_ext_out[] = {
  {"tl_out", 0, 1229, false},
};
inline constexpr FieldDesc kF_ccv_rau_fet_launch[] = {
  {"warp_id", 173, 5, false},
  {"tier1_id", 171, 2, false},
  {"start_pc", 107, 64, false},
  {"code_bounds", 43, 64, false},
  {"asid", 35, 8, false},
  {"cta_slot", 32, 3, false},
  {"live_mask", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_rau_ooe_alloc[] = {
  {"warp_id", 49, 5, false},
  {"tier1_id", 47, 2, false},
  {"alloc_op", 45, 2, false},
  {"ctaid", 13, 32, false},
  {"warp_in_cta", 8, 5, false},
  {"barrier_count", 3, 5, false},
  {"cta_slot", 0, 3, false},
};
inline constexpr FieldDesc kF_ccv_ooe_rau_status[] = {
  {"warp_id", 15, 5, false},
  {"fault_taken", 14, 1, false},
  {"stalled", 13, 1, false},
  {"mlc_miss_seen", 12, 1, false},
  {"retired_since_restore", 4, 8, false},
  {"exited", 3, 1, false},
  {"memops_out", 1, 2, false},
  {"waiting", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_rau_ooe_demote[] = {
  {"warp_id", 1, 5, false},
  {"squash_to_retirement", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_rau_drained[] = {
  {"warp_id", 67, 5, false},
  {"resume_pc", 3, 64, false},
  {"arch_state_ready", 2, 1, false},
  {"refused", 1, 1, false},
  {"pc_kept", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_rau_rcu_mig[] = {
  {"warp_id", 1, 5, false},
  {"direction", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ooe_rcu_map[] = {
  {"warp_id", 217, 5, false},
  {"direction", 216, 1, false},
  {"gpr_map", 88, 128, false},
  {"gpr_pos", 56, 32, false},
  {"gpr_width", 24, 32, false},
  {"pred_map", 0, 24, false},
};
inline constexpr FieldDesc kF_ccv_rcu_pca_mig[] = {
  {"warp_id", 1029, 5, false},
  {"mig_row", 1024, 5, false},
  {"row_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_pca_rcu_mig[] = {
  {"warp_id", 1029, 5, false},
  {"mig_row", 1024, 5, false},
  {"row_data", 0, 1024, false},
};
inline constexpr FieldDesc kF_ccv_fet_pca_mig[] = {
  {"warp_id", 215, 5, false},
  {"mig_beat_idx", 212, 3, false},
  {"mig_beat", 0, 212, false},
};
inline constexpr FieldDesc kF_ccv_pca_fet_mig[] = {
  {"warp_id", 215, 5, false},
  {"mig_beat_idx", 212, 3, false},
  {"mig_beat", 0, 212, false},
};
inline constexpr FieldDesc kF_ccv_rau_fet_mig[] = {
  {"warp_id", 75, 5, false},
  {"tier1_id", 73, 2, false},
  {"direction", 72, 1, false},
  {"asid", 64, 8, false},
  {"code_bounds", 0, 64, false},
};
inline constexpr FieldDesc kF_ccv_pca_rau_mig_done[] = {
  {"warp_id", 2, 5, false},
  {"direction", 1, 1, false},
  {"ue", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_rau_pca_mig[] = {
  {"warp_id", 6, 5, false},
  {"direction", 5, 1, false},
  {"pca_place", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_miu_rau_ready[] = {
  {"warp_id", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_rau_miu_cta[] = {
  {"cta_slot", 274, 3, false},
  {"spm_base", 257, 17, false},
  {"spm_limit", 240, 17, false},
  {"launch_block_addr", 176, 64, false},
  {"const_base", 112, 64, false},
  {"const_limit", 48, 64, false},
  {"local_base", 0, 48, false},
};
inline constexpr FieldDesc kF_ccv_ooe_syu_bar[] = {
  {"warp_id", 107, 5, false},
  {"cta_slot", 104, 3, false},
  {"barrier_id", 100, 4, false},
  {"bar_kind", 97, 3, false},
  {"issue_mask", 65, 32, false},
  {"guard_mask", 33, 32, false},
  {"phase_mask", 1, 32, false},
  {"held", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_syu_ooe_rel[] = {
  {"warp_id", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_syu_fet_rel[] = {
  {"warp_id", 32, 5, false},
  {"lane_mask", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_syu_rau_ready[] = {
  {"warp_id", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_syu_cru_wait[] = {
  {"warp_id", 32, 5, false},
  {"wait_count", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_rau_syu_alloc[] = {
  {"cta_slot", 55, 3, false},
  {"barrier_base", 49, 6, false},
  {"barrier_count", 44, 5, false},
  {"syu_alloc_op", 42, 2, false},
  {"warp_mask", 10, 32, false},
  {"warp_id", 5, 5, false},
  {"last_lanes", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_ooe_cru_fault[] = {
  {"cause", 168, 4, false},
  {"pc", 104, 64, false},
  {"lane_mask", 72, 32, false},
  {"address", 8, 64, false},
  {"cta_slot", 5, 3, false},
  {"warp_id", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_dcu_cru_err[] = {
  {"ue", 1, 1, false},
  {"ce_alert", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_cru_dcu_cfg[] = {
  {"cfg_op", 38, 1, false},
  {"cfg_addr", 32, 6, false},
  {"cfg_wdata", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_dcu_cru_cfg_rsp[] = {
  {"cfg_rdata", 0, 32, false},
};
inline constexpr FieldDesc kF_ccv_pca_cru_err[] = {
  {"ue", 6, 1, false},
  {"ce_alert", 5, 1, false},
  {"warp_id", 0, 5, false},
};
inline constexpr FieldDesc kF_ccv_cru_rau_cfg[] = {
  {"demotion_threshold", 26, 16, false},
  {"progress_threshold", 18, 8, false},
  {"launch_enable", 17, 1, false},
  {"kill_req", 16, 1, false},
  {"kill_grid", 8, 8, false},
  {"asid", 0, 8, false},
};
inline constexpr FieldDesc kF_ccv_cru_rau_grid[] = {
  {"grid_beat_idx", 65, 4, false},
  {"grid_beat_last", 64, 1, false},
  {"grid_beat_data", 0, 64, false},
};
inline constexpr FieldDesc kF_ccv_rau_cru_grid_evt[] = {
  {"grid_evt", 11, 2, false},
  {"grid_tag", 3, 8, false},
  {"grid_cause", 0, 3, false},
};
inline constexpr FieldDesc kF_ccv_rau_spm_zero[] = {
  {"spm_base", 17, 17, false},
  {"spm_limit", 0, 17, false},
};
inline constexpr FieldDesc kF_ccv_spm_rau_zero_done[] = {
  {"spm_base", 0, 17, false},
};
inline constexpr FieldDesc kF_ccv_miu_rau_drain[] = {
  {"drained_slots", 0, 8, false},
};
inline constexpr FieldDesc kF_ccv_cru_fet_inval[] = {
  {"inval_req", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_fet_cru_inval_done[] = {
  {"inval_done", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_cru_miu_inval[] = {
  {"inval_req", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_miu_cru_inval_done[] = {
  {"inval_done", 0, 1, false},
};
inline constexpr FieldDesc kF_ccv_ext_exb_in[] = {
  {"tl_in", 0, 1180, false},
};
inline constexpr FieldDesc kF_ccv_dcu_miu_fill_ntc[] = {
  {"req_id", 0, 8, false},
};
inline constexpr FieldDesc kF_ccv_dcu_miu_cred[] = {
  {"ent_ret", 8, 8, false},
  {"std_ret", 0, 8, false},
};
inline constexpr FieldDesc kF_ccv_miu_ooe_cmpl_hint[] = {
  {"rs_idx", 10, 6, false},
  {"rob_tag", 2, 8, false},
  {"no_hit", 1, 1, false},
  {"safe", 0, 1, false},
};

inline constexpr ChanDesc kChans[] = {
  {0, "ccv_fet_dec_instr", Blk::FET, Blk::DEC, 8, 162, 12, kF_ccv_fet_dec_instr, 1, false, 2, Order::kSlotGroup, -1, false, 10, 1, false, false, 4, 8192},
  {1, "ccv_ooe_fet_decq_credit", Blk::OOE, Blk::FET, 4, 7, 3, kF_ccv_ooe_fet_decq_credit, 1, false, 1, Order::kSlotGroup, -1, false, 1, 0, false, false, 4, 8192},
  {2, "ccv_dec_ooe_uop", Blk::DEC, Blk::OOE, 6, 237, 35, kF_ccv_dec_ooe_uop, 1, false, 0, Order::kField, 0, false, 10, -1, false, true, 4, 40960},
  {3, "ccv_ooe_rcu_issue", Blk::OOE, Blk::RCU, 9, 291, 45, kF_ccv_ooe_rcu_issue, 1, false, 1, Order::kNone, -1, false, 10, -1, true, false, 4, 8192},
  {4, "ccv_rcu_lane_ops", Blk::RCU, Blk::LANE, 1, 344, 12, kF_ccv_rcu_lane_ops, 32, false, 0, Order::kNone, -1, true, 10, -1, true, false, 4, 8192},
  {5, "ccv_lane_rcu_res", Blk::LANE, Blk::RCU, 1, 73, 5, kF_ccv_lane_rcu_res, 32, false, 0, Order::kNone, -1, true, 10, -1, true, false, 4, 8192},
  {6, "ccv_rcu_ooe_done", Blk::RCU, Blk::OOE, 7, 108, 7, kF_ccv_rcu_ooe_done, 1, false, 0, Order::kNone, -1, false, 10, -1, true, false, 4, 8192},
  {7, "ccv_rcu_miu_addr", Blk::RCU, Blk::MIU, 4, 3112, 5, kF_ccv_rcu_miu_addr, 1, false, 1, Order::kNone, -1, false, 10, -1, true, false, 4, 8192},
  {8, "ccv_miu_rcu_data", Blk::MIU, Blk::RCU, 4, 1115, 9, kF_ccv_miu_rcu_data, 1, false, 0, Order::kNone, -1, false, 10, -1, true, false, 4, 8192},
  {9, "ccv_ooe_miu_memop", Blk::OOE, Blk::MIU, 4, 127, 21, kF_ccv_ooe_miu_memop, 1, false, 0, Order::kNone, -1, false, 11, -1, false, false, 10, 40960, true, 51, 4, 3u},
  {10, "ccv_miu_ooe_cmpl", Blk::MIU, Blk::OOE, 4, 121, 10, kF_ccv_miu_ooe_cmpl, 1, false, 0, Order::kNone, -1, false, 10, -1, true, false, 4, 8192},
  {11, "ccv_ooe_miu_retire", Blk::OOE, Blk::MIU, 4, 9, 2, kF_ccv_ooe_miu_retire, 1, false, 0, Order::kNone, -1, false, 2, -1, false, false, 4, 8192},
  {12, "ccv_ooe_fet_redirect", Blk::OOE, Blk::FET, 1, 114, 12, kF_ccv_ooe_fet_redirect, 1, false, 0, Order::kNone, -1, false, 2, -1, true, false, 4, 8192},
  {13, "ccv_ooe_fet_ckpt_free", Blk::OOE, Blk::FET, 1, 16, 1, kF_ccv_ooe_fet_ckpt_free, 1, false, 0, Order::kNone, -1, false, 1, -1, true, false, 4, 8192},
  {14, "ccv_fet_ooe_ptgt", Blk::FET, Blk::OOE, 4, 41, 4, kF_ccv_fet_ooe_ptgt, 1, false, 1, Order::kSlotGroup, -1, false, 10, 0, true, false, 4, 8192},
  {15, "ccv_miu_spm_req", Blk::MIU, Blk::SPM, 4, 1479, 5, kF_ccv_miu_spm_req, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {16, "ccv_spm_miu_rsp", Blk::SPM, Blk::MIU, 4, 1035, 3, kF_ccv_spm_miu_rsp, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {17, "ccv_miu_dcu_req", Blk::MIU, Blk::DCU, 4, 1334, 33, kF_ccv_miu_dcu_req, 1, false, 0, Order::kNone, -1, false, 4, -1, false, true, 4, 8192},
  {18, "ccv_dcu_miu_rsp", Blk::DCU, Blk::MIU, 4, 1115, 7, kF_ccv_dcu_miu_rsp, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {19, "ccv_dcu_mlc_req", Blk::DCU, Blk::MLC, 1, 1085, 5, kF_ccv_dcu_mlc_req, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {20, "ccv_mlc_dcu_rsp", Blk::MLC, Blk::DCU, 1, 1049, 8, kF_ccv_mlc_dcu_rsp, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {21, "ccv_mlc_dcu_probe", Blk::MLC, Blk::DCU, 1, 51, 3, kF_ccv_mlc_dcu_probe, 1, false, 0, Order::kNone, -1, false, 1, -1, false, true, 4, 2048},
  {22, "ccv_dcu_mlc_probe_ack", Blk::DCU, Blk::MLC, 1, 1027, 3, kF_ccv_dcu_mlc_probe_ack, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {23, "ccv_fet_mlc_ifill", Blk::FET, Blk::MLC, 1, 50, 2, kF_ccv_fet_mlc_ifill, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {24, "ccv_mlc_fet_ifill_rsp", Blk::MLC, Blk::FET, 1, 1026, 2, kF_ccv_mlc_fet_ifill_rsp, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {25, "ccv_miu_fet_itlb", Blk::MIU, Blk::FET, 1, 64, 1, kF_ccv_miu_fet_itlb, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {26, "ccv_fet_miu_itlb_req", Blk::FET, Blk::MIU, 1, 56, 2, kF_ccv_fet_miu_itlb_req, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {27, "ccv_mlc_exb_req", Blk::MLC, Blk::EXB, 1, 1092, 7, kF_ccv_mlc_exb_req, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {28, "ccv_exb_mlc_rsp", Blk::EXB, Blk::MLC, 1, 1084, 6, kF_ccv_exb_mlc_rsp, 1, false, 0, Order::kNone, -1, false, 5, -1, false, false, 4, 8192},
  {29, "ccv_exb_ext_out", Blk::EXB, Blk::EXTERNAL, 1, 1229, 1, kF_ccv_exb_ext_out, 1, false, 0, Order::kNone, -1, false, 4, -1, false, false, 4, 8192},
  {30, "ccv_rau_fet_launch", Blk::RAU, Blk::FET, 1, 178, 7, kF_ccv_rau_fet_launch, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {31, "ccv_rau_ooe_alloc", Blk::RAU, Blk::OOE, 1, 54, 7, kF_ccv_rau_ooe_alloc, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {32, "ccv_ooe_rau_status", Blk::OOE, Blk::RAU, 1, 20, 8, kF_ccv_ooe_rau_status, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {33, "ccv_rau_ooe_demote", Blk::RAU, Blk::OOE, 1, 6, 2, kF_ccv_rau_ooe_demote, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {34, "ccv_ooe_rau_drained", Blk::OOE, Blk::RAU, 1, 72, 5, kF_ccv_ooe_rau_drained, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {35, "ccv_rau_rcu_mig", Blk::RAU, Blk::RCU, 1, 6, 2, kF_ccv_rau_rcu_mig, 1, false, 0, Order::kNone, -1, false, 1, -1, false, true, 4, 8192},
  {36, "ccv_ooe_rcu_map", Blk::OOE, Blk::RCU, 1, 222, 6, kF_ccv_ooe_rcu_map, 1, false, 0, Order::kNone, -1, false, 1, -1, false, true, 4, 8192},
  {37, "ccv_rcu_pca_mig", Blk::RCU, Blk::PCA, 1, 1034, 3, kF_ccv_rcu_pca_mig, 1, false, 0, Order::kNone, -1, false, 1, -1, false, true, 4, 8192},
  {38, "ccv_pca_rcu_mig", Blk::PCA, Blk::RCU, 1, 1034, 3, kF_ccv_pca_rcu_mig, 1, false, 0, Order::kNone, -1, false, 1, -1, false, true, 4, 8192},
  {39, "ccv_fet_pca_mig", Blk::FET, Blk::PCA, 1, 220, 3, kF_ccv_fet_pca_mig, 1, false, 0, Order::kNone, -1, false, 2, -1, false, false, 4, 8192},
  {40, "ccv_pca_fet_mig", Blk::PCA, Blk::FET, 1, 220, 3, kF_ccv_pca_fet_mig, 1, false, 0, Order::kNone, -1, false, 2, -1, false, false, 5, 8192},
  {41, "ccv_rau_fet_mig", Blk::RAU, Blk::FET, 1, 80, 5, kF_ccv_rau_fet_mig, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {42, "ccv_pca_rau_mig_done", Blk::PCA, Blk::RAU, 1, 7, 3, kF_ccv_pca_rau_mig_done, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {43, "ccv_rau_pca_mig", Blk::RAU, Blk::PCA, 1, 11, 3, kF_ccv_rau_pca_mig, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {44, "ccv_miu_rau_ready", Blk::MIU, Blk::RAU, 1, 5, 1, kF_ccv_miu_rau_ready, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {45, "ccv_rau_miu_cta", Blk::RAU, Blk::MIU, 1, 277, 7, kF_ccv_rau_miu_cta, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {46, "ccv_ooe_syu_bar", Blk::OOE, Blk::SYU, 1, 112, 8, kF_ccv_ooe_syu_bar, 1, false, 0, Order::kNone, -1, false, 2, -1, false, true, 4, 8192},
  {47, "ccv_syu_ooe_rel", Blk::SYU, Blk::OOE, 1, 5, 1, kF_ccv_syu_ooe_rel, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {48, "ccv_syu_fet_rel", Blk::SYU, Blk::FET, 1, 37, 2, kF_ccv_syu_fet_rel, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {49, "ccv_syu_rau_ready", Blk::SYU, Blk::RAU, 1, 5, 1, kF_ccv_syu_rau_ready, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {50, "ccv_syu_cru_wait", Blk::SYU, Blk::CRU, 1, 37, 2, kF_ccv_syu_cru_wait, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {51, "ccv_rau_syu_alloc", Blk::RAU, Blk::SYU, 1, 58, 7, kF_ccv_rau_syu_alloc, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {52, "ccv_ooe_cru_fault", Blk::OOE, Blk::CRU, 1, 172, 6, kF_ccv_ooe_cru_fault, 1, false, 0, Order::kNone, -1, false, 2, -1, false, false, 4, 8192},
  {53, "ccv_dcu_cru_err", Blk::DCU, Blk::CRU, 1, 2, 2, kF_ccv_dcu_cru_err, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {54, "ccv_cru_dcu_cfg", Blk::CRU, Blk::DCU, 1, 39, 3, kF_ccv_cru_dcu_cfg, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {55, "ccv_dcu_cru_cfg_rsp", Blk::DCU, Blk::CRU, 1, 32, 1, kF_ccv_dcu_cru_cfg_rsp, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {56, "ccv_pca_cru_err", Blk::PCA, Blk::CRU, 1, 7, 3, kF_ccv_pca_cru_err, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 5, 8192},
  {57, "ccv_cru_rau_cfg", Blk::CRU, Blk::RAU, 1, 42, 6, kF_ccv_cru_rau_cfg, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {58, "ccv_cru_rau_grid", Blk::CRU, Blk::RAU, 1, 69, 3, kF_ccv_cru_rau_grid, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {59, "ccv_rau_cru_grid_evt", Blk::RAU, Blk::CRU, 1, 13, 3, kF_ccv_rau_cru_grid_evt, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {60, "ccv_rau_spm_zero", Blk::RAU, Blk::SPM, 1, 34, 2, kF_ccv_rau_spm_zero, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {61, "ccv_spm_rau_zero_done", Blk::SPM, Blk::RAU, 1, 17, 1, kF_ccv_spm_rau_zero_done, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {62, "ccv_miu_rau_drain", Blk::MIU, Blk::RAU, 1, 8, 1, kF_ccv_miu_rau_drain, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {63, "ccv_cru_fet_inval", Blk::CRU, Blk::FET, 1, 1, 1, kF_ccv_cru_fet_inval, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {64, "ccv_fet_cru_inval_done", Blk::FET, Blk::CRU, 1, 1, 1, kF_ccv_fet_cru_inval_done, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {65, "ccv_cru_miu_inval", Blk::CRU, Blk::MIU, 1, 1, 1, kF_ccv_cru_miu_inval, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {66, "ccv_miu_cru_inval_done", Blk::MIU, Blk::CRU, 1, 1, 1, kF_ccv_miu_cru_inval_done, 1, false, 0, Order::kNone, -1, false, 1, -1, false, false, 4, 8192},
  {67, "ccv_ext_exb_in", Blk::EXTERNAL, Blk::EXB, 1, 1180, 1, kF_ccv_ext_exb_in, 1, false, 0, Order::kNone, -1, false, 5, -1, false, false, 4, 8192},
  {68, "ccv_dcu_miu_fill_ntc", Blk::DCU, Blk::MIU, 4, 8, 1, kF_ccv_dcu_miu_fill_ntc, 1, false, 0, Order::kNone, -1, false, 4, -1, true, false, 4, 8192},
  {69, "ccv_dcu_miu_cred", Blk::DCU, Blk::MIU, 1, 16, 2, kF_ccv_dcu_miu_cred, 1, false, 0, Order::kNone, -1, false, 1, -1, true, false, 4, 8192},
  {70, "ccv_miu_ooe_cmpl_hint", Blk::MIU, Blk::OOE, 4, 16, 4, kF_ccv_miu_ooe_cmpl_hint, 1, false, 0, Order::kNone, -1, false, 10, -1, true, false, 4, 8192, false, 0, 0, 0u, 1, {0, 0, 0, 0}, {1, 0, 0, 0}},
};
constexpr unsigned kNumChans = 71;
/// Per channel: its sending end is the COMB form (params/links.json
/// credit_form; RI-104), a credit spendable the cycle it arrives.
inline constexpr bool kChanCombSend[] = {false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, true, true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false};
/// Per channel: its receiver promises never to stall (schema no_stall;
/// WA-40). The kernel check fails a run on any stall it sees there.
inline constexpr bool kChanNoStall[] = {false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, true, true, false, true, false, true, false, false, false, false, false, true, false, true, false, true, false, false, false, false, false, true, false, false, false, false, false, false, false, true, true, false, true, false, false, false, false, false, false, false, false};
/// Per channel: a level (schema level; WI-128, TI-962 (b)). Its
/// Sender ignores credits and counts any it sees; its Receiver keeps
/// the newest value it has taken and returns no credit.
inline constexpr bool kChanLevel[] = {false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, true, false, false, false, false, false, false, false, false};

/// Block INSTANCES: 45 of them. A multi-instance type's copies
/// are contiguous.
struct BlkInst { Blk type; uint16_t index; };
inline constexpr BlkInst kBlkInsts[] = {
  {Blk::FET, 0},
  {Blk::DEC, 0},
  {Blk::OOE, 0},
  {Blk::RCU, 0},
  {Blk::LANE, 0},
  {Blk::LANE, 1},
  {Blk::LANE, 2},
  {Blk::LANE, 3},
  {Blk::LANE, 4},
  {Blk::LANE, 5},
  {Blk::LANE, 6},
  {Blk::LANE, 7},
  {Blk::LANE, 8},
  {Blk::LANE, 9},
  {Blk::LANE, 10},
  {Blk::LANE, 11},
  {Blk::LANE, 12},
  {Blk::LANE, 13},
  {Blk::LANE, 14},
  {Blk::LANE, 15},
  {Blk::LANE, 16},
  {Blk::LANE, 17},
  {Blk::LANE, 18},
  {Blk::LANE, 19},
  {Blk::LANE, 20},
  {Blk::LANE, 21},
  {Blk::LANE, 22},
  {Blk::LANE, 23},
  {Blk::LANE, 24},
  {Blk::LANE, 25},
  {Blk::LANE, 26},
  {Blk::LANE, 27},
  {Blk::LANE, 28},
  {Blk::LANE, 29},
  {Blk::LANE, 30},
  {Blk::LANE, 31},
  {Blk::MIU, 0},
  {Blk::SPM, 0},
  {Blk::DCU, 0},
  {Blk::MLC, 0},
  {Blk::RAU, 0},
  {Blk::SYU, 0},
  {Blk::PCA, 0},
  {Blk::CRU, 0},
  {Blk::EXB, 0},
};
constexpr unsigned kNumBlkInsts = 45;

/// Channel INSTANCES. src/dst index kBlkInsts; -1 is EXTERNAL.
/// slot_base and payload_base locate this instance in the
/// checker bank's flat valid/credit/stall and payload vectors.
/// stages: sequential repeater stages each way (params/links.json);
/// src_stages: how many of them are in the source's wrapper, which is
/// where the checker bank watches the link.
/// bnd_src, bnd_rx: whether the source's and the receiver's end hold
/// the boundary flop (params/links.json no_flop), built as one stage
/// more at that end (rtl/phys/ccv_common_rpt.sv BOUNDARY). CCV_RT_ABUT
/// counts the sender's; a flopped receiving end in front of a block
/// that registers its own inputs and credit (every DPI host) is a stage
/// each way, so the round trip and credit depth grow by 2 x (stages +
/// bnd_rx), and a crossing is CCV_LAT_HOP + stages + bnd_rx (AR's revs
/// 300 and 301).
/// cor: credit on receipt (params/links.json; AR's rev 322, RA-41): the
/// receiving end's boundary stage loads its credit from its own valid
/// flop, and the receiving block, which takes every message the cycle it
/// is presented, returns none.
struct ChanInst {
  uint16_t chan; uint16_t inst; int16_t src; int16_t dst;
  uint32_t slot_base; uint64_t payload_base;
  uint16_t stages; uint16_t src_stages;
  uint8_t bnd_src; uint8_t bnd_rx; uint8_t cor;
  /// Flops each way between the sender and the receiver.
  constexpr unsigned pipe() const { return stages + bnd_src + bnd_rx; }
  /// Stages each way the round trip and credit depth count. A credit-on-
  /// receipt end's boundary flop returns the credit itself, flop to flop,
  /// with no block register behind it: its loop is CCV_CREDIT_DEPTH + 2N,
  /// as an RTL block's flopped end is (AR's rev 322).
  constexpr unsigned rtStages() const { return stages + (cor ? 0 : bnd_rx); }
};
inline constexpr ChanInst kChanInsts[] = {
  {0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0},
  {1, 0, 2, 0, 8, 1296, 0, 0, 0, 0, 0},
  {2, 0, 1, 2, 12, 1324, 0, 0, 0, 0, 0},
  {3, 0, 2, 3, 18, 2746, 0, 0, 0, 0, 0},
  {4, 0, 3, 4, 27, 5365, 0, 0, 0, 0, 0},
  {4, 1, 3, 5, 28, 5709, 0, 0, 0, 0, 0},
  {4, 2, 3, 6, 29, 6053, 0, 0, 0, 0, 0},
  {4, 3, 3, 7, 30, 6397, 0, 0, 0, 0, 0},
  {4, 4, 3, 8, 31, 6741, 0, 0, 0, 0, 0},
  {4, 5, 3, 9, 32, 7085, 0, 0, 0, 0, 0},
  {4, 6, 3, 10, 33, 7429, 0, 0, 0, 0, 0},
  {4, 7, 3, 11, 34, 7773, 0, 0, 0, 0, 0},
  {4, 8, 3, 12, 35, 8117, 0, 0, 0, 0, 0},
  {4, 9, 3, 13, 36, 8461, 0, 0, 0, 0, 0},
  {4, 10, 3, 14, 37, 8805, 0, 0, 0, 0, 0},
  {4, 11, 3, 15, 38, 9149, 0, 0, 0, 0, 0},
  {4, 12, 3, 16, 39, 9493, 0, 0, 0, 0, 0},
  {4, 13, 3, 17, 40, 9837, 0, 0, 0, 0, 0},
  {4, 14, 3, 18, 41, 10181, 0, 0, 0, 0, 0},
  {4, 15, 3, 19, 42, 10525, 0, 0, 0, 0, 0},
  {4, 16, 3, 20, 43, 10869, 0, 0, 0, 0, 0},
  {4, 17, 3, 21, 44, 11213, 0, 0, 0, 0, 0},
  {4, 18, 3, 22, 45, 11557, 0, 0, 0, 0, 0},
  {4, 19, 3, 23, 46, 11901, 0, 0, 0, 0, 0},
  {4, 20, 3, 24, 47, 12245, 0, 0, 0, 0, 0},
  {4, 21, 3, 25, 48, 12589, 0, 0, 0, 0, 0},
  {4, 22, 3, 26, 49, 12933, 0, 0, 0, 0, 0},
  {4, 23, 3, 27, 50, 13277, 0, 0, 0, 0, 0},
  {4, 24, 3, 28, 51, 13621, 0, 0, 0, 0, 0},
  {4, 25, 3, 29, 52, 13965, 0, 0, 0, 0, 0},
  {4, 26, 3, 30, 53, 14309, 0, 0, 0, 0, 0},
  {4, 27, 3, 31, 54, 14653, 0, 0, 0, 0, 0},
  {4, 28, 3, 32, 55, 14997, 0, 0, 0, 0, 0},
  {4, 29, 3, 33, 56, 15341, 0, 0, 0, 0, 0},
  {4, 30, 3, 34, 57, 15685, 0, 0, 0, 0, 0},
  {4, 31, 3, 35, 58, 16029, 0, 0, 0, 0, 0},
  {5, 0, 4, 3, 59, 16373, 0, 0, 0, 0, 0},
  {5, 1, 5, 3, 60, 16446, 0, 0, 0, 0, 0},
  {5, 2, 6, 3, 61, 16519, 0, 0, 0, 0, 0},
  {5, 3, 7, 3, 62, 16592, 0, 0, 0, 0, 0},
  {5, 4, 8, 3, 63, 16665, 0, 0, 0, 0, 0},
  {5, 5, 9, 3, 64, 16738, 0, 0, 0, 0, 0},
  {5, 6, 10, 3, 65, 16811, 0, 0, 0, 0, 0},
  {5, 7, 11, 3, 66, 16884, 0, 0, 0, 0, 0},
  {5, 8, 12, 3, 67, 16957, 0, 0, 0, 0, 0},
  {5, 9, 13, 3, 68, 17030, 0, 0, 0, 0, 0},
  {5, 10, 14, 3, 69, 17103, 0, 0, 0, 0, 0},
  {5, 11, 15, 3, 70, 17176, 0, 0, 0, 0, 0},
  {5, 12, 16, 3, 71, 17249, 0, 0, 0, 0, 0},
  {5, 13, 17, 3, 72, 17322, 0, 0, 0, 0, 0},
  {5, 14, 18, 3, 73, 17395, 0, 0, 0, 0, 0},
  {5, 15, 19, 3, 74, 17468, 0, 0, 0, 0, 0},
  {5, 16, 20, 3, 75, 17541, 0, 0, 0, 0, 0},
  {5, 17, 21, 3, 76, 17614, 0, 0, 0, 0, 0},
  {5, 18, 22, 3, 77, 17687, 0, 0, 0, 0, 0},
  {5, 19, 23, 3, 78, 17760, 0, 0, 0, 0, 0},
  {5, 20, 24, 3, 79, 17833, 0, 0, 0, 0, 0},
  {5, 21, 25, 3, 80, 17906, 0, 0, 0, 0, 0},
  {5, 22, 26, 3, 81, 17979, 0, 0, 0, 0, 0},
  {5, 23, 27, 3, 82, 18052, 0, 0, 0, 0, 0},
  {5, 24, 28, 3, 83, 18125, 0, 0, 0, 0, 0},
  {5, 25, 29, 3, 84, 18198, 0, 0, 0, 0, 0},
  {5, 26, 30, 3, 85, 18271, 0, 0, 0, 0, 0},
  {5, 27, 31, 3, 86, 18344, 0, 0, 0, 0, 0},
  {5, 28, 32, 3, 87, 18417, 0, 0, 0, 0, 0},
  {5, 29, 33, 3, 88, 18490, 0, 0, 0, 0, 0},
  {5, 30, 34, 3, 89, 18563, 0, 0, 0, 0, 0},
  {5, 31, 35, 3, 90, 18636, 0, 0, 0, 0, 0},
  {6, 0, 3, 2, 91, 18709, 0, 0, 0, 0, 0},
  {7, 0, 3, 36, 98, 19465, 0, 0, 0, 0, 0},
  {8, 0, 36, 3, 102, 31913, 0, 0, 0, 1, 1},
  {9, 0, 2, 36, 106, 36373, 0, 0, 0, 0, 0},
  {10, 0, 36, 2, 110, 36881, 0, 0, 0, 0, 0},
  {11, 0, 2, 36, 114, 37365, 0, 0, 0, 0, 0},
  {12, 0, 2, 0, 118, 37401, 0, 0, 0, 0, 0},
  {13, 0, 2, 0, 119, 37515, 0, 0, 0, 0, 0},
  {14, 0, 0, 2, 120, 37531, 0, 0, 0, 0, 0},
  {15, 0, 36, 37, 124, 37695, 0, 0, 0, 0, 0},
  {16, 0, 37, 36, 128, 43611, 0, 0, 0, 0, 0},
  {17, 0, 36, 38, 132, 47751, 0, 0, 0, 0, 0},
  {18, 0, 38, 36, 136, 53087, 0, 0, 0, 0, 0},
  {19, 0, 38, 39, 140, 57547, 0, 0, 0, 0, 0},
  {20, 0, 39, 38, 141, 58632, 0, 0, 0, 0, 0},
  {21, 0, 39, 38, 142, 59681, 0, 0, 0, 0, 0},
  {22, 0, 38, 39, 143, 59732, 0, 0, 0, 0, 0},
  {23, 0, 0, 39, 144, 60759, 0, 0, 0, 0, 0},
  {24, 0, 39, 0, 145, 60809, 0, 0, 0, 0, 0},
  {25, 0, 36, 0, 146, 61835, 0, 0, 0, 0, 0},
  {26, 0, 0, 36, 147, 61899, 0, 0, 0, 0, 0},
  {27, 0, 39, 44, 148, 61955, 0, 0, 0, 0, 0},
  {28, 0, 44, 39, 149, 63047, 0, 0, 0, 0, 0},
  {29, 0, 44, -1, 150, 64131, 0, 0, 0, 0, 0},
  {30, 0, 40, 0, 151, 65360, 0, 0, 0, 0, 0},
  {31, 0, 40, 2, 152, 65538, 0, 0, 0, 0, 0},
  {32, 0, 2, 40, 153, 65592, 0, 0, 0, 0, 0},
  {33, 0, 40, 2, 154, 65612, 0, 0, 0, 0, 0},
  {34, 0, 2, 40, 155, 65618, 0, 0, 0, 0, 0},
  {35, 0, 40, 3, 156, 65690, 0, 0, 0, 0, 0},
  {36, 0, 2, 3, 157, 65696, 0, 0, 0, 0, 0},
  {37, 0, 3, 42, 158, 65918, 0, 0, 0, 0, 0},
  {38, 0, 42, 3, 159, 66952, 0, 0, 0, 0, 0},
  {39, 0, 0, 42, 160, 67986, 0, 0, 0, 0, 0},
  {40, 0, 42, 0, 161, 68206, 0, 0, 0, 0, 0},
  {41, 0, 40, 0, 162, 68426, 0, 0, 0, 0, 0},
  {42, 0, 42, 40, 163, 68506, 0, 0, 0, 0, 0},
  {43, 0, 40, 42, 164, 68513, 0, 0, 0, 0, 0},
  {44, 0, 36, 40, 165, 68524, 0, 0, 0, 0, 0},
  {45, 0, 40, 36, 166, 68529, 0, 0, 0, 0, 0},
  {46, 0, 2, 41, 167, 68806, 0, 0, 0, 1, 0},
  {47, 0, 41, 2, 168, 68918, 0, 0, 0, 0, 0},
  {48, 0, 41, 0, 169, 68923, 0, 0, 0, 0, 0},
  {49, 0, 41, 40, 170, 68960, 0, 0, 0, 0, 0},
  {50, 0, 41, 43, 171, 68965, 0, 0, 0, 0, 0},
  {51, 0, 40, 41, 172, 69002, 0, 0, 0, 1, 0},
  {52, 0, 2, 43, 173, 69060, 0, 0, 0, 0, 0},
  {53, 0, 38, 43, 174, 69232, 0, 0, 0, 0, 0},
  {54, 0, 43, 38, 175, 69234, 0, 0, 0, 0, 0},
  {55, 0, 38, 43, 176, 69273, 0, 0, 0, 0, 0},
  {56, 0, 42, 43, 177, 69305, 0, 0, 0, 0, 0},
  {57, 0, 43, 40, 178, 69312, 0, 0, 0, 0, 0},
  {58, 0, 43, 40, 179, 69354, 0, 0, 0, 0, 0},
  {59, 0, 40, 43, 180, 69423, 0, 0, 0, 0, 0},
  {60, 0, 40, 37, 181, 69436, 0, 0, 0, 0, 0},
  {61, 0, 37, 40, 182, 69470, 0, 0, 0, 0, 0},
  {62, 0, 36, 40, 183, 69487, 0, 0, 0, 0, 0},
  {63, 0, 43, 0, 184, 69495, 0, 0, 0, 0, 0},
  {64, 0, 0, 43, 185, 69496, 0, 0, 0, 0, 0},
  {65, 0, 43, 36, 186, 69497, 0, 0, 0, 0, 0},
  {66, 0, 36, 43, 187, 69498, 0, 0, 0, 0, 0},
  {67, 0, -1, 44, 188, 69499, 0, 0, 0, 0, 0},
  {68, 0, 38, 36, 189, 70679, 0, 0, 0, 0, 0},
  {69, 0, 38, 36, 193, 70711, 0, 0, 0, 0, 0},
  {70, 0, 36, 2, 194, 70727, 0, 0, 0, 0, 0},
};
constexpr unsigned kNumChanInsts = 133;
constexpr unsigned kNumSlots = 198;
constexpr uint64_t kPayloadBits = 70791;

/// Fabrics between blocks, outside the credit scheme (schema
/// common_ports): a broadcast is driven by `end` and read by every
/// block in `blks`; a gather is driven by each block in `blks`, its
/// own copy, and read whole by `end` (its port `port`). Registered:
/// a block reads the value as the cycle starts and drives the next.
/// slot_base locates it in the hosts' fabric state: one slot for a
/// broadcast, one per source for a gather, in `blks` order. `ded`
/// names a broadcast source's ports to its dedicated destinations
/// (schema fabric dedicated; WA-42), each the broadcast's own slot.
enum class FabKind : uint8_t { BROADCAST, GATHER };
struct FabDesc {
  const char *name, *port; uint32_t width; FabKind kind; Blk end;
  const Blk *blks; uint8_t nblks; uint16_t slot_base;
  const char *const *ded; uint8_t nded;
};
inline constexpr Blk kFabBlks_kill_valid[] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU, Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};
inline constexpr Blk kFabBlks_kill_warp_mask[] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU, Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};
inline constexpr Blk kFabBlks_kill_epoch[] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU, Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};
inline constexpr Blk kFabBlks_kill_ack[] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU, Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};
inline constexpr Blk kFabBlks_kill_ack_epoch[] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU, Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};
inline constexpr Blk kFabBlks_slot_guar[] = {Blk::MIU};
inline constexpr Blk kFabBlks_dcu_mwake_valid[] = {Blk::SYU, Blk::RAU};
inline constexpr Blk kFabBlks_dcu_mwake_id[] = {Blk::SYU, Blk::RAU};
inline constexpr Blk kFabBlks_cru_twake_valid[] = {Blk::SYU, Blk::RAU};
inline constexpr Blk kFabBlks_cru_twake_id[] = {Blk::SYU, Blk::RAU};
inline constexpr Blk kFabBlks_rau_dcu_clr[] = {Blk::DCU};
inline constexpr const char *kFabDed_kill_warp_mask[] = {"kill_warp_mask_syu"};
inline constexpr FabDesc kFabs[] = {
  {"kill_valid", "kill_valid", 1, FabKind::BROADCAST, Blk::RAU, kFabBlks_kill_valid, 8, 0, nullptr, 0},
  {"kill_warp_mask", "kill_warp_mask", 32, FabKind::BROADCAST, Blk::RAU, kFabBlks_kill_warp_mask, 8, 1, kFabDed_kill_warp_mask, 1},
  {"kill_epoch", "kill_epoch", 2, FabKind::BROADCAST, Blk::RAU, kFabBlks_kill_epoch, 8, 2, nullptr, 0},
  {"kill_ack", "kill_acks", 1, FabKind::GATHER, Blk::RAU, kFabBlks_kill_ack, 8, 3, nullptr, 0},
  {"kill_ack_epoch", "kill_ack_epochs", 2, FabKind::GATHER, Blk::RAU, kFabBlks_kill_ack_epoch, 8, 11, nullptr, 0},
  {"slot_guar", "slot_guar", 1, FabKind::BROADCAST, Blk::DCU, kFabBlks_slot_guar, 1, 19, nullptr, 0},
  {"dcu_mwake_valid", "dcu_mwake_valid", 1, FabKind::BROADCAST, Blk::DCU, kFabBlks_dcu_mwake_valid, 2, 20, nullptr, 0},
  {"dcu_mwake_id", "dcu_mwake_id", 5, FabKind::BROADCAST, Blk::DCU, kFabBlks_dcu_mwake_id, 2, 21, nullptr, 0},
  {"cru_twake_valid", "cru_twake_valid", 1, FabKind::BROADCAST, Blk::CRU, kFabBlks_cru_twake_valid, 2, 22, nullptr, 0},
  {"cru_twake_id", "cru_twake_id", 5, FabKind::BROADCAST, Blk::CRU, kFabBlks_cru_twake_id, 2, 23, nullptr, 0},
  {"rau_dcu_clr", "rau_dcu_clr", 32, FabKind::BROADCAST, Blk::RAU, kFabBlks_rau_dcu_clr, 1, 24, nullptr, 0},
  {"host_irq", "host_irq", 1, FabKind::BROADCAST, Blk::CRU, nullptr, 0, 25, nullptr, 0},
};
constexpr unsigned kNumFabs = 12;
constexpr unsigned kNumFabSlots = 26;

/// Level holds (schema level_hold; AR 497, MI-141, TI-718): per hold,
/// the fabric slot whose bit 0 drives the checker bank's hold_lvl[i].
inline constexpr uint16_t kHoldFab[] = {19};
constexpr unsigned kNumHolds = 1;

} // namespace skel
} // namespace ccv
#endif // CCV_SKEL_WIRING_H
