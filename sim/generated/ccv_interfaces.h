// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-interfaces.py from schema/interfaces.json.
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.

#ifndef CCV_INTERFACES_H
#define CCV_INTERFACES_H

#include <cstdint>

namespace ccv {

/// Channel topology. The skeleton wires blocks from this, so a
/// connection that exists in the model and not in the RTL is a
/// generation error rather than a wiring mistake.
enum Channel : uint16_t {
  /// fet -> dec, 8/cycle
  CH_FET_DEC_INSTR = 0,
  /// ooe -> fet, 4/cycle
  CH_OOE_FET_DECQ_CREDIT = 1,
  /// dec -> ooe, 6/cycle
  CH_DEC_OOE_UOP = 2,
  /// ooe -> rcu, 9/cycle
  CH_OOE_RCU_ISSUE = 3,
  /// rcu -> lane, 1/cycle
  CH_RCU_LANE_OPS = 4,
  /// lane -> rcu, 1/cycle
  CH_LANE_RCU_RES = 5,
  /// rcu -> ooe, 7/cycle
  CH_RCU_OOE_DONE = 6,
  /// rcu -> miu, 4/cycle
  CH_RCU_MIU_ADDR = 7,
  /// miu -> rcu, 4/cycle
  CH_MIU_RCU_DATA = 8,
  /// ooe -> miu, 4/cycle
  CH_OOE_MIU_MEMOP = 9,
  /// miu -> ooe, 4/cycle
  CH_MIU_OOE_CMPL = 10,
  /// ooe -> miu, 4/cycle
  CH_OOE_MIU_RETIRE = 11,
  /// ooe -> fet, 1/cycle
  CH_OOE_FET_REDIRECT = 12,
  /// ooe -> fet, 1/cycle
  CH_OOE_FET_CKPT_FREE = 13,
  /// fet -> ooe, 4/cycle
  CH_FET_OOE_PTGT = 14,
  /// miu -> spm, 4/cycle
  CH_MIU_SPM_REQ = 15,
  /// spm -> miu, 4/cycle
  CH_SPM_MIU_RSP = 16,
  /// miu -> dcu, 4/cycle
  CH_MIU_DCU_REQ = 17,
  /// dcu -> miu, 4/cycle
  CH_DCU_MIU_RSP = 18,
  /// dcu -> mlc, 1/cycle
  CH_DCU_MLC_REQ = 19,
  /// mlc -> dcu, 1/cycle
  CH_MLC_DCU_RSP = 20,
  /// mlc -> dcu, 1/cycle
  CH_MLC_DCU_PROBE = 21,
  /// dcu -> mlc, 1/cycle
  CH_DCU_MLC_PROBE_ACK = 22,
  /// fet -> mlc, 1/cycle
  CH_FET_MLC_IFILL = 23,
  /// mlc -> fet, 1/cycle
  CH_MLC_FET_IFILL_RSP = 24,
  /// miu -> fet, 1/cycle
  CH_MIU_FET_ITLB = 25,
  /// fet -> miu, 1/cycle
  CH_FET_MIU_ITLB_REQ = 26,
  /// mlc -> exb, 1/cycle
  CH_MLC_EXB_REQ = 27,
  /// exb -> mlc, 1/cycle
  CH_EXB_MLC_RSP = 28,
  /// exb -> EXTERNAL, 1/cycle
  CH_EXB_EXT_OUT = 29,
  /// rau -> fet, 1/cycle
  CH_RAU_FET_LAUNCH = 30,
  /// rau -> ooe, 1/cycle
  CH_RAU_OOE_ALLOC = 31,
  /// ooe -> rau, 1/cycle
  CH_OOE_RAU_STATUS = 32,
  /// rau -> ooe, 1/cycle
  CH_RAU_OOE_DEMOTE = 33,
  /// ooe -> rau, 1/cycle
  CH_OOE_RAU_DRAINED = 34,
  /// rau -> rcu, 1/cycle
  CH_RAU_RCU_MIG = 35,
  /// ooe -> rcu, 1/cycle
  CH_OOE_RCU_MAP = 36,
  /// rcu -> pca, 1/cycle
  CH_RCU_PCA_MIG = 37,
  /// pca -> rcu, 1/cycle
  CH_PCA_RCU_MIG = 38,
  /// fet -> pca, 1/cycle
  CH_FET_PCA_MIG = 39,
  /// pca -> fet, 1/cycle
  CH_PCA_FET_MIG = 40,
  /// rau -> fet, 1/cycle
  CH_RAU_FET_MIG = 41,
  /// pca -> rau, 1/cycle
  CH_PCA_RAU_MIG_DONE = 42,
  /// rau -> pca, 1/cycle
  CH_RAU_PCA_MIG = 43,
  /// miu -> rau, 1/cycle
  CH_MIU_RAU_READY = 44,
  /// rau -> miu, 1/cycle
  CH_RAU_MIU_CTA = 45,
  /// ooe -> syu, 1/cycle
  CH_OOE_SYU_BAR = 46,
  /// syu -> ooe, 1/cycle
  CH_SYU_OOE_REL = 47,
  /// syu -> fet, 1/cycle
  CH_SYU_FET_REL = 48,
  /// syu -> rau, 1/cycle
  CH_SYU_RAU_READY = 49,
  /// syu -> cru, 1/cycle
  CH_SYU_CRU_WAIT = 50,
  /// rau -> syu, 1/cycle
  CH_RAU_SYU_ALLOC = 51,
  /// ooe -> cru, 1/cycle
  CH_OOE_CRU_FAULT = 52,
  /// dcu -> cru, 1/cycle
  CH_DCU_CRU_ERR = 53,
  /// cru -> dcu, 1/cycle
  CH_CRU_DCU_CFG = 54,
  /// dcu -> cru, 1/cycle
  CH_DCU_CRU_CFG_RSP = 55,
  /// pca -> cru, 1/cycle
  CH_PCA_CRU_ERR = 56,
  /// cru -> rau, 1/cycle
  CH_CRU_RAU_CFG = 57,
  /// cru -> rau, 1/cycle
  CH_CRU_RAU_GRID = 58,
  /// rau -> cru, 1/cycle
  CH_RAU_CRU_GRID_EVT = 59,
  /// rau -> spm, 1/cycle
  CH_RAU_SPM_ZERO = 60,
  /// spm -> rau, 1/cycle
  CH_SPM_RAU_ZERO_DONE = 61,
  /// miu -> rau, 1/cycle
  CH_MIU_RAU_DRAIN = 62,
  /// cru -> fet, 1/cycle
  CH_CRU_FET_INVAL = 63,
  /// fet -> cru, 1/cycle
  CH_FET_CRU_INVAL_DONE = 64,
  /// cru -> miu, 1/cycle
  CH_CRU_MIU_INVAL = 65,
  /// miu -> cru, 1/cycle
  CH_MIU_CRU_INVAL_DONE = 66,
  /// EXTERNAL -> exb, 1/cycle
  CH_EXT_EXB_IN = 67,
  /// dcu -> miu, 4/cycle
  CH_DCU_MIU_FILL_NTC = 68,
  /// dcu -> miu, 1/cycle
  CH_DCU_MIU_CRED = 69,
  /// miu -> ooe, 4/cycle
  CH_MIU_OOE_CMPL_HINT = 70,
  kChannelCount = 71,
};

struct ChannelInfo {
  const char *name;
  const char *src;
  const char *dst;
  unsigned    rate;
};

inline const ChannelInfo &channelInfo(Channel c) {
  static const ChannelInfo kInfo[] = {
      {"ccv_fet_dec_instr", "fet", "dec", 8},
      {"ccv_ooe_fet_decq_credit", "ooe", "fet", 4},
      {"ccv_dec_ooe_uop", "dec", "ooe", 6},
      {"ccv_ooe_rcu_issue", "ooe", "rcu", 9},
      {"ccv_rcu_lane_ops", "rcu", "lane", 1},
      {"ccv_lane_rcu_res", "lane", "rcu", 1},
      {"ccv_rcu_ooe_done", "rcu", "ooe", 7},
      {"ccv_rcu_miu_addr", "rcu", "miu", 4},
      {"ccv_miu_rcu_data", "miu", "rcu", 4},
      {"ccv_ooe_miu_memop", "ooe", "miu", 4},
      {"ccv_miu_ooe_cmpl", "miu", "ooe", 4},
      {"ccv_ooe_miu_retire", "ooe", "miu", 4},
      {"ccv_ooe_fet_redirect", "ooe", "fet", 1},
      {"ccv_ooe_fet_ckpt_free", "ooe", "fet", 1},
      {"ccv_fet_ooe_ptgt", "fet", "ooe", 4},
      {"ccv_miu_spm_req", "miu", "spm", 4},
      {"ccv_spm_miu_rsp", "spm", "miu", 4},
      {"ccv_miu_dcu_req", "miu", "dcu", 4},
      {"ccv_dcu_miu_rsp", "dcu", "miu", 4},
      {"ccv_dcu_mlc_req", "dcu", "mlc", 1},
      {"ccv_mlc_dcu_rsp", "mlc", "dcu", 1},
      {"ccv_mlc_dcu_probe", "mlc", "dcu", 1},
      {"ccv_dcu_mlc_probe_ack", "dcu", "mlc", 1},
      {"ccv_fet_mlc_ifill", "fet", "mlc", 1},
      {"ccv_mlc_fet_ifill_rsp", "mlc", "fet", 1},
      {"ccv_miu_fet_itlb", "miu", "fet", 1},
      {"ccv_fet_miu_itlb_req", "fet", "miu", 1},
      {"ccv_mlc_exb_req", "mlc", "exb", 1},
      {"ccv_exb_mlc_rsp", "exb", "mlc", 1},
      {"ccv_exb_ext_out", "exb", "EXTERNAL", 1},
      {"ccv_rau_fet_launch", "rau", "fet", 1},
      {"ccv_rau_ooe_alloc", "rau", "ooe", 1},
      {"ccv_ooe_rau_status", "ooe", "rau", 1},
      {"ccv_rau_ooe_demote", "rau", "ooe", 1},
      {"ccv_ooe_rau_drained", "ooe", "rau", 1},
      {"ccv_rau_rcu_mig", "rau", "rcu", 1},
      {"ccv_ooe_rcu_map", "ooe", "rcu", 1},
      {"ccv_rcu_pca_mig", "rcu", "pca", 1},
      {"ccv_pca_rcu_mig", "pca", "rcu", 1},
      {"ccv_fet_pca_mig", "fet", "pca", 1},
      {"ccv_pca_fet_mig", "pca", "fet", 1},
      {"ccv_rau_fet_mig", "rau", "fet", 1},
      {"ccv_pca_rau_mig_done", "pca", "rau", 1},
      {"ccv_rau_pca_mig", "rau", "pca", 1},
      {"ccv_miu_rau_ready", "miu", "rau", 1},
      {"ccv_rau_miu_cta", "rau", "miu", 1},
      {"ccv_ooe_syu_bar", "ooe", "syu", 1},
      {"ccv_syu_ooe_rel", "syu", "ooe", 1},
      {"ccv_syu_fet_rel", "syu", "fet", 1},
      {"ccv_syu_rau_ready", "syu", "rau", 1},
      {"ccv_syu_cru_wait", "syu", "cru", 1},
      {"ccv_rau_syu_alloc", "rau", "syu", 1},
      {"ccv_ooe_cru_fault", "ooe", "cru", 1},
      {"ccv_dcu_cru_err", "dcu", "cru", 1},
      {"ccv_cru_dcu_cfg", "cru", "dcu", 1},
      {"ccv_dcu_cru_cfg_rsp", "dcu", "cru", 1},
      {"ccv_pca_cru_err", "pca", "cru", 1},
      {"ccv_cru_rau_cfg", "cru", "rau", 1},
      {"ccv_cru_rau_grid", "cru", "rau", 1},
      {"ccv_rau_cru_grid_evt", "rau", "cru", 1},
      {"ccv_rau_spm_zero", "rau", "spm", 1},
      {"ccv_spm_rau_zero_done", "spm", "rau", 1},
      {"ccv_miu_rau_drain", "miu", "rau", 1},
      {"ccv_cru_fet_inval", "cru", "fet", 1},
      {"ccv_fet_cru_inval_done", "fet", "cru", 1},
      {"ccv_cru_miu_inval", "cru", "miu", 1},
      {"ccv_miu_cru_inval_done", "miu", "cru", 1},
      {"ccv_ext_exb_in", "EXTERNAL", "exb", 1},
      {"ccv_dcu_miu_fill_ntc", "dcu", "miu", 4},
      {"ccv_dcu_miu_cred", "dcu", "miu", 1},
      {"ccv_miu_ooe_cmpl_hint", "miu", "ooe", 4},
  };
  return kInfo[static_cast<unsigned>(c)];
}

static constexpr unsigned kPortsCru = 13;  // 8 in, 5 out
static constexpr unsigned kPortsDcu = 11;  // 4 in, 7 out
static constexpr unsigned kPortsDec = 2;  // 1 in, 1 out
static constexpr unsigned kPortsExb = 4;  // 2 in, 2 out
static constexpr unsigned kPortsFet = 16;  // 10 in, 6 out
static constexpr unsigned kPortsLane = 2;  // 1 in, 1 out
static constexpr unsigned kPortsMiu = 19;  // 10 in, 9 out
static constexpr unsigned kPortsMlc = 8;  // 4 in, 4 out
static constexpr unsigned kPortsOoe = 19;  // 8 in, 11 out
static constexpr unsigned kPortsPca = 7;  // 3 in, 4 out
static constexpr unsigned kPortsRau = 19;  // 9 in, 10 out
static constexpr unsigned kPortsRcu = 10;  // 6 in, 4 out
static constexpr unsigned kPortsSpm = 4;  // 2 in, 2 out
static constexpr unsigned kPortsSyu = 6;  // 2 in, 4 out

} // namespace ccv
#endif // CCV_INTERFACES_H
