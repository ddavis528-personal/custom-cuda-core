//===-- ooe_core.cpp - the OOE microarchitecture, port-agnostic ----------===//
//
// See ooe_core.h. Section names follow the design doc
// (docs/design-snapshots/ooe-microarchitecture.md); decisions the doc leaves
// open are in docs/ooe-model.md and cited here by its section names.
//===----------------------------------------------------------------------===//
#include "ooe_core.h"
#include "ccv_interfaces.h"
#include "ccv_event_ids.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <set>
#include <sstream>

namespace ccv {
namespace ooe {

// ---- configuration --------------------------------------------------------------

std::string Config::apply(const std::string &spec) {
  std::map<std::string, unsigned *> u = {
      {"slots", &slots}, {"rob_depth", &rob_depth}, {"retire_per_rob", &retire_per_rob}, {"commit_per_slot", &commit_per_slot},
      {"issue_width", &issue_width}, {"memop_width", &memop_width},
      {"rename_width", &rename_width}, {"rs_rcu", &rs_rcu}, {"rs_miu", &rs_miu},
      {"rs_warp_cap", &rs_warp_cap}, {"decq", &decq}, {"decq_warp_max", &decq_warp_max},
      {"phys_regs", &phys_regs}, {"pred_regs", &pred_regs},
      {"fl_buf", &fl_buf}, {"fl_banks", &fl_banks}, {"fl_free_lag", &fl_free_lag},
      {"rs_free_lag", &rs_free_lag}, {"cw_hold_lag", &cw_hold_lag}, {"discard_reserve", &discard_reserve}, {"discard_reserve_cond", &discard_reserve_cond}, {"discard_wait_max", &discard_wait_max}, {"discard_wait_free_max", &discard_wait_free_max}, {"drain_fixed_max", &drain_fixed_max}, {"kill_fixed_max", &kill_fixed_max}, {"decq_stuck_max", &decq_stuck_max}, {"inject_ath_final", &inject_ath_final}, {"inject_fallback_no_exempt", &inject_fallback_no_exempt}, {"rs_late_lag", &rs_late_lag}, {"decq_free_lag", &decq_free_lag}, {"decq_credit_lag", &decq_credit_lag}, {"ren_floor", &ren_floor},
      {"ren_ceil", &ren_ceil}, {"pred_ren_floor", &pred_ren_floor},
      {"pred_ren_ceil", &pred_ren_ceil}, {"lat_rcu", &lat_rcu}, {"lat_lane", &lat_lane},
      {"lat_lane_byp", &lat_lane_byp}, {"lat_lane_byp_int", &lat_lane_byp_int}, {"lat_l1_wake", &lat_l1_wake},
      {"lat_l1_cmpl", &lat_l1_cmpl}, {"cmpl_wake_delay", &cmpl_wake_delay}, {"payload_stages", &payload_stages}, {"rename_stages", &rename_stages}, {"branch_ends_group", &branch_ends_group}, {"rename_one_warp", &rename_one_warp}, {"demote_fallback", &demote_fallback}, {"idle_r_k", &idle_r_k},
      {"demote_mlc_miss", &demote_mlc_miss}, {"demote_barrier", &demote_barrier}, {"demote_wait", &demote_wait}, {"place", &place}, {"cand", &cand}, {"cand_lag", &cand_lag},
      {"ren_credit", &ren_credit}, {"ren_free_cap", &ren_free_cap},
      {"fits_conservative", &fits_conservative}, {"fits_stale", &fits_stale}, {"unmet_reg", &unmet_reg}, {"floor_take_lag", &floor_take_lag}, {"floor_held_gate", &floor_held_gate}, {"fault_head_only", &fault_head_only}, {"fault_one_reg", &fault_one_reg}, {"share_return", &share_return},
      {"held_late", &held_late}, {"retire_lag", &retire_lag}, {"rob_retire_lag", &rob_retire_lag}, {"load_retire_at_accept", &load_retire_at_accept}, {"lra_accept_lag", &lra_accept_lag}, {"late_names", &late_names}, {"name_budget", &name_budget}, {"late_reserve", &late_reserve}, {"late_watchdog", &late_watchdog}, {"late_fill_cap", &late_fill_cap}, {"late_ret_cap", &late_ret_cap}, {"late_pass_lat", &late_pass_lat}, {"late_pass_rule", &late_pass_rule}, {"late_pass_named", &late_pass_named}, {"late_pass_name", &late_pass_name}, {"opt_b", &opt_b}, {"rob_alloc_lag", &rob_alloc_lag}, {"xr_obs_lag", &xr_obs_lag}, {"ath_obs_lag", &ath_obs_lag}, {"demote_hold_lag", &demote_hold_lag}, {"ckpt_free_lag", &ckpt_free_lag}, {"redirect_send_lag", &redirect_send_lag}, {"bar_buf_depth", &bar_buf_depth}, {"bar_pend", &bar_pend}, {"resolve_lag", &resolve_lag},
      {"defer_release_lag", &defer_release_lag}, {"squash_room_lag", &squash_room_lag},
      {"resolve_lag_wrong_only", &resolve_lag_wrong_only}, {"resolve_lag_ret_only", &resolve_lag_ret_only}, {"ret_hold", &ret_hold}, {"branch_ends_window", &branch_ends_window},
      {"release_names_lag", &release_names_lag}, {"squash_act_lag", &squash_act_lag},
      {"held_room_lag", &held_room_lag}, {"kill_free_lag", &kill_free_lag}, {"slot_verdict_lag", &slot_verdict_lag},
      {"squash_held_room_lag", &squash_held_room_lag}, {"rx_lag", &rx_lag}, {"cmpl_split", &cmpl_split}, {"sfu_interval", &sfu_interval}, {"restore_lag", &restore_lag}};
  // `sectioned` itself is not a knob until the adapter places operands by
  // position (OI-32); place, loads_pass_loads and foot act only under it.
  std::map<std::string, bool *> b = {{"bypass", &bypass}, {"demote_walk", &demote_walk}, {"beat_merge", &beat_merge}, {"straggler_walk", &straggler_walk}, {"inject_straggler_early_credit", &inject_straggler_early_credit}, {"inject_due_epoch_lost", &inject_due_epoch_lost}, {"inject_no_rr_stepback", &inject_no_rr_stepback}, {"l1_spec", &l1_spec}, {"l1_nohit", &l1_nohit}, {"late_zero_old", &late_zero_old}, {"inject_late_zero_old", &inject_late_zero_old}, {"inject_late_narrow_old", &inject_late_narrow_old}, {"inject_late_masked", &inject_late_masked}, {"late_fill_steal", &late_fill_steal}, {"inject_late_fill_cap", &inject_late_fill_cap}, {"inject_late_ret_cap", &inject_late_ret_cap}, {"inject_late_steal", &inject_late_steal}, {"inject_late_issue_overdraw", &inject_late_issue_overdraw},
                                     {"rename_preds", &rename_preds}, {"loads_pass_loads", &loads_pass_loads},
                                     {"decq_late_credit", &decq_late_credit},
                                     {"decq_flush_late", &decq_flush_late}, {"sq_free_late", &sq_free_late},
                                     {"decq_take_late", &decq_take_late}, {"rs_same_edge", &rs_same_edge}, {"fl_direct", &fl_direct}, {"fl_two_step", &fl_two_step},
                                     {"take_young", &take_young}, {"cand_return", &cand_return}, {"cand_indep", &cand_indep}, {"cand_indep_pend", &cand_indep_pend}, {"cand_home", &cand_home}, {"ret_late", &ret_late}, {"split_r_class", &split_r_class}, {"ret_now", &ret_now}, {"go_static", &go_static},
                                     {"copy_conf_late", &copy_conf_late}, {"req_alloc_lead", &req_alloc_lead},
                                     {"req_rows_late", &req_rows_late},
                                     {"miss_lead", &miss_lead},
                                     {"ready_rep_late", &ready_rep_late}, {"replay_drain", &replay_drain},
                                     {"owed_lag", &owed_lag},
                                     {"names_pool_lag", &names_pool_lag},
                                     {"full_rows", &full_rows},
                                     {"inject_partial_taken_ok", &inject_partial_taken_ok}, {"inject_verdict_early", &inject_verdict_early}, {"inject_reserve_cond_off", &inject_reserve_cond_off}, {"inject_reserve_cond_narrow", &inject_reserve_cond_narrow},
                                     {"inject_keep_no_rel_bypass", &inject_keep_no_rel_bypass},
                                     {"inject_kill_free_kept", &inject_kill_free_kept},
                                     {"inject_kill_discard", &inject_kill_discard},
                                     {"inject_kill_keep_queue", &inject_kill_keep_queue},
                                     {"inject_bar_nop_release", &inject_bar_nop_release},
                                     {"inject_held_resume_past", &inject_held_resume_past},
                                     {"inject_no_memop_credit", &inject_no_memop_credit}, {"inject_rename_stall", &inject_rename_stall}, {"inject_atom_after_accept", &inject_atom_after_accept}, {"inject_memop_data_foot", &inject_memop_data_foot}, {"inject_pxfer_narrow", &inject_pxfer_narrow}, {"inject_memop_pipes_wide", &inject_memop_pipes_wide}, {"a3_credit_free", &a3_credit_free}, {"inject_a3_credit", &inject_a3_credit},
                                     {"inject_ignore_nohit", &inject_ignore_nohit},
                                     {"inject_safe_cancels", &inject_safe_cancels},
                                     {"inject_discard_spare_off", &inject_discard_spare_off},
                                     {"inject_lra_rs_take", &inject_lra_rs_take}, {"inject_rs_free1", &inject_rs_free1},
                                     {"inject_sq_keep_decq", &inject_sq_keep_decq}};
  std::stringstream ss(spec);
  // byp.P.C=N (a penalty, 255 for none), fast.U=N and lat.U=N: the bypass
  // table by group, the units' fastest points and the latencies 4-7.
  std::map<std::string, uint8_t *> bt;
  for (unsigned p = 0; p != kGroups; ++p)
    for (unsigned g = 0; g != kGroups; ++g)
      bt["byp." + std::to_string(p) + "." + std::to_string(g)] = &byp[p][g];
  for (unsigned p = 0; p != kUnits; ++p) u["fast." + std::to_string(p)] = &fast[p];
  for (unsigned g = 0; g != kGroups; ++g) u["foot." + std::to_string(g)] = &foot_min[g];
  for (unsigned p = 4; p != kUnits; ++p) u["lat." + std::to_string(p)] = &unit_lat[p];
  std::string kv;
  while (std::getline(ss, kv, ',')) {
    if (kv.empty()) continue;
    const size_t eq = kv.find('=');
    if (eq == std::string::npos) return "ooe config: '" + kv + "' is not name=value";
    const std::string k = kv.substr(0, eq), v = kv.substr(eq + 1);
    char *end = nullptr;
    const unsigned long n = std::strtoul(v.c_str(), &end, 0);
    if (!end || *end) return "ooe config: '" + v + "' is not a number";
    if (u.count(k)) *u[k] = unsigned(n);
    else if (bt.count(k)) *bt[k] = uint8_t(n);
    else if (b.count(k)) *b[k] = n != 0;
    else return "ooe config: no knob '" + k + "'";
  }
  return check();
}

std::string Config::check() const {
  char buf[200];
  if (payload_stages > 1) return "payload_stages: 0 or 1";
  if (rename_stages < 1) return "rename_stages: at least 1";
  if (place > 4) return "place: 0 (home = slot), 1 (home = 0), 2 (rotate from 0), 3 (rotate from slot) or 4 (slot + register)";
  for (unsigned f : foot_min)
    if (f != 0 && f != 1 && f != 2 && f != 4) return "foot.G: 0, 1, 2 or 4 sections";
  // V-59 (elaboration): every wake offset is at least 2 + the cancel's hop
  // time, 1 cycle, so a transitive cancel lands before the next hop's ready
  // computation (OA-1). Wakes are raised a cycle early, so a dependant of a
  // producer granted at t is selected no sooner than t + 3.
  {
    unsigned lo = std::min({lat_rcu, lat_lane, lat_l1_wake});
    for (unsigned u = 0; u != kUnits; ++u) {
      if (unit_lat[u]) lo = std::min(lo, unit_lat[u]);
      for (unsigned pg = 0; pg != kGroups && bypass; ++pg)
        for (unsigned cg = 0; cg != kGroups; ++cg)
          if (bypWake(u, pg, cg)) lo = std::min(lo, bypWake(u, pg, cg));
    }
    if (lo < 3) {
      std::snprintf(buf, sizeof buf, "V-59: a wake offset of %u, under 2 + the 1-cycle cancel hop", lo);
      return buf;
    }
  }
  // V-31: ceiling + (slots - 1) x floor <= rename pool, both pools (A-40).
  const unsigned gren = phys_regs - slots * kArchGprs;
  if (phys_regs < slots * kArchGprs || ren_ceil + (slots - 1) * ren_floor > gren) {
    std::snprintf(buf, sizeof buf, "V-31: GPR ceiling %u + %u x floor %u exceeds the rename pool %u",
                  ren_ceil, slots - 1, ren_floor, gren);
    return buf;
  }
  const unsigned pren = pred_regs - slots * kArchPreds;
  if (pred_regs < slots * kArchPreds || pred_ren_ceil + (slots - 1) * pred_ren_floor > pren) {
    std::snprintf(buf, sizeof buf, "V-31: predicate ceiling %u + %u x floor %u exceeds %u",
                  pred_ren_ceil, slots - 1, pred_ren_floor, pren);
    return buf;
  }
  // V-51: the zero registers lie outside their pools.
  if (phys_zero < phys_regs || pred_zero < pred_regs) return "V-51: a zero register inside its pool";
  // V-55: the epoch cannot wrap within one flight (A-70).
  if (epochs <= ckpts + 1) return "V-55: 2^CCV_P_W_FETCH_EPOCH must exceed CCV_P_BR_CKPTS + 1";
  if (rob_depth > (1u << ccv::prov::kWRobIdx)) return "rob_depth exceeds rob_tag's index field";
  if (slots > ccv::kTier1Warps || slots == 0) return "slots must be 1..CCV_TIER1_WARPS";
  if (ckpts > (1u << ccv::prov::kWCkptId)) return "ckpts exceeds checkpoint_id";
  if (issue_width == 0 || rename_width == 0 || retire_per_rob == 0) return "a zero width";
  if (load_retire_at_accept && memop_rcu_done) return "OA 527: load_retire_at_accept needs memop_rcu_done off";
  if (late_names > 4) return "late_names is 0, 1 (a), 2 (b), 3 (OA 546: late at rename, named at issue if a unit is free) or 4 (OA 547: 3 plus (b)'s return past the MLC-miss threshold)";
  if (late_names && (!name_budget || name_budget > phys_regs))
    return "OA 532: late_names needs a name_budget within the index space phys_regs";
  if (late_names && load_retire_at_accept) return "OA 532: late_names needs lra off";
  if (opt_b && (late_names || load_retire_at_accept)) return "OA 535: opt_b needs late_names and lra off";
  // V-31 holds of the budget too, its reserves aside: rename's floors and
  // shares count the units, not the indices.
  if (late_names && (name_budget < slots * (kArchGprs + late_reserve) ||
                     ren_ceil + (slots - 1) * ren_floor > name_budget - slots * (kArchGprs + late_reserve))) {
    std::snprintf(buf, sizeof buf, "V-31: GPR ceiling %u + %u x floor %u exceeds the name budget's rename pool",
                  ren_ceil, slots - 1, ren_floor);
    return buf;
  }
  if (lat_lane_byp > lat_lane) return "CCV_LAT_LANE_BYP exceeds CCV_LAT_LANE";
  // OA 564/565: a pool the banks do not divide rounds up, its top rows held.
  if ((fl_buf || fl_direct) && fl_banks == 0) return "fl_banks must be nonzero";
  for (unsigned u = 0; u != kUnits; ++u)
    for (unsigned g : {unsigned(kGrpInt), unsigned(kGrpFp)})
    if (fastOf(u, g) && fastOf(u, g) >= unitLat(u)) {
      std::snprintf(buf, sizeof buf, "unit %u's fastest bypass %u is not under its latency %u",
                    u, fastOf(u, g), unitLat(u));
      return buf;
    }
  return "";
}

SchedAttr SchedAttr::decode(uint32_t a) {
  SchedAttr s;
  s.rs_miu = (a >> 13) & 1u;
  s.exec_rcu = (a >> 12) & 1u;
  s.cross_lane = (a >> 11) & 1u;
  s.writes_gpr = (a >> 10) & 1u;
  s.writes_pred = (a >> 9) & 1u;
  s.mem_kind = (a >> 7) & 3u;
  s.branch = (a >> 6) & 1u;
  // serial[3] at bit 21, above commit_width (TI-862 (9)): no field moved.
  s.serial = ((a >> 3) & 7u) | ((a >> 21) & 1u) << 3;
  s.lat_class = a & 7u;
  s.bypass_group = (a >> 14) & 7u;
  s.pair_first = (a >> 17) & 1u;
  s.pair_second = (a >> 18) & 1u;
  s.ret = (a >> 19) & 1u;
  s.commit_width = (a >> 20) & 1u;
  return s;
}

// ---- construction ------------------------------------------------------------------

Core::Core(const Config &cfg) : cfg_(cfg) {
  static uint64_t next_serial = 0;
  serial_ = ++next_serial;
  // The composed RTL's timing (OI-45) is the sectioned select's: the
  // unsectioned one issues a copy with its load, past the request register,
  // and has no RTL to mirror.
  // They are the model's defaults for the sectioned select (OA's response
  // OI-45, rev 153).
  if (!cfg_.sectioned)
    cfg_.copy_conf_late = cfg_.req_alloc_lead = cfg_.req_rows_late = cfg_.miss_lead = cfg_.ready_rep_late = false;
  const std::string e = cfg_.check();
  if (!e.empty()) {
    std::fprintf(stderr, "ooe: %s\n", e.c_str());
    std::abort();
  }
  kPos_ = cfg_.sectioned ? 4 : 1;
  slot_.resize(cfg_.slots);
  for (Slot &s : slot_) {
    s.rob.resize(cfg_.rob_depth);
    s.ckpt.resize(cfg_.ckpts);
    s.rat.fill(zeroName());
    s.crat.fill(zeroName());
    s.prat.fill(cfg_.pred_zero);
    s.cprat.fill(cfg_.pred_zero);
  }
  slot_of_.fill(-1);
  n_ = cfg_.rs_rcu + cfg_.rs_miu;
  rs_.resize(n_);
  lra_rob_.assign(n_, RobEntry());
  ready_q_.assign(n_, 0);
  req_q_.assign(n_, 0);
  req_gnt_q_.assign(n_, 0);
  req_gnt_now_.assign(n_, 0);
  cell_.assign(size_t(n_) * n_, 0);
  woff_.assign(size_t(n_) * n_, kLateOff);
  cok_.assign(size_t(n_) * n_, 0);
  skew_ = cfg_.inject_early_wake ? 1 : 0;
  for (const auto &row : cfg_.byp)
    for (uint8_t v : row)
      if (v != Config::kNoByp && std::find(pens_.begin(), pens_.end(), v) == pens_.end()) pens_.push_back(v);
  std::sort(pens_.begin(), pens_.end());
  pens_fit_ = pens_.size() <= kWakeLines - 1;
  const unsigned names = cfg_.phys_regs * kPos_;
  gprod_.assign(names, {kNoEntry, kNoEntry});
  gbuf_.assign(names, 0);
  pbuf_.assign(std::max(cfg_.pred_regs, 4u * kWarpIds), 0);
  optb_q_.clear();
  pprod_.assign(std::max(cfg_.pred_regs, 4u * kWarpIds), {kNoEntry, kNoEntry});
  gfree_.reset(cfg_.phys_regs, cfg_.fl_buf, cfg_.fl_banks, cfg_.fl_free_lag, cfg_.fl_direct, cfg_.fl_two_step);
  late_name_.assign(cfg_.phys_regs, 0);
  late_n_ = 0;
  late_unf_.clear();
  res_left_.assign(cfg_.late_names ? cfg_.slots : 0, cfg_.late_reserve);
  late_slot_n_.assign(cfg_.late_names ? cfg_.slots : 0, 0);
  late_hold_.clear();
  lateSync();
  pfree_.reset(cfg_.pred_regs, cfg_.fl_buf, cfg_.fl_banks, cfg_.fl_free_lag, cfg_.fl_direct, cfg_.fl_two_step);
  gowner_.assign(names, 0);
  powner_.assign(cfg_.pred_regs, 0);
  gever_.assign(names, 0);
  gw_.assign(names, 0);
  rowOwner_.assign(cfg_.phys_regs, 0);
  rowSec_.assign(cfg_.phys_regs, 0);
  cand_.assign(cfg_.slots, {});
  for (auto &c : cand_) c.fill(kNoRow);
  row_claim_.assign(cfg_.phys_regs, 0);
  row_alloc_.assign(cfg_.phys_regs, 0);
  ret_owner_.assign(cfg_.phys_regs, 0);
  row_alloc_prev_.assign(cfg_.phys_regs, 0);
  cand_ret_.clear();
  ret_pend_.clear();
  free_defer_.clear();
  ret_defer_.clear();
  bar_deferred_.clear();
  bar_unsent_.clear();
  squash_at_.clear();
  squash_held_.clear();
  name_free_.clear();
  squash_due_.clear();
}

void Core::ev(const char *name, unsigned warp, uint64_t a, uint64_t b, uint64_t tid) {
  if (on_event) on_event(name, warp, a, b, tid);
}

void Core::err(const char *fmt, ...) {
  char buf[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(buf, sizeof buf, fmt, ap);
  va_end(ap);
  ++counters["errors"];
  if (on_error) on_error(buf);
  else std::fprintf(stderr, "ooe: %s\n", buf);
}

int Core::slotOf(unsigned warp) const { return slot_of_[warp % kWarpIds]; }

Core::RobEntry *Core::byTag(unsigned tag, unsigned *slot) {
  const unsigned s = tag >> ccv::prov::kWRobIdx, i = tag & ((1u << ccv::prov::kWRobIdx) - 1);
  if (s >= slot_.size() || i >= cfg_.rob_depth || !slot_[s].rob[i].valid) return nullptr;
  if (slot) *slot = s;
  return &slot_[s].rob[i];
}

Core::RobEntry *Core::cmplRob(unsigned tag, unsigned rs_idx, unsigned *slot, bool *lra) {
  *lra = false;
  if (cfg_.load_retire_at_accept && rs_idx < n_ && rs_[rs_idx].valid && rs_[rs_idx].lra &&
      lra_rob_[rs_idx].lra_tag == tag) {
    *lra = true;
    if (slot) *slot = rs_[rs_idx].slot;
    return &lra_rob_[rs_idx];
  }
  return byTag(tag, slot);
}

/// OA 527: a plain load at its warp's head, held sent safe by MIU (OA 533:
/// its safe event, or under the old stand-in lra_accept_lag after its send),
/// its data not yet in.
bool Core::lraOk(const Slot &s, const RobEntry &r) const {
  (void)s;
  return cfg_.load_retire_at_accept && r.valid && !r.complete && !r.squashed && !r.fault && r.is_load &&
         !r.atomic && !r.copy && r.rs_copy == kNoEntry && r.rs_a2 == kNoEntry && r.rs_a3 == kNoEntry &&
         r.rs_main != kNoEntry && rs_[r.rs_main].valid && rs_[r.rs_main].issued && !r.u.pred_we &&
         !r.u.attr.pair_first && !r.u.attr.pair_second && r.ptmp_t == kNoEntry && r.ptmp_n == kNoEntry &&
         r.at_miu && !r.miu_done && (cfg_.lra_accept_lag ? now_ >= r.miu_at + cfg_.lra_accept_lag : r.safe) &&
         r.rcu_dones_owed == 0;
}

bool Core::lraPending(unsigned slot, unsigned p) const {
  for (unsigned e = 0; e != n_; ++e) {
    const RsEntry &x = rs_[e];
    if (x.valid && x.lra && x.slot == slot && lra_rob_[e].alloc_gpr &&
        (lra_rob_[e].pnew == p || (cfg_.sectioned && nameRow(lra_rob_[e].pnew) == nameRow(p) &&
                                   (sectionsOf(lra_rob_[e].pnew) & sectionsOf(p)))))
      return true;
  }
  return false;
}

/// OA 527: a retired-at-acceptance load's data is in and its RS entry
/// confirmed: free the entry, then the frees its fill held.
void Core::lraDone(unsigned e) {
  const unsigned slot = rs_[e].slot;
  // The fill writes the load's name: still its own, not reallocated (V-01).
  if (lra_rob_[e].alloc_gpr) {
    const unsigned p = lra_rob_[e].pnew;
    bool again = !cfg_.sectioned && gfree_.has(p);
    for (const Slot &x : slot_)
      for (const RobEntry &r : x.rob)
        again = again || (r.valid && r.alloc_gpr && r.pnew == p);
    if (again) err("V-01: p%u, a load's that retired at acceptance, was freed before its fill (OA 527)", p);
  }
  rsFree(e);
  rs_[e].lra = false;
  lra_rob_[e] = RobEntry();
  --slot_[slot].lra_out;
  count("lra.fill");
  std::vector<std::pair<unsigned, unsigned>> d;
  d.swap(lra_defer_);
  for (const auto &f : d) freeGpr(f.first, f.second);   // a still-pending one defers again
}

// ---- inputs ---------------------------------------------------------------------------

std::vector<Core::DecqView> Core::decodeQueue() const {
  std::vector<DecqView> v;
  for (size_t i = 0; i != decq_.size(); ++i) v.push_back({unsigned(slotOf(decq_[i].warp)), decq_seq_[i]});
  return v;
}

bool Core::canAccept(unsigned warp, unsigned n) const {
  const unsigned max = cfg_.decq_warp_max ? cfg_.decq_warp_max : cfg_.decq;
  if (decqHeld() + n > cfg_.decq) return false;
  const int s = slotOf(warp);
  if (s < 0) return true;      // refused, and reported, when it is taken
  const unsigned late = cfg_.decq_late_credit && size_t(s) < decq_slot_take_.size() ? decq_slot_take_[s] : 0;
  return slot_[s].decq + late + n <= max;
}

void Core::noteRefused(unsigned warp) {
  if (decqHeld() >= cfg_.decq) {
    count("stall.decq_full");
    oev(OoeEv::kDecqFull, warp, decq_.size());
    return;
  }
  count("stall.decq_warp_max");
  const int s = slotOf(warp);
  oev(OoeEv::kDecqWarpMax, warp, s < 0 ? 0 : slot_[s].decq,
      cfg_.decq_warp_max ? cfg_.decq_warp_max : cfg_.decq);
}

/// AR 395 / OA 457: a uop of a demoted warp's last epoch arriving after its
/// walk began is walked on arrival: read by ooe_decq's walk port, a beat for
/// lanes not yet covered, then held in the queue and dropped once the beat
/// has left (its credit with the drop). Returns false for a plain epoch drop.
bool Core::straggler(const Uop &u) {
  const int si = slotOf(u.warp);
  if (si < 0) return false;
  Slot &s = slot_[si];
  if (!s.walk_open || u.fetch_epoch != s.walk_epoch) return false;
  rxlog_.arr.push_back({u.warp, u.fetch_epoch, si, true});
  // In this cycle's queue from the next: the walk port reads it then, or
  // once the walk ahead of it ends.
  uint64_t rd = now_ + 1;
  if (cfg_.demote_walk) {
    rd = std::max(rd, decq_walk_free_);
    decq_walk_free_ = rd + 1;
  }
  Uop h = u;
  h.walk_pass = rd + 1;
  h.walk_id = 0;
  if (const uint32_t m = u.group_mask & ~s.walk_covered) {
    s.walk_covered |= m;
    Redirect x;
    x.warp = s.warp;
    x.slot = unsigned(si);
    x.epoch = epoch_[s.warp % kWarpIds];
    x.epoch_only = x.rewind = true;
    x.taken_mask = m;
    x.target_pc = u.pc;
    x.tid = u.tid;
    x.ready = cfg_.demote_walk ? rd + 1 : 0;
    x.walk_id = h.walk_id = next_walk_id_++;
    redirects_.push_back(x);
    ++s.rewind_pending;
    count("demote.straggler_beat");
  }
  count("demote.straggler");
  ev("straggler", u.warp, u.fetch_epoch, 0, u.tid);
  decq_.push_back(h);
  decq_seq_.push_back(next_decq_seq_++);
  ++s.decq;
  ++s.walk_held;
  return true;
}

/// Into the decode queue, after this cycle's rename: renamed from the next.
void Core::uop(const Uop &u) {
  for (unsigned w : keep_prev_)
    if (w == u.warp % kWarpIds)
      err("keep_row_settled (OA 513 (3), OA 623): warp %u's uop arrived the cycle after its slot was allocated%s",
          u.warp, cfg_.inject_keep_no_rel_bypass ? " or released" : "");
  // keep_no_stale (OA 623 (1)): an arrival that meets its warp's release
  // finds no slot (u_keep's bypass) and is never kept; the kill's epoch
  // bump lands no later than its release, so its epoch is older than the
  // row's, and a relaunch does not reset the row.
  // (A release and the same warp's allocation at one decision is the
  // allocation's case, keep_row_settled's.)
  const bool met_rel = std::find(rel_prev_.begin(), rel_prev_.end(), u.warp % kWarpIds) != rel_prev_.end() &&
                       std::find(keep_prev_.begin(), keep_prev_.end(), u.warp % kWarpIds) == keep_prev_.end();
  // A uop fetched before its warp's last epoch change is wrong-path (A-70).
  // A killed warp's uop still on the link from DEC is one (RI-57, rokilllane
  // on test/phys/links_split.json): OOE advanced the epoch at the kill and
  // may have released the slot since, so the epoch is checked first.
  if (u.fetch_epoch != epoch_[u.warp % kWarpIds]) {
    if (straggler(u)) {
      if (met_rel) err("keep_no_stale (OA 623 (1)): warp %u's straggler was kept as its slot's release landed", u.warp);
      return;
    }
    ev("epoch_drop", u.warp, u.fetch_epoch, 0, u.tid);
    rxlog_.arr.push_back({u.warp, u.fetch_epoch, -1, false});
    return;
  }
  const int si = slotOf(u.warp);
  rxlog_.arr.push_back({u.warp, u.fetch_epoch, si, si >= 0});
  if (si >= 0 && met_rel)
    err("keep_no_stale (OA 623 (1)): warp %u's uop of epoch %u was kept as its slot's release landed", u.warp, u.fetch_epoch);
  if (si < 0) { err("uop for warp %u, which holds no tier-1 slot", u.warp); return; }
  // OA 690, an input assumption: a fault uop (nonzero cause) is DEC's no-op;
  // OOE keys on cause alone, and DEC promises the rest is zero.
  if (u.cause && (u.attr_raw || u.shape.gpr_reads || u.pred_we || u.mem_op))
    err("OA 690: warp %u's fault uop (seq %u, cause %u) carries sched_attr %x, src_valid %x, pred_we %u, mem_op %u; "
        "all must be 0", u.warp, uint32_t(u.tid), u.cause, u.attr_raw, unsigned(u.shape.gpr_reads), unsigned(u.pred_we),
        u.mem_op);
  // V-36, an input assumption: only a fence (mem_op 0xE) carries an
  // ordering; DEC's output refuses any other (TI's a4fa218).
  if (u.ordering && u.mem_op != kMemOpFence)
    err("V-36: uop seq %u carries ordering %u on mem_op %u, not a fence", uint32_t(u.tid), u.ordering, u.mem_op);
  // TI-39, an input assumption: a CAS's first slot comes with credit for
  // its second, which follows it at once.
  // OI-80 (d) (DA tab rev 94): an atomic is two decode slots, an RMW's as
  // a CAS's; DEC never sends one alone.
  if (u.attr.rs_miu && u.attr.mem_kind == kMemKAtomic && !u.attr.pair_first && !u.attr.pair_second)
    err("OI-80: warp %u's atomic (seq %u) arrives in one decode slot, not two", u.warp, uint32_t(u.tid));
  if (u.attr.pair_first && !canAccept(u.warp, 2))
    err("TI-39: warp %u's CAS first slot (seq %u) arrives without credit for its second", u.warp, uint32_t(u.tid));
  // ooe_decq applies a flush an edge late, dropping its slot's uops then:
  // none may arrive in the flush's cycle (OI-58).
  if ((decq_flushed_ >> si) & 1u) err("OI-58: uop seq %u arrived for slot %d in its decode-queue flush's cycle", uint32_t(u.tid), si);
  // demote_walk (OA 451): ooe_decq holds the flush of the walked uops,
  // dropping them at the walk's end; none arrives for the slot meanwhile.
  if (slot_[si].walk_held) count("demote.walk_arrival");
  // OA 460: FET fetches nothing for a warp past its demotion's notice, and
  // the notice's epoch is new to it, so no uop of a demoting or drained
  // slot carries the current epoch.
  if (slot_[si].st == WarpState::kDemoting || slot_[si].st == WarpState::kDrained)
    err("OA 460: warp %u's uop seq %u arrives in its demotion's own epoch %u: FET fetched past the notice", u.warp,
        uint32_t(u.tid), u.fetch_epoch);
  // A uop behind no hold stops the barrier timer: the warp is moving.
  if (!slot_[si].bar_hold) slot_[si].bar_idle = false;
  // ... and ends a timed or monitored wait's waiting bit (OA 666 (2)).
  if (!cfg_.inject_wait_bit_stuck) slot_[si].wait_bit = false;
  if (!slot_[si].first_pc_valid) {
    slot_[si].first_pc_valid = true;
    slot_[si].first_pc = u.pc;
  }
  decq_.push_back(u);
  decq_seq_.push_back(next_decq_seq_++);
  ++slot_[si].decq;
}
void Core::done(const Done &d) { dones_.push_back(d); }
void Core::cmpl(const Cmpl &c) { cmpls_.push_back(c); }
void Core::hint(unsigned rob_tag, bool no_hit, bool safe) { hints_.push_back({rob_tag, no_hit, safe}); }
void Core::safe(unsigned rob_tag, unsigned rs_idx) { safes_.push_back({rob_tag, rs_idx}); }
void Core::alloc(const Alloc &a) { allocs_.push_back(a); }
void Core::demote(unsigned warp) { demotes_.push_back(warp); }
void Core::barRelease(uint32_t m) { released_ |= m; }
void Core::kill(uint32_t mask, unsigned epoch) {
  robStop("kill");
  kill_pending_ = true;
  kill_mask_ = mask;
  kill_epoch_ = epoch;
}

// ---- the clock --------------------------------------------------------------------------

bool Core::barUnsent(unsigned w) const {
  const int si = slotOf(w);
  if (si >= 0 && slot_[si].bar_pv) return true;
  if (std::find(bar_deferred_.begin(), bar_deferred_.end(), w) != bar_deferred_.end()) return true;
  return std::any_of(bar_unsent_.begin(), bar_unsent_.end(), [&](const Bar &b) { return b.warp == w; });
}

// OA 700/701: no drained (refused included), exited or kill ack for a warp
// leaves OOE while a barrier report of that warp has not.
void Core::checkBarSent(unsigned w, const char *what) {
  if (barUnsent(w)) err("OA 700: warp %u's %s leaves with a barrier report not yet sent", w, what);
}

void Core::cycle(uint64_t now) {
  now_ = now;
  // An input assumption: no channel carries more in a cycle than its rate
  // (schema/interfaces.json), which the RTL's lanes cannot exceed.
  auto rate = [&](size_t n, ccv::Channel ch) {
    if (n > ccv::channelInfo(ch).rate)
      err("contract: %s carries %u messages in a cycle, over its rate %u", ccv::channelInfo(ch).name, unsigned(n),
          ccv::channelInfo(ch).rate);
  };
  rate(dones_.size(), ccv::CH_RCU_OOE_DONE);
  rate(cmpls_.size(), ccv::CH_MIU_OOE_CMPL);
  rate(hints_.size(), ccv::CH_MIU_OOE_CMPL_HINT);
  // OA-23's hints, two cycles ahead of their completions: ooe_wake keeps a
  // spec load's lead line on one that comes by its miss's lead (the
  // completion at the L1 contract), and drops it otherwise.
  std::set<unsigned> refill;
  for (const auto &h : hints_)
    if (!h.second) refill.insert(h.first);
  for (const auto &h : hints_) {
    const unsigned tag = h.first;
    RobEntry *r = byTag(tag, nullptr);
    if (cfg_.load_retire_at_accept)   // OA 527: a retired load's, by its RS entry
      for (unsigned e = 0; e != n_; ++e)
        if (rs_[e].valid && rs_[e].lra && lra_rob_[e].lra_tag == tag) r = &lra_rob_[e];
    // OI-311 (MA rev 383, OA 608): {no_hit 1, safe 1} is the safe beat, not
    // a no-hit: it promises no completion and says the load is sent safe, so
    // it neither cancels nor clears a wake. OOE reads safe before no_hit.
    if (h.second && h.safe && !cfg_.inject_safe_cancels) {
      count("load.safe_beat");
      continue;
    }
    if (h.second) {
      // OA 410: a no-hit names an outstanding global load; a refill hint
      // for the same load wins, and the no-hit is dropped.
      if (!r || !r->is_load || r->u.space != 0 || r->atomic)
        err("OA 410: a no-hit hint for rob tag %u, not an outstanding global load", tag);
      if (!r || refill.count(tag) || r->rs_main == kNoEntry) continue;
      RsEntry &x = rs_[r->rs_main];
      if (x.valid && x.issued && x.spec) {
        count("load.no_hit");
        if (cfg_.l1_nohit && !cfg_.inject_ignore_nohit) {
          if (h.safe) err("OI-311: a wake cancel on rob tag %u's hint with safe set (MA rev 383)", tag);
          cancel(r->rs_main);
          count("cancel.no_hit");
        }
      }
      continue;
    }
    if (!r || r->rs_main == kNoEntry) continue;
    RsEntry &x = rs_[r->rs_main];
    if (x.valid && x.issued && x.spec && now_ + 2 <= x.issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl)
      x.hinted = true;
  }
  hints_.clear();
  // OA 533: MIU's sent-safe events (model-only), for a load still in the ROB.
  for (const auto &sf : safes_) {
    if (!cfg_.load_retire_at_accept) break;
    const unsigned tag = sf.first;
    unsigned s;
    bool lra = false;
    RobEntry *r = cmplRob(tag, sf.second, &s, &lra);   // a retired one too (a lag run)
    if (r && r->squashed) { count("lra.safe_squashed"); continue; }
    if (!r || !r->is_load || !r->at_miu || r->miu_done || r->safe) {
      err("OA 533: a safe event for rob tag %u, not an outstanding load", tag);
      continue;
    }
    r->safe = true;
    safe_seen_ = true;
    ++histograms["lra.safe_after_send"][now_ - r->miu_at];
  }
  safes_.clear();
  // The settings audit (docs/ooe-model.md): each slot's ROB room as the
  // cycle starts, the registered room the RTL's fits read.
  audit_room_.assign(slot_.size(), 0);
  audit_squash_.assign(slot_.size(), 0);
  for (unsigned si = 0; si != slot_.size(); ++si)
    for (const RobEntry &r : slot_[si].rob) audit_room_[si] += !r.valid;
  // go_static: each slot's free run from its tail as the cycle starts (the
  // ROB's valid bits, registered), and whether it reaches the head.
  go_run_.assign(slot_.size(), 0);
  go_reach_.assign(slot_.size(), 0);
  hrel_seen_ = hrel_now_;
  hrel_now_.assign(slot_.size() * cfg_.rob_depth, 0);
  if (hrel_seen_.size() != hrel_now_.size()) hrel_seen_.assign(hrel_now_.size(), 0);
  go_hold_.assign(slot_.size(), 0);
  go_hold_why_.assign(slot_.size(), "");
  for (unsigned si = 0; si != slot_.size(); ++si) {
    if (slot_[si].chwidth_hold && now_ >= slot_[si].chwidth_rel) {
      slot_[si].chwidth_hold = false;   // cw_hold_lag: its retired chwidth's hold lifts
      count("hold.chwidth_lag_done");
    }
    const Slot &x = slot_[si];
    // And its holds, as the go's registered bit reads them this cycle.
    go_hold_[si] = x.st != WarpState::kActive || x.fault_stop || x.chwidth_hold || x.bar_hold;
    go_hold_why_[si] = x.st != WarpState::kActive ? "hold.registered.inactive"
                     : x.chwidth_hold ? "hold.registered.chwidth"
                     : x.bar_hold ? "hold.registered.barrier" : "hold.registered.other";
    unsigned run = 0;
    auto held = [&](unsigned i) {
      return x.rob[i].valid || (cfg_.held_room_lag && hrel_seen_[si * cfg_.rob_depth + i]);
    };
    while (run != cfg_.rob_depth && !held((x.tail + run) % cfg_.rob_depth)) ++run;
    go_run_[si] = run;
    // squash_held_room_lag: the ROB registers no run in a squash's cycle
    // that leaves held entries, so the run reads 0 the cycle after.
    if (cfg_.squash_held_room_lag && si < squash_held_.size() && squash_held_[si] && si < squash_at_.size() &&
        squash_at_[si] && now_ >= squash_at_[si] && now_ < squash_at_[si] + cfg_.squash_held_room_lag)
      go_run_[si] = 0;
    // Reaching the head: the run ends at its live entry. An empty ROB whose
    // run ends at a held entry sitting at the head's index does not reach
    // it (nothing retires there; ooe_rob's reach is "no held entry").
    go_reach_[si] = run == cfg_.rob_depth || ((x.tail + run) % cfg_.rob_depth == x.head && x.count != 0);
  }
  fr_prev2_ = fr_prev_;
  if (fr_prev2_.size() != slot_.size()) fr_prev2_.assign(slot_.size(), {0, 0});
  fr_prev_ = fr_now_;
  fr_now_.assign(slot_.size(), {0, 0});
  if (fr_prev_.size() != slot_.size()) fr_prev_.assign(slot_.size(), {0, 0});
  gfree_.clock();      // last cycle's frees become allocatable
  if (cfg_.late_names) {
    // N-b: a slot's reserve refills first from the budget's free units.
    for (unsigned si = 0; si != res_left_.size(); ++si)
      while (res_left_[si] < cfg_.late_reserve && budgetFree() - long(resAvail()) >= 1 &&
             (cfg_.inject_late_reserve_seen || lateRoom(true))) {
        ++res_left_[si];
        lateSync();
        count("late.reserve_refill");
      }
    // (b): a plain load outstanding past the MLC-miss threshold returns its
    // unit (the cmpl_hint MLC-miss report's stand-in).
    unsigned rets = 0;   // OA 540: this cycle's threshold rewrites
    if (cfg_.late_names == 2 || cfg_.late_names == 4)
      for (unsigned si = 0; si != slot_.size(); ++si)
        for (RobEntry &r : slot_[si].rob) {
          // OA 547 (mode 4): a load still nameless holds no unit to return.
          if (cfg_.late_names == 4 && r.valid && r.alloc_gpr && late_name_[lateKey(r.pnew)] && !r.late_ret) continue;
          if (!r.late_inelig && !r.squashed && !r.late_ret && r.at_miu && !r.miu_done &&
              now_ > r.miu_at + cfg_.demote_mlc_miss && latePlain(r, true, false) && !latePlain(r)) {
            r.late_inelig = true;
            count("late.ineligible_mask");
          }
          if (cfg_.late_zero_old && !r.late_inelig && !lateOldOk(r.pold) && !r.squashed && !r.late_ret &&
              r.at_miu && !r.miu_done && now_ > r.miu_at + cfg_.demote_mlc_miss) {
            if (latePlain(r, false)) { r.late_inelig = true; count("late.ineligible_old"); }
          }
          if (latePlain(r) && !r.squashed && !r.late_ret && r.at_miu && !r.miu_done &&
              now_ > r.miu_at + cfg_.demote_mlc_miss) {
            if (!lateCap(si)) { if (!r.late_capped) { r.late_capped = true; count("late.capped"); } continue; }
            if (cfg_.late_ret_cap && rets >= cfg_.late_ret_cap && !cfg_.inject_late_ret_cap) {
              count("late.ret_cap_hold");   // a cycle a past-threshold load waits its turn
              continue;
            }
            if (cfg_.late_ret_cap && rets >= cfg_.late_ret_cap)
              err("OA 540: %u threshold rewrites in a cycle, over late_ret_cap %u", rets + 1, cfg_.late_ret_cap);
            ++rets;
            r.late_ret = true;
            if (lateMasked(r)) err("RA-170: a late load in slot %u (p%u) has a copy half writing its rename-time name", si, r.pnew);
            lateMark(si, r.pnew);
            count("late.mlc_return");
          }
        }
    lateSync();
  }
  if (cfg_.opt_b) optbPark();
  cyc_sa_.clear();
  cyc_sf_.clear();
  cyc_rt_.clear();
  retPending();
  // release_names_lag: last cycle's held releases free their names now.
  {
    // kill_free_lag: a killed fill's, when their wait runs out.
    const auto nf = std::move(name_free_);
    name_free_.clear();
    for (NameFree f : nf) {
      if (f.wait > 1) { --f.wait; name_free_.push_back(f); continue; }
      if (f.pred) freePred(f.slot, f.name); else freeGpr(f.slot, f.name);
    }
  }
  pfree_.clock();
  rxlog_ = RxLog();
  keep_prev_.swap(keep_now_);
  keep_now_.clear();
  rel_prev_.swap(rel_now_);
  rel_now_.clear();
  slotlog_ = SlotLog();
  decq_flushed_ = 0;
  decq_freed_prev_ = decq_freed_;
  decq_freed_ = 0;
  decq_flush_prev_ = decq_flush_now_;
  decq_flush_now_ = 0;
  decq_take_prev_ = decq_take_now_;
  decq_take_now_ = 0;
  decq_slot_take_.assign(slot_.size(), 0);
  rs_prev_late_ = rs_lhold_;
  if (rs_prev_late_.size() != n_) rs_prev_late_.assign(n_, 0);
  rs_late_.assign(n_, 0);
  rs_lhold_.assign(n_, 0);
  // rs_free_lag: last cycle's frees (wlog_ is cleared below).
  rs_prev_free_.assign(n_, 0);
  for (unsigned e = 0; e != n_ && e < wlog_.rfree.size(); ++e) rs_prev_free_[e] = wlog_.rfree[e];
  rs_prev_hfree_ = rs_hfree_;
  rs_hfree_.assign(n_, 0);
  rob_late_.assign(slot_.size() * cfg_.rob_depth, 0);
  if (cfg_.fits_stale) {
    rob_prompt_prev_ = rob_prompt_;
    if (rob_prompt_prev_.size() != slot_.size() * cfg_.rob_depth) rob_prompt_prev_.assign(slot_.size() * cfg_.rob_depth, 0);
    rs_prompt_prev_[0] = rs_prompt_[0];
    rs_prompt_prev_[1] = rs_prompt_[1];
    decq_seq_prev_ = decq_seq_at_;
    decq_seq_at_ = next_decq_seq_;
  }
  rob_prompt_.assign(slot_.size() * cfg_.rob_depth, 0);
  rob_freed_now_.assign(slot_.size(), 0);
  for (unsigned c = 0; c != 2; ++c) {
    rs_late_prev2_[c] = rs_late_prev_[c];
    rs_free_prev_[c] = rs_free_now_[c];
    rs_pcnt_prev_[c] = std::min(rs_free_now_[c], std::min(rs_prompt_[c], cfg_.ren_free_cap));
    rs_late_prev_[c] = rs_free_now_[c] - std::min(rs_free_now_[c], std::min(rs_prompt_[c], cfg_.ren_free_cap));
    rs_free_now_[c] = 0;
  }
  rs_prompt_[0] = rs_prompt_[1] = 0;
  for (auto *v : {&wlog_.grant, &wlog_.kind, &wlog_.cls, &wlog_.done, &wlog_.cmpl, &wlog_.stop, &wlog_.miss, &wlog_.fin,
                 &wlog_.replay, &wlog_.conf, &wlog_.sqcf, &wlog_.hop_iss, &wlog_.hop_msd, &wlog_.hop_new, &wlog_.cf_iss, &wlog_.cf_fin, &wlog_.cf_prod,
                 &wlog_.rfree, &wlog_.hfree, &wlog_.sel_valid, &wlog_.sel_elig, &wlog_.sel_iss, &wlog_.sel_rq, &wlog_.sel_gnt,
                 &wlog_.sel_ready, &wlog_.sel_conf, &wlog_.sel_slot, &wlog_.sel_copy, &wlog_.sel_chas,
                 &wlog_.sel_cand, &wlog_.sel_grant, &wlog_.sel_ret, &wlog_.sel_brk, &wlog_.sel_hold})
    v->assign(n_, 0);
  wlog_.sel_res.assign(n_, 0);
  // OA-644 (A): ooe_rs counts a confirmation from its flops, so an entry
  // the squash frees in a cycle it confirms in is a confirmation's free
  // (prompt to rename). Its sources are judged as the cycle began, before
  // this cycle's frees clear their columns.
  rs_srcok_.assign(n_, 1);
  for (unsigned e = 0; e != n_; ++e)
    for (unsigned j = 0; j != n_ && rs_srcok_[e]; ++j)
      if ((cell(e, j) & 1) && !rs_[j].confirmed) rs_srcok_[e] = 0;
  wlog_.sel_cidx.assign(n_, 0);
  wlog_.sel_busy = wlog_.sel_block = 0;
  wlog_.sel_cok = 0xF;
  wlog_.sel_cret = 0;
  wlog_.sel_rsv = 0xF;
  wlog_.sel_live = false;
  wlog_.sel_mig = false;
  wlog_.ralloc.clear();
  wlog_.hop_live = false;
  wlog_.hop_dep.clear();
  wlog_.cf_dep.clear();
  // OA 629 (rat_restore_after_retire): ooe_rat applies a squash an edge
  // after its cycle, so a retirement of its slot in that cycle or the next
  // would still be in flight. Counted, not acted on (the model applies both
  // at once); CCV_OOE_RAR=1 prints each meeting.
  {
    unsigned retm = 0;
    for (const auto &r : rlog_.ret) retm |= 1u << r.slot;
    const unsigned meet = (rlog_.squash | rar_sq_) & retm;
    if (meet) {
      ++rar_meets_;
      static const bool rar_print = std::getenv("CCV_OOE_RAR") != nullptr;
      if (rar_print) std::fprintf(stderr, "ooe rat_restore_after_retire: cycle %llu slots 0x%x\n",
                                  (unsigned long long)now_, meet);
    }
    rar_sq_ = rlog_.squash;
  }
  rlog_ = RatLog();
  roblog_ = RobLog();
  golog_ = GoLog();
  // OI-425 (OA 704): each warp's reports on ccv_ooe_syu_bar leave in its
  // program order (tid order), a monitor arm before a younger mwait.
  for (const Bar &b : out.bars) {
    uint64_t &last = bar_last_tid_[b.warp % kWarpIds];
    if (b.tid && last && b.tid < last)
      err("OI-425: warp %u's bar report (kind %u, tid %llu) leaves after a younger one (tid %llu)", b.warp, b.kind,
          (unsigned long long)b.tid, (unsigned long long)last);
    if (b.tid > last) last = b.tid;
  }
  out.clear();
  retired.clear();
  // rob_retire_lag: the registered pick acts now, before any squash or kill
  // (it is older than any flush target, OA 420 (2)).
  {
    const auto due = std::move(ret_defer_);
    ret_defer_.clear();
    for (const auto &f : due) f();
  }
  // sq_free_late (OA 633 (A)): last cycle's branch squash frees its RS
  // entries now, at the squash's own point, before this cycle's select.
  if (!sq_free_due_.empty()) {
    const auto due = std::move(sq_free_due_);
    sq_free_due_.clear();
    for (unsigned e : due) {
      rs_[e].sq_pend = false;
      rsFree(e);
    }
    count("squash.rs_free_late", due.size());
  }
  squashDue();
  // resolve_lag: branches whose resolution is due, oldest first per slot,
  // in the phase a same-cycle resolution has.
  if (cfg_.resolve_lag)
    for (unsigned si = 0; si != slot_.size(); ++si) {
      Slot &x = slot_[si];
      for (unsigned k = 0; k < x.count; ++k) {
        const unsigned i = (x.head + k) % cfg_.rob_depth;
        RobEntry &r = x.rob[i];
        if (r.valid && r.res_pend && !r.squashed && now_ >= r.res_at) completeNow(si, i);
      }
    }
  takeCompletions();   // dones, completions: complete, resolve, squash
  advanceWakes();      // timed wakes, L1 miss cancel, copy landing, confirm, free
  control();           // RAU's alloc and demote, kill, barrier release
  retire();
  select();
  memopCreditsNext();  // MA-5: ooe_sched's credit flag for the next cycle
  // OA 593: the decode queue full with no entry leaving it, in a row (its
  // drift report, held below DRAIN_BOUND).
  {
    const uint64_t gone = next_decq_seq_ - decq_.size();
    decq_stuck_ = decqHeld() >= cfg_.decq && gone == decq_gone_ ? decq_stuck_ + 1 : 0;
    decq_gone_ = gone;
    uint64_t &m = counters["decq.full_nofree_max"];
    if (decq_stuck_ > m) { m = decq_stuck_; ev("decq_stuck_max", 0, m); }
    if (cfg_.decq_stuck_max && decq_stuck_ == uint64_t(cfg_.decq_stuck_max) + 1) {
      count("decq.stuck_late");
      ev("decq_stuck_late", 0, decq_stuck_);
      err("OA 593: the decode queue full with none leaving for %llu cycles, over decq_stuck_max %u",
          (unsigned long long)decq_stuck_, cfg_.decq_stuck_max);
    }
  }
  // Payload read (OA-1): what select granted leaves on the channels a cycle
  // later, so this cycle's grants wait and last cycle's go out.
  if (cfg_.payload_stages) {
    std::swap(out.issues, held_issues_);
    std::swap(out.memops, held_memops_);
  }
  // OA-618 (3): nothing of a killed warp leaves OOE after its kill's cycle
  // until it is launched again (a memop selected the cycle before leaves in
  // the kill's own cycle, beside it, under MIU's kill mask).
  if (killed_ && !cfg_.inject_kill_discard)
    for (const Memop &m : out.memops) {
      const unsigned w = m.warp % kWarpIds;
      const auto &ka = killed_atoms_[w];
      if ((killed_ >> w & 1u) && now_ > killed_at_[w] && m.mem_op != 0xF &&
          std::find(ka.begin(), ka.end(), m.rob_tag) != ka.end())
        count("kill.atomic_step_out");   // V-70: its pass keeps its steps
      else if ((killed_ >> w & 1u) && now_ > killed_at_[w])
        err("OA-618: warp %u's %s (op %u, row %u, rob tag %u) leaves OOE at %llu, after its kill at %llu", m.warp,
            m.mem_op == 0xF ? "discard" : "memop", m.mem_op, m.row, m.rob_tag, (unsigned long long)now_,
            (unsigned long long)killed_at_[w]);
    }
  // cw_rename_gap: a change this cycle before rename (a retire's, a
  // restore-allocate's) counts from now, as one after it does.
  if (cw_prev_.size() == slot_.size()) {
    if (cw_at_.size() != slot_.size()) cw_at_.assign(slot_.size(), -1);
    for (unsigned si = 0; si != slot_.size(); ++si)
      if (!((cw_preset_ >> si) & 1u) && !std::equal(cw_prev_[si].begin(), cw_prev_[si].end(), slot_[si].cw.begin()))
        cw_at_[si] = int64_t(now_);
  }
  rename();            // the decode queue; uop() refills it after the clock
  // OA 540: rename's names and the cycle's late fills share its GPR ports.
  if (cfg_.late_fill_steal && ren_tot_[2] - late_stolen_ + late_fills_now_ > cfg_.rename_width)
    err("OA 540: rename took %u names and %u late fills popped, over rename_width %u",
        ren_tot_[2] - late_stolen_, late_fills_now_, cfg_.rename_width);
  // The committed width tables after the cycle, for rename_tb (AR-24 (d)).
  rlog_.cw.resize(slot_.size());
  for (unsigned si = 0; si != slot_.size(); ++si) {
    if (cw_prev_.size() != slot_.size()) cw_prev_.assign(slot_.size(), {});
    for (unsigned a = 0; a != kArchGprs; ++a) rlog_.cw[si][a] = slot_[si].cw[a];
    if (rlog_.cw[si] != cw_prev_[si]) {
      rlog_.cw_changed |= 1u << si;
      if (cw_at_.size() != slot_.size()) cw_at_.assign(slot_.size(), -1);
      if (!((cw_preset_ >> si) & 1u)) cw_at_[si] = int64_t(now_);
    }
    cw_prev_[si] = rlog_.cw[si];
  }
  cw_preset_ = 0;
  sendRedirect();
  mapQueueStep();
  readyRegister();
  requestRegister();
  namePressureStats();
  if (check_invariants) checkInvariants();
}

/// TI 361 / AR 315-316 / OA 378: what holds the names when they are scarce,
/// sampled at each cycle's end. rename.frag: the rows owned by a slot with
/// fewer than all their sections live (sectioned), per cycle as a histogram
/// and its peak. gpr_held_by_memop: the GPR names (rows, sectioned) written
/// by memory ops still in flight (allocated, not complete), likewise.
void Core::namePressureStats() {
  if (cfg_.sectioned && kPos_ > 1) {
    const uint8_t full = uint8_t((1u << kPos_) - 1);
    unsigned frag = 0;
    for (unsigned r = 0; r != rowOwner_.size(); ++r)
      if (rowOwner_[r] && (rowSec_[r] & full) != full) ++frag;
    ++histograms["rename.frag"][frag];
    uint64_t &pk = counters["rename.frag.peak"];
    pk = std::max<uint64_t>(pk, frag);
  }
  unsigned held = 0;
  for (const Slot &s : slot_)
    for (const RobEntry &r : s.rob)
      if (r.valid && !r.squashed && r.is_mem && r.alloc_gpr && !r.complete) ++held;
  ++histograms["gpr_held_by_memop"][held];
  uint64_t &pk = counters["gpr_held_by_memop.peak"];
  pk = std::max<uint64_t>(pk, held);
}

bool Core::busy() const {
  if (!decq_.empty() || !redirects_.empty() || free_mask_ || free_held_ || !restore_q_.empty() || !restore_pend_.empty() ||
      !commits_.empty() || !discards_.empty() || !held_issues_.empty() ||
      !held_memops_.empty())
    return true;
  for (const Slot &s : slot_) {
    if (s.count || s.lra_out) return true;
    for (const RobEntry &r : s.rob) if (r.valid) return true;
  }
  return false;
}

std::vector<unsigned> Core::committedGprMap(unsigned warp) const {
  const int s = slotOf(warp);
  if (s < 0) return std::vector<unsigned>(kArchGprs, zeroName());
  return std::vector<unsigned>(slot_[s].crat.begin(), slot_[s].crat.end());
}

std::array<unsigned, kArchPreds> Core::committedPredMap(unsigned warp) const {
  std::array<unsigned, kArchPreds> m;
  m.fill(cfg_.pred_zero);
  const int s = slotOf(warp);
  if (s >= 0) m = slot_[s].cprat;
  return m;
}

// ---- free lists, floors and ceilings (A-26, A-34, A-39, A-40) ------------------------

bool Core::gprAllowed(unsigned slot, unsigned n) const {
  return gAvail() >= n && gprReserved(slot, n);
}

/// The slot's ceiling, and every other slot's reservation, with n more
/// taken: the floors (A-26, A-34), whatever the candidate buffer holds.
bool Core::gprReserved(unsigned slot, unsigned n, bool in_flight) const {
  const Slot &s = slot_[slot];
  if (s.held_gpr + n > kArchGprs + cfg_.ren_ceil) return false;
  const size_t ready = in_flight ? gfree_.size() : gfree_.ready();
  // Under fits_stale 6 rename's allowance holds the floors (OA's rev 138).
  if (ren_floors_in_share_) return ready >= n;
  // Every other tier-1 slot, occupied or not, keeps its architectural 16
  // plus its floor reserved: free registers must still cover them.
  unsigned owed = 0;
  for (unsigned v = 0; v != slot_.size(); ++v)
    if (v != slot) {
      const unsigned want = kArchGprs + cfg_.ren_floor;
      owed += slot_[v].held_gpr < want ? want - slot_[v].held_gpr : 0;
    }
  return ready >= n + owed;
}

bool Core::predAllowed(unsigned slot, unsigned n) const {
  return pAvail() >= n && predReserved(slot, n);
}

bool Core::predReserved(unsigned slot, unsigned n, bool in_flight) const {
  const Slot &s = slot_[slot];
  if (s.held_pred + n > kArchPreds + cfg_.pred_ren_ceil) return false;
  const size_t ready = in_flight ? pfree_.size() : pfree_.ready();
  if (ren_floors_in_share_) return ready >= n;
  unsigned owed = 0;
  for (unsigned v = 0; v != slot_.size(); ++v)
    if (v != slot) {
      const unsigned want = kArchPreds + cfg_.pred_ren_floor;
      owed += slot_[v].held_pred < want ? want - slot_[v].held_pred : 0;
    }
  return ready >= n + owed;
}

/// A slot's floor still unspent (A-26, A-34): its architectural registers
/// plus its floor, less what it holds.
unsigned Core::unmetFloor(unsigned slot, bool pred) const {
  const unsigned want = pred ? kArchPreds + cfg_.pred_ren_floor : kArchGprs + cfg_.ren_floor;
  const unsigned held = heldSeen(slot, pred);
  return held < want ? want - held : 0;
}

/// Held as rename's register sees it (OI-75 (b), OA's rev 216): held_late
/// cycles of frees behind, the free list's registered count by owner and
/// held's own register.
unsigned Core::heldSeen(unsigned slot, bool pred) const {
  const Slot &s = slot_[slot];
  unsigned h = pred ? s.held_pred : s.held_gpr;
  if (slot < fr_now_.size()) {
    if (cfg_.held_late >= 1) h += fr_now_[slot][pred];
    if (cfg_.held_late >= 2) h += fr_prev_[slot][pred];
    if (cfg_.held_late >= 3 && slot < fr_prev2_.size()) h += fr_prev2_[slot][pred];
  }
  return h;
}

/// The floors owed as rename's pool register forms them (OI-74 (iii), OA's
/// rev 216): from held before last cycle's takes, which reach the counters a
/// cycle late. Never fewer than floorsOwed's, so the pool only shrinks.
unsigned Core::floorsOwedLag(bool pred) const {
  unsigned owed = 0;
  for (unsigned v = 0; v != slot_.size(); ++v) {
    const unsigned want = pred ? kArchPreds + cfg_.pred_ren_floor : kArchGprs + cfg_.ren_floor;
    unsigned h = heldSeen(v, pred);
    const unsigned took = v < ceil_names_prev_.size() ? ceil_names_prev_[v][pred ? 1 : 0] : 0;
    h -= std::min(h, took);
    owed += h < want ? want - h : 0;
  }
  return owed;
}

/// Every tier-1 slot's unspent floor, occupied or not.
unsigned Core::floorsOwed(bool pred) const {
  unsigned owed = 0;
  for (unsigned v = 0; v != slot_.size(); ++v) owed += unmetFloor(v, pred);
  return owed;
}

unsigned Core::allocGpr(unsigned slot) {
  if (cfg_.sectioned) return allocSlice(slot, 0, 0);
  const unsigned p = gTake();
  if (gowner_[p]) err("V-03: GPR p%u allocated while slot %u owns it", p, gowner_[p] - 1);
  gowner_[p] = uint8_t(slot + 1);
  ++slot_[slot].held_gpr;
  if (gever_[p]) ev("reg_reuse", slot_[slot].warp, p);
  gever_[p] = 1;
  return p;
}

/// Sectioned allocation (OI-29). A 32-bit register takes a free row. A
/// narrow one takes its sections at the wanted position in a row its slot
/// already owns, else a free row; failing both, another position in an
/// owned row (its footprint then widens, but it does not wait).
unsigned Core::planSlice(unsigned slot, unsigned w, unsigned &pos, bool allow_row) {
  cand_row_ = kNoRow;
  if (w == 0) { pos = 0; return allow_row && gAvail() ? 1 : 2; }
  const unsigned step = w == 1 ? 2 : 1;
  pos = w == 1 ? (pos & 2u) : (pos & 3u);
  if (cfg_.cand) {
    // The candidates as the group started, less the rows it took one of.
    auto ok = [&](unsigned p) {
      const unsigned r = cand_[slot][candKind(w, p)];
      return r != kNoRow && !row_claim_[r];
    };
    auto take = [&](unsigned p) {
      const unsigned r = cand_[slot][candKind(w, p)];
      if (rowOwner_[r] != slot + 1 || (rowSec_[r] & secMask(w, p)))
        err("OI-29: slot %u's candidate row %u at position %u is not free", slot, r, p);
      cand_row_ = r;
      pos = p;
      return 0u;
    };
    auto other = [&]() {
      for (unsigned k = step; k < 4; k += step)
        if (ok((pos + k) & 3u)) return true;
      return false;
    };
    auto otherTake = [&]() {
      for (unsigned k = step; k < 4; k += step)
        if (ok((pos + k) & 3u)) return take((pos + k) & 3u);
      return 2u;
    };
    if (ok(pos)) return take(pos);
    // A conflict in the group takes the next position (AR-15); no
    // candidate at all, a fresh row.
    const bool conflict = !cfg_.cand_indep && cand_[slot][candKind(w, pos)] != kNoRow;
    if (conflict && other()) return otherTake();
    if (allow_row && gAvail()) return 1;
    return otherTake();
  }
  auto partial = [&](unsigned p) {
    const unsigned m = secMask(w, p);
    for (unsigned row = 0; row != cfg_.phys_regs; ++row)
      if (rowOwner_[row] == slot + 1 && !(rowSec_[row] & m)) return true;
    return false;
  };
  if (partial(pos)) return 0;
  if (allow_row && gAvail()) return 1;
  for (unsigned k = step; k < 4; k += step) {
    const unsigned p = (pos + k) & 3u;
    if (partial(p)) { pos = p; return 0; }
  }
  return 2;
}

unsigned Core::allocSlice(unsigned slot, unsigned w, unsigned pos, bool own_row) {
  unsigned want = pos;
  // own_row: restore-allocate's, a fresh row at the parked position (TI-25).
  const unsigned plan = own_row ? (gprAllowed(slot, 1) ? 1u : 2u) : planSlice(slot, w, want, gprAllowed(slot, 1));
  if (plan == 2) { err("V-04: no slice for slot %u at width %u", slot, w); return zeroName(); }
  const unsigned m = secMask(w, want);
  unsigned row = cfg_.phys_regs;
  if (plan == 0 && cfg_.cand) {
    row = cand_row_;
    row_claim_[row] = 1;
    // cand_return: the row the go's count took, given back.
    if (cfg_.cand_return && gAvail()) {
      const unsigned rr = gTake();
      cand_ret_.push_back(rr);
      ret_owner_[rr] = uint8_t(slot + 1);
      ++slot_[slot].held_gpr;
      count("place.row_returned");
    }
  } else if (plan == 0) {
    for (unsigned r = 0; r != cfg_.phys_regs && row == cfg_.phys_regs; ++r)
      if (rowOwner_[r] == slot + 1 && !(rowSec_[r] & m)) row = r;
  } else {
    row = gTake();
    if (rowOwner_[row]) err("V-03: row %u allocated while slot %u owns it", row, rowOwner_[row] - 1);
    rowOwner_[row] = uint8_t(slot + 1);
    ++slot_[slot].held_gpr;
  }
  // TI-851: a write into a row another live register of the warp holds
  // sections of (narrow registers sharing a row; coverage bin row_shared).
  if (rowSec_[row] & ~m & 0xFu) {
    count("place.row_shared");
    ev("row_shared", slot_[slot].warp, row);
  }
  rowSec_[row] = uint8_t(rowSec_[row] | m);
  row_alloc_[row] = uint8_t(row_alloc_[row] | m);
  cyc_sa_.push_back({row, m, slot});
  const unsigned p = row * kPos_ + want;
  gw_[p] = uint8_t(w);
  if (gever_[p]) ev("reg_reuse", slot_[slot].warp, p);
  gever_[p] = 1;
  if (!own_row && want != (w == 1 ? (pos & 2u) : (pos & 3u))) count("place.fallback_position");
  return p;
}

/// ret_late: last cycle's emptied and returned rows join the pool now,
/// leaving their slots' held counts.
void Core::retPending() {
  // Last cycle's deferred frees first, as the retire stage's: their rows,
  // emptied, return next cycle.
  const auto defer = std::move(free_defer_);
  free_defer_.clear();
  const auto pend = std::move(ret_pend_);
  ret_pend_.clear();
  for (const auto &d : defer) freeGpr(d.first, d.second);
  for (unsigned r : pend) {
    const unsigned si = ret_owner_[r] - 1u;
    ret_owner_[r] = 0;
    if (si < slot_.size()) --slot_[si].held_gpr;
    if (si < fr_now_.size()) ++fr_now_[si][0];
    if (!gfree_.free(r)) err("V-01: row %u freed twice", r);
    lateUnfilledFree(r);   // N-b: a late row's index is back only now
  }
}

/// A slot's candidate of a kind: the lowest row it owns with the kind's
/// sections free, over the live sections sec (the RTL's find-first, over
/// the free list's owner and section bits).
unsigned Core::candFind(unsigned slot, unsigned kind, const std::vector<uint8_t> &sec) const {
  const unsigned m = kind >= 4 ? 3u << (2 * (kind - 4)) : 1u << kind;
  for (unsigned r = 0; r != cfg_.phys_regs; ++r)
    if (sec[r] && rowOwner_[r] == slot + 1 && !(sec[r] & m)) return r;
  return kNoRow;
}

/// The candidates a rename group starts from. cand 1: found on the state
/// now. cand 2: ooe_freelist's registered find, over every free so far but
/// without last cycle's allocations (Rename 2's, which reach the section
/// bits a cycle on), and void in a row last cycle allocated in.
void Core::candStart() {
  if (!cfg_.sectioned) return;
  if (!cfg_.cand) {
    // The search form keeps no candidates, but ret_late's deferred frees
    // read the last group's allocations, so they still turn over.
    row_alloc_prev_ = row_alloc_;
    std::fill(row_alloc_.begin(), row_alloc_.end(), 0);
    return;
  }
  for (unsigned r : cand_ret_) {
    cyc_rt_.push_back(r);
    if (cfg_.ret_late) { ret_pend_.push_back(r); continue; }   // returned next cycle
    const unsigned si = ret_owner_[r] - 1u;
    ret_owner_[r] = 0;
    --slot_[si].held_gpr;
    if (si < fr_now_.size()) ++fr_now_[si][0];
    if (!gfree_.free(r)) err("V-01: returned row %u freed twice", r);
  }
  cand_ret_.clear();
  std::fill(row_claim_.begin(), row_claim_.end(), 0);
  grp_written_prev_ = grp_written_;
  grp_written_prev_.resize(slot_.size(), 0);
  grp_written_.assign(slot_.size(), 0);
  // cand 2: the find without the last cand_lag groups' allocations, and
  // void in their rows.
  std::vector<uint8_t> recent(cfg_.phys_regs, 0);
  if (cfg_.cand == 2)
    for (unsigned r = 0; r != cfg_.phys_regs; ++r)
      recent[r] = uint8_t(row_alloc_[r] | (cfg_.cand_lag >= 2 ? row_alloc_prev_[r] : 0));
  std::vector<uint8_t> sec = rowSec_;
  for (unsigned r = 0; r != cfg_.phys_regs; ++r) sec[r] = uint8_t(sec[r] & ~recent[r]);
  cand_sec_ = sec;
  for (unsigned si = 0; si != slot_.size(); ++si)
    for (unsigned k = 0; k != 6; ++k) {
      const unsigned r = candFind(si, k, sec);
      cand_[si][k] = r != kNoRow && recent[r] ? kNoRow : r;
      // cand_home: only the home position's two kinds are kept.
      if (cfg_.cand_home && k != (si & 3u) && k != 4 + (si & 1u)) cand_[si][k] = kNoRow;
    }
  row_alloc_prev_ = row_alloc_;
  std::fill(row_alloc_.begin(), row_alloc_.end(), 0);
}

/// Where a narrow destination goes (AR-15, OA-14): a merged op's old
/// destination's position; else an existing narrow source's, never a
/// third; else the warp's home position (place: slot index, 0, or the
/// slot's rotating counter).
unsigned Core::placePos(unsigned slot, const Uop &u, bool merge) const {
  const unsigned w = dstWidth(slot, u);
  if (!cfg_.sectioned || w == 0) return 0;
  const Slot &s = slot_[slot];
  auto align = [&](unsigned p) { return w == 1 ? (p & 2u) : (p & 3u); };
  // cand_indep: a register written earlier in the group is not seen.
  auto unseen = [&](unsigned a) {
    if (!cfg_.cand || !cfg_.cand_indep || slot >= grp_written_.size()) return false;
    const unsigned wr = grp_written_[slot] | (cfg_.cand_indep_pend && slot < grp_written_prev_.size() ? grp_written_prev_[slot] : 0u);
    return ((wr >> (a & 15)) & 1u) != 0;
  };
  // A register's width as rename has it: its committed width (the table
  // the issue's codes come from), not its name's. They differ only where an
  // atomic wrote it, as a whole row (OI-81: the RTL keeps no width a name).
  auto width = [&](unsigned a, unsigned n) { return cfg_.cand ? unsigned(s.cw[a & 15]) : nameWidth(n); };
  const unsigned old = s.rat[u.dst & 15];
  if (merge && !unseen(u.dst) && !isZeroName(old) && width(u.dst, old) == w) return align(namePos(old));
  for (unsigned i = 0; i != 3; ++i) {
    if (!((u.shape.gpr_reads >> i) & 1u) || unseen(u.src[i])) continue;
    const unsigned n = s.rat[u.src[i] & 15];
    if (!isZeroName(n) && width(u.src[i], n) != 0) return align(namePos(n));
  }
  const unsigned home = cfg_.place == 1   ? 0
                        : cfg_.place == 2 ? s.home_ctr
                        : cfg_.place == 3 ? s.home_ctr + slot
                        : cfg_.place == 4 ? slot + (u.dst & 15)
                                          : slot;
  return w == 1 ? (home % 2) * 2 : home % 4;
}

/// A memop's data register: a load's destination; a store's first source,
/// src_arch[0], which is its data, the base and index following it
/// (ccv_dec_ooe_uop; TI, AR-24 (d)).
unsigned Core::dataName(const RobEntry &r) const {
  if (r.alloc_gpr) return r.pnew;
  return (r.u.shape.gpr_reads & 1u) ? r.psrc[0] : zeroName();
}

/// Its width code (AR-24 (d)), at rename.
unsigned Core::dataWidth(const RobEntry &r) const {
  if (r.alloc_gpr) return r.wdst;
  return (r.u.shape.gpr_reads & 1u) ? r.wsrc[0] : 0;
}

/// A memop's footprint (V-63; RA 266, OA 722): the sections of its data,
/// base and index (the zero register adds none), all four pipes if none.
/// OI-33's data-only footprint left a narrow memop's base outside it.
/// A predicate transfer (ld.pred, st.pred; TI-36): a memop with no GPR
/// data, its predicate the data. Read from the uop's fields, not its opcode,
/// as ooe_ren2 reads them: a memop writing a predicate and no GPR, or one
/// reading its predicate as data. dataName() takes a store's src[0] for its
/// data, which for st.pred is the base.
bool Core::isPxfer(const RobEntry &r) const {
  return r.is_mem && ((r.alloc_pred && !r.alloc_gpr) || r.u.shape.pdata);
}

/// MA 653 (OA 736): MIU pairs every memop's address on its lowest pipe, so a
/// memop with no GPR data holds all four pipes and P0 is always its own,
/// whatever its base's sections. Fences and the LOCAL forms (no base) were
/// all four already; ld.pred and st.pred with a base widen here.
unsigned Core::memopFoot(const RobEntry &r) const {
  if (isPxfer(r) && !cfg_.inject_pxfer_narrow) return 0xFu;
  unsigned m = sectionsOf(dataName(r));
  if (!cfg_.inject_memop_data_foot)
    for (unsigned i = 0; i != 3; ++i)
      if ((r.u.shape.gpr_reads >> i) & 1u) m |= sectionsOf(r.psrc[i]);
  return m ? m : 0xFu;
}

/// An entry's resources (OI-31, OI-33, AR-12). A memop takes the MIU pipes
/// of its footprint (memopFoot); an op RCU executes, or a
/// warp-collective or predicate op, takes R; a lane op takes the union of
/// its operands' sections (OI-30 revised), widened to its unit's minimum.
unsigned Core::resOf(const RobEntry &r, bool copy_half, bool widen) const {
  const Uop &u = r.u;
  const SchedAttr &a = u.attr;
  if (r.is_mem && !copy_half) return memopFoot(r) << 5;
  if (!copy_half && (a.exec_rcu || u.shape.exit || u.cause)) return 1u << 4;
  const unsigned fm = copy_half ? 1 : cfg_.foot_min[a.bypass_group & 7];
  if (!fm) return 1u << 4;
  unsigned m = 0;
  if (r.alloc_gpr) m |= sectionsOf(r.pnew);
  if (copy_half) {
    m |= sectionsOf(r.pold);
  } else {
    for (unsigned i = 0; i != 3; ++i)
      if ((u.shape.gpr_reads >> i) & 1u) m |= sectionsOf(r.psrc[i]);
    if (r.merge && r.alloc_gpr) m |= sectionsOf(r.pold);
  }
  if (!m) m = 1;                       // no GPR operand: section 0
  if (cfg_.inject_narrow_footprint) return m & (~m + 1u);
  if (!widen) return m;                // operand spread alone (AR, OI-34)
  if (fm >= 4) m = 0xFu;
  else if (fm == 2) m |= ((m & 0x5u) << 1) | ((m & 0xAu) >> 1);
  return m;
}

unsigned Core::resEntry(unsigned e, bool widen) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  if (!x.atom) return resOf(r, x.copy, widen);
  // An atomic's steps: A1 and A3 the MIU pipes of their data, T and N; A2
  // the lane sections of T, N and its operands.
  auto pipes = [&](unsigned p) { const unsigned m = sectionsOf(p); return (m ? m : 0xFu) << 5; };
  if (x.atom == 1) return pipes(r.atom_t);
  if (x.atom == 3) return pipes(r.ptmp_n);
  unsigned m = sectionsOf(r.atom_t) | sectionsOf(r.ptmp_n);
  for (unsigned i = 1; i != 3; ++i)
    if ((r.u.shape.gpr_reads >> i) & 1u) m |= sectionsOf(r.psrc[i]);
  if (!m) m = 1;
  const unsigned fm = cfg_.foot_min[Config::kGrpInt];
  if (!widen || !fm) return m;
  if (fm >= 4) m = 0xFu;
  else if (fm == 2) m |= ((m & 0x5u) << 1) | ((m & 0xAu) >> 1);
  return m;
}

unsigned Core::allocPred(unsigned slot, unsigned arch) {
  if (!cfg_.rename_preds) return cfg_.pred_window(slot_[slot].warp, arch);
  const unsigned p = pTake();
  if (powner_[p]) err("V-03: predicate pp%u allocated while slot %u owns it", p, powner_[p] - 1);
  powner_[p] = uint8_t(slot + 1);
  ++slot_[slot].held_pred;
  return p;
}

void Core::freeGpr(unsigned slot, unsigned p) {
  if (isZeroName(p)) return;                // never freed (A-64)
  // OA 527: a name whose load retired at acceptance is written at its fill;
  // a retiring overwrite's free of it waits for that.
  if (cfg_.load_retire_at_accept && !cfg_.inject_lra_free_early && lraPending(slot, p)) {
    lra_defer_.push_back({slot, p});
    count("lra.free_deferred");
    return;
  }
  if (cfg_.sectioned) {
    // A slice frees its sections; its row returns to the pool when its last
    // live section frees (OI-29).
    const unsigned row = nameRow(p);
    if (row >= cfg_.phys_regs) { err("V-29: free of GPR %u outside the pool", p); return; }
    if (rowOwner_[row] != slot + 1) {
      err("V-62: slot %u frees p%u in row %u, owned by %d", slot, p, row, int(rowOwner_[row]) - 1);
      return;
    }
    const unsigned m = sectionsOf(p);
    if ((rowSec_[row] & m) != m) { err("V-01: GPR p%u freed twice", p); return; }
    if (cfg_.ret_late && (row_alloc_[row] & m)) {
      // Allocated by the last group: freed next cycle (retPending).
      for (const auto &d : free_defer_)
        if (d.second == p) { err("V-01: GPR p%u freed twice", p); return; }
      free_defer_.push_back({slot, p});
      return;
    }
    rowSec_[row] = uint8_t(rowSec_[row] & ~m);
    cyc_sf_.push_back({row, m, slot});
    // N-b, sectioned: a late row holds one full-width slice, so its free
    // empties the row; its index returns, the budget unchanged (under
    // ret_late when the row returns, in retPending).
    if (!rowSec_[row] && !cfg_.ret_late) lateUnfilledFree(row);
    if (!rowSec_[row] && cfg_.ret_late) {
      // Returned next cycle (retPending), its slot holding it until then.
      rowOwner_[row] = 0;
      ret_owner_[row] = uint8_t(slot + 1);
      ret_pend_.push_back(row);
    } else if (!rowSec_[row]) {
      rowOwner_[row] = 0;
      --slot_[slot].held_gpr;
      if (slot < fr_now_.size()) ++fr_now_[slot][0];
      if (gfree_.takenNow(row)) err("OI-58: row %u freed in the cycle it was allocated (ooe_freelist)", row);
      if (!gfree_.free(row)) err("V-01: row %u freed twice", row);
    }
    return;
  }
  if (p >= cfg_.phys_regs) { err("V-29: free of GPR %u outside the pool", p); return; }
  if (gowner_[p] != slot + 1) {
    err("V-01: slot %u frees GPR p%u, owned by %d", slot, p, int(gowner_[p]) - 1);
    return;
  }
  gowner_[p] = 0;
  --slot_[slot].held_gpr;
  if (slot < fr_now_.size()) ++fr_now_[slot][0];
  if (gfree_.takenNow(p)) err("OI-58: GPR p%u freed in the cycle it was allocated (ooe_freelist)", p);
  if (!gfree_.free(p)) err("V-01: GPR p%u freed twice", p);
  // N-b: a late name freed unfilled (discard, redirect, kill) held no unit:
  // the index returns, the budget is unchanged.
  lateUnfilledFree(p);
}

/// N-b: a late name freed unfilled (discard, redirect, kill) held no unit.
// ---- OA 535 option B's stand-in (Config::opt_b) --------------------------------------

void Core::optbMark(const RobEntry &r, int d) {
  auto bump = [&](std::vector<uint16_t> &v, unsigned p) {
    if (p >= v.size()) return;
    if (d < 0 && !v[p]) { err("OA 535: name %u unbuffered twice", p); return; }
    v[p] = uint16_t(v[p] + d);
  };
  if (r.alloc_gpr && !isZeroName(r.pnew)) bump(gbuf_, r.pnew);
  if (r.u.pred_we && r.ppnew != cfg_.pred_zero) bump(pbuf_, r.ppnew);
}

/// A source buffered: addDeps's reads of a main entry.
bool Core::optbHeld(const RobEntry &r) const {
  const Uop &u = r.u;
  auto g = [&](unsigned p) { return !isZeroName(p) && p < gbuf_.size() && gbuf_[p]; };
  auto q = [&](unsigned p) { return p != cfg_.pred_zero && p < pbuf_.size() && pbuf_[p]; };
  for (unsigned i = 0; i != 3; ++i)
    if (((u.shape.gpr_reads >> i) & 1u) && g(r.psrc[i])) return true;
  if (r.merge && r.alloc_gpr && !r.copy && g(r.pold)) return true;
  // A masked load's copy half reads the old names (addDeps' copy_half).
  if (r.copy && ((r.alloc_gpr && g(r.pold)) || (u.pred_we && r.alloc_pred && q(r.ppold)) ||
                 (u.shape.guard && q(r.ppguard))))
    return true;
  if ((u.shape.guard || u.shape.pdata) && q(r.ppguard)) return true;
  if (u.shape.pred_logic && !cfg_.inject_pq_no_dep && (q(r.pq[0]) || q(r.pq[1]))) return true;
  if (u.pred_we && r.merge && !(r.copy && r.is_mem) && q(r.ppold)) return true;
  return false;
}

bool Core::optbReads(unsigned si, const Uop &u, bool merge, bool copy, bool wgpr, bool mem) const {
  if (cfg_.inject_optb_unmarked) return false;
  const Slot &s = slot_[si];
  RobEntry r;
  r.u = u;
  r.merge = merge;
  r.copy = copy;
  r.alloc_gpr = wgpr;
  r.is_mem = mem;
  r.alloc_pred = u.pred_we;
  for (unsigned i = 0; i != 3; ++i) r.psrc[i] = s.rat[u.src[i] & 15];
  r.pold = s.rat[u.dst & 15];
  r.ppguard = s.prat[u.pred_guard & 3];
  r.ppold = s.prat[u.pred_dst & 3];
  if (u.shape.pred_logic) {
    r.pq[0] = s.prat[u.imm & 3];
    r.pq[1] = s.prat[(u.imm >> 3) & 3];
  }
  return optbHeld(r);
}

/// The miss: a plain load past demote_mlc_miss frees its RS_MIU row and
/// column, and its waiters, transitively, move to the buffer.
void Core::optbPark() {
  for (unsigned si = 0; si != slot_.size(); ++si)
    for (unsigned idx = 0; idx != cfg_.rob_depth; ++idx) {
      RobEntry &r = slot_[si].rob[idx];
      if (!r.valid || r.squashed || r.optb_park || r.optb_blk || !r.is_load || r.atomic || r.copy || !r.at_miu ||
          r.miu_done || now_ <= r.miu_at + cfg_.demote_mlc_miss)
        continue;
      if (r.rs_copy != kNoEntry || r.rs_a2 != kNoEntry || r.rs_a3 != kNoEntry || r.u.pred_we ||
          r.u.attr.pair_first || r.u.attr.pair_second)
        continue;
      const unsigned e = r.rs_main;
      if (e == kNoEntry || !rs_[e].valid || !rs_[e].issued || rs_[e].spec || rs_[e].late || rs_[e].lra) continue;
      std::vector<unsigned> set{e};
      std::vector<char> in(n_, 0);
      in[e] = 1;
      for (size_t k = 0; k != set.size(); ++k)
        for (unsigned i = 0; i != n_; ++i)
          if (!in[i] && rs_[i].valid && (cell(i, set[k]) & 1)) {
            in[i] = 1;
            set.push_back(i);
          }
      bool ok = true;
      for (size_t k = 1; k != set.size() && ok; ++k) {
        const RsEntry &x = rs_[set[k]];
        const RobEntry &q = robOf(x);
        ok = !x.issued && !x.copy && !x.atom && !x.lra && !q.squashed && !q.atomic && q.rs_main == set[k] &&
             q.rs_copy == kNoEntry && q.rs_a2 == kNoEntry && q.rs_a3 == kNoEntry && !q.u.attr.pair_first &&
             !q.u.attr.pair_second && !q.u.attr.serial;
        // RH oa536: memops issue in program order and hold younger memops
        // only from RS, so a memop never leaves RS for the buffer; a chain
        // with one keeps its load's row.
        if (ok && q.is_mem && !cfg_.inject_optb_mem) { ok = false; count("optb.blocked_mem"); }
      }
      if (!ok || optb_q_.size() + set.size() - 1 > cfg_.opt_b) {
        r.optb_blk = true;
        count(ok ? "optb.blocked_full" : "optb.blocked");
        continue;
      }
      std::sort(set.begin() + 1, set.end(), [&](unsigned a, unsigned b) { return rs_[a].age < rs_[b].age; });
      r.optb_park = true;
      optbMark(r, 1);
      count("optb.park");
      ++histograms["optb.moved_per_park"][set.size() - 1];
      for (size_t k = 1; k != set.size(); ++k) {
        RobEntry &q = robOf(rs_[set[k]]);
        q.optb_buf = true;
        optb_q_.push_back({rs_[set[k]].slot, rs_[set[k]].rob, q.seq});
        optbMark(q, 1);
        count("optb.moved");
      }
      for (unsigned i : set) rsFree(i);
    }
}

/// Oldest first, each buffered entry no buffered name holds takes an RS
/// row on rename's ports, ahead of the take.
void Core::optbReinsert() {
  ++histograms["optb.depth"][optb_q_.size()];
  std::vector<OptbEnt> keep;
  // Under fits_stale 6 the go admits this cycle against allowances split
  // last cycle; the buffer takes only RS rows no allowance holds.
  unsigned room[2] = {~0u, ~0u};
  if (cfg_.fits_stale == 6 && share_reg_.size() == slot_.size()) {
    const RenCredits rc = renCredits();
    const bool one = cfg_.rename_one_warp == 1;
    for (unsigned r = 0; r != 2; ++r) {
      unsigned adm = 0;
      for (unsigned si = 0; si != slot_.size(); ++si)
        adm = one ? std::max(adm, share_reg_[si][r]) : adm + share_reg_[si][r];
      adm = std::min(adm, cfg_.rename_width);
      room[r] = rc.c[r] - std::min(adm, rc.c[r]);
    }
  }
  for (const OptbEnt &b : optb_q_) {
    RobEntry &q = slot_[b.slot].rob[b.idx];
    if (!q.valid || q.seq != b.seq || !q.optb_buf) continue;   // squashed
    if (q.is_mem && !cfg_.inject_optb_mem) err("OA 535: memop tag %u in the buffer", tagOf(b.slot, b.idx));
    if (optbHeld(q)) { keep.push_back(b); continue; }
    const unsigned c = q.is_mem ? 1 : 0;
    if (ren_tot_[c] >= cfg_.rename_width) { count("optb.reinsert_ports"); keep.push_back(b); continue; }
    if (!room[c]) { count("optb.reinsert_held"); keep.push_back(b); continue; }
    const unsigned e = rsAlloc(c ? RsCls::kMiu : RsCls::kRcu, b.slot, b.idx, false);
    if (e == kNoEntry) { count("optb.reinsert_full"); keep.push_back(b); continue; }
    ++ren_tot_[c];
    if (room[c] != ~0u) --room[c];
    q.rs_main = e;
    rs_[e].produces = q.alloc_gpr || q.u.pred_we;
    addDeps(e, q, false);
    if (cfg_.sectioned) rs_[e].res = resEntry(e);
    if (q.alloc_gpr) gprod_[q.pnew] = {e, kNoEntry};
    if (q.u.pred_we) pprod_[q.ppnew] = {e, kNoEntry};
    q.optb_buf = false;
    optbMark(q, -1);
    count("optb.reinsert");
  }
  optb_q_.swap(keep);
}

void Core::optbDrop(RobEntry &r) {
  if (r.optb_buf) { optbMark(r, -1); r.optb_buf = false; count("optb.squashed"); }
  if (r.optb_park) { optbMark(r, -1); r.optb_park = false; }
}

void Core::lateUnfilledFree(unsigned k) {
  if (late_name_.size() > k && late_name_[k]) {
    --late_slot_n_[late_name_[k] - 1];
    late_name_[k] = 0;
    if (!cfg_.inject_late_leak) {
      --late_n_;
      // Its index reaches rename's counted credit only once the free list
      // and rename's held lag have passed it (held_late), so the hold keeps
      // it until then: the credit never dips under last cycle's allowances.
      const unsigned lag = cfg_.held_late >= 3 ? 3 : cfg_.held_late >= 2 ? 2 : 1;
      if (!cfg_.inject_late_unfilled_now) late_unf_.push_back(now_ + lag);
    }
    count("late.freed_unfilled");
  }
  lateSync();
}

// ---- N-b: late name allocation (OA 531/532) -------------------------------------------

/// Rename sees the budget less the reserve units the slots hold now:
/// min(raw free, budget free) - (reserve left). A fill from a reserve takes
/// a unit rename never saw, so rename's credit is unchanged; the refill
/// takes a unit rename saw, so it waits for one no go allowance holds
/// (lateRoom; RH's rh-oa532 fits_stale 6 CHECK, where a used reserve left
/// the counted credit below the allowances split the cycle before).
void Core::lateSync() {
  if (!cfg_.late_names) return;
  const unsigned x = cfg_.phys_regs - cfg_.name_budget;
  while (!late_unf_.empty() && late_unf_.front() <= now_) late_unf_.pop_front();
  const unsigned n = late_n_ + unsigned(late_unf_.size());   // an unfilled free not yet counted
  gfree_.setHold((x > n ? x - n : 0) + (cfg_.inject_late_reserve_seen ? lateR() : resAvail()));
}

void Core::lateMark(unsigned slot, unsigned p) {
  const unsigned k = lateKey(p);
  if (late_name_[k]) return;
  late_name_[k] = uint8_t(slot + 1);
  ++late_slot_n_[slot];
  ++late_n_;
  lateSync();
}

/// The cap: a load may go late only while its slot's reserve left covers
/// every unfilled late load of the slot, so each reaches the head with a
/// unit for it there.
bool Core::lateCap(unsigned slot) const {
  if (cfg_.inject_late_uncapped || cfg_.late_zero_old) return true;
  return slot < late_slot_n_.size() && late_slot_n_[slot] < res_left_[slot];
}

/// The fill takes its unit; false when it must wait.
bool Core::lateTake(unsigned p) {
  const unsigned k = lateKey(p);
  if (!late_name_[k]) return true;
  --late_slot_n_[late_name_[k] - 1];
  late_name_[k] = 0;
  --late_n_;
  lateSync();
  return true;
}

/// A unit leaves the budget outside rename (a fill, a reserve refill) only
/// if no rename allowance holds it: under fits_stale 6 rename admits this
/// cycle against allowances split from last cycle's credit, which must
/// still cover them (the pool only shrinks by rename's own takes).
bool Core::lateRoom(bool refill) const {
  const unsigned x = cfg_.phys_regs - cfg_.name_budget;
  if (cfg_.fits_stale != 6 || (!refill && x < late_n_) || cfg_.inject_late_promised) return true;   // the hold is unchanged
  unsigned adm = 0;
  const bool one = cfg_.rename_one_warp == 1;
  for (const auto &a : share_reg_) adm = one ? std::max(adm, a[2]) : adm + a[2];
  adm = std::min(adm, cfg_.rename_width);
  // And never a unit a slot's floor still owes: the go gives each warp its
  // unspent floor whatever the pool, so the credit must keep covering every
  // one after the allowances' takes (rh-oa532: a fill took the last unit
  // under an unspent floor).
  unsigned owed = 0;
  for (const Slot &v : slot_) {
    const unsigned want = kArchGprs + cfg_.ren_floor;
    owed += v.held_gpr < want ? want - v.held_gpr : 0;
  }
  if (cfg_.inject_late_room_no_floor) owed = 0;
  return renCredits().c[2] > adm + owed;   // an allowance's take may leave a floor owed
}

/// A plain GPR load: not atomic, copy, predicate or pair (OA 531 (a)), and
/// with a full mask and no guard (RA-170).
bool Core::latePlain(const RobEntry &r, bool old_rule, bool mask_rule) const {
  return r.valid && r.is_load && r.alloc_gpr && !r.atomic && !r.copy && !r.u.pred_we && !r.u.attr.pair_first &&
         !r.u.attr.pair_second && r.ptmp_t == kNoEntry && r.ptmp_n == kNoEntry && !isZeroName(r.pnew) &&
         lateWide(r.pnew) && (!old_rule || lateOldOk(r.pold)) &&
         (!mask_rule || cfg_.inject_late_masked || !lateMasked(r));
}

/// OA 536/537: under the zero-old-name arm a load may go late only if
/// retiring its overwrite frees a whole unit: its old name is neither the
/// zero name nor a slice of a shared row.
bool Core::lateOldOk(unsigned pold) const {
  if (!cfg_.late_zero_old || cfg_.inject_late_zero_old) return true;
  return !isZeroName(pold) && (cfg_.inject_late_narrow_old || lateWide(pold));
}

/// Sectioned: only a full-width slice may be late. It fills its row, so no
/// other name shares the row's unit and the row is the late unit.
bool Core::lateWide(unsigned p) const {
  return !cfg_.sectioned || (nameRow(p) < cfg_.phys_regs && sectionsOf(p) == 0xFu);
}

/// A completion of a late load takes a budget unit for its fill, or waits
/// in OOE's capture. The general units first; the slot's reserve only for
/// its ROB head (OA 532: a non-head taker deadlocks behind a late head).
bool Core::lateGate(const Cmpl &c) {
  if (!cfg_.late_names) return true;
  unsigned s;
  bool lra = false;
  RobEntry *r = cmplRob(c.rob_tag, c.rs_idx, &s, &lra);
  if (!r || r->squashed || !r->alloc_gpr || c.status) return true;
  // OA 546: a nameless load's data waits for its unit, then its late pass.
  if (r->late_pass_at) {
    if (now_ < r->late_pass_at) return false;
    r->late_pass_at = 0;
    if (cfg_.late_pass_rule && r->late_fill_at) {
      counters["late.pass_lat_sum"] += now_ - r->late_fill_at;
      r->late_fill_at = 0;
      if (!r->nameless) return true;
    }
    r->nameless = false;
    counters["late.nameless_lat_sum"] += now_ - r->late_arr;
    if (r->late_hit) counters["late.nameless_hit_lat_sum"] += now_ - r->late_arr;
    return true;
  }
  if (!late_name_[lateKey(r->pnew)]) return true;
  if (cfg_.late_pass_rule && !r->late_fill_at) r->late_fill_at = now_;
  if (r->nameless && !r->late_arr) {
    r->late_arr = now_;
    r->late_hit = r->rs_main != kNoEntry && rs_[r->rs_main].valid &&
                  (rs_[r->rs_main].spec || rs_[r->rs_main].issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl == now_);
    if (r->late_hit) count("late.nameless_hit");
  }
  if (cfg_.late_fill_cap && late_fills_now_ >= cfg_.late_fill_cap) {
    if (!cfg_.inject_late_fill_cap) {
      count("late.fill_cap_hold");   // a cycle a fill waits for the one broadcast
      return false;
    }
    err("OA 540: %u late fills in a cycle, over late_fill_cap %u", late_fills_now_ + 1, cfg_.late_fill_cap);
  }
  const unsigned idx = c.rob_tag & ((1u << ccv::prov::kWRobIdx) - 1);
  const long bf = budgetFree();
  if (bf - long(cfg_.inject_late_reserve_seen ? lateR() : resAvail()) >= 1 && lateRoom()) {
    count("late.fill_general");
  } else if (bf >= 1 && s < res_left_.size() && res_left_[s] &&
             ((slot_[s].count && slot_[s].head == idx) || cfg_.inject_late_nonhead_reserve)) {
    --res_left_[s];
    count("late.fill_reserve");
  } else {
    count("late.fill_stall");   // a cycle a fill waits
    if (!r->late_stalled) { r->late_stalled = true; count("late.fill_stalled_loads"); }
    return false;
  }
  ++histograms["late.fill_wait"][r->late_stalled ? 1 : 0];
  const bool took = lateTake(r->pnew);
  if (took) ++late_fills_now_;
  if (took && cfg_.late_pass_rule) {
    // OA 549: named by the fill (its unit free then): fill + 2, DCU's answer
    // carries the data; named after it: the name + 15, an L1 re-read.
    const bool named = !r->late_stalled;
    count(named ? "late.pass_named" : "late.pass_name_late");
    r->late_pass_at = now_ + (named ? cfg_.late_pass_named : cfg_.late_pass_name);
    if (r->late_pass_at == now_) { r->late_pass_at = 0; r->late_fill_at = 0; r->nameless = false; return true; }
    return false;
  }
  if (took && r->nameless) {
    r->late_pass_at = now_ + (cfg_.late_pass_lat ? cfg_.late_pass_lat : cfg_.lat_l1_cmpl);
    return false;
  }
  return took;
}

void Core::freePred(unsigned slot, unsigned p) {
  if (!cfg_.rename_preds || p == cfg_.pred_zero) return;
  if (p >= cfg_.pred_regs) { err("V-29: free of predicate %u outside the pool", p); return; }
  if (powner_[p] != slot + 1) {
    err("V-02: slot %u frees predicate pp%u, owned by %d", slot, p, int(powner_[p]) - 1);
    return;
  }
  powner_[p] = 0;
  --slot_[slot].held_pred;
  if (slot < fr_now_.size()) ++fr_now_[slot][1];
  if (pfree_.takenNow(p)) err("OI-58: predicate pp%u freed in the cycle it was allocated (ooe_freelist)", p);
  if (!pfree_.free(p)) err("V-02: predicate pp%u freed twice", p);
}

// ---- reservation stations and the dependency matrix (A-62, A-73) ---------------------

unsigned Core::rsAlloc(RsCls c, unsigned slot, unsigned rob, bool copy) {
  const unsigned lo = c == RsCls::kRcu ? 0 : cfg_.rs_rcu;
  const unsigned hi = c == RsCls::kRcu ? cfg_.rs_rcu : n_;
  // First fit, same-edge reuse included: the RS's own rule (OI-43), which
  // TI-19 leaves alone. Only rename's go counts this cycle's late frees as
  // held, and it has already checked there is room without them.
  for (unsigned e = lo; e != hi; ++e)
    if ((!rs_[e].valid || (cfg_.inject_lra_rs_take && rs_[e].lra)) && (cfg_.rs_same_edge || !wlog_.rfree[e]) && !(cfg_.rs_free_lag && !cfg_.inject_rs_free1 && e < rs_prev_free_.size() && rs_prev_free_[e]) &&
        !(cfg_.rs_late_lag && e < rs_prev_late_.size() && rs_prev_late_[e]) &&   // L1's late hold (ooe_rs tk_nx)
        !((cfg_.cmpl_split & 8) && e < rs_prev_hfree_.size() && rs_prev_hfree_[e])) {
      // OA 613: a load retired at acceptance keeps its RS entry (and its rob
      // tag there) until its data lands; no allocation may take it.
      if (rs_[e].lra || lra_rob_[e].valid)
        err("OA 613: RS entry %u allocated while it holds a load retired at acceptance (tag %u)", e, lra_rob_[e].lra_tag);
      // OA 650: no entry is allocated before free+2 (rs_free_lag; control free1).
      if (cfg_.rs_free_lag && e < rs_prev_free_.size() && rs_prev_free_[e])
        err("OA 650: RS entry %u allocated a cycle after its free (rs_free_lag)", e);
      if (rs_[e].valid) --slot_[rs_[e].slot].rs_held;   // only under the control
      rs_[e] = RsEntry();
      rs_[e].valid = true;
      rs_[e].cls = c;
      rs_[e].slot = slot;
      rs_[e].rob = rob;
      rs_[e].copy = copy;
      rs_[e].age = next_age_++;
      rs_[e].eligible_at = now_ + cfg_.rename_stages;
      wlog_.ralloc.push_back(e);
      for (unsigned j = 0; j != n_; ++j) {
        cell(e, j) = 0;
        woff_[size_t(e) * n_ + j] = kLateOff;
        cok_[size_t(e) * n_ + j] = 0;
      }
      ++slot_[slot].rs_held;
      return e;
    }
  return kNoEntry;
}

void Core::rsFree(unsigned e) {
  RsEntry &x = rs_[e];
  if (!x.valid) return;
  for (unsigned i = 0; i != n_; ++i) {   // its column: satisfied for good
    cell(i, e) = 0;
    cok_[size_t(i) * n_ + e] = 0;
  }
  for (unsigned j = 0; j != n_; ++j) cell(e, j) = 0;
  for (auto &p : gprod_) for (unsigned &q : p) if (q == e) q = kNoEntry;
  for (auto &p : pprod_) for (unsigned &q : p) if (q == e) q = kNoEntry;
  RobEntry &r = robOf(x);
  roblog_.rsf.push_back(x.lra ? r.lra_tag : tagOf(x.slot, x.rob));
  if (r.rs_main == e) r.rs_main = kNoEntry;
  if (r.rs_copy == e) r.rs_copy = kNoEntry;
  if (r.rs_a2 == e) r.rs_a2 = kNoEntry;
  if (r.rs_a3 == e) r.rs_a3 = kNoEntry;
  --slot_[x.slot].rs_held;
  x.valid = false;
  const unsigned c = e < cfg_.rs_rcu ? 0 : 1;
  ++rs_free_now_[c];
  // A squash's free of an entry ooe_rs confirms in this cycle (iss, its
  // sources confirmed, final or producing nothing) is that confirmation's.
  // A timed wake due this cycle is already final there: the model raises it
  // in advanceWakes, after the squash, where ooe_wake's final bit stands.
  const bool fin = x.late || (!x.on_completion && now_ + skew_ >= x.late_at);
  const bool cfnow = !free_prompt_ && x.issued && !x.confirmed && !x.stale && (!x.produces || (fin && !x.spec)) &&
                     e < rs_srcok_.size() && rs_srcok_[e];
  if (cfnow && e < wlog_.sqcf.size()) wlog_.sqcf[e] = 1;
  // ooe_wake's final bit as ooe_rs reads it this cycle (cf_fin is logged at
  // confirmPass, after this free has cleared the entry).
  if (!free_prompt_ && fin && !x.spec && e < wlog_.cf_fin.size()) wlog_.cf_fin[e] = 1;
  const bool nonprompt = cfg_.ren_credit == 1 || (cfg_.ren_credit == 2 && !(free_prompt_ || cfnow));
  if (nonprompt || (cfg_.ren_credit == 2 && rs_prompt_[c]++ >= cfg_.ren_free_cap))
    rs_late_[e] = 1;
  // rs_late_lag: ooe_rs holds only its non-prompt frees (free & ~conf) the
  // extra cycle; a prompt free over the cap is counted late but released
  // on time, which only under-counts rename's room.
  if (nonprompt) rs_lhold_[e] = 1;
  if (e < wlog_.stop.size()) wlog_.stop[e] = 1;
  if (e < wlog_.rfree.size()) wlog_.rfree[e] = 1;
}

/// Record that entry e reads physical register preg. `group` is the
/// consumer's bypass group for this use (Config::byp), or -1 for a use no
/// bypass reaches: a predicate read as guard, data or merge source (A-62).
/// The cell waits for a bypass wake only if every use it makes of the
/// producer may take that bypass (V-48), else for the full-latency wake.
void Core::dep(unsigned e, unsigned preg, bool pred, int group) {
  if (pred ? preg == cfg_.pred_zero : isZeroName(preg)) return;
  const auto &prods = pred ? pprod_[preg] : gprod_[preg];
  for (unsigned j : prods) {
    if (j == kNoEntry || !rs_[j].valid) continue;
    if (j == e) { err("V-10: entry %u depends on itself", e); continue; }
    const RsEntry &p = rs_[j];
    const RobEntry &pr = robOf(p);
    const unsigned unit = pr.u.attr.lat_class;
    uint8_t off = kLateOff;
    // Only a fixed-latency, non-cross-lane producer bypasses (A-59): never a
    // memop, a copy-only op or a unit that wakes on its done.
    if (cfg_.bypass && group >= 0 && !p.copy && !pr.is_mem && !pr.u.attr.cross_lane &&
        unit < Config::kUnits && cfg_.unitLat(unit)) {
      const unsigned b = cfg_.bypWake(unit, pr.u.attr.bypass_group, unsigned(group));
      if (b) off = uint8_t(b);
    }
    uint8_t &c = cell(e, j);
    uint8_t &w = woff_[size_t(e) * n_ + j];
    if (!(c & 1)) { c = 1; w = off; }
    else if (w != kLateOff && (off == kLateOff || off > w)) w = off;   // the later wins
  }
}

void Core::addDeps(unsigned e, const RobEntry &r, bool copy_half) {
  const Uop &u = r.u;
  // The consumer's bypass group for its GPR operands: its bypass_group; a
  // memop consumes as address calculation, since RCU sends its address and
  // data to MIU; and an op RCU executes takes no bypass (V-48).
  const int group = r.is_mem ? int(Config::kGrpAddr) : u.attr.exec_rcu ? -1 : int(u.attr.bypass_group);
  if (copy_half) {
    // The copy-only op: the old destination through a lane as merge_data,
    // under the load's guard (A-38); a predicate destination's old
    // predicate likewise (ld.pred, OA's rev 180).
    if (r.alloc_gpr) dep(e, r.pold, false, int(Config::kGrpInt));
    if (u.pred_we && r.alloc_pred) dep(e, r.ppold, true, -1);
    if (u.shape.guard) dep(e, r.ppguard, true, -1);
    return;
  }
  for (unsigned i = 0; i != 3; ++i)
    if ((u.shape.gpr_reads >> i) & 1u) dep(e, r.psrc[i], false, group);
  // The old destination is a fourth source when the write merges (A-33),
  // except for a masked load, whose copy reads it instead.
  if (r.merge && r.alloc_gpr && !r.copy) dep(e, r.pold, false, group);
  if (u.shape.guard || u.shape.pdata) dep(e, r.ppguard, true, -1);
  if (u.shape.pred_logic && !cfg_.inject_pq_no_dep) {
    dep(e, r.pq[0], true, -1);
    dep(e, r.pq[1], true, -1);
  }
  // The old predicate destination when the predicate write merges (A-43).
  // A masked load's copy reads it instead (ld.pred).
  if (u.pred_we && r.merge && !(r.copy && r.is_mem)) dep(e, r.ppold, true, -1);
}

bool Core::cellOk(unsigned i, unsigned j) const {
  if (!(cell(i, j) & 1)) return true;
  const RsEntry &p = rs_[j];
  const uint8_t w = woff_[size_t(i) * n_ + j];
  if (w == kLateOff) return p.late;
  // A bypass wake: its offset after the producer's issue, while that issue
  // stands (a cancel clears issued). dep() gives offsets only to timed
  // producers.
  return p.issued && now_ + skew_ >= p.issue_at + w;
}

unsigned Core::cellCode(unsigned i, unsigned j) const {
  const uint8_t w = woff_[size_t(i) * n_ + j];
  if (w == kLateOff) return kLateLine;
  const unsigned unit = robOf(rs_[j]).u.attr.lat_class;
  const unsigned pen = w - cfg_.fastOf(unit, robOf(rs_[j]).u.attr.bypass_group & 7u);
  for (unsigned k = 0; k != pens_.size(); ++k)
    if (pens_[k] == pen) return k;
  return kWakeLines;   // no line carries it: the structural check reports it
}

bool Core::wakeLine(unsigned j, unsigned k) const {
  const RsEntry &p = rs_[j];
  if (k == kLateLine) return p.late;
  if (k >= pens_.size() || !p.issued) return false;
  const unsigned unit = robOf(p).u.attr.lat_class;
  const unsigned f = unit < Config::kUnits ? cfg_.fastOf(unit, robOf(p).u.attr.bypass_group & 7u) : 0;
  return f && now_ + skew_ >= p.issue_at + f + pens_[k];
}

bool Core::rowReady(unsigned i) const {
  for (unsigned j = 0; j != n_; ++j)
    if (!cellOk(i, j)) return false;
  return true;
}

bool Core::rowReadyAt(unsigned i, uint64_t t) const {
  for (unsigned j = 0; j != n_; ++j) {
    if (!(cell(i, j) & 1)) continue;
    const RsEntry &p = rs_[j];
    const uint8_t w = woff_[size_t(i) * n_ + j];
    // miss_lead: the lead line's drop at the miss, known two cycles ahead.
    if (cfg_.miss_lead && p.issued && p.spec && !p.hinted &&
        t >= p.issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl)
      return false;
    // ready_rep_late: a source replayed this cycle or the last still reads
    // the timer its replay withdrew.
    const bool old = cfg_.ready_rep_late && !p.issued && p.rep_at != ~uint64_t(0) && p.rep_at + 1 >= now_;
    const bool issued = p.issued || old, late = old ? p.rep_late : p.late,
               onc = old ? p.rep_on_completion : p.on_completion;
    const uint64_t issue_at = old ? p.rep_issue_at : p.issue_at, late_at = old ? p.rep_late_at : p.late_at;
    if (w == kLateOff) {
      // The full-latency wake: raised, or its timer fires by t.
      if (!(late || (issued && !onc && t + skew_ >= late_at))) return false;
    } else if (!(issued && t + skew_ >= issue_at + w)) {
      return false;
    }
  }
  return true;
}

unsigned Core::issueRow(unsigned e) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  return r.atomic && e == r.rs_a2 ? 2u : 0u;
}

bool Core::rowHeld(unsigned e) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  // Only an issue that owes a done: an RCU op (not a copy), an atomic's A2,
  // a memop's RCU done under memop_rcu_done.
  const bool owes = !x.copy && (x.cls == RsCls::kRcu || cfg_.memop_rcu_done || (r.atomic && e == r.rs_a2));
  return owes && !cfg_.inject_row_no_hold && r.owed_row[issueRow(e)] >= 3;
}

bool Core::requestNext(unsigned e) const {
  const RsEntry &x = rs_[e];
  // Issued as ooe_wake holds it after this edge: this cycle's own grants
  // reach it from the grant register at the next (the register masks them).
  // req_rows_late: and a replay of this cycle at the next (ooe_rs and
  // ooe_wake take it while ooe_sched is a cycle on).
  // req_rows_late: issued as ooe_sched forms it, ooe_wake's bits as they
  // stood two cycles ago with the grant register, less the replays those
  // and the held misses give (req_ise_).
  const bool issued = cfg_.req_rows_late && e < req_ise_.size() ? bool(req_ise_[e]) : x.issued && !req_gnt_now_[e];
  // copy_conf_late: ooe_sched sees a source's confirmation a cycle after
  // the model's select would (OI-45), so a copy requests a cycle later.
  const bool conf = rowConfirmed(e) && (!cfg_.copy_conf_late || (e < row_conf_prev_.size() && row_conf_prev_[e]));
  if (cfg_.req_rows_late && e < req_row_q_[1].size()) {
    const uint8_t old = req_row_q_[1][e];
    const bool touched = (req_row_q_[0][e] & 8) || wlog_.rfree[e] ||
                         std::count(wlog_.ralloc.begin(), wlog_.ralloc.end(), e);
    if (touched) {
      // A copy reads the row as ooe_sched holds it: the matrix then, less
      // this cycle's confirmations.
      bool empty = true;
      for (unsigned j = 0; j != n_ && empty && x.copy; ++j)
        empty = !(req_dep_q_[1].size() == size_t(n_) * n_ && req_dep_q_[1][size_t(e) * n_ + j] && !req_cnf_[j]);
      return (old & 1) && !(e < req_ise_.size() && req_ise_[e]) &&
             (slot_[x.slot].st == WarpState::kActive || atomFinishing(x)) && (!x.copy || empty);
    }
  }
  return x.valid && !issued && (slot_[x.slot].st == WarpState::kActive || atomFinishing(x)) &&
         (!x.copy || conf);
}

/// The request register (OA's response OI-53), as ooe_sched builds it: an
/// enable from its own flops only (CG-5). A grant's not-issued fall is
/// captured at the edge after the grant register holds it (the grant
/// register masks select until then). Anything else (warp active, a copy's
/// confirmation, a replay's return, a row written) is captured one edge
/// late, by the flop of "the register differs from its next value and this
/// edge does not capture it". A late
/// rise costs a cycle at most; a late fall is safe: a warp leaves Active
/// only by a squash of all its entries, and select reads ooe_rs's valid and
/// past-rename bit live, so a row freed and written again on one edge
/// never requests on its last occupant's bit.
void Core::requestRegister() {
  if (!cfg_.req_reg) return;
  bool gany = false;
  for (unsigned e = 0; e != n_; ++e) gany = gany || req_gnt_q_[e];
  // The stop lead (ooe_sched's flop of OI-50's replay rule, which the
  // ready register's enable takes too): this cycle's hop on time.
  bool stop = false;
  for (unsigned e = 0; e != n_ && e < wlog_.replay.size(); ++e) stop = stop || wlog_.replay[e];
  // req_rows_late: ooe_sched's stop lead, registered last cycle.
  bool stop_pred = false;
  if (cfg_.req_rows_late) stop = req_stop_q_;
  // req_alloc_lead: a row written at the last edge enters at this one
  // (ooe_sched's registered allocation lead on the request enable, OI-45).
  // req_rows_late: the lead comes a cycle later, with the row.
  if (cfg_.req_rows_late && req_row_q_[1].size() == n_ && req_dep_q_[1].size() == size_t(n_) * n_) {
    std::vector<uint8_t> isg(n_);
    for (unsigned j = 0; j != n_; ++j) isg[j] = (req_row_q_[1][j] & 2) || (j < req_gnt_q_.size() && req_gnt_q_[j]);
    req_ise_.assign(n_, 0);
    for (unsigned i = 0; i != n_; ++i) {
      if (!isg[i]) continue;
      bool rep = false;
      for (unsigned j = 0; j != n_ && !rep; ++j)
        rep = req_dep_q_[1][size_t(i) * n_ + j] && (!(req_row_q_[1][j] & 2) || (req_row_q_[1][j] & 16));
      req_ise_[i] = !rep;
    }
    // The stop lead ooe_sched registers for the next edge: the replay rule
    // over issued less these replays, the matrix less this cycle's
    // confirmations, and the held misses with the miss pulses (ooe_wake's
    // pulse is a cycle ahead of its held miss: last cycle's).
    std::vector<uint8_t> &cnf = req_cnf_;
    cnf.assign(n_, 0);
    for (unsigned i = 0; i != n_; ++i) {
      bool empty = true;
      for (unsigned j = 0; j != n_ && empty; ++j) empty = !req_dep_q_[1][size_t(i) * n_ + j];
      const uint8_t o = req_row_q_[1][i];
      // ooe_wake's final bits are a cycle nearer than ooe_rs's rows, a
      // squash's free reaching them a cycle after.
      cnf[i] = isg[i] && empty && ((req_row_q_[0][i] & 64) || !(o & 128));
    }
    bool pred = false;
    for (unsigned i = 0; i != n_ && !pred; ++i) {
      if (!req_ise_[i]) continue;
      for (unsigned j = 0; j != n_ && !pred; ++j)
        pred = req_dep_q_[1][size_t(i) * n_ + j] && !cnf[j] &&
               (!req_ise_[j] || (req_row_q_[1][j] & 16) || (req_row_q_[0][j] & 32));
    }
    stop_pred = pred;
  }
  const bool alc = cfg_.req_rows_late ? req_alloc_q2_ : req_alloc_q_;
  const bool en = req_lead_q_ || gany || stop || (cfg_.req_alloc_lead && alc);
  bool diff = false;
  for (unsigned e = 0; e != n_; ++e) {
    const bool d = requestNext(e);
    diff = diff || (!en && d != bool(req_q_[e]));
    if (en) req_q_[e] = d;
  }
  req_lead_q_ = diff;
  req_alloc_q2_ = req_alloc_q_;
  req_stop_q_ = stop_pred;
  req_alloc_q_ = !wlog_.ralloc.empty();
  req_row_q_[1].swap(req_row_q_[0]);
  req_row_q_[0].resize(n_);
  for (unsigned e = 0; e != n_; ++e)
    req_row_q_[0][e] = uint8_t(rs_[e].valid | (rs_[e].valid && rs_[e].issued) << 1 |
                               (rs_[e].valid && rowConfirmed(e)) << 2 | (wlog_.rfree[e] ? 8 : 0) |
                               (rs_[e].valid && rs_[e].msd) << 4 | (e < wlog_.miss.size() && wlog_.miss[e]) << 5 |
                               ((rs_[e].valid || wlog_.rfree[e]) && rs_[e].issued && rs_[e].late && !rs_[e].spec) << 6 |
                               (rs_[e].valid && rs_[e].produces) << 7);
  for (unsigned e : wlog_.ralloc) req_row_q_[0][e] |= 8;
  req_dep_q_[1].swap(req_dep_q_[0]);
  req_dep_q_[0].resize(size_t(n_) * n_);
  for (size_t k = 0; k != req_dep_q_[0].size(); ++k) req_dep_q_[0][k] = cell_[k] & 1;
  row_conf_prev_.resize(n_);
  for (unsigned e = 0; e != n_; ++e) row_conf_prev_[e] = rs_[e].valid && rowConfirmed(e);
  req_gnt_q_.swap(req_gnt_now_);
  std::fill(req_gnt_now_.begin(), req_gnt_now_.end(), 0);
}

bool Core::lineAt(unsigned j, unsigned k, uint64_t t) const {
  const RsEntry &p = rs_[j];
  if (k == kLateLine) return p.late || (p.issued && !p.on_completion && t + skew_ >= p.late_at);
  if (k >= pens_.size() || !p.issued) return false;
  const unsigned unit = robOf(p).u.attr.lat_class;
  const unsigned f = unit < Config::kUnits ? cfg_.fastOf(unit, robOf(p).u.attr.bypass_group & 7u) : 0;
  return f && t + skew_ >= p.issue_at + f + pens_[k];
}

/// The ready register (OA's responses OI-51, OI-53, OI-54; V-73). It
/// captures each row's lines as they will stand next cycle (rowReadyNext),
/// at every edge after which any line or row it reads changes, and holds
/// otherwise. Its enable is ooe_sched's flop of the leads: ooe_wake's
/// timers (and completions, which raise lines by timer) and its miss
/// checks, ooe_sched's own OR of the replay rule over its iss, dep and msd
/// inputs, and the allocation grant. Here a change the timers did not
/// predict a cycle ago (a stop, a miss) is captured on its own edge, as
/// those leads give it.
void Core::readyRegister() {
  if (!cfg_.ready_reg) return;
  constexpr unsigned W = kWakeLines;
  bool timer = false, event = false;
  for (unsigned j = 0; j != n_ && !timer; ++j)
    for (unsigned k = 0; k != W && !timer; ++k)
      if (lineAt(j, k, now_ + 2) != lineAt(j, k, now_ + 1)) timer = true;
  if (row_pred_.size() != n_) row_pred_.assign(n_, 0);
  std::vector<uint8_t> pred(n_);
  for (unsigned e = 0; e != n_; ++e) {
    if (row_pred_live_ && rs_[e].valid && rowReadyNext(e) != bool(row_pred_[e])) event = true;
    pred[e] = rowReadyAt(e, now_ + 2);
    // A row the timers change implies a line that changes, where every
    // offset has its line (wakeLinesFit); the unit tests' wider bypass
    // tables have offsets no line carries.
    if (rs_[e].valid && bool(pred[e]) != rowReadyNext(e)) timer = true;
  }
  const bool alloc = !wlog_.ralloc.empty() && !cfg_.inject_no_alloc_lead;
  const bool late = cfg_.inject_late_event;
  if (ready_lead_q_ || (event && !late)) {
    for (unsigned e = 0; e != n_; ++e) ready_q_[e] = rs_[e].valid && rowReadyNext(e);
  } else if (!late) {
    // V-73: the register holds only when nothing it reads has changed.
    for (unsigned e = 0; e != n_; ++e)
      if (rs_[e].valid && rs_[e].eligible_at <= now_ + 1 && bool(ready_q_[e]) != rowReadyNext(e))
        err("V-73: entry %u's ready register holds %d with no lead to capture %d", e, int(ready_q_[e]),
            int(rowReadyNext(e)));
  }
  ready_lead_q_ = timer || alloc || (late && event);
  row_pred_.swap(pred);
  row_pred_live_ = true;
}

bool Core::rowConfirmed(unsigned i) const {
  for (unsigned j = 0; j != n_; ++j)
    if ((cell(i, j) & 1) && !rs_[j].confirmed) return false;
  return true;
}

// ---- wake, cancel, confirm ---------------------------------------------------------------

std::pair<uint8_t, uint8_t> Core::wakeKindClass(unsigned e) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  const SchedAttr &a = r.u.attr;
  if (x.copy) return {kWakeCopy, uint8_t(a.lat_class)};
  if (x.atom == 2) return {kWakeTimed, uint8_t(kLatClsLane)};
  if (r.is_mem)
    return {cfg_.l1_spec && r.is_load && a.lat_class == kLatClsL1 && r.u.space == 0 ? kWakeSpec : kWakeMem,
            uint8_t(a.lat_class)};
  return {kWakeTimed, uint8_t(a.lat_class)};
}

void Core::setWakes(unsigned e) {
  RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  const SchedAttr &a = r.u.attr;
  x.late = false;
  x.spec = x.on_completion = false;
  if (e < wlog_.grant.size()) {
    const auto kc = wakeKindClass(e);
    wlog_.grant[e] = 1;
    wlog_.kind[e] = kc.first;
    wlog_.cls[e] = kc.second;
  }
  if (x.copy) {
    x.late_at = now_ + cfg_.lat_lane;     // a lane op; no done (A-38)
    return;
  }
  if (x.atom == 2) {
    // An atomic's lane op: N at the lane latency, for A3 (AR-21).
    x.late_at = now_ + cfg_.unitLat(kLatClsLane);
    return;
  }
  if (r.is_mem) {
    // Only an L1-contracted global load wakes before its completion (A-46);
    // scratchpad loads, atomics and everything past L1 wake on completion.
    if (cfg_.l1_spec && r.is_load && a.lat_class == kLatClsL1 && r.u.space == 0) {
      x.spec = true;
      x.late_at = now_ + cfg_.lat_l1_wake;
    } else {
      x.on_completion = true;
    }
    return;
  }
  // A fixed-latency unit: the full-latency wake at its latency, and its
  // bypass wakes at each cell's offset (cellOk). A unit with no latency
  // named yet -- lat_class 3, or a spare code -- wakes on its done.
  const unsigned lat = a.lat_class < Config::kUnits ? cfg_.unitLat(a.lat_class) : 0;
  if (lat) x.late_at = now_ + lat;
  else x.on_completion = true;
}

void Core::wake(unsigned e) { rs_[e].late = true; }

/// EV_WAKEUP for every operand whose wake was satisfied this cycle: the
/// dependant's RS entry and the producer's.
void Core::emitWakeups() {
  for (unsigned i = 0; i != n_; ++i) {
    if (!rs_[i].valid || rs_[i].issued) continue;
    for (unsigned j = 0; j != n_; ++j) {
      if (!(cell(i, j) & 1)) continue;
      uint8_t &k = cok_[size_t(i) * n_ + j];
      const bool ok = cellOk(i, j);
      if (ok && !k)
        ev("wakeup", slot_[rs_[i].slot].warp, i, j, robOf(rs_[i]).u.tid);
      k = ok;
    }
  }
}

/// A load missed its L1 slot: withdraw its wakes and poison everything that
/// issued on them, transitively through the matrix (A-46; V-15). Poisoned
/// entries are still in the RS -- held until confirmed -- and return to
/// Waiting; the load itself stays at MIU and wakes again on its completion.
void Core::cancel(unsigned e) {
  RsEntry &x = rs_[e];
  if (e < wlog_.miss.size()) wlog_.miss[e] = 1;
  x.late = false;
  x.spec = false;
  x.on_completion = true;
  x.msd = true;   // held until its completion: the hop sees it from the next cycle (OI-50)
  count("cancel.miss");
  // advanceWakes takes the hops, one a cycle from the next, until nothing
  // changes (OA-1: transitive cancel moves one hop per cycle; OI-50: the
  // first a cycle after the miss).
  if (!cancel_live_) cancel_depth_ = 0;
  cancel_live_ = true;
  miss_now_ = true;
}

/// One hop of transitive cancel: every issued, unconfirmed entry whose row
/// is no longer ready -- a producer it issued on has missed (msd), is not
/// issued, or was granted at the same edge as it (OI-133) -- returns to
/// Waiting. False when nothing changed. Run at the start of every cycle, as
/// ooe_confirm's level rule (OI-50).
bool Core::cancelHop() {
  // Granted at the last edge: issued, the hop's first cycle (the RTL's
  // register of the last edge's grant).
  auto fresh = [&](const RsEntry &y) { return y.valid && y.issued && !y.confirmed && y.issue_at + 1 == now_; };
  // Decide the whole hop first, so a return to Waiting in this hop does not
  // reach that entry's own dependants until the next.
  std::vector<unsigned> hop;
  for (unsigned i = 0; i != n_; ++i) {
    const RsEntry &y = rs_[i];
    if (i < wlog_.hop_iss.size()) wlog_.hop_iss[i] = y.valid && y.issued && !y.confirmed;
    if (i < wlog_.hop_msd.size()) wlog_.hop_msd[i] = y.valid && y.msd;
    if (i < wlog_.hop_new.size()) wlog_.hop_new[i] = fresh(y);
    // OI-50's rule, as the RTL decides it: an issued, unconfirmed entry
    // returns to Waiting when a producer it depends on is not issued or has
    // missed its L1 slot. A producer cancelled and granted again at the
    // same edge as its dependant (granted on the ready bit the producer's
    // first issue woke: OA-17's stale grant) is issued in the hop's first
    // cycle with it, so the hop also counts a producer granted at the
    // dependant's own edge as gone (OI-133; L1_WAKE 16 exposed it).
    // A dependant granted before such a re-grant saw the producer not
    // issued for a cycle at least, and returned then.
    if (!(y.valid && y.issued && !y.confirmed)) continue;
    const bool yf = fresh(y) && !cfg_.inject_no_cogrant;
    for (unsigned j = 0; j != n_; ++j)
      if ((cell(i, j) & 1) && (!rs_[j].issued || rs_[j].msd || (yf && fresh(rs_[j])))) {
        if (rs_[j].issued && !rs_[j].msd) count("cancel.cogrant");
        hop.push_back(i);
        break;
      }
  }
  wlog_.hop_dep.assign(size_t(n_) * n_, 0);
  for (size_t k = 0; k != wlog_.hop_dep.size(); ++k) wlog_.hop_dep[k] = cell_[k] & 1;
  wlog_.hop_live = true;
  bool changed = false;
  {
    for (unsigned i : hop) {
      RsEntry &y = rs_[i];
      // ooe_wake clocks a timer's replay on its age alone (OI-58: no stop
      // lead), so a replay must reach it before the age saturates.
      if (now_ - y.issue_at >= kWakeAgeMax)
        err("OI-58: a replay reached RS entry %u issued %llu cycles ago, past ooe_wake's age saturation (%u)", i,
            (unsigned long long)(now_ - y.issue_at), kWakeAgeMax);
      // Issued on a wake that has been withdrawn: back to Waiting.
      RobEntry &r = robOf(y);
      if (y.cls == RsCls::kMiu || y.copy) {
        err("V-17: memop entry %u was issued on an unconfirmed source", i);
        continue;
      }
      y.rep_at = now_;
      y.rep_issue_at = y.issue_at;
      y.rep_late_at = y.late_at;
      y.rep_late = y.late;
      y.rep_on_completion = y.on_completion;
      y.issued = false;
      y.late = false;
      ++y.replays;
      if (i < wlog_.stop.size()) wlog_.stop[i] = 1;
      if (i < wlog_.replay.size()) wlog_.replay[i] = 1;
      // Its done still comes, at the contracted cycle: void it (A-47). If
      // it has come already, void what it said.
      if (r.rcu_dones_owed > r.stale_dones) {
        ++r.stale_dones;
      } else if (r.rcu_done) {
        r.rcu_done = false;
        r.resolved = false;
      }
      count(y.stale ? "cancel.replay_stale" : "cancel.replay");
      y.stale = false;
      ev("cancel", slot_[y.slot].warp, i, cancel_depth_ + 1, r.u.tid);
      oev(OoeEv::kCancelReplay, slot_[y.slot].warp, i, cancel_depth_ + 1, r.u.tid);
      changed = true;
    }
  }
  if (changed) ++cancel_depth_;
  return changed;
}

/// Confirm results that can no longer be cancelled, oldest first (producers
/// are older, V-10), and free the RS entries whose sources and result are
/// confirmed (V-16).
void Core::confirmPass() {
  std::vector<unsigned> order;
  for (unsigned e = 0; e != n_; ++e)
    if (rs_[e].valid && rs_[e].issued && !rs_[e].confirmed) order.push_back(e);
  std::sort(order.begin(), order.end(),
            [&](unsigned a, unsigned b) { return rs_[a].age < rs_[b].age; });
  // One level a cycle, as ooe_confirm builds it: a source counts as
  // confirmed only if it was before this pass. Every confirmed entry is
  // freed below, clearing its column, so a consumer of one confirmed now
  // confirms from the next cycle.
  std::vector<uint8_t> was(n_);
  for (unsigned j = 0; j != n_; ++j) was[j] = rs_[j].confirmed;
  wlog_.cf_dep.assign(size_t(n_) * n_, 0);
  for (size_t k = 0; k != wlog_.cf_dep.size(); ++k) wlog_.cf_dep[k] = cell_[k] & 1;
  for (unsigned e = 0; e != n_ && e < wlog_.cf_iss.size(); ++e) {
    const RsEntry &x = rs_[e];
    wlog_.cf_iss[e] = x.valid && x.issued && !x.confirmed;
    wlog_.cf_fin[e] = wlog_.cf_fin[e] || (x.late && !x.spec);
    wlog_.cf_prod[e] = x.produces;
  }
  for (unsigned e : order) {
    RsEntry &x = rs_[e];
    bool sources = true;
    for (unsigned j = 0; j != n_ && sources; ++j)
      if ((cell(e, j) & 1) && !was[j]) sources = false;
    if (!sources) continue;
    // A grant on a stale ready bit stands on a producer that returned to
    // Waiting: the next hop must return it too, never confirm it (OA-17).
    if (x.stale && x.issued) err("OA-17: entry %u, granted on a stale ready bit, confirms", e);
    if (!x.produces) {   // nothing to wake
      x.confirmed = true;
      if (e < wlog_.conf.size()) wlog_.conf[e] = 1;
      continue;
    }
    if (x.late && !x.spec) {
      x.confirmed = true;
      if ((cfg_.cmpl_split & 8) && x.hit_at != ~0ull && x.hit_at + 1 >= now_ && e < rs_hfree_.size()) {
        rs_hfree_[e] = 1;
        if (e < wlog_.hfree.size()) wlog_.hfree[e] = 1;
        count("cmpl_split.hit_free_held");
      }
      if (e < wlog_.fin.size()) wlog_.fin[e] = 1;
      if (e < wlog_.conf.size()) wlog_.conf[e] = 1;
    }
  }
  free_prompt_ = true;   // a confirmation's free: from flops in the RTL (TI-19)
  for (unsigned e : order)
    if (rs_[e].valid && rs_[e].confirmed &&
        !(rs_[e].atom && !robOf(rs_[e]).atom_final)) {   // held across passes
      const unsigned slot = rs_[e].slot, rob = rs_[e].rob;
      if (rs_[e].lra) { lraDone(e); continue; }   // OA 527: retired already
      rsFree(e);
      complete(slot, rob);
    }
  free_prompt_ = false;
}

void Core::advanceWakes() {
  // Transitive cancel is a level, decided every cycle from the state as it
  // stands at the cycle's start (OI-50): an issued entry whose row is no
  // longer ready returns to Waiting, and so does one whose producer was
  // granted at the same edge as it (the co-grant arm, OI-133). A miss is seen from the cycle after
  // it (the hardware's FMISS, held as msd), so the first hop comes a cycle
  // after the miss, and each further hop a cycle after the last (V-59, V-67).
  const bool after_miss = miss_now_;
  miss_now_ = false;
  const bool hopped = (!cfg_.inject_shallow_cancel || after_miss) && cancelHop();
  // A completion clears a held miss at its edge, after this cycle's hop has
  // read it: the hardware's msd flop.
  for (RsEntry &x : rs_)
    if (x.msd_end) x.msd = x.msd_end = false;
  for (unsigned e = 0; e != n_; ++e) {
    RsEntry &x = rs_[e];
    if (!x.valid || !x.issued || x.on_completion) continue;
    if (now_ + skew_ >= x.late_at) wake(e);
  }
  // L1 contract: no completion at CCV_LAT_L1_CMPL is the miss (A-46, A-54).
  for (unsigned e = cfg_.rs_rcu; e != n_; ++e) {
    RsEntry &x = rs_[e];
    if (x.valid && x.issued && x.spec && now_ >= x.issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl)
      cancel(e);
  }
  // A cancel has settled once a cycle's hop changes nothing with no new
  // miss behind it.
  if (cancel_live_ && !hopped && !miss_now_) {
    ++histograms["cancel_depth"][cancel_depth_];
    cancel_live_ = false;
  }
  // Copy-only ops land at their contracted cycle and send no done (A-38).
  for (unsigned s = 0; s != slot_.size(); ++s)
    for (unsigned i = 0; i != cfg_.rob_depth; ++i) {
      RobEntry &r = slot_[s].rob[i];
      if (r.valid && r.copy_pending && now_ >= r.copy_land) {
        r.copy_pending = false;
        roblog_.cpl.push_back(tagOf(s, i));
        if (!r.squashed) complete(s, i);
      }
    }
  confirmPass();
  // Squashed entries held for an outstanding op release when it lands (V-22).
  for (unsigned s = 0; s != slot_.size(); ++s)
    for (unsigned i = 0; i != cfg_.rob_depth; ++i) {
      RobEntry &r = slot_[s].rob[i];
      if (!(r.valid && r.squashed && !outstanding(r))) continue;
      if (cfg_.defer_release_lag && !r.rel_pend) { r.rel_pend = true; r.rel_at = now_ + cfg_.defer_release_lag; }
      if (!cfg_.defer_release_lag || now_ >= r.rel_at) {
        roblog_.hrel.push_back(tagOf(s, i));
        if (hrel_now_.size() == slot_.size() * cfg_.rob_depth) hrel_now_[s * cfg_.rob_depth + i] = 1;
        releaseEntry(s, i);
      }
    }
  emitWakeups();
}

// ---- completions -------------------------------------------------------------------------

/// OA 582 (DA rev 139): the count RAU's occmo3 rule reads, saturating at
/// CCV_P_RAU_MO_THRESH; its control reports it 0.
unsigned Core::moOut(const Slot &s) const {
  if (cfg_.inject_mo_zero) return 0;
  return std::min(s.mo_out, unsigned(ccv::prov::kRauMoThresh));
}

bool Core::outstanding(const RobEntry &r) const {
  return r.rcu_dones_owed > 0 || (r.at_miu && !r.miu_done) || r.copy_pending || r.atom_pass;
}

void Core::complete(unsigned slot, unsigned idx) {
  RobEntry &r = slot_[slot].rob[idx];
  if (r.complete || r.squashed) return;
  bool c;
  if (r.u.shape.exit || r.u.cause || barNop(r.u, cfg_.inject_bar_nop_release) || hintNop(r.u, !cfg_.inject_reconv_real) || r.fault_cause == kCauseWidth || r.fault_cause == kCauseFormat ||
      r.fault_cause == kCauseBarrier) c = true;   // no-ops: faulted before or at dispatch
  else if (r.atomic) c = r.atom_final && r.miu_done && !r.copy_pending && r.rcu_dones_owed == 0;   // V-71
  else if (r.is_mem) c = r.miu_done && (!cfg_.memop_rcu_done || r.rcu_done) &&
                         !r.copy_pending && r.rcu_dones_owed == 0;
  else c = r.rcu_done && r.rcu_dones_owed == 0;
  // A ROB entry outlives its RS entries: it completes only once every one
  // is confirmed and freed, so no result it reports can still be cancelled
  // and no RS entry ever names a retired ROB slot.
  c = c && ((r.rs_main == kNoEntry && r.rs_copy == kNoEntry && r.rs_a2 == kNoEntry && r.rs_a3 == kNoEntry) ||
            cfg_.inject_complete_early);
  if (!c) return;
  // OA 617 (TI-719): a release arrive (rs_miu) completes only on MIU's
  // completion of its fence, never at allocation; a faulted one sends no
  // memop and completes as a no-op.
  if (r.u.attr.serial == kSerArrive && r.u.attr.rs_miu && !r.u.cause && !r.fault_cause && !r.miu_done)
    err("OA 617: release arrive (rob tag %u) completes with no fence completed at MIU", tagOf(slot, idx));
  r.complete = true;
  r.ret_at = now_ + cfg_.retire_lag;
  // A branch acts on its outcome only once confirmed: a resolution read
  // from a cancelled wake would squash on garbage. resolve_lag: it acts
  // that many cycles later (its squash, restore, redirect and free).
  if (r.u.attr.branch && r.resolved) {
    const bool right = r.u.pred_taken ? r.taken && (r.taken_mask == r.u.group_mask || cfg_.inject_partial_taken_ok)
                                      : !r.taken;
    if (cfg_.resolve_lag && !(cfg_.resolve_lag_wrong_only && right) && !(cfg_.resolve_lag_ret_only && !r.u.attr.ret)) { r.res_pend = true; r.res_at = now_ + cfg_.resolve_lag; }
    else resolveBranch(slot, idx);
  }
}

void Core::completeNow(unsigned slot, unsigned idx) {
  RobEntry &r = slot_[slot].rob[idx];
  r.res_pend = false;
  resolveBranch(slot, idx);
}

void Core::takeCompletions() {
  for (const Done &d : dones_) {
    unsigned s;
    RobEntry *r = byTag(d.rob_tag, &s);
    if (!r) { err("done for rob tag %u, which is not in the ROB", d.rob_tag); continue; }
    roblog_.done.push_back(d.rob_tag);
    roblog_.dpay.push_back({d.row, d.branch_taken, d.branch_mask, d.aux});
    if (r->rcu_dones_owed == 0) {
      err("done for rob tag %u, which owes none", d.rob_tag);
      continue;
    }
    --r->rcu_dones_owed;
    if (d.row < 4) {
      if (r->owed_row[d.row] == 0) err("OI-90: done for rob tag %u row %u, which has none in flight", d.rob_tag, d.row);
      else --r->owed_row[d.row];
    }
    if (r->stale_dones) { --r->stale_dones; count("done.voided"); continue; }
    if (r->squashed) { count("done.after_squash"); continue; }   // dropped (A-58)
    const unsigned idx = d.rob_tag & ((1u << ccv::prov::kWRobIdx) - 1);
    if (!r->is_mem) {
      const unsigned lc = r->u.attr.lat_class;
      const uint64_t took = now_ - (r->rcu_issue_at + cfg_.payload_stages);
      ++histograms["done_after_issue.lat" + std::to_string(lc)][took];
      // V-35, the arrival-cycle checker on ccv_rcu_ooe_done (repo Q-53).
      // A dependant issued at the contracted latency reaches RCU one issue
      // crossing later and must read the result, so RCU has written it by
      // the cycle before, and its done -- sent with the write -- lands no
      // later than issue + issue link + latency - 1 + done link. Earlier is
      // a faster RCU, which is safe; later broke the contract dependants
      // were woken on.
      if (lc < Config::kUnits && cfg_.unitLat(lc)) {
        const uint64_t lat = cfg_.unitLat(lc);
        const uint64_t bound = cfg_.issue_link + lat - 1 + cfg_.done_link;
        if (took > bound)
          err("V-35: seq %u (rob tag %u) done %llu cycles after issue; latency class %u "
              "allows %llu", uint32_t(r->u.tid) /* the uid's sequence field */, d.rob_tag,
              (unsigned long long)took, lc, (unsigned long long)bound);
      }
    }
    r->rcu_done = true;
    // No v1.9 cause originates in RCU or a lane (AR's response IS-16): a
    // done carries none.
    // A done is a completion for an RS entry that wakes on it.
    if (r->rs_main != kNoEntry && rs_[r->rs_main].valid && r->rs_main < wlog_.done.size())
      wlog_.done[r->rs_main] = 1;
    if (r->rs_main != kNoEntry && rs_[r->rs_main].valid && rs_[r->rs_main].on_completion &&
        rs_[r->rs_main].cls == RsCls::kRcu) {
      // ooe_wake takes no done: no latency class waits for one (OI-58).
      // One that did would need the RS index as a lead field on
      // ccv_rcu_ooe_done.
      err("OI-58: a done woke RS entry %u, and ooe_wake takes no done", r->rs_main);
      wake(r->rs_main);
    }
    if (r->u.attr.branch) {
      r->resolved = true;
      if (cfg_.ret_hold) {
        // OA's rev 293: a ret resolves a cycle after its done (resolve_lag
        // 1), a branch or call in its done's cycle (RCU's lead), so a branch
        // done the cycle after a ret's would resolve beside it.
        if (r->u.attr.ret) res_ret_ = now_ + 1;
        else if (res_ret_ == now_) err("ret_hold: a branch resolves beside a ret in cycle %llu", (unsigned long long)now_);
      }
      r->taken = d.branch_taken;
      r->taken_mask = d.branch_mask;
      r->ret_aux = d.aux;
    }
    // A guarded barrier's guard lanes come back on its done's branch_mask
    // (issue mask AND guard), and wait.phase's expected phases (its
    // predicate data source, O-27) on aux (TI-40, OA's rev 226): only RCU
    // reads predicates.
    if (isBarrierSer(r->u.attr.serial)) {
      if (r->u.shape.guard) r->bar_guard = d.branch_mask;
      if (r->u.shape.pdata) r->bar_phase = d.aux;
    }
    // A timed or monitored wait's operand, the lowest executing lane's rs,
    // and its guard lanes come back the same way (OI-386).
    if (isWaitSer(r->u.attr.serial)) {
      if (r->u.shape.guard && !cfg_.inject_wait_guard_drop) r->bar_guard = d.branch_mask;   // OA 686
      r->bar_phase = d.aux;
    }
    complete(s, idx);
  }
  dones_.clear();
  // cmpl_split (OI rev 300): parts deferred last cycle act now, then this
  // cycle's completions act in the parts not deferred.
  cs_due_.swap(cs_next_);
  cs_next_.clear();
  auto part = [&](const Cmpl &c, unsigned parts, unsigned late) {
    unsigned s;
    bool lra = false;
    RobEntry *r = cmplRob(c.rob_tag, c.rs_idx, &s, &lra);
    if (!r) {
      if (late && !(parts & 1)) { count("cmpl_split.rs_after_retire"); return; }
      err("completion for rob tag %u, which is not in the ROB", c.rob_tag);
      return;
    }
    const unsigned idx = c.rob_tag & ((1u << ccv::prov::kWRobIdx) - 1);
    if (parts & 1) {
      roblog_.cmpl.push_back(c.rob_tag);
      roblog_.cmplf.push_back({c.status == kCmplFault, c.cause, c.lane_mask, c.address});
      if (!r->at_miu || r->miu_done) {
        err("V-43: a second completion for rob tag %u", c.rob_tag);
        return;
      }
      // OA 610: a load retired at acceptance is never orphaned; its data lands.
      if (lra && c.status == kCmplReplay)
        err("OA 610: rob tag %u, retired at acceptance, orphaned by a discard (replay)", c.rob_tag);
      // OA 533 (MA rev 266): a load sent safe completes only ok. OA 610: one
      // still in the ROB that a demotion squashed replays like any other.
      if (r->safe && c.status != kCmplOk && !(r->squashed && c.status == kCmplReplay))
        err("OA 533: rob tag %u, sent safe, completed with status %u", c.rob_tag, c.status);
      r->miu_done = true;
      if (!r->mo_cnt || !slot_[s].mo_out) err("OA 582: a completion for rob tag %u with no memop counted out", c.rob_tag);
      else --slot_[s].mo_out;
      r->mo_cnt = false;
      if (r->optb_park) {   // OA 535 B: the fill; its waiters re-insert
        optbMark(*r, -1);
        r->optb_park = false;
        count("optb.fill");
      }
      // OA 475: the MLC trigger's split, by the completion's own mlc_miss.
      // A false demotion is a hit (or an L1 miss MLC served) held past the
      // threshold; a replay after a squash decides nothing.
      if (r->mlc_trig && c.status != kCmplReplay) {
        count(c.mlc_miss || cfg_.inject_mlc_split_all_miss ? "demote_trigger.mlc_miss.true_miss"
                                                            : "demote_trigger.mlc_miss.false_hit");
        r->mlc_trig = false;
      }
      if (r->atomic) { atomCmpl(s, idx, c); return; }
      if (c.more) err("V-72: a completion for rob tag %u, not an atomic's write, carries more", c.rob_tag);
    }
    if (r->squashed) {
      if (parts & 1) count(c.status == kCmplReplay ? "cmpl.replay_after_squash" : "cmpl.after_squash");
      return;
    }
    if (parts & 1) {
      if (c.status == kCmplReplay) err("PF-23: a replay completion for rob tag %u, which is not discarded", c.rob_tag);
      if (c.status && lra) {
        err("OA 527: rob tag %u, a load retired at acceptance, faults after it (CRU, fatal: IS-2)", c.rob_tag);
        return;
      }
      if (c.status) {
        if (!c.cause) err("a faulting completion for rob tag %u carries no cause (ISA v1.9 section 12.6)", c.rob_tag);
        r->fault = true;
        r->fault_cause = c.cause;
        r->fault_lanes = c.lane_mask;
        r->fault_addr = c.address;
        Slot &fs = slot_[s];
        if (!fs.fa_valid || robAge(fs, idx) < robAge(fs, fs.fa_idx) || cfg_.inject_fa_youngest) {
          fs.fa_valid = true;
          fs.fa_idx = idx;
          fs.fa_addr = c.address;
        }
      }
      r->mlc_miss = c.mlc_miss;
    }
    if ((parts & 2) && r->rs_main != kNoEntry && rs_[r->rs_main].valid) {
      RsEntry &x = rs_[r->rs_main];
      if (!x.issued) err("OI-58: a completion for RS entry %u, not issued", r->rs_main);
      if (r->rs_main < wlog_.cmpl.size()) wlog_.cmpl[r->rs_main] = 1;
      if (x.spec) {
        if (now_ - late != x.issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl)
          err("V-44: rob tag %u completed %llu cycles after issue; the L1 contract is %u",
              c.rob_tag, (unsigned long long)(now_ - late - x.issue_at - cfg_.payload_stages),
              cfg_.lat_l1_cmpl);
        x.spec = false;
        x.hit_at = now_;
        count("load.l1_hit");
      } else {
        if (r->is_load) count("load.past_l1");
        if (r->rs_main < wlog_.cmpl.size()) wlog_.cmpl[r->rs_main] = 2;
        x.on_completion = false;
        x.msd_end = x.msd;
        x.late_at = now_ + cfg_.cmpl_wake_delay;
        if (!cfg_.cmpl_wake_delay) wake(r->rs_main);
      }
    }
    if ((parts & 1) && !lra) complete(s, idx);
  };
  for (const auto &d : cs_due_) part(d.first, d.second, 1);
  // N-b: last cycle's held completions retry first, in arrival order, then
  // this cycle's; one finding no budget unit waits (lateGate).
  std::vector<std::pair<Cmpl, uint64_t>> in;
  late_fills_now_ = 0;
  in.swap(late_hold_);
  for (const Cmpl &c : cmpls_) in.push_back({c, now_});
  for (const auto &ci : in) {
    const Cmpl &c = ci.first;
    if (!lateGate(c)) {
      if (now_ - ci.second == cfg_.late_watchdog)
        err("late-deadlock: rob tag %u's fill has waited %u cycles for a name budget unit (OA 532)", c.rob_tag,
            cfg_.late_watchdog);
      late_hold_.push_back(ci);
      continue;
    }
    // 1: the ROB's part; 2: the RS part of a hit (the spec timer's
    // confirm); 4: the RS part of any other (a restart).
    unsigned later = 0;
    if (cfg_.cmpl_split) {
      unsigned s;
      bool lra = false;
      const RobEntry *r = cmplRob(c.rob_tag, c.rs_idx, &s, &lra);
      if (r && !r->atomic) {
        const bool hit = r->rs_main != kNoEntry && rs_[r->rs_main].valid && rs_[r->rs_main].spec;
        later = (cfg_.cmpl_split & 1) | ((cfg_.cmpl_split & (hit ? 2 : 4)) ? 2 : 0);
        // OA 527: a load retired at acceptance has no ROB part left to act
        // (its entry is gone), so nothing of it waits behind the RS part.
        if (lra) later &= ~1u;
      }
    }
    if (later) cs_next_.push_back({c, later});
    if (later != 3) part(c, 3 & ~later, 0);
  }
  cmpls_.clear();
}

// ---- atomics: read, lane op, write (AR-21) -------------------------------------------

bool Core::missStalled(unsigned slot) const {
  unsigned old = kNoEntry;
  for (unsigned e = 0; e != n_; ++e)
    if (rs_[e].valid && rs_[e].slot == slot && (old == kNoEntry || rs_[e].age < rs_[old].age)) old = e;
  if (old == kNoEntry) return false;
  const RsEntry &x = rs_[old];
  // wake's msd (missed its L1 slot), or a memop issued, its completion not
  // in, past the L1 contract.
  return x.msd || (x.cls == RsCls::kMiu && x.issued && x.on_completion && !x.late &&
                   now_ > x.issue_at + cfg_.payload_stages + cfg_.lat_l1_cmpl);
}

unsigned Core::readsOf(unsigned e) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = robOf(x);
  const unsigned g = r.u.shape.gpr_reads;
  if (x.copy) return 1;                                   // the old destination
  if (x.atom == 1) return g & 1u;
  if (x.atom == 2) return 1 + unsigned(__builtin_popcount(g & 6u));
  if (x.atom == 3) return 1;
  return unsigned(__builtin_popcount(g & 7u)) + (r.merge && r.alloc_gpr && !r.copy ? 1 : 0);
}

bool Core::atomIssueOk(unsigned e) const {
  const RsEntry &x = rs_[e];
  if (!x.atom) return true;
  const Slot &s = slot_[x.slot];
  const RobEntry &r = robOf(x);
  // A2 and A3 only inside a pass, after its read: a return to Waiting
  // reaches the registered ready a cycle late (OI-51), and the read, a
  // memop, is never replayed to catch a lane op granted on the old bit.
  if (x.atom != 1)
    return r.atom_pass && r.rs_main != kNoEntry && rs_[r.rs_main].issued && rs_[r.rs_main].issue_at < now_;
  // OA 640: no atomic starts while a demote is past the slot (dp); one
  // already started runs its passes, which the squash waits for.
  return !r.squashed && !r.atom_pass && !r.atom_final && s.count && s.st == WarpState::kActive &&
         (s.head == x.rob || cfg_.inject_atom_off_head) &&
         !(s.dp && !(cfg_.inject_atom_after_accept && !r.atom_started) && (!r.atom_started || cfg_.inject_dp_no_exempt));
}

bool Core::atomFinishing(const RsEntry &x) const {
  if (!x.atom || x.atom == 1) return false;
  const RobEntry &r = robOf(x);
  return r.squashed && r.atom_pass;
}

bool Core::atomAtHead(unsigned slot) const {
  const Slot &s = slot_[slot];
  if (!s.count) return false;
  const RobEntry &h = s.rob[s.head];
  // OA 782 (1) (ii): from a sent A1 until the atomic retires, not only
  // until its last write completes; a replay from that gap would re-send a
  // performed atomic. A faulted atomic performed nothing (V-72: it faults
  // on its first pass only), so it holds nothing.
  if (cfg_.inject_ath_final) return h.valid && h.atomic && h.atom_started && !h.atom_final;
  return h.valid && h.atomic && h.atom_started && !h.fault;
}

void Core::atomFree(RobEntry &r) {
  r.a1_held = r.a3_out = false;   // MA-40: MIU releases A1's entry with the atomic
  for (unsigned e : {r.rs_main, r.rs_a2, r.rs_a3})
    if (e != kNoEntry && rs_[e].atom) rsFree(e);
}

void Core::atomNextPass(RobEntry &r) {
  for (unsigned e : {r.rs_main, r.rs_a2, r.rs_a3}) {
    if (e == kNoEntry) { err("AR-21: an atomic's next pass finds a step freed"); continue; }
    RsEntry &x = rs_[e];
    x.issued = x.confirmed = x.late = x.spec = x.on_completion = false;
    x.msd = x.msd_end = x.stale = x.hinted = x.ready_seen = false;
    x.rep_at = ~uint64_t(0);
    if (e < wlog_.stop.size()) wlog_.stop[e] = 1;
  }
}

void Core::atomCmpl(unsigned slot, unsigned idx, const Cmpl &c) {
  RobEntry &r = slot_[slot].rob[idx];
  const unsigned tag = tagOf(slot, idx);
  const bool a1 = r.rs_main != kNoEntry && c.rs_idx == r.rs_main;
  const bool a3 = r.rs_a3 != kNoEntry && c.rs_idx == r.rs_a3;
  if (!a1 && !a3) {
    err("AR-21: a completion for rob tag %u names RS entry %u, neither its read nor its write", tag, c.rs_idx);
    return;
  }
  RsEntry &x = rs_[c.rs_idx];
  if (!x.issued) err("OI-58: a completion for RS entry %u, not issued", c.rs_idx);
  // A bulk discard exempts mem_op 2 and 3 (ccv_ooe_miu_memop; TI rev
  // 366): an atomic's read or write completes with status 0 or 1, never 2.
  if (c.status == kCmplReplay) {
    err("OI-127: rob tag %u, an atomic's %s, completed with status replay", tag, a1 ? "read" : "write");
    return;
  }
  if (a1) {
    if (c.more) err("V-72: rob tag %u's atomic read completes with more", tag);
    if (c.status) {
      // MIU checked every lane before any hold: the fault leaves memory
      // untouched, and the entry faults at the head, restartable (V-72).
      if (!c.cause) err("a faulting completion for rob tag %u carries no cause (ISA v1.9 section 12.6)", tag);
      r.fault = true;
      r.fault_cause = c.cause;
      r.fault_lanes = c.lane_mask;
      r.fault_addr = c.address;
      Slot &fs = slot_[slot];
      if (!fs.fa_valid || robAge(fs, idx) < robAge(fs, fs.fa_idx) || cfg_.inject_fa_youngest) {
        fs.fa_valid = true;
        fs.fa_idx = idx;
        fs.fa_addr = c.address;
      }
      if (r.atom_passes) err("V-72: rob tag %u's atomic faults after its first pass", tag);
      r.atom_pass = false;
      r.atom_final = true;
      atomFree(r);
      count("atomic.fault");
      if (!r.squashed) complete(slot, idx);
      return;
    }
    r.mlc_miss = c.mlc_miss;
    // T is readable once the data lands (Config::cmpl_wake_delay): A2 wakes.
    x.on_completion = false;
    x.late_at = now_ + cfg_.cmpl_wake_delay;
    if (!cfg_.cmpl_wake_delay) wake(c.rs_idx);
    return;
  }
  ++histograms["atomic.hold_cycles"][now_ - r.atom_pass_at];
  r.a1_held = r.a3_out = false;   // MA-40: A3's completion releases A1's entry
  r.atom_pass = false;
  ++r.atom_passes;
  if (c.more && !r.squashed) {
    atomNextPass(r);
    count("atomic.pass");
    if (cfg_.inject_atom_early_wake && r.atom_passes == 1) {
      // The control: T's consumers woken by this write, not the last. A3
      // returns to Waiting with its wake still raised.
      x.late = true;
    }
    return;
  }
  if (c.more) count("atomic.kill_stops");   // a kill starts no further pass
  ++histograms["atomic.passes"][r.atom_passes];
  r.atom_final = true;
  if (r.squashed) {
    atomFree(r);   // released when nothing else is outstanding (V-22)
    return;
  }
  // The last pass: A3 wakes T's consumers once (V-71). A1 and A2 have
  // confirmed and go now; A3 confirms on this wake.
  x.on_completion = false;
  x.late_at = now_ + cfg_.cmpl_wake_delay;
  if (!cfg_.cmpl_wake_delay) wake(c.rs_idx);
  if (r.rs_main != kNoEntry) rsFree(r.rs_main);
  if (r.rs_a2 != kNoEntry) rsFree(r.rs_a2);
  complete(slot, idx);
}

// ---- branches and squash (A-41, A-42, A-56, A-58) ------------------------------------

void Core::withdrawFree(uint64_t m) {
  free_mask_ &= ~m;
  free_held_ &= ~m;
}

void Core::freeCkptsFrom(unsigned slot, unsigned idx) {
  // The branch at idx and every younger branch: OOE's RAT checkpoints. FET
  // frees its own on the redirect (A-56), so no free bit is sent for these,
  // and any not yet sent this cycle is withdrawn (A-58).
  Slot &s = slot_[slot];
  for (unsigned k = robAge(s, idx); k < s.count; ++k) {
    RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
    if (r.valid && r.ckpt_live) {
      s.ckpt[r.u.ckpt].live = false;
      r.ckpt_live = false;
      withdrawFree(uint64_t(1) << (slot * cfg_.ckpts + r.u.ckpt));
    } else if (r.valid && r.u.attr.branch && cfg_.ckpt_free_lag && !cfg_.inject_free_held_kept) {
      // ckpt_free_lag: a younger branch resolved right a cycle ago has its
      // free still held; FET frees it at this redirect, so it is withdrawn.
      if (free_held_ >> (slot * cfg_.ckpts + r.u.ckpt) & 1) count("branch.free_withdrawn");
      free_held_ &= ~(uint64_t(1) << (slot * cfg_.ckpts + r.u.ckpt));
    }
  }
}

void Core::resolveBranch(unsigned slot, unsigned idx) {
  Slot &s = slot_[slot];
  RobEntry &r = s.rob[idx];
  // squash_act_lag: a branch on the path a due squash takes is not resolved
  // (the squash frees its checkpoint).
  if (slot < squash_due_.size() && squash_due_[slot].on && int(r.seq - squash_due_[slot].seq) > 0) {
    count("branch.under_squash");
    return;
  }
  if (!r.ckpt_live) {
    err("V-07: branch at rob tag %u resolved without a live checkpoint", tagOf(slot, idx));
    return;
  }
  // V-41: a redirect exactly when the outcome disagrees with pred_taken. A
  // taken prediction is right only if every active lane took it (FET spec
  // rev 28, TI's rev 199): a branch or ret that splits its group is a
  // mispredict, redirected for the lanes that took it. (A ret's target
  // against FET's predicted one waits on a field that carries it.)
  const bool right = r.u.pred_taken ? r.taken && (r.taken_mask == r.u.group_mask || cfg_.inject_partial_taken_ok)
                                    : !r.taken;
  roblog_.resolve.push_back({tagOf(slot, idx), right});
  if (right) {
    if (!cfg_.ckpt_free_lag) roblog_.ckfree.push_back({slot, r.u.ckpt});   // else as sent
    free_mask_ |= uint64_t(1) << (slot * cfg_.ckpts + r.u.ckpt);
    s.ckpt[r.u.ckpt].live = false;
    r.ckpt_live = false;
    count("branch.correct");
    return;
  }
  count("branch.mispredict");
  ev("redirect", s.warp, tagOf(slot, idx), r.u.ckpt, r.u.tid);
  free_pick_ |= uint64_t(1) << slot;
  const Ckpt cp = s.ckpt[r.u.ckpt];
  freeCkptsFrom(slot, idx);
  unsigned epoch = epoch_[s.warp];
  if (cfg_.squash_act_lag) {
    // The squash acts later (squashDue); the redirect leaves now, with the
    // epoch the squash will advance to.
    if (squash_due_.size() != slot_.size()) squash_due_.assign(slot_.size(), SquashDue());
    SquashDue &q = squash_due_[slot];
    q.on = true;
    q.seq = r.seq;
    q.ckpt = r.u.ckpt;
    q.at = now_ + cfg_.squash_act_lag;
    q.cp = cp;
    epoch = (epoch + 1) % cfg_.epochs;
  } else {
    branch_squash_ = true;
    squashAfter(slot, int(idx), false);
    branch_squash_ = false;
    sqActNote(slot);
    // Restore OOE's RAT in the same cycle FET restores its groups (Q8).
    s.rat = cp.gpr;
    s.prat = cp.pred;
    rlog_.restore.push_back({slot, r.u.ckpt});
    advanceEpoch(slot, false);
    epoch = epoch_[s.warp];
  }
  Redirect rd;
  rd.tid = r.u.tid;
  rd.warp = s.warp;
  rd.slot = slot;
  rd.ckpt = r.u.ckpt;
  rd.taken_mask = r.taken_mask;
  // imm is the architectural offset, in halfwords from the next instruction
  // (arch open A-8); the length rides in ilen.
  const uint64_t next = r.u.pc + 2 * (r.u.ilen + 1);
  rd.target_pc = r.taken ? next + uint64_t(2 * int64_t(int32_t(r.u.imm))) : next;
  // A ret (AR-24 (b)): its target is {PC[47:32], aux}, the lowest active
  // lane's rs within the ret's 4 GiB code window, for the lanes whose rs
  // equals it; the others stay at the ret, which re-issues for them.
  if (r.u.attr.ret) {
    rd.target_pc = (r.u.pc & ~uint64_t(0xffffffffu)) | r.ret_aux;
    rd.stay = true;
    count("branch.ret_redirect");
  }
  rd.epoch = epoch;
  roblog_.redirect.push_back({slot, rd.ckpt, rd.taken_mask, rd.target_pc, rd.stay, rd.warp, rd.epoch});
  // A queued redirect of this warp is for a branch this squash removed.
  for (auto it = redirects_.begin(); it != redirects_.end();)
    if (it->slot == slot && !it->epoch_only) { it = redirects_.erase(it); count("redirect.superseded"); }
    else ++it;
  // A cycle's redirects queue in slot order, whatever order their
  // completions came in (OI-179: ooe_redir's ties go to the lowest slot).
  rd.at = now_;
  auto pos = redirects_.end();
  while (pos != redirects_.begin()) {
    auto prev = std::prev(pos);
    if (prev->at != now_ || prev->epoch_only || prev->slot < slot) break;
    pos = prev;
  }
  if (pos != redirects_.end()) count("redirect.slot_order");
  redirects_.insert(pos, rd);
}

void Core::releaseEntry(unsigned slot, unsigned idx) {
  RobEntry &r = slot_[slot].rob[idx];
  // release_names_lag: a held entry's names free next cycle, its slot now.
  // kill_free_lag: an entry squashed before its fill, kill_wait cycles on.
  const unsigned wait = r.kill_wait ? r.kill_wait : 1;
  const bool late = (cfg_.release_names_lag && r.squashed) || r.kill_wait;
  auto gpr = [&](unsigned p) { if (late) name_free_.push_back({slot, p, false, wait}); else freeGpr(slot, p); };
  if (r.alloc_gpr) gpr(r.pnew);
  if (r.alloc_pred) { if (late) name_free_.push_back({slot, r.ppnew, true, wait}); else freePred(slot, r.ppnew); }
  if (r.ptmp_t != kNoEntry) gpr(r.ptmp_t);
  if (r.ptmp_n != kNoEntry) gpr(r.ptmp_n);
  if (r.ckpt_live) { slot_[slot].ckpt[r.u.ckpt].live = false; r.ckpt_live = false; }
  r = RobEntry();
  robFreed(slot, idx, false);
}

/// Squash every entry of the slot younger than keep_idx, in ROB order; with
/// to_retirement, every entry. The caller restores the RAT.
void Core::squashAfter(unsigned slot, int keep_idx, bool to_retirement, bool discard_all) {
  // A branch's squash is ROB slice 2b's; any other (a kill, a demotion) stops it.
  if (!branch_squash_) robStop("squash");
  // A squash to retirement (a kill, a demotion, a due squash whose branch
  // has retired) takes any squash still due.
  // Its redirect has already left, stamped with the epoch that squash was
  // to advance to, so the advance is taken here too: a demotion's or a
  // kill's notice then moves past it, and what FET fetched behind the
  // redirect arrives in the epoch the demotion ended, walked as a straggler
  // (OA 460). inject_due_epoch_lost: the advance is dropped with the squash,
  // so the notice repeats the redirect's epoch.
  if (to_retirement && slot < squash_due_.size() && squash_due_[slot].on) {
    squash_due_[slot].on = false;
    if (!cfg_.inject_due_epoch_lost) {
      advanceEpoch(slot, false);
      count("squash.due_epoch_taken");
    }
  }
  if (slot < audit_squash_.size()) audit_squash_[slot] = 1;
  if (squash_at_.size() != slot_.size()) squash_at_.assign(slot_.size(), 0);
  squash_at_[slot] = now_ + 1;
  Slot &s = slot_[slot];
  const unsigned first = to_retirement ? 0 : robAge(s, unsigned(keep_idx)) + 1;
  const uint32_t gmask = to_retirement ? 0 : s.rob[unsigned(keep_idx)].u.group_mask;
  bool stores_at_miu = false;
  unsigned n = 0, deferred = 0, other = 0;
  // The discard's trace identity, read before the loop releases the head.
  const uint64_t discard_tid =
      s.count ? s.rob[to_retirement ? s.head : unsigned(keep_idx)].u.tid : 0;
  // V-74: a squash takes the fault-address register with its entry.
  if (s.fa_valid && robAge(s, s.fa_idx) >= first) s.fa_valid = false;
  roblog_.squash.push_back({slot, to_retirement ? -1 : keep_idx});
  // OI piece (g): ooe_sqc frees each valid RS entry whose rob tag lies in
  // the squash's range. Checked against the entries this squash frees.
  std::vector<uint8_t> sqc_exp, sqc_pre;
  if (branch_squash_) {
    sqc_exp.assign(n_, 0);
    sqc_pre.assign(n_, 0);
    std::vector<uint8_t> in(cfg_.rob_depth, 0), live(cfg_.rob_depth, 0);
    for (unsigned k = first; k < s.count; ++k) in[(s.head + k) % cfg_.rob_depth] = 1;
    for (unsigned k = 0; k < s.count; ++k) live[(s.head + k) % cfg_.rob_depth] = 1;
    static const bool sqc_print0 = std::getenv("CCV_OOE_SQC") != nullptr;
    for (unsigned e = 0; e != n_; ++e)
      if (rs_[e].valid && rs_[e].slot == slot && !live[rs_[e].rob]) {
        count("squash.sqc_stale");
        if (sqc_print0)
          std::fprintf(stderr, "ooe sqc stale: cycle %llu slot %u rs %u rob %u lra %d\n",
                       (unsigned long long)now_, slot, e, rs_[e].rob, int(rs_[e].lra));
      }
    for (unsigned e = 0; e != n_; ++e) {
      sqc_pre[e] = e < wlog_.rfree.size() && wlog_.rfree[e];
      sqc_exp[e] = rs_[e].valid && rs_[e].slot == slot && in[rs_[e].rob];
    }
  }
  for (unsigned k = first; k < s.count; ++k) {
    const unsigned idx = (s.head + k) % cfg_.rob_depth;
    RobEntry &r = s.rob[idx];
    ++n;
    if (!to_retirement && r.u.group_mask != gmask) { count("squash.cross_group"); ++other; }   // A-31
    // An atomic's pass in flight keeps its three steps, so its write goes
    // and releases the hold; no later pass starts (V-70). Only a kill
    // reaches one: it is at its warp's head, and a demote waits for it.
    if (r.atomic && r.atom_pass) {
      if (r.rs_copy != kNoEntry) rsFree(r.rs_copy);
      count("atomic.kill_in_flight");
      if (kill_squash_) killed_atoms_[s.warp % kWarpIds].push_back(tagOf(slot, idx));
    } else {
      if (branch_squash_ && cfg_.sq_free_late) {
        for (unsigned e : {r.rs_main, r.rs_copy, r.rs_a2, r.rs_a3})
          if (e != kNoEntry && rs_[e].valid && !rs_[e].sq_pend &&
              (e == r.rs_main || e == r.rs_copy || rs_[e].atom)) {
            rs_[e].sq_pend = true;
            sq_free_due_.push_back(e);
          }
        r.rs_main = r.rs_copy = r.rs_a2 = r.rs_a3 = kNoEntry;   // the entry is released below
      } else {
        if (r.rs_main != kNoEntry) rsFree(r.rs_main);
        if (r.rs_copy != kNoEntry) rsFree(r.rs_copy);
      }
      atomFree(r);
      r.rs_main = r.rs_copy = kNoEntry;
    }
    optbDrop(r);
    if (r.is_store && r.at_miu && !r.committed) stores_at_miu = true;
    if (s.chwidth_hold && s.chwidth_rob == idx && s.chwidth_rel == ~uint64_t(0)) s.chwidth_hold = false;
    if (r.u.attr.serial == kSerBarrier) s.bar_hold = false;
    if (outstanding(r)) {
      // Keeps its destinations and rob_tag until the op lands (V-22).
      r.squashed = true;
      r.stale_dones = r.rcu_dones_owed;
      roblog_.sq_ent.push_back({tagOf(slot, idx), true});
      ++deferred;
      ev("deferred_free", s.warp, tagOf(slot, idx), 0, r.u.tid);
      oev(OoeEv::kDeferredFree, s.warp, tagOf(slot, idx), 0, r.u.tid);
    } else {
      roblog_.sq_ent.push_back({tagOf(slot, idx), false});
      // kill_free_lag: not yet filled (Rename 2 fills two cycles on), its
      // names free with the killed fill, a cycle after it arrives.
      if (cfg_.kill_free_lag && r.alloc_at + 2 >= now_) {
        r.kill_wait = unsigned(r.alloc_at + 3 - now_);
        count("squash.killed_fill");
      }
      releaseEntry(slot, idx);
    }
  }
  if (other)
    oev(OoeEv::kCrossGroupSquash, s.warp, other, tagOf(slot, unsigned(keep_idx)),
        s.rob[unsigned(keep_idx)].u.tid);
  count("squash.entries", n);
  count("squash.deferred", deferred);
  if (branch_squash_) {
    static const bool sqc_print = std::getenv("CCV_OOE_SQC") != nullptr;
    for (unsigned e = 0; e != n_; ++e) {
      const bool got = cfg_.sq_free_late ? rs_[e].sq_pend
                                         : e < wlog_.rfree.size() && wlog_.rfree[e] && !sqc_pre[e];
      if (got != bool(sqc_exp[e])) {
        count("squash.sqc_mismatch");
        if (sqc_print)
          std::fprintf(stderr, "ooe sqc mismatch: cycle %llu slot %u rs %u freed %d expected %d lra %d rob %u\n",
                       (unsigned long long)now_, slot, e, got, int(sqc_exp[e]), int(rs_[e].lra), rs_[e].rob);
      }
    }
  }
  if (squash_held_.size() != slot_.size()) squash_held_.assign(slot_.size(), 0);
  squash_held_[slot] = 0;
  for (const RobEntry &e : s.rob)
    if (e.valid && e.squashed) squash_held_[slot] = 1;
  // OA-618 (re:MI-157 (a)): a kill sends no bulk discard. MIU's kill frees
  // every uncommitted memop of the warp (MA-59 (c)) and spares nothing (OA
  // 596); a discard queued behind a memop credit reached MIU after the kill
  // mask had cleared, and MIU answered it with a ready for a FREE warp.
  if ((stores_at_miu || discard_all) && kill_squash_ && !cfg_.inject_kill_discard) {
    count("kill.discard_withheld");
  } else if (stores_at_miu || discard_all) {
    // One bulk discard of the circular range (branch, tail] (A-41, A-53),
    // which takes the loads with the stores (TI-21). A demotion's covers the
    // whole ROB, branch == tail when it is full or empty.
    Memop d;
    d.tid = discard_tid;
    d.warp = s.warp;
    d.cta_slot = cfg_.inject_cta_slot_zero ? 0 : s.cta_slot;
    d.mem_op = 0xF;
    // OA 588 (re:MI-95 (A)): a to-retirement discard's rob_tag index is
    // disp, the youngest entry, so branch == tail exactly for a demotion or
    // a kill (the whole ROB) and never for a mispredict, whose range is
    // never empty. head - 1 breaks the contract once the ROB is not a power
    // of two deep (MIU reads the index modulo 2^W).
    d.disp = (s.head + s.count - 1) % cfg_.rob_depth;   // youngest allocated
    const unsigned branch = !to_retirement ? unsigned(keep_idx)
                            : cfg_.inject_discard_head ? (s.head + cfg_.rob_depth - 1) % cfg_.rob_depth
                                                       : d.disp;
    if (!cfg_.inject_discard_head && to_retirement != (branch == d.disp))
      err("OA 588: warp %u's %s discard names branch %u, youngest %u", s.warp,
          to_retirement ? "to-retirement" : "mispredict", branch, d.disp);
    d.rob_tag = tagOf(slot, branch);
    // OA 610: MIU spares a load at a bulk discard only when OOE asks: while
    // the slot has loads retired at acceptance whose data is not in
    // (lra_out, which already holds drained), on a demotion's or a
    // mispredict's (OA 612: a retired load's tag can be reused while its
    // data is out, so (branch, tail] can cover it). A kill spares nothing
    // (OA 596). An in-ROB load is squashed and replays.
    const bool may_spare = (demote_squash_ || branch_squash_ || !to_retirement) && s.lra_out;
    d.spare = may_spare && !cfg_.inject_discard_spare_off;
    if (d.spare) count(demote_squash_ ? "discard.spare" : "discard.spare_branch");
    else if (may_spare) count("discard.spare_withheld");
    if (stores_at_miu) disc_store_tids_.insert(d.tid);   // OA 765 (1)
    discards_.push_back(d);
    roblog_.discard.push_back({slot, branch, d.disp});
    count("bulk_discard");
  }
  s.count = first;
  s.tail = (s.head + s.count) % cfg_.rob_depth;
  // Wrong-path uops still in the decode queue: their epoch is stale once the
  // caller advances it, so drop them now and free the space.
  decq_flushed_ |= 1u << slot;
  for (auto it = decq_.begin(); it != decq_.end();)
    if (it->warp == s.warp && !it->walk_pass && !cfg_.inject_sq_keep_decq) {
      decq_seq_.erase(decq_seq_.begin() + (it - decq_.begin()));
      ++decq_freed_;
      ++decq_flush_now_;
      it = decq_.erase(it);
      --s.decq;
      ev("epoch_drop", s.warp);
    }
    else ++it;
}

/// OA 635 (1): the gap in cycles from a branch squash's act (the RAT's
/// restore, here in the same cycle) to its slot's first rename take after
/// it, a correct-path uop (the squash dropped the slot's decode queue and
/// moved its epoch). ooe_rob_w restores the RAT a cycle after its squash
/// (OA 633 (B)), so a gap under 2 would read a map the RTL has not yet
/// restored. Histogram squash.rename_gap (CCV_OOE_STATS).
void Core::sqActNote(unsigned si) {
  if (sq_act_at_.size() != slot_.size()) sq_act_at_.assign(slot_.size(), -1);
  sq_act_at_[si] = int64_t(now_);
}
void Core::sqTakeNote(unsigned si) {
  if (si >= sq_act_at_.size() || sq_act_at_[si] < 0) return;
  const int64_t gap = int64_t(now_) - sq_act_at_[si];
  ++histograms["squash.rename_gap"][uint64_t(gap)];
  // sq_rename_gap (OA 636, re:OI-351): ooe_rob_w restores the RAT a cycle
  // after its squash (OA 633 (B)), so a rename of the slot under 2 cycles
  // after the act reads a map the RTL has not restored.
  if (gap < 2) err("OA 636: slot %u renamed %lld cycle(s) after its squash acted (sq_rename_gap: at least 2)", si, (long long)gap);
  sq_act_at_[si] = -1;
}

/// cw_rename_gap (piece (h), OI-469): ccv_ooe carries a width-table change
/// (a width commit's retire, a launch's or release's clear, a
/// restore-allocate's load) from ooe_rob_w and ooe_ratmap through ooe_rat to
/// ooe_rename's copy two cycles later than rename_tb presents it (the
/// declared loops u_rat.rwl_cq00h, ret_wc/wv_cq01h, pkl_cq00h, pk_w_cq01h),
/// so a rename take of the slot under 3 cycles after the change would read
/// a width the RTL has not yet written. Histogram width.rename_gap
/// (CCV_OOE_STATS).
void Core::cwTakeNote(unsigned si) {
  if (si >= cw_at_.size() || cw_at_[si] < 0) return;
  const int64_t gap = int64_t(now_) - cw_at_[si];
  ++histograms["width.rename_gap"][uint64_t(gap)];
  if (gap < 3) err("OI-469: slot %u renamed %lld cycle(s) after its width table changed (cw_rename_gap: at least 3)", si, (long long)gap);
  cw_at_[si] = -1;
}

/// squash_act_lag: each slot's due squash takes every entry younger than
/// its branch (all of them once the branch has retired), their
/// checkpoints, the decode queue's uops; the RAT restores and the epoch
/// moves, as a same-cycle mispredict does at its resolution.
void Core::squashDue() {
  for (unsigned si = 0; si < squash_due_.size(); ++si) {
    SquashDue &q = squash_due_[si];
    if (!q.on || now_ < q.at) continue;
    q.on = false;
    Slot &s = slot_[si];
    int keep = -1;
    for (unsigned k = 0; k < s.count; ++k) {
      const unsigned i = (s.head + k) % cfg_.rob_depth;
      if (s.rob[i].valid && int(s.rob[i].seq - q.seq) <= 0) keep = int(i);
    }
    for (unsigned k = keep < 0 ? 0 : robAge(s, unsigned(keep)) + 1; k < s.count; ++k) {
      RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
      if (r.valid && r.ckpt_live) {
        s.ckpt[r.u.ckpt].live = false;
        r.ckpt_live = false;
        withdrawFree(uint64_t(1) << (si * cfg_.ckpts + r.u.ckpt));
      } else if (r.valid && r.u.attr.branch && cfg_.ckpt_free_lag && !cfg_.inject_free_held_kept) {
        if (free_held_ >> (si * cfg_.ckpts + r.u.ckpt) & 1) count("branch.free_withdrawn");
        free_held_ &= ~(uint64_t(1) << (si * cfg_.ckpts + r.u.ckpt));   // as freeCkptsFrom's
      }
    }
    if (keep < 0) count("squash.due_branch_retired");
    branch_squash_ = true;
    squashAfter(si, keep, keep < 0);
    branch_squash_ = false;
    sqActNote(si);
    s.rat = q.cp.gpr;
    s.prat = q.cp.pred;
    rlog_.restore.push_back({si, q.ckpt});
    advanceEpoch(si, false);
  }
}

void Core::advanceEpoch(unsigned slot, bool notice) {
  const unsigned w = slot_[slot].warp;
  epoch_[w] = (epoch_[w] + 1) % cfg_.epochs;
  (notice ? rxlog_.adn : rxlog_.adv).push_back(slot);
}

void Core::epochNotice(unsigned slot, bool kill) {
  Redirect n;
  n.warp = slot_[slot].warp;
  n.slot = slot;
  n.epoch = epoch_[n.warp % kWarpIds];
  n.epoch_only = true;
  n.kill = kill;
  slot_[slot].notice_sent = false;
  // OA 696 (2): at most one notice of a slot queued at a time, which the
  // kill notice's bound rests on.
  for (const Redirect &q : redirects_)
    if (q.slot == slot && q.epoch_only && !q.rewind) {
      count("redirect.notice_twice");
      err("OA 696: slot %u queues a %s epoch notice with its %s one still queued", slot, kill ? "kill's" : "demotion's",
          q.kill ? "kill's" : "demotion's");
      break;
    }
  if (kill && !cfg_.inject_kill_keep_queue) {
    // OA 696 (1): a kill notice goes ahead of every other entry, behind the
    // same kill's notices of lower slots (slot order).
    auto pos = redirects_.begin();
    while (pos != redirects_.end() && pos->kill && pos->epoch_only && !pos->rewind) ++pos;
    redirects_.insert(pos, n);
  } else {
    redirects_.push_back(n);
  }
  if (cfg_.inject_old_redirect) {   // OA 692's control
    Redirect o;
    o.warp = n.warp;
    o.slot = slot;
    o.epoch = (n.epoch + cfg_.epochs - 1) % cfg_.epochs;
    o.at = now_;
    redirects_.push_back(o);
  }
}

// ---- RAU, kill and barriers ----------------------------------------------------------------

void Core::releaseSlot(unsigned slot) {
  Slot &s = slot_[slot];
  // A restore still taking registers is abandoned with the slot.
  restore_q_.erase(std::remove(restore_q_.begin(), restore_q_.end(), slot), restore_q_.end());
  restore_pend_.erase(std::remove_if(restore_pend_.begin(), restore_pend_.end(),
                                     [&](const std::pair<unsigned, uint64_t> &x) { return x.first == slot; }),
                      restore_pend_.end());
  for (unsigned i = 0; i != cfg_.rob_depth; ++i)
    if (s.rob[i].valid) err("V-28: slot %u released with rob entry %u", slot, i);
  // release_names_lag: a held release's names, due next cycle, free with
  // the slot (the free lists take them from flops either way).
  for (auto it = name_free_.begin(); it != name_free_.end();)
    if (it->slot == slot) {
      if (it->pred) freePred(slot, it->name); else freeGpr(slot, it->name);
      it = name_free_.erase(it);
    } else ++it;
  for (unsigned a = 0; a != kArchGprs; ++a) freeGpr(slot, s.crat[a]);
  for (unsigned a = 0; a != kArchPreds; ++a) freePred(slot, s.cprat[a]);
  // ret_late: rows on their way back stay counted until they join the pool.
  unsigned pend = 0;
  for (unsigned r : ret_pend_) pend += ret_owner_[r] == slot + 1;
  for (unsigned r : cand_ret_) pend += ret_owner_[r] == slot + 1;
  if (s.held_gpr != pend || (cfg_.rename_preds && s.held_pred))
    err("V-01: slot %u released holding %u GPRs, %u predicates", slot, s.held_gpr - pend, s.held_pred);
  // RI-12: uops that landed after the demotion's squash, fetched in the new
  // epoch from the rewind while the warp drained, are dropped with the slot;
  // its restore refetches from the resume PC. ooe_decq frees the slot's
  // entries at the free as at a flush (the free's cycle takes no uop for
  // the slot: its warp holds none).
  // AR 395 (3): FET migrates only on full credits, so no walked uop is still
  // held at the release: its credit would not have returned.
  for (const Uop &u : decq_)
    if (u.warp == s.warp && u.walk_pass)
      err("AR 395: slot %u released holding warp %u's walked uop seq %u, its credit not returned", slot, s.warp,
          uint32_t(u.tid));
  if (!cfg_.inject_keep_released_uops) {
    decq_flushed_ |= 1u << slot;
    for (auto it = decq_.begin(); it != decq_.end();)
      if (it->warp == s.warp) {
        decq_seq_.erase(decq_seq_.begin() + (it - decq_.begin()));
        ++decq_freed_;
        ++decq_flush_now_;
        it = decq_.erase(it);
        --s.decq;
        count("decq.release_drop");
        ev("release_drop", s.warp);
      } else ++it;
  }
  {
    unsigned q = 0;
    for (const Uop &u : decq_) q += u.warp == s.warp;
    if (q || s.decq)
      err("RI-12: slot %u released with %u of warp %u's uops queued, its count %u", slot, q, s.warp, s.decq);
  }
  slot_of_[s.warp % kWarpIds] = -1;
  // OA 623: u_keep bypasses the release's write, so the release is no
  // keep_row_settled write (its control puts it back).
  if (cfg_.inject_keep_no_rel_bypass) keep_now_.push_back(s.warp % kWarpIds);
  rel_now_.push_back(s.warp % kWarpIds);
  rxlog_.rel |= 1u << slot;
  if (slot < squash_due_.size()) squash_due_[slot].on = false;
  rlog_.release |= 1u << slot;
  if (cw_at_.size() != slot_.size()) cw_at_.assign(slot_.size(), -1);
  cw_at_[slot] = int64_t(now_);   // cw_rename_gap: ooe_rat clears the slot's widths
  roblog_.release |= 1u << slot;
  slotlog_.release |= 1u << slot;
  const unsigned keep_epoch_warp = s.warp;
  (void)keep_epoch_warp;    // the epoch is per warp_id and survives (A-74)
  Slot fresh;
  fresh.rob.resize(cfg_.rob_depth);
  fresh.ckpt.resize(cfg_.ckpts);
  fresh.rat.fill(zeroName());
  fresh.crat.fill(zeroName());
  fresh.prat.fill(cfg_.pred_zero);
  fresh.cprat.fill(cfg_.pred_zero);
  fresh.held_gpr = pend;   // ret_late: its rows on their way back, until they join the pool
  s = fresh;
}

/// OA 604: ooe_ratmap's queue after the cycle's maps. They join behind those
/// waiting; a kill drops every waiting map of a slot it holds killing (OA 589
/// (5)), an arriving one unsent too; then the oldest is picked, its payload
/// read next cycle.
void Core::mapQueueStep() {
  const size_t n_old = mapq_.size();
  for (const RatMap &m : out.maps) {
    const int si = slotOf(m.warp);
    if (si < 0) { err("OA 604: a map of warp %u, which holds no slot", m.warp); continue; }
    mapq_.push_back({unsigned(si), m.warp});
  }
  size_t k = 0;
  for (auto it = mapq_.begin(); it != mapq_.end(); ++k) {
    // Killing as ooe_slot's state shows it (a kill's release this cycle
    // shows it empty; its maps went when the kill landed).
    const bool kl = slot_[it->slot].st == WarpState::kKilling && !((slotlog_.release >> it->slot) & 1u);
    if (!kl || cfg_.inject_kill_map_send) { ++it; continue; }
    count("map.kill_dropped");
    const unsigned w = it->warp;
    if (k < n_old) { out.map_drops.push_back(w); count("map.kill_dropped_waiting"); }
    else
      for (auto m = out.maps.begin(); m != out.maps.end(); ++m)
        if (m->warp == w) { out.maps.erase(m); break; }
    it = mapq_.erase(it);
  }
  map_read_ = -1;
  if (mapq_.empty()) return;
  const MapWait &f = mapq_.front();
  if (slot_[f.slot].st == WarpState::kKilling && !((slotlog_.release >> f.slot) & 1u))
    err("OA 604: warp %u's map leaves after the kill of its slot %u landed", f.warp, f.slot);
  if (mapq_.size() > 1) count("map.queued");
  map_read_ = int(f.slot);
  mapq_.pop_front();
}

void Core::control() {
  SlotLog &sl = slotlog_;
  sl.ran = true;
  // slot_verdict_lag (OA 443): the verdicts decided lag cycles ago go out
  // now, a kill's release first, as ooe_slot's flops send them.
  const size_t n_maps = out.maps.size(), n_drained = out.drained.size(), n_acks = out.kill_acks.size();
  std::vector<VerdictHold> due_now;
  for (auto it = verdict_held_.begin(); it != verdict_held_.end();)
    if (it->due <= now_) { due_now.push_back(std::move(*it)); it = verdict_held_.erase(it); } else ++it;
  for (const VerdictHold &v : due_now)
    for (unsigned si = 0; si != slot_.size(); ++si)
      if ((v.release >> si) & 1u) releaseSlot(si);
  sl.release = 0;   // logged at the decision, not here
  uint32_t kill_release = 0;
  // OA 604: ooe_ratmap's queue as this cycle's pick finds it: the maps
  // waiting, then the demotions' maps arriving now (decided a verdict lag
  // ago), in order. A demoting slot's drained goes in the cycle its map is
  // picked or later (map_wait: in the queue, not its head), so RAU never
  // frees and reloads the slot before the map's payload is read. The pick
  // among the waiting reads only ooe_ratmap's flops, so ooe_slot sees mpw
  // and mpa from them; an arriving map waits behind any waiting one or a
  // lower slot's (ooe_ratmap's order).
  uint32_t map_wait = 0, map_pend = 0;
  {
    int front = -1;
    for (const MapWait &q : mapq_) {
      if (front < 0) front = int(q.slot);
      map_pend |= 1u << q.slot;
    }
    sl.mpa = !mapq_.empty();
    sl.mpw = map_pend & ~(front < 0 ? 0u : 1u << front);
    for (const VerdictHold &v : due_now)
      for (const RatMap &m : v.maps) {
        const int si = slotOf(m.warp);
        if (si < 0) continue;
        if (front < 0) front = si;
        map_pend |= 1u << si;
      }
    map_wait = map_pend & ~(front < 0 ? 0u : 1u << front);
    if (map_read_ >= 0) map_pend |= 1u << map_read_;
  }
  for (unsigned si = 0; si != slot_.size(); ++si) {
    Slot &q = slot_[si];
    q.ath_hist = (q.ath_hist << 1) | uint64_t(atomAtHead(si));
    q.xr_hist = (q.xr_hist << 1) | uint64_t(q.exit_retired);
  }
  for (unsigned si = 0; si != slot_.size() && si != 8; ++si) {
    if (atomAtHead(si)) sl.ath |= 1u << si;
    if (slot_[si].exit_retired) sl.xr |= 1u << si;
  }
  for (const Alloc &a : allocs_)
    sl.alloc.push_back({a.slot, unsigned(a.op), a.warp, uint32_t(a.ctaid), unsigned(a.warp_in_cta),
                        unsigned(a.barrier_count), unsigned(a.cta_slot)});
  sl.demote = demotes_;
  for (const Alloc &a : allocs_) {
    if (a.slot >= slot_.size()) { err("alloc names tier-1 slot %u", a.slot); continue; }
    Slot &s = slot_[a.slot];
    // OA 604: no slot is released or rewritten while ooe_ratmap holds its
    // map, or in the cycle it reads the map's payload.
    if (a.op != kAllocRestoreActivate && ((map_pend >> a.slot) & 1u) && s.st != WarpState::kFree)
      err("OA 604: slot %u (warp %u) freed or reloaded while ooe_ratmap holds its map", a.slot, s.warp);
    switch (a.op) {
    case kAllocLaunch:
    case kAllocRestoreAlloc: {
      if (s.st != WarpState::kFree) {
        err("alloc op %u for slot %u, which holds warp %u", a.op, a.slot, s.warp);
        break;
      }
      s.warp = a.warp;
      s.ctaid = a.ctaid;
      s.warp_in_cta = a.warp_in_cta;
      slot_of_[a.warp % kWarpIds] = int(a.slot);
      after_notice_[a.warp % kWarpIds] = 0;   // OA 692: a relaunch or restore
      if (a.op == kAllocLaunch) bar_last_tid_[a.warp % kWarpIds] = 0;   // OI-425: a new warp's order
      // OA 696 (2): a slot is not relaunched while its notice is queued.
      for (const Redirect &q : redirects_)
        if (q.slot == a.slot && q.epoch_only && !q.rewind)
          err("OA 696: slot %u taken by warp %u with an epoch notice still queued", a.slot, a.warp);
      rxlog_.alloc.push_back({a.slot, a.warp});
      keep_now_.push_back(a.warp % kWarpIds);
      // The CTA's barrier count, at launch and at restore-allocate, since a
      // restored warp may land in another slot (OA's response IS-16).
      s.bar_count = a.barrier_count;
      // The CTA slot, held per tier-1 slot while resident (TI-34): it parks
      // at RAU, and restore-allocate carries it again.
      s.cta_slot = a.cta_slot;
      // pc_kept (OA 469): nothing of this warp has retired here yet, and
      // the slot's last next_pc was its previous warp's.
      s.rsa = false;
      s.alloc_restore = a.op == kAllocRestoreAlloc;
      s.first_pc_valid = false;
      killed_ &= ~(1u << (a.warp % kWarpIds));   // OA-618: relaunched
      killed_atoms_[a.warp % kWarpIds].clear();
      s.next_pc = 0;
      // Every register 32 bits wide: at launch, and at restore-allocate
      // until the map carries the saved widths (A-64, OI-32).
      s.cw.fill(0);
      // cw_rename_gap: ooe_rat clears a slot's widths at its release (counted
      // there), so a launch's clear is no change it carries; a
      // restore-allocate's load is.
      if (a.op != kAllocRestoreAlloc) cw_preset_ |= 1u << a.slot;
      rlog_.alloc |= 1u << a.slot;
      if (a.op == kAllocRestoreAlloc) rlog_.alloc_rst |= 1u << a.slot;
      // TI-25: a restore takes the committed widths from the parked layout
      // (OI-57's table survives the park).
      if (a.op == kAllocRestoreAlloc && !cfg_.inject_park_layout_lost)
        for (unsigned r = 0; r != kArchGprs; ++r) s.cw[r] = parked_[a.warp % kWarpIds].w[r];
      // OA 585 (4): memops_out from zero at launch and restore-allocate.
      s.mo_out = 0;
      s.dp = false;   // OA 640: no demote past the slot for a new warp
      // OA 585 (16): a launched warp's count starts saturated, so it is
      // never P-guarded; a restore's at 0 (below).
      s.retired_since_restore = a.op == kAllocLaunch && !cfg_.inject_launch_count_zero ? (1u << ccv::kWRetiredCnt) - 1 : 0;
      s.ret_seq_valid = false;
      if (a.op == kAllocLaunch) {
        exit_lanes_[a.warp % kWarpIds] = 0;
        // Every architectural register maps to the zero registers (A-64):
        // no zeroing traffic, and nothing from another context is readable.
        s.st = WarpState::kActive;
        ev("launch", a.warp, a.slot);
        break;
      }
      // Restore-allocate (A-64): 16 GPRs and 4 predicates from the slot's
      // reservation, which the floor guarantees (V-30), then the map so
      // PCA's rows land in them. The warp waits for restore-activate.
      // RAU sends it with the slot's own free (kAllocFree, the same cycle),
      // so the check counts the frees in flight, every free register
      // buffered or not (OI-428; OA 709 (A)): only frees already sent when
      // the restore-allocate is decided, those this cycle's earlier allocs
      // and steps made, never a later one. They are allocatable by the
      // first bind, which checks it (restoreStep).
      if (!gprReserved(a.slot, kArchGprs, true) ||
          (cfg_.rename_preds && !predReserved(a.slot, kArchPreds, true)))
        err("V-30: restore-allocate for slot %u finds its reservation short", a.slot);
      // The registers come through the candidate buffers, up to a port's
      // worth a cycle, while rename stalls (OA's response OI-41): see
      // restoreStep. The map goes when both are done.
      s.st = WarpState::kAllocated;
      s.restoring = true;
      s.restore_gpr = kArchGprs;
      s.restore_pred = kArchPreds;
      s.restore_first = true;
      s.restore_waited = false;
      if (cfg_.restore_lag) {
        // OI-427: due restore_lag cycles on; those arriving together, by slot.
        auto it = restore_pend_.end();
        while (it != restore_pend_.begin() && std::prev(it)->second == now_ + cfg_.restore_lag &&
               std::prev(it)->first > a.slot)
          --it;
        restore_pend_.insert(it, {a.slot, now_ + cfg_.restore_lag});
      } else
        restoreJoin(a.slot);
      s.retired_since_restore = 0;
      break;
    }
    case kAllocRestoreActivate:
      if (s.st != WarpState::kAllocated || s.warp != a.warp)
        err("V-49: restore-activate for slot %u without its restore-allocate", a.slot);
      else if (s.restoring)
        err("V-49: restore-activate for slot %u before its map", a.slot);
      else s.st = WarpState::kActive;
      break;
    case kAllocFree:
      if (s.st == WarpState::kFree) break;
      if (s.warp != a.warp) { err("free of warp %u names slot %u, which holds %u", a.warp, a.slot, s.warp); break; }
      // After a demotion, migration is complete: only now are the
      // registers freed (V-27).
      if (s.st == WarpState::kDemoting) err("V-27: slot %u freed before it drained", a.slot);
      releaseSlot(a.slot);
      break;
    }
  }
  allocs_.clear();

  // A demote waits while its warp's head is an atomic in progress, which
  // runs to its last pass first: a resumed atomic would apply its finished
  // passes twice (V-70). A kill meanwhile supersedes it.
  std::vector<unsigned> held_demotes;
  held_demotes.swap(demotes_held_);
  for (unsigned w : held_demotes) {
    const int si = slotOf(w);
    if (si < 0 || slot_[si].st != WarpState::kActive) { count("demote.held_superseded"); continue; }
    demotes_.insert(demotes_.begin(), w);
  }
  for (unsigned w : demotes_) {
    const int si = slotOf(w);
    if (si < 0) { err("demote of warp %u, which is not resident", w); continue; }
    Slot &s = slot_[si];
    if (s.st != WarpState::kActive) { err("demote of warp %u in state %d", w, int(s.st)); continue; }
    // OI-354: ooe_slot decides on rob_w's state as it was xr_obs_lag and
    // ath_obs_lag cycles ago; a stale view that would act otherwise is an error.
    if (cfg_.xr_obs_lag && s.exit_retired && !((s.xr_hist >> std::min(cfg_.xr_obs_lag, 63u)) & 1u))
      err("OI-354: demote of warp %u passes the slot %u cycle(s) after its exit retired (demote_xr_race)", w,
          cfg_.xr_obs_lag);
    if (cfg_.ath_obs_lag && atomAtHead(unsigned(si)) && !((s.ath_hist >> std::min(cfg_.ath_obs_lag, 63u)) & 1u))
      err("OI-354: demote of warp %u passes the slot with its atomic started under %u cycle(s) ago (demote_atomic_race)",
          w, cfg_.ath_obs_lag);
    if (s.exit_retired && !cfg_.inject_no_refuse && s.bar_pv && !cfg_.inject_bar_credit_skip) {
      // OA 699 (f): the exit's report waits in bar_pend's register, so the
      // refused drained waits with it, as the drain path's hold does.
      demotes_held_.push_back(w);
      count("demote.refused_bar_hold");
      continue;
    }
    if (s.exit_retired && !cfg_.inject_no_refuse) {
      // Refused (OA's response TI-25 (2)): the exit has retired, so the warp
      // is finishing. No squash, no map, no rewind; exited frees the slot.
      checkBarSent(s.warp, "refused drained");
      out.drained.push_back({s.warp, 0, true});
      sl.drained.push_back({s.warp, true});
      s.dp = false;
      count("demote.refused");
      continue;
    }
    if (cfg_.demote_hold_lag) {
      // OA 640: past the slot, dp gates new atomics; rob_w squashes on its
      // own frame, holding while the head's atomic runs to its last pass.
      if (!s.dp) { s.dp = true; s.dp_due = now_ + cfg_.demote_hold_lag; count("demote.dp"); }
      if (now_ < s.dp_due) { demotes_held_.push_back(w); continue; }
      if (atomAtHead(unsigned(si)) && !cfg_.inject_atom_demote_mid) {
        demotes_held_.push_back(w);
        count("demote.held_atomic");
        continue;
      }
      s.dp = false;
    } else if (atomAtHead(unsigned(si)) && !cfg_.inject_atom_demote_mid) {
      // OA 782 (1) (i): accepted, so no new atomic starts while it waits.
      s.dp = true;
      demotes_held_.push_back(w);
      count("demote.held_atomic");
      continue;
    } else {
      s.dp = false;
    }
    // OA 782 (1) (ii): no demote passes an atomic that has sent A1 and not
    // retired (one only at the head: atomIssueOk, V-69).
    if (cfg_.inject_ath_final != 2 && !cfg_.inject_atom_demote_mid && s.count) {
      const RobEntry &h = s.rob[s.head];
      if (h.valid && h.atomic && h.atom_started && !h.fault)
        err("OA 782: warp %u's demotion passes its atomic (rob tag %u), sent and not retired", w, tagOf(unsigned(si), s.head));
    }
    // Squash to retirement (Demotion): the resume PC is the oldest
    // unretired instruction's, or the next after the last retirement.
    s.resume_pc = s.count ? s.rob[s.head].u.pc : s.next_pc;
    if (!s.count)
      for (const Uop &u : decq_) if (u.warp == w) { s.resume_pc = u.pc; break; }
    // OI-321 (AR-506, OA-619; ruling (b)): a warp held behind a retired
    // converged wait drains at the wait itself, the architectural PC once
    // FET steps its lanes back to it (TI-40), so RAU's parked record, and a
    // later pc_kept drain (AR 408), resume there. FET's beat is unchanged
    // (target_pc past the wait, rewind_held). inject_held_resume_past: the
    // old PC, past the wait.
    if (s.bar_hold && s.bar_retired && !s.count && !cfg_.inject_held_resume_past) {
      const uint64_t wait_pc = s.next_pc - (s.bar_long ? 4 : 2);
      if (s.resume_pc != s.next_pc)
        err("OI-321: warp %u held behind its wait at %#llx drains with %#llx unretired past it", w,
            (unsigned long long)wait_pc, (unsigned long long)s.resume_pc);
      s.resume_pc = wait_pc;
      count("demote.held_resume_wait");
    }
    // The rewind (TI-24 (3), OA's revs 150-151): each lane's oldest
    // unretired uop, across the ROB and then the decode queue, lanes that
    // share a PC merged into one beat, oldest first. Lanes with none keep
    // FET's PC. resume_pc is the oldest beat's.
    // Each beat carries, on the trace sideband, the identity of the uop
    // that opened it (its oldest): trace-only, for a trace-driven FET to
    // find its place in the oracle's order (TI).
    // demote_walk (OA 451): the walk reads ROB entry k in cycle k after the
    // demote and, by a flopped request once it ends, the warp's i-th
    // decode-queue uop in cycle count + 1 + i; a beat leaves no earlier
    // than the cycle after its entry is read. beat_merge 0: a beat per
    // entry with new lanes (AR 393).
    struct Beat { uint64_t pc; uint32_t mask; uint64_t tid; uint64_t ready; uint64_t id; };
    std::vector<Beat> beats;
    uint64_t walk_end = 0;
    uint32_t covered = 0;
    {
      // Returns the id of the beat that carries the entry's new lanes (0: none).
      auto take = [&](uint64_t pc, uint32_t mask, uint64_t tid, uint64_t idx) -> uint64_t {
        const uint32_t m = mask & ~covered;
        if (!m) return 0;
        covered |= m;
        if (cfg_.beat_merge)
          for (auto &b : beats)
            if (b.pc == pc) { b.mask |= m; return b.id; }
        beats.push_back({pc, m, tid, cfg_.demote_walk ? now_ + 1 + idx : 0, next_walk_id_++});
        return beats.back().id;
      };
      for (unsigned k = 0; k != s.count; ++k) {
        const RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
        if (r.valid && !r.squashed) take(r.u.pc, r.u.group_mask, r.u.tid, k);
      }
      // ooe_decq has one walk port: a warp's decode-queue walk starts after
      // its ROB walk's request and after the walk ahead of it ends; its
      // uops are held to the walk's end, then flushed together.
      uint64_t n = 0;
      for (const Uop &u : decq_) n += u.warp == w;
      const uint64_t d0 = n ? std::max<uint64_t>(s.count + 1, decq_walk_free_ > now_ ? decq_walk_free_ - now_ : 0) : 0;
      uint64_t i = 0;
      for (Uop &u : decq_)
        if (u.warp == w) u.walk_id = take(u.pc, u.group_mask, u.tid, d0 + i++);
      walk_end = n ? d0 + n : s.count;
      // AR 395 (2): without the streaming walk, the queued uops are still
      // held until their beats leave (straggler_walk), so no credit of the
      // warp lands at FET ahead of the beat that names its lanes.
      if ((cfg_.demote_walk || cfg_.straggler_walk) && n) {
        if (cfg_.demote_walk) decq_walk_free_ = now_ + walk_end;
        for (Uop &u : decq_)
          if (u.warp == w) {
            u.walk_pass = now_ + (cfg_.demote_walk ? walk_end : 1);
            ++s.walk_held;
          }
      }
      // A warp held behind a retired converged wait (TI-40) with nothing
      // younger still names the lanes past the wait: one beat at the next
      // PC with the wait's lanes, so FET can step them back to it.
      if (s.bar_hold && s.bar_retired && beats.empty()) take(s.next_pc, s.bar_mask, 0, 0);
    }
    if (cfg_.demote_walk) ++histograms["demote.walk_cycles"][walk_end];
    // own_pc (AR's rev 176): with nothing unretired, FET's own PC is the
    // one past the wait, so the RTL stores no PC for this beat.
    bool own_pc = false;
    if (s.bar_hold && s.bar_retired && !s.count) {
      own_pc = true;
      for (const Uop &u : decq_) own_pc = own_pc && u.warp != w;
    }
    const bool held = s.bar_hold && s.bar_retired;
    const bool held_long = s.bar_long;
    if (held) count("demote.held_wait");
    ++histograms["demote.rewind_beats"][beats.size()];
    if (cfg_.inject_rewind_order) std::reverse(beats.begin(), beats.end());
    for (unsigned c = 0; c != cfg_.ckpts; ++c) s.ckpt[c].live = false;   // FET resets its own
    for (unsigned k = 0; k != s.count; ++k) s.rob[(s.head + k) % s.rob.size()].ckpt_live = false;
    // FET frees the warp's checkpoints itself at the epoch notice, so a
    // free resolved this cycle, which would land with it, is not sent
    // (ccv_ooe_fet_ckpt_free: freed exactly once; V-46).
    withdrawFree(((uint64_t(1) << cfg_.ckpts) - 1) << (unsigned(si) * cfg_.ckpts));
    demote_squash_ = true;
    squashAfter(unsigned(si), -1, true, cfg_.replay_drain);
    demote_squash_ = false;
    s.rat = s.crat;
    s.prat = s.cprat;
    rlog_.squash |= 1u << si;
    sl.ntc |= 1u << si;
    s.chwidth_hold = s.bar_hold = false;
    s.bar_retired = s.bar_long = s.bar_idle = false;
    s.wait_bit = false;   // the restored warp re-executes the wait (OA 666 (4))
    advanceEpoch(unsigned(si), true);
    epochNotice(unsigned(si));
    for (const auto &b : beats) {
      Redirect x;
      x.warp = s.warp;
      x.slot = unsigned(si);
      x.epoch = epoch_[s.warp % kWarpIds];
      x.epoch_only = x.rewind = true;
      x.taken_mask = b.mask;
      x.target_pc = b.pc;
      x.tid = b.tid;
      x.ready = b.ready;
      x.rewind_held = held && !cfg_.inject_beat_unheld;
      x.held_long = x.rewind_held && held_long;
      x.own_pc = x.rewind_held && own_pc;
      x.walk_id = b.id;
      redirects_.push_back(x);
      ++s.rewind_pending;
    }
    s.st = WarpState::kDemoting;
    s.map_sent = false;
    s.dm_fix = 1;   // drain_fixed_max: the acceptance's own cycle
    // AR 395: the walk stays open for the warp's stragglers, which carry the
    // epoch the demotion ended, until the slot is released.
    s.walk_open = cfg_.straggler_walk;
    s.walk_epoch = (epoch_[s.warp % kWarpIds] + cfg_.epochs - 1) % cfg_.epochs;
    if (s.walk_open) rxlog_.wopen |= 1u << si;
    s.walk_covered = covered;
    count("demote");
  }
  demotes_.clear();

  if (kill_pending_) {
    kill_pending_ = false;
    sl.kill = true;
    sl.kill_mask = kill_mask_;
    sl.kill_epoch = kill_epoch_;
    kill_fix_ = 1;   // kill_fixed_max: the landing's own cycle
    for (unsigned si = 0; si != slot_.size(); ++si) {
      Slot &s = slot_[si];
      if (s.st == WarpState::kFree || !((kill_mask_ >> (s.warp % 32)) & 1u)) continue;
      for (unsigned c = 0; c != cfg_.ckpts; ++c) s.ckpt[c].live = false;
      for (unsigned k = 0; k != s.count; ++k) s.rob[(s.head + k) % s.rob.size()].ckpt_live = false;
      // As a demote's (V-46): a free resolved this cycle, or held under
      // ckpt_free_lag, would land after FET freed the warp's checkpoints at
      // the kill's notice (TI-485, OA 436).
      const uint64_t km = ((uint64_t(1) << cfg_.ckpts) - 1) << (si * cfg_.ckpts);
      if ((free_mask_ | free_held_) & km) count("kill.free_withdrawn");
      if (!cfg_.inject_kill_free_kept) withdrawFree(km);
      kill_squash_ = true;
      squashAfter(si, -1, true);
      kill_squash_ = false;
      // OA-618 (2): a discard of the warp still queued (a demotion's or a
      // mispredict's, waiting on a memop credit) is dropped, never sent
      // after the kill.
      if (!cfg_.inject_kill_discard) {
        const size_t before = discards_.size();
        discards_.erase(std::remove_if(discards_.begin(), discards_.end(),
                                       [&](const Memop &d) { return d.warp == s.warp; }),
                        discards_.end());
        count("kill.discard_dropped", before - discards_.size());
        if (before != discards_.size()) ++disc_sent_;   // OA 752: a new head, if any, starts its wait
      }
      killed_ |= 1u << (s.warp % kWarpIds);
      killed_at_[s.warp % kWarpIds] = now_;
      s.rat = s.crat;
      s.prat = s.cprat;
      rlog_.squash |= 1u << si;
      sl.ntc |= 1u << si;
      // OA 696 (1): the warp's queued redirects and rewind beats are dropped
      // (FET ends the warp at the notice and frees its checkpoints). A
      // dropped beat's held decode-queue uops go free as if it had left.
      if (!cfg_.inject_kill_keep_queue) {
        size_t dropped = 0;
        for (auto it = redirects_.begin(); it != redirects_.end();)
          if (it->slot == si) {
            if (it->walk_id) s.walk_sent[it->walk_id] = now_;
            it = redirects_.erase(it);
            ++dropped;
          } else ++it;
        s.rewind_pending = 0;
        count("kill.redirect_dropped", dropped);
      }
      advanceEpoch(si, true);
      epochNotice(si, true);   // its kill flag: the slot's whole flush credit (OA 714)
      s.st = WarpState::kKilling;
      s.walk_open = false;   // a kill drops its stragglers by epoch
      s.kill_epoch = kill_epoch_;
      count("kill");
    }
    // A kill naming nothing OOE holds is acked at once.
    bool any = false;
    for (const Slot &s : slot_) any = any || s.st == WarpState::kKilling;
    if (!any) { out.kill_acks.push_back(kill_epoch_); sl.kill_ack = int(kill_epoch_); }
  }

  // demote_walk (OA 451): a held decode-queue uop is flushed once the walk
  // has passed it; every one the walk held must still be there.
  // AR 395 (2): and no earlier than decq_credit_delay after the beat that
  // carries its lanes leaves, so its credit lands no earlier than the beat.
  {
    for (unsigned si = 0; si != slot_.size(); ++si) {
      Slot &s = slot_[si];
      if (!s.walk_held) continue;
      unsigned left = 0;
      for (auto it = decq_.begin(); it != decq_.end();)
        if (it->warp == s.warp && it->walk_pass) {
          bool wait = now_ < it->walk_pass;
          if (it->walk_id && !cfg_.inject_straggler_early_credit) {
            const auto b = s.walk_sent.find(it->walk_id);
            wait = wait || b == s.walk_sent.end() || now_ < b->second + cfg_.decq_credit_delay;
          }
          if (wait) { ++left; ++it; continue; }
          decq_seq_.erase(decq_seq_.begin() + (it - decq_.begin()));
          ++decq_freed_;
          ++decq_flush_now_;
          it = decq_.erase(it);
          --s.decq;
          --s.walk_held;
          count("demote.walk_flushed");
          ev("epoch_drop", s.warp);
        } else ++it;
      if (s.walk_held != left) {
        err("OA 451: warp %u lost %u held decode-queue uop(s) before the walk passed them", s.warp,
            s.walk_held - left);
        s.walk_held = left;
      }
    }
  }

  // Demotion and kill progress: wait for every outstanding memop and held
  // entry, and for the epoch notice to land in FET (A-74, V-57).
  bool killing = false, kill_done = true;
  for (unsigned si = 0; si != slot_.size(); ++si) {
    Slot &s = slot_[si];
    bool held = false;
    if (s.bar_pv) held = true;   // bar_pend: a report not yet sent
    for (const RobEntry &r : s.rob)
      if (r.valid) {
        sl.hrob |= 1u << si;
        if (si < 8) ++sl.nrob[si];
      }
    for (const RobEntry &r : s.rob)
      held = held || (r.valid && !(cfg_.inject_drain_early && s.st == WarpState::kDemoting && r.squashed &&
                                   r.is_load && r.at_miu && !r.miu_done));
    const bool hnw = held || s.lra_out;
    held = held || s.walk_held;
    held = held || s.lra_out;   // OA 527: a retired load's data not in yet
    if (hnw) sl.hnw |= 1u << si;
    if (s.walk_held) sl.hwalk |= 1u << si;
    // The notice and every rewind beat have landed in FET (TI-24 (3)).
    const bool landed = s.notice_sent && !s.rewind_pending && now_ >= s.notice_lands;
    if (held) sl.held |= 1u << si;
    if (landed) sl.landed |= 1u << si;
    // exited (OA's rev 149): the exit retired, nothing held in the ROB, a
    // deferred free included, so no memop is out at MIU either.
    // OA 520: no exited while the first-fault register is full, so the
    // context cannot end with its fault still on the way to CRU.
    const bool fault_full = cfg_.fault_one_reg && fault_reg_;
    if (s.st == WarpState::kActive && s.exit_retired && !s.exited_sent && !held &&
        (!fault_full || cfg_.inject_fault_stale_exit)) {
      if (fault_full) err("OA 520: exited raised while the first-fault register is full");
      if (s.mo_out) err("OA 582: exited with %u memops counted out at MIU", s.mo_out);
      Status x;
      x.warp = s.warp;
      x.retired_since_restore = s.retired_since_restore;
      x.exited = true;
      checkBarSent(s.warp, "exited");
      out.status.push_back(x);
      s.exited_sent = true;
      count("exited");
    }
    // drain_fixed_max: a cycle none of the bound's explicit terms holds
    // (OA 589 (2)) is the demotion's own.
    if (s.st == WarpState::kDemoting && !held && !s.rewind_pending) ++s.dm_fix;
    if (s.st == WarpState::kDemoting && !held && landed) {
      if (!s.map_sent) {
        RatMap m;
        m.warp = s.warp;
        m.direction = 0;
        std::copy(s.crat.begin(), s.crat.end(), m.gpr.begin());
        std::copy(s.cw.begin(), s.cw.end(), m.w.begin());
        std::copy(s.cprat.begin(), s.cprat.end(), m.pred.begin());
        out.maps.push_back(m);
        s.map_sent = true;
        sl.map |= 1u << si;
        // TI-25: the parked layout, one row per register (no merging), each
        // its position and committed width.
        Parked &pk = parked_[s.warp % kWarpIds];
        for (unsigned a = 0; a != kArchGprs; ++a) {
          const unsigned n = s.crat[a];
          const bool narrow = cfg_.sectioned && !cfg_.full_rows && !isZeroName(n);
          pk.pos[a] = uint8_t(narrow ? namePos(n) : 0);
          pk.w[a] = uint8_t(narrow ? nameWidth(n) : s.cw[a]);
          // A name's width is the committed one, taken at rename (OA's rev
          // 166), so the entry's width is the table's either way.
          if (narrow && nameWidth(n) != s.cw[a])
            err("OI-57: warp %u's R%u parks at width %u, its committed width %u", s.warp, a, nameWidth(n), s.cw[a]);
        }
      } else if (((map_wait >> si) & 1u) && !cfg_.inject_release_early) {
        count("drained.map_wait");   // OA 604: its map still waits in ooe_ratmap
      } else {
        // pc_kept (AR 408, OA 470): nothing retired since the allocation,
        // so RAU's PC stands; the PC this drain would send must be it, or
        // there is none (no uop arrived).
        const bool kept = !s.rsa;
        if (kept) {
          const bool any = s.count || std::any_of(decq_.begin(), decq_.end(),
                                                  [&](const Uop &u) { return u.warp == s.warp; });
          if (any && s.first_pc_valid && s.resume_pc != s.first_pc)
            err("OA 470: warp %u drains with pc_kept, resume PC %#llx, but RAU's is %#llx", s.warp,
                (unsigned long long)s.resume_pc, (unsigned long long)s.first_pc);
          count(s.alloc_restore ? "drained.pc_kept_restore" : "drained.pc_kept_launch");
        }
        checkBarSent(s.warp, "drained");
        out.drained.push_back({s.warp, s.resume_pc, false, kept});
        sl.drained.push_back({s.warp, false, kept});
        drain_fix_[s.warp % kWarpIds] = s.dm_fix + (cfg_.inject_verdict_early ? 0 : cfg_.slot_verdict_lag);
        s.st = WarpState::kDrained;
      }
    }
    if (s.st == WarpState::kKilling) {
      killing = true;
      if (!held && landed) {
        if (cfg_.slot_verdict_lag && !cfg_.inject_verdict_early) {
          kill_release |= 1u << si;
          sl.release |= 1u << si;   // stays killing until its release, next cycle's first act
        } else releaseSlot(si);
      } else {
        kill_done = false;
      }
    }
  }
  // kill_fixed_max (OA 587): a cycle no killing slot is held is the kill's own.
  if (killing) {
    bool kh = false;
    for (unsigned si = 0; si != slot_.size(); ++si) kh = kh || (slot_[si].st == WarpState::kKilling && ((sl.held >> si) & 1u));
    if (!kh) ++kill_fix_;
  }
  if (killing && kill_done) {
    const uint64_t kf = kill_fix_ + (cfg_.inject_verdict_early ? 0 : cfg_.slot_verdict_lag);
    uint64_t &km = counters["kill.fixed_max"];
    km = std::max(km, kf);
    ++histograms["kill.fixed"][kf];
    ev("kill_fixed_max", 0, kf);
    if (cfg_.kill_fixed_max && kf > cfg_.kill_fixed_max) {
      count("kill.fixed_late");
      ev("kill_fixed_late", 0, kf);
      err("OA 587: kill epoch %u took %llu cycles of OOE's own, over kill_fixed_max %u", kill_epoch_,
          (unsigned long long)kf, cfg_.kill_fixed_max);
    }
    for (unsigned w = 0; w != 32; ++w)
      if ((kill_mask_ >> w) & 1u) checkBarSent(w, "kill_ack");
    out.kill_acks.push_back(kill_epoch_);
    sl.kill_ack = int(kill_epoch_);
  }
  for (unsigned si = 0; si != slot_.size() && si != 8; ++si) {
    const Slot &s = slot_[si];
    static const uint8_t code[] = {0, 1, 2, 3, 5, 6};
    sl.st[si] = s.st == WarpState::kDemoting && s.map_sent ? 4 : code[unsigned(s.st)];
    if ((kill_release >> si) & 1u) sl.st[si] = 0;   // ooe_slot's EMPTY with its rel
    sl.warp[si] = s.warp;
    sl.ctaid[si] = s.ctaid;
    sl.wic[si] = s.warp_in_cta;
    sl.barc[si] = s.bar_count;
    sl.cta[si] = s.cta_slot;
  }
  for (unsigned w : demotes_held_)
    if (slotOf(w) >= 0) sl.dmh |= 1u << slotOf(w);
  {
    VerdictHold v;
    v.due = now_ + (cfg_.inject_verdict_early ? 0 : cfg_.slot_verdict_lag);
    v.release = kill_release;
    v.maps.assign(out.maps.begin() + n_maps, out.maps.end());
    v.drained.assign(out.drained.begin() + n_drained, out.drained.end());
    v.acks.assign(out.kill_acks.begin() + n_acks, out.kill_acks.end());
    out.maps.resize(n_maps);
    out.drained.resize(n_drained);
    out.kill_acks.resize(n_acks);
    if (v.due <= now_) due_now.push_back(std::move(v));
    else verdict_held_.push_back(std::move(v));
    for (VerdictHold &d : due_now) {
      out.maps.insert(out.maps.end(), d.maps.begin(), d.maps.end());
      out.drained.insert(out.drained.end(), d.drained.begin(), d.drained.end());
      out.kill_acks.insert(out.kill_acks.end(), d.acks.begin(), d.acks.end());
    }
  }

  if (released_) {
    for (unsigned si = 0; si != slot_.size(); ++si) {
      Slot &s = slot_[si];
      if (s.st == WarpState::kFree || !((released_ >> (s.warp % 32)) & 1u)) continue;
      // ccv_syu_ooe_rel answers a held wait that has reported (TI-40); any
      // other is stale (a demotion took the hold first) and is dropped.
      if (s.bar_hold && s.bar_retired) {
        s.bar_hold = false;
        s.bar_retired = false;
        s.bar_long = false;
        s.bar_idle = false;
        count("bar.release");
      } else {
        count("bar.release_dropped");
      }
    }
    released_ = 0;
  }
}

// ---- retire (V-19, V-24) -------------------------------------------------------------------

void Core::retire() {
  unsigned ports = 0, bars_picked = 0;
  // rob_retire_lag (OA 420): a pick's effects wait for the next cycle's start.
  auto act = [this](std::function<void()> f) {
    if (cfg_.rob_retire_lag) ret_defer_.push_back(std::move(f));
    else f();
  };
  // bar_pend (OA 448 (2) B): send one pending report, rotating over slots.
  // A slot's register frees only after the cycle it is picked: ooe_rob_w
  // sees the picker's grant as an input, so the stop reads the register as
  // the cycle started (bar_pv0).
  // OA 700: a report goes out only with a ccv_ooe_syu_bar credit; one
  // already on out.bars this cycle (rob_retire_lag's) has taken one.
  bar_credit_ = bar_credit_in_ > out.bars.size() ? bar_credit_in_ - unsigned(out.bars.size()) : 0;
  while (bar_credit_ && !bar_unsent_.empty()) {   // inject_bar_credit_skip's queue drains
    out.bars.push_back(bar_unsent_.front());
    bar_unsent_.pop_front();
    --bar_credit_;
  }
  uint64_t bar_pv0 = 0;
  if (cfg_.bar_pend) {
    for (unsigned k = 0; k != slot_.size(); ++k) if (slot_[k].bar_pv) bar_pv0 |= uint64_t(1) << k;
    for (unsigned k = 0; k != slot_.size(); ++k) {
      const unsigned si = (rr_bar_ + k) % slot_.size();
      if (!slot_[si].bar_pv) continue;
      if (!bar_credit_) { count("bar_pend.credit_wait"); break; }
      --bar_credit_;
      const Bar b = slot_[si].bar_pb;
      slot_[si].bar_pv = false;
      act([this, b] { out.bars.push_back(b); });
      rr_bar_ = (si + 1) % slot_.size();
      break;
    }
  }
  for (unsigned k = 0; k != slot_.size(); ++k) {
    const unsigned si = (rr_select_ + k) % slot_.size();
    Slot &s = slot_[si];
    if (s.st != WarpState::kActive) continue;
    // Head-stall timer: the demotion triggers' input (Demotion; Q18).
    if (s.count) {
      const unsigned h = tagOf(si, s.head);
      // rob_alloc_lag: an entry held past its allocation is not yet in the
      // ROB's window, so it becomes the head (fault_head_only 2's
      // registered head) only once it reaches it.
      const RobEntry &hr = s.rob[s.head];
      if (s.head_seen != h && !(hr.alloc_held && now_ < hr.ret_at)) {
        s.head_seen = h; s.head_since = now_; s.stalled_reported = s.miss_reported = false;
      }
    }
    unsigned n = 0, slot_commits = 0;
    bool slot_bar = false;   // bar_pend: a barrier op retired in this window
    bool after_branch = false;
    while (n != cfg_.retire_per_rob && s.count && !s.fault_stop) {
      RobEntry &r = s.rob[s.head];
      if (r.complete && now_ < r.ret_at && r.alloc_held) count("retire.alloc_lag_wait");
      // OA 527: a plain load MIU accepted with no fault retires before its
      // data; its RS entry and destination wait for the fill.
      const bool lra_now = lraOk(s, r);
      if (!lra_now && (!r.complete || now_ < r.ret_at)) break;
      // resolve_lag: a branch retires only once its resolution has acted;
      // under retire_lag 0 it would otherwise retire in its completion's
      // cycle and its squash would be lost.
      if (r.res_pend && !cfg_.inject_retire_unresolved) { count("retire.res_pend"); break; }
      // resolve_lag: a branch ends its window, so nothing younger retires
      // beside it before its resolution has acted.
      if (after_branch) { count("retire.branch_ends_window"); break; }
      after_branch = cfg_.resolve_lag && cfg_.branch_ends_window && r.u.attr.branch;
      if (r.fault) {
        // fault_head_only (ROB slice 4): 1 takes it on the window's port 0
        // alone; 2 only once it was the head a cycle before (the RTL's
        // registered head), so a fault behind older retirees waits there.
        if ((n && cfg_.fault_head_only) || (cfg_.fault_head_only >= 2 && s.head_since >= now_)) {
          count("retire.fault_waits_head");
          break;
        }
        // Faults are taken at retirement: stop, report, let RAU's kill clean
        // up (Faults; V-24). OOE does not squash.
        s.fault_stop = true;
        Status st;
        st.warp = s.warp;
        st.fault_taken = true;
        st.retired_since_restore = s.retired_since_restore;
        Fault f;
        f.tid = r.u.tid;
        f.warp = s.warp;
        f.cta_slot = cfg_.inject_cta_slot_zero ? 0 : s.cta_slot;
        f.cause = r.fault_cause;
        f.pc = r.u.pc;
        f.lane_mask = r.fault_lanes;
        // The address comes from the warp's register (V-74), which must hold
        // the head's when the head's fault came from MIU.
        f.address = s.fa_valid && s.fa_idx == s.head ? s.fa_addr : 0;
        if (r.at_miu && (!s.fa_valid || s.fa_idx != s.head || s.fa_addr != r.fault_addr))
          err("V-74: the fault-address register does not hold rob tag %u's address", tagOf(si, s.head));
        roblog_.fault.push_back({si, s.head, r.fault_cause, r.u.pc, r.fault_lanes, f.address});
        // OA 520: one first-fault register. A fault taken while it is full
        // stops its warp and reaches RAU as fault_taken, but not CRU.
        const bool report = !cfg_.fault_one_reg || !fault_reg_;
        if (cfg_.fault_one_reg) fault_reg_ = true;
        if (!report) count("fault.not_reported");
        act([this, st, f, report] {
          out.status.push_back(st);
          if (report) out.faults.push_back(f);
        });
        count("fault");
        ev("fault", s.warp, r.fault_cause, r.u.pc, r.u.tid);
        break;
      }
      if (r.is_store && !r.committed) {
        if (ports == cfg_.retire_msgs) { count("stall.retire_port"); robStop("retire port"); break; }
        if (cfg_.commit_per_slot && slot_commits) { count("stall.commit_slot_port"); break; }
        ++slot_commits;
        Commit c;
        c.tid = r.u.tid;
        c.port = cfg_.commit_per_slot ? si : ports;
        ++ports;
        c.rob_tag = tagOf(si, s.head);
        act([this, c] { out.commits.push_back(c); });
        r.committed = true;
        roblog_.commit.push_back({si, s.head});
      }
      // OA 527: marked only once nothing above stops the retire.
      if (lra_now) {
        const unsigned e = r.rs_main;
        // OA 533: never before its sent-safe event (MA: retire-before-safe).
        if (safe_seen_ && !r.safe) err("OA 533: load rob tag %u retired before its safe event", tagOf(si, s.head));
        lra_rob_[e] = r;
        lra_rob_[e].lra_tag = tagOf(si, s.head);
        rs_[e].lra = true;
        ++s.lra_out;
        count("lra.retire");
      }
      const unsigned idx = s.head;
      act([this, si, idx] {
      Slot &s = slot_[si];
      RobEntry &r = s.rob[idx];
      // Commit the mapping; free the one it replaced: no older instruction
      // can still read it, and every younger one reads the new name.
      // A width commit (piece (h)): as the committed table's write below.
      const bool wc = r.u.attr.serial == kSerChwidth || (r.u.attr.commit_width && !cfg_.inject_sibling_uncommitted);
      if (r.alloc_gpr || r.u.pred_we || wc) {
        RatLog::Ret w;
        w.slot = si;
        w.gwe = r.alloc_gpr;
        w.dst = r.u.dst & 15;
        w.gname = r.pnew;
        w.pwe = r.u.pred_we;
        w.pdst = r.u.pred_dst & 3;
        w.pname = r.ppnew;
        w.wc = wc;
        w.wv = r.u.imm & 3u;
        rlog_.ret.push_back(w);
      }
      {
        RobLog::Ret q;
        q.slot = si;
        q.idx = idx;
        q.gwe = r.alloc_gpr;
        q.dst = r.u.dst & 15;
        q.gname = r.pnew;
        q.gold = r.alloc_gpr ? r.pold : 0;
        q.gsec = r.alloc_gpr ? sectionsOf(r.pold) : 0;
        q.pwe = r.u.pred_we;
        q.pdst = r.u.pred_dst & 3;
        q.pname = r.ppnew;
        q.pold = r.ppold;
        q.pfree = r.u.pred_we && cfg_.rename_preds && r.ppold != cfg_.pred_zero;
        q.wc = wc;                       // piece (h): as RatLog's
        q.wv = r.u.imm & 3u;
        roblog_.ret.push_back(q);
      }
      if (r.alloc_gpr) {
        s.crat[r.u.dst & 15] = r.pnew;
        freeGpr(si, cfg_.inject_free_new ? r.pnew : r.pold);
      }
      // An atomic's temporaries: N, and T for red (AR-21).
      if (r.ptmp_t != kNoEntry) freeGpr(si, r.ptmp_t);
      if (r.ptmp_n != kNoEntry) freeGpr(si, r.ptmp_n);
      if (r.u.pred_we) {
        if (cfg_.rename_preds) {
          s.cprat[r.u.pred_dst & 3] = r.ppnew;
          freePred(si, r.ppold);
        } else {
          s.cprat[r.u.pred_dst & 3] = r.ppnew;
        }
      }
      });
      if (r.u.attr.serial == kSerChwidth) {
        s.chwidth = r.u.imm & 3u;     // temporary: A-75 names the field
        s.cw[r.u.dst & 15] = uint8_t(r.u.imm & 3u);   // the committed table (OI-57)
        // cw_hold_lag: the hold lifts cw_hold_lag cycles after the next
        // cycle's start, which is when the retire alone would lift it.
        if (cfg_.cw_hold_lag) s.chwidth_rel = now_ + 1 + cfg_.cw_hold_lag;
        else s.chwidth_hold = false;
      } else if (r.u.attr.commit_width && !cfg_.inject_sibling_uncommitted) {
        // A chwidth.multi sibling (AR-24 (c)): its register's width commits
        // at its retire, before the last sibling's, which lifts the hold.
        s.cw[r.u.dst & 15] = uint8_t(r.u.imm & 3u);
        count("chwidth.sibling");
      }
      // TI-27 (OA's rev 170): the warp is done at its final exit's retire,
      // when every lane has a retired exit; a partial exit (div's or
      // spinwait's shape) leaves it running.
      // Barrier reports at retire (TI-40, AR's revs 161-164): every arrive,
      // wait and exit, one a cycle (ccv_ooe_syu_bar is rate 1). Nothing
      // leaves before it retires, so no report is recalled.
      const bool bar_rep = (r.u.attr.serial == kSerBarrier || r.u.attr.serial == kSerArrive || r.u.shape.exit ||
                            isWaitSer(r.u.attr.serial) || r.u.attr.serial == kSerBarInit ||
                            r.u.attr.serial == kSerMonitor) &&
                           !r.fault && !r.u.cause;
      if (cfg_.bar_pend) {
        if (bar_rep && ((((bar_pv0 >> si) & 1u) && !cfg_.inject_bar_pend_overwrite) || slot_bar)) { count("stall.bar_pend"); robStop("barrier pending"); break; }
      } else if (bar_rep && bars_picked) { count("stall.bar_port"); robStop("barrier port"); break; }
      else if (bar_rep && !bar_credit_ && !cfg_.inject_bar_credit_skip) {
        // OA 700/703: no credit, so this slot's retire stops at the report;
        // OOE queues none. Counted per slot too, to tell SYU's hold from a
        // slot's own report rate.
        count("stall.bar_credit");
        count("stall.bar_credit.s" + std::to_string(si));
        robStop("barrier credit");
        break;
      }
      if (bar_rep) {
        Bar b;
        b.tid = r.u.tid;
        b.warp = s.warp;
        b.cta_slot = cfg_.inject_cta_slot_zero ? 0 : s.cta_slot;
        const bool wt = isWaitSer(r.u.attr.serial);
        const bool init = r.u.attr.serial == kSerBarInit;
        const bool mon = r.u.attr.serial == kSerMonitor;   // OI-425: barrier_id, phase_mask 0
        b.kind = r.u.shape.exit ? kBarExit : r.u.attr.serial == kSerArrive ? kBarArrive
                 : r.u.attr.serial == kSerTWait ? kBarTWait : r.u.attr.serial == kSerMWait ? kBarMWait
                 : init ? kBarInit : mon ? kBarMonitor : r.u.shape.pdata ? kBarWaitPhase : kBarWait;
        b.barrier_id = r.u.shape.exit || wt || mon ? 0
                       : init ? r.u.imm & ((1u << kBarInitIdBits) - 1u) : r.u.imm;    // temporary: A-75 names the field
        b.issue_mask = r.u.group_mask;
        b.guard_mask = !r.u.shape.exit && r.u.shape.guard ? r.bar_guard : ~0u;
        // OA 699 (a): DEC never marks an exit guarded (c_exit's guard is
        // false), so an exit's lanes are issue_mask; a guarded one would
        // need guard_mask = bar_guard and issue&guard exited lanes.
        if (r.u.shape.exit && r.u.shape.guard) err("OA 699 (a): warp %u retires a guarded exit", s.warp);
        // wait.phase's phases, or a wait's wait_count / mwait_bound overlay.
        b.phase_mask = b.kind == kBarWaitPhase || (wt && !cfg_.inject_wait_count_zero) ? r.bar_phase : 0;
        // A barrier init's init_count overlay (OI-424): DEC's imm[15:6].
        if (init) b.phase_mask = (r.u.imm >> kBarInitIdBits) & ((1u << kBarInitCountBits) - 1u);
        b.held = (b.kind == kBarWait || b.kind == kBarWaitPhase) && s.bar_hold && !s.bar_retired &&
                 (convergedWait(r.u) || (cfg_.inject_parked_idle_hold && parkedIdle(r.u)));
        ++bars_picked;
        if (cfg_.bar_pend) { s.bar_pv = true; s.bar_pb = b; slot_bar = true; }
        else if (!bar_credit_) { bar_unsent_.push_back(b); count("bar.unsent_injected"); }   // the control
        else if (cfg_.inject_bar_monitor_reorder && mon && !mon_stash_v_) {
          mon_stash_ = b;                       // OI-425's control: held past the warp's next report
          mon_stash_v_ = true;
          count("bar.monitor_reorder_injected");
        } else {
          --bar_credit_;
          if (cfg_.rob_retire_lag) bar_deferred_.push_back(b.warp);   // unsent until the registered pick acts
          act([this, b] {
            out.bars.push_back(b);
            if (!bar_deferred_.empty()) bar_deferred_.pop_front();
            if (mon_stash_v_ && mon_stash_.warp == b.warp) { bar_unsent_.push_back(mon_stash_); mon_stash_v_ = false; }
          });
        }
        count(b.kind == kBarExit ? "bar.report.exit" : b.kind == kBarArrive ? "bar.report.arrive"
              : b.kind == kBarTWait ? "bar.report.twait" : b.kind == kBarMWait ? "bar.report.mwait"
              : b.kind == kBarInit ? "bar.report.init" : b.kind == kBarMonitor ? "bar.report.monitor"
              : b.kind == kBarWaitPhase ? (b.held ? "bar.report.phase_held" : "bar.report.phase") : b.held ? "bar.report.wait_held" : "bar.report.wait");
        // The wait bit rises with the report (OA 666 (2)).
        if (wt) { s.wait_bit = true; s.wait_reported = false; s.wait_since = now_; }
        if (b.held) {
          // The hold stays until SYU's answer (ccv_syu_ooe_rel).
          s.bar_retired = true;
          s.bar_long = r.u.ilen == 1;
          s.bar_mask = r.u.group_mask;
        }
      }
      // The barrier demotion timer starts at a held wait's retire, or a
      // marked wait's or exit's that leaves nothing younger in the ROB (FET
      // spec; AR's rev 186): no other uop's mark starts it, a converged
      // chwidth's (O-81) among them. A parked-idle wait of serial 2, 6 or 7
      // is marked (FA-30, OA 711); an unmarked timed wait is not.
      const bool marked = r.u.all_waiting && (convergedWait(r.u) || parkedIdle(r.u) || r.u.shape.exit);
      if ((r.u.attr.serial == kSerBarrier && s.bar_hold && s.bar_retired) || (marked && s.count == 1)) {
        s.bar_idle = true;
        s.bar_idle_reported = false;
        s.bar_idle_since = now_;
      }
      if (r.u.shape.exit) {
        uint32_t &lanes = exit_lanes_[s.warp % kWarpIds];
        lanes |= r.u.group_mask;
        if (r.u.shape.final_exit) {
          const uint32_t want = launch_lanes_[s.warp % kWarpIds];
          if ((lanes & want) != want)
            err("TI-27: warp %u's final exit retired with lanes %08x yet to exit", s.warp, want & ~lanes);
          lanes = 0;     // the warp_id's next warp starts afresh
          s.exit_retired = true;
        } else {
          count("exit.partial");
        }
      }
      const uint64_t next = r.u.pc + 2 * (r.u.ilen + 1);
      s.next_pc = r.u.attr.branch && r.taken ? next + uint64_t(2 * int64_t(int32_t(r.u.imm))) : next;
      if (!cfg_.inject_pc_kept_lost) s.rsa = true;
      if (si < 8) slotlog_.ret |= 1u << si;
      Retired rt;
      rt.tid = r.u.tid;
      rt.warp = s.warp;
      rt.rob_tag = tagOf(si, s.head);
      rt.exit = r.u.shape.exit && r.u.shape.final_exit;   // the warp's last (TI-27)
      rt.writes_gpr = r.alloc_gpr;
      rt.dst = r.u.dst & 15;
      rt.pnew = r.pnew;
      rt.writes_pred = r.alloc_pred;
      rt.pdst = r.u.pred_dst & 3;
      rt.ppnew = r.ppnew;
      retired.push_back(rt);
      ev("retire", s.warp, rt.rob_tag, r.u.group_mask, r.u.tid);
      // Saturating (CCV_W_RETIRED_CNT's contract), as ooe_slot counts.
      // OA 585 (16): instructions, each at its last uop's retire. DEC sends
      // no last-uop mark yet (ccv_dec_ooe_uop), so the model reads the
      // instruction from the trace id's seq (uidSeq; cracked uops share it,
      // TI-36): the last uop is the one whose next ROB entry is another
      // instruction's. A sibling allocated after that retire is not counted
      // again.
      {
        const uint32_t q = ccv::uidSeq(r.u.tid);
        const bool more = s.count > 1 && ccv::uidSeq(s.rob[(s.head + 1) % cfg_.rob_depth].u.tid) == q;
        if (cfg_.inject_count_uops || (!more && !(s.ret_seq_valid && s.ret_seq == q))) {
          if (s.retired_since_restore < (1u << ccv::kWRetiredCnt) - 1) ++s.retired_since_restore;
          s.ret_seq = q;
          s.ret_seq_valid = true;
        } else if (!more) {
          count("retire.count_late_sibling");
        }
      }
      act([this, si, idx] {
        slot_[si].rob[idx] = RobEntry();
        robFreed(si, idx, true);
      });
      s.head = (s.head + 1) % cfg_.rob_depth;
      --s.count;
      ++n;
    }
    ++histograms["retire_per_cycle"][n];
    // Active slot-cycles (OI-504, FA's PF-73): the head_wait bins' denominator,
    // a slot whose ROB held a uop at this cycle's retire (before it retired).
    if (s.count + n) count("retire.slot_cycles");
    // Why the head waits (TI's rev 193): a cycle that retires nothing with
    // an incomplete head, counted once under its first cause: the ROB full,
    // else the head's kind and state. A lane op by its RS entry (TI's rev
    // 198): unissued, issued and unconfirmed, or confirmed (or its entry
    // freed) awaiting RCU's done.
    if (!n && s.count && !s.fault_stop && !s.rob[s.head].complete) {
      const RobEntry &h = s.rob[s.head];
      const char *lane = "retire.head_wait.lane_confirmed";
      if (!h.is_mem && !h.u.attr.branch && !h.u.attr.exec_rcu)
        for (const RsEntry &e : rs_)
          if (e.valid && e.slot == si && e.rob == s.head && e.cls == RsCls::kRcu && !e.confirmed) {
            lane = e.issued ? "retire.head_wait.lane_unconfirmed" : "retire.head_wait.lane_unissued";
            break;
          }
      count("retire.head_wait");
      count(s.count == cfg_.rob_depth ? "retire.head_wait.rob_full"
            : h.is_load ? (h.at_miu ? "retire.head_wait.load_at_miu" : "retire.head_wait.load_unissued")
            : h.is_store ? "retire.head_wait.store"
            : h.is_mem ? "retire.head_wait.mem_other"
            : h.u.attr.branch ? "retire.head_wait.branch"
            : h.u.attr.exec_rcu ? "retire.head_wait.rcu" : lane);
    }
    // Demotion triggers at the head (Q18): reported to RAU, which decides.
    // None while the head is an atomic in progress (V-70).
    if (s.count && !s.fault_stop && atomAtHead(si)) count("demote_trigger.held_atomic");
    if (s.count && !s.fault_stop && !atomAtHead(si)) {
      const RobEntry &h = s.rob[s.head];
      const uint64_t stall = now_ - s.head_since;
      // The MLC-miss trigger as OA's rev 151 defines it (AR's rev 101, TI-24
      // (5)): a load still outstanding at MIU, blocked past the threshold,
      // which exceeds MLC's worst hit (CCV_LAT_MLC_HIT_MAX). The completion's
      // mlc_miss comes with the data, too late to demote on.
      // OA 528 (b): under load_retire_at_accept the load has left the ROB,
      // so the head blocks instead on a consumer of its pending register:
      // the oldest unretired uop waiting on a load retired at acceptance and
      // not yet filled triggers alike, past the same threshold.
      unsigned lw = kNoEntry;
      if (cfg_.load_retire_at_accept && !cfg_.inject_lra_no_trigger && h.rs_main != kNoEntry &&
          rs_[h.rs_main].valid && !rs_[h.rs_main].issued)
        for (unsigned e = 0; e != n_ && lw == kNoEntry; ++e)
          if (rs_[e].valid && rs_[e].lra && rs_[e].slot == si && depBit(h.rs_main, e)) lw = e;
      const bool miss = (h.is_load && h.at_miu && !h.miu_done) || lw != kNoEntry;
      // OA 585 (2): re-reported every demote_mlc_miss cycles while the same
      // head stays stalled on its miss (RAU may have refused or been busy);
      // a new head restarts the timer.
      const bool rearm = s.miss_reported && now_ - s.miss_rep_at >= cfg_.demote_mlc_miss;
      if (miss && stall > cfg_.demote_mlc_miss && (!s.miss_reported || (rearm && !cfg_.inject_mlc_no_rearm))) {
        out.status.push_back({s.warp, false, true, true, s.retired_since_restore});
        out.status.back().memops_out = moOut(s);   // OA 585 (4): on this report only
        s.miss_rep_at = now_;
        if (s.miss_reported) {
          count("demote_trigger.mlc_miss.rearm");
        } else {
          s.miss_reported = true;
          (lw != kNoEntry ? lra_rob_[lw] : s.rob[s.head]).mlc_trig = true;
          if (lw != kNoEntry) count("demote_trigger.mlc_miss.lra_consumer");
          count("demote_trigger.mlc_miss");
        }
        oev(OoeEv::kDemoteTrigger, s.warp, 0, stall, h.u.tid);
      }
      // OA 585 (1) (WA-16 (3)): no head-stall fallback report. RAU times
      // CCV_DEMOTION_THRESHOLD itself, as its waiting-warp period. The
      // legacy report stays behind demote_fallback (0, off, by default)
      // only for the RAU fallback-policy runs that still set it, until RAU
      // keeps its own timer.
      const unsigned lim = cfg_.demote_fallback;
      // OA 782 (2): a restored warp is exempt until its head retires once,
      // so every demote and restore round retires an instruction.
      const bool exempt = !s.retired_since_restore && !cfg_.inject_fallback_no_exempt;
      if (lim && stall > lim && !s.stalled_reported && exempt) count("demote_trigger.fallback_exempt");
      if (lim && stall > lim && !s.stalled_reported && !exempt) {
        if (!s.retired_since_restore && cfg_.inject_fallback_no_exempt != 2)
          err("OA 782: warp %u reports the stall fallback after its restore, before its head retired", s.warp);
        out.status.push_back({s.warp, false, true, miss && (s.miss_reported || cfg_.inject_fallback_claims_mlc),
                                 s.retired_since_restore});
        s.stalled_reported = true;
        count("demote_trigger.fallback");
        oev(OoeEv::kDemoteTrigger, s.warp, 2, stall, h.u.tid);
      }
    }
    // The barrier demotion timer (TI-40): started at a held wait's retire,
    // or a marked uop's that left the ROB empty; it fires once the ROB has
    // stayed empty past demote_barrier.
    if (!s.count && s.bar_idle && !s.bar_idle_reported && now_ - s.bar_idle_since > cfg_.demote_barrier) {
      out.status.push_back({s.warp, false, true, false, s.retired_since_restore});
      s.bar_idle_reported = true;
      count("demote_trigger.barrier");
      oev(OoeEv::kDemoteTrigger, s.warp, 1, now_ - s.bar_idle_since, 0);
    }
    // The WAIT trigger (OA 666 (2), TI-802): the barrier's timer, restarted
    // while the ROB holds anything (the warp's other lanes are moving), and
    // past demote_wait reported once with stalled and waiting.
    if (s.wait_bit && s.count) s.wait_since = now_;
    if (!s.count && s.wait_bit && !s.wait_reported && now_ - s.wait_since > cfg_.demote_wait) {
      out.status.push_back({s.warp, false, true, false, s.retired_since_restore});
      out.status.back().waiting = true;
      s.wait_reported = true;
      count("demote_trigger.wait");
      oev(OoeEv::kDemoteTrigger, s.warp, 3, now_ - s.wait_since, 0);
    }
  }
}

// ---- select (Select; Q-4) --------------------------------------------------------------------

/// The fixed-window predicate fallback (Config::rename_preds off): a write
/// to a window register waits until every older reader of it has issued in
/// an earlier cycle and every older writer of it has completed.
bool Core::predHold(unsigned slot, const RobEntry &r) const {
  if (cfg_.rename_preds || !r.u.pred_we) return false;
  const Slot &s = slot_[slot];
  const unsigned me = r.ppnew;
  for (unsigned k = 0; k != s.count; ++k) {
    const RobEntry &o = s.rob[(s.head + k) % s.rob.size()];
    if (&o == &r) break;
    if (!o.valid) continue;
    if (o.u.pred_we && o.ppnew == me && !o.complete) return true;     // WAW
    bool reads = false;
    if ((o.u.shape.guard || o.u.shape.pdata) && o.ppguard == me) reads = true;
    if (o.u.shape.pred_logic && (o.pq[0] == me || o.pq[1] == me)) reads = true;
    if (o.u.pred_we && o.merge && o.ppold == me) reads = true;
    if (!reads) continue;
    if (o.complete) continue;
    const bool issued_before = o.rs_main == kNoEntry ||
        (rs_[o.rs_main].issued && rs_[o.rs_main].issue_at < now_);
    if (!issued_before) return true;                                    // WAR
  }
  return false;
}

std::vector<bool> pickResources(const std::vector<PickReq> &req, unsigned nres, unsigned *lost,
                                unsigned fallback) {
  std::vector<size_t> win(nres, SIZE_MAX);
  for (size_t e = 0; e != req.size(); ++e)
    for (unsigned k = 0; k != nres; ++k)
      if (((req[e].res >> k) & 1u) && (win[k] == SIZE_MAX || req[e].age < req[win[k]].age)) win[k] = e;
  std::vector<bool> grant(req.size(), false);
  for (size_t e = 0; e != req.size(); ++e) {
    bool all = true, some = false;
    for (unsigned k = 0; k != nres; ++k)
      if ((req[e].res >> k) & 1u) {
        if (win[k] == e) some = true;
        else all = false;
      }
    grant[e] = all && req[e].res != 0;
    if (lost && !all && some) ++*lost;
  }
  if (!fallback || nres < 4) return grant;
  // The fallback picks, each the oldest of its own requesters: f1[k], those
  // naming section k alone; u[h], those naming half h exactly or one of its
  // sections alone.
  auto oldest = [&](auto names) {
    size_t best = SIZE_MAX;
    for (size_t e = 0; e != req.size(); ++e)
      if (names(req[e].res) && (best == SIZE_MAX || req[e].age < req[best].age)) best = e;
    return best;
  };
  bool free_[4];
  size_t f1[4];
  for (unsigned k = 0; k != 4; ++k) {
    free_[k] = win[k] == SIZE_MAX || !grant[win[k]];
    f1[k] = oldest([k](unsigned r) { return r == (1u << k); });
  }
  std::vector<bool> fb(grant);
  for (unsigned h = 0; h != 2; ++h) {
    const unsigned a = 2 * h, b = a + 1, pair = 3u << a;
    const size_t u = oldest([&](unsigned r) { return r == pair || r == (1u << a) || r == (1u << b); });
    const bool half = fallback >= 2 && free_[a] && free_[b] && u != SIZE_MAX && req[u].res == pair;
    if (half) {
      fb[u] = true;
      continue;
    }
    for (unsigned k : {a, b})
      if (free_[k] && f1[k] != SIZE_MAX) fb[f1[k]] = true;
  }
  return fb;
}

/// Select over resources (OI-31, OI-33): S0-S3, R and P0-P3, bits 0 to 8.
/// Each resource grants its oldest ready requester; an entry issues only
/// if it wins every resource its footprint names, so co-issued footprints
/// are disjoint by construction (V-60) and no grant count feeds another
/// pick. The oldest ready entry wins all its resources, so it always
/// issues. A masked load's copy is a lane op of its own and issues at
/// least a cycle before its load (V-61).
bool Core::memopOrderOk(const Slot &s, const RobEntry &r) const {
  // Program order per warp (OI-15), or OA-13's relaxation: a plain load
  // passes older loads, never a store, atomic, fence or ordered access.
  const bool plain_load = r.is_load && r.u.ordering == 0 && r.u.attr.mem_kind == kMemKLoad;
  for (unsigned k = 0; k != s.count; ++k) {
    const RobEntry &o = s.rob[(s.head + k) % s.rob.size()];
    if (&o == &r) break;
    // An older atomic holds younger memops until its last write (AR-21).
    if (o.valid && o.atomic && !o.atom_final) return false;
    if (!o.valid || !o.is_mem || o.rs_main == kNoEntry || rs_[o.rs_main].issued) continue;
    if (cfg_.loads_pass_loads && plain_load && o.is_load && o.u.ordering == 0 &&
        o.u.attr.mem_kind == kMemKLoad)
      continue;
    return false;
  }
  return true;
}

bool Core::migInFlight() const {
  for (const Slot &s : slot_)
    if (s.st == WarpState::kAllocated || s.st == WarpState::kDrained || (s.st == WarpState::kDemoting && s.map_sent))
      return true;
  return false;
}

/// MA-5 (AR 345/347, OA-412): what each ccv_ooe_miu_memop slot may still
/// carry this cycle. With the payload stage, last cycle's grants leave now
/// and spend their credits first.
void Core::memopCreditsLeft() {
  if (!mcred_set_) return;
  static_assert(sizeof(mleft_) == sizeof(mcred_), "four slots");
  const bool first = mprev_[0] == ~0u;
  for (unsigned p = 0; p != 4; ++p) {
    mleft_[p] = mcred_[p];
    mdepth_[p] = std::max(mdepth_[p], mcred_[p]);   // the slot's depth: its most credits
    // What came back since last cycle: the credits now less last cycle's
    // A (its departures already out of it).
    if (!first && mcred_[p] > mprev_[p]) wlog_.sel_cret |= 1u << p;
  }
  if (cfg_.payload_stages)
    for (const Memop &m : held_memops_)
      if (m.port < 4 && mleft_[m.port] && !(m.row == 3 && cfg_.a3_credit_free && !cfg_.inject_a3_credit))
        --mleft_[m.port];   // MA-40: a credit-free A3 spends none
  wlog_.sel_cok = mcok_;
}

/// The flag for the next cycle, as ooe_sched registers it (see
/// memopCredits()); A is mleft_, before this cycle's grants.
void Core::memopCreditsNext() {
  if (!mcred_set_) return;
  // OA 760 (b), as built (OI-479): the reserve is kept only while some warp
  // holds an uncommitted store in its ROB (a store commits at retire), or a
  // discard is queued (the demotion squashed those entries, but MIU still
  // holds them until the discard). OA's narrower condition, a memop at MIU
  // behind its own warp's store, fails the unit case: the first store
  // itself takes the last credit before anything is behind it, and MIU
  // returns none while it is held (MA 679). The reserve
  // is kept on pipe 0 only: a bulk discard takes P0 (sectioned) or the
  // first memop port (unsectioned), so a credit kept on any other pipe can
  // never be a discard's.
  resv_hold_ = 0;
  if (cfg_.discard_reserve_cond && !cfg_.inject_reserve_cond_off) {
    bool any = !discards_.empty() || cfg_.discard_reserve_cond == 2;   // 2: pipe 0 always (a price arm)
    for (const Slot &s : slot_) {
      bool store = false;
      for (unsigned k = 0; k != s.count && !any; ++k) {
        const RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
        if (!cfg_.inject_reserve_cond_narrow) { any = r.valid && r.is_store && !r.squashed; continue; }
        if (!r.valid) continue;   // OA 761 (1)'s control: own-warp-blocked only
        if (store && r.is_mem && r.at_miu && !r.miu_done) any = true;
        if (r.is_store && r.at_miu) store = true;
      }
    }
    resv_hold_ = any ? 1u : 0u;
  }
  wlog_.sel_rsv = cfg_.discard_reserve_cond ? resv_hold_ : 0xFu;
  unsigned nx = 0, dx = 0;
  for (unsigned p = 0; p != 4; ++p) {
    const unsigned a = mleft_[p];
    // A grant on p this cycle, a memop's (any cycle its flag was up) or a
    // discard's (one taken), is not out of A yet. An ordinary memop leaves
    // discard_reserve credits (OA 752); a discard may take the last.
    const bool g = ((mcok_ | disc_grant_) >> p) & 1u;
    // A slot of one credit keeps none back (depth-1 benches; the
    // product's CCV_MEMOP_CREDITS is 10).
    unsigned r = std::min(cfg_.discard_reserve, mdepth_[p] ? mdepth_[p] - 1 : 0u);
    if (cfg_.discard_reserve_cond && !((resv_hold_ >> p) & 1u)) r = 0;   // OA 760 (b)
    nx |= unsigned(a >= 2 + r || (a == 1 + r && !g)) << p;
    dx |= unsigned(a >= 2 || (a == 1 && !g)) << p;
    mprev_[p] = a;
  }
  mcok_ = nx;
  mdok_ = dx;
  disc_grant_ = 0;
}

/// The pipes of a footprint (bit p for P<p>) whose slots may take a memop
/// this cycle; inject_no_memop_credit (the control) takes every pipe.
unsigned Core::memopCredited(unsigned pipes) const {
  pipes &= 0xFu;
  if (cfg_.inject_no_memop_credit || !mcred_set_) return pipes;
  return pipes & mcok_;
}

/// OA 752: the pipes a bulk discard may take this cycle, the reserved
/// credit included.
unsigned Core::discardCredited(unsigned pipes) const {
  pipes &= 0xFu;
  if (cfg_.inject_no_memop_credit || !mcred_set_) return pipes;
  return pipes & mdok_;
}

void Core::selectSectioned() {
  constexpr unsigned kP0 = 5, kR = 4, kRc = 9;
  // RA-29 (a): RCU-only ops and warp-collectives are one issue class at R,
  // one a cycle. split_r_class (a price) and inject_split_r_class (its
  // control) give collectives R's own copy in the pick, kRc, so one of
  // each may go together.
  const bool split = cfg_.split_r_class || cfg_.inject_split_r_class;
  const unsigned kRes = split ? 10 : 9;
  const auto pickRes = [&](unsigned e) {
    const unsigned m = rs_[e].res;
    if (!split || !((m >> kR) & 1u) || rs_[e].copy) return m;
    if (robOf(rs_[e]).u.attr.lat_class != kLatClsCollective) return m;
    return (m & ~(1u << kR)) | (1u << kRc);
  };
  unsigned busy = 0;
  // idle_r_k (RA-17): R left idle this cycle for a migration's row.
  const bool mig = cfg_.idle_r_k && migInFlight();
  // Decided a cycle ahead, as ooe_sched's force register is: the run as
  // the cycle before last ended, K - 2 grants, whatever the last cycle
  // did (R's grant there is select's own deepest path).
  const bool force_r = mig && !cfg_.inject_no_idle_r && r_run_q_ + 2 >= cfg_.idle_r_k;
  if (force_r) {
    busy |= 1u << kR | (split ? 1u << kRc : 0u);
    count("issue.idle_r");
  }
  std::vector<bool> memop_block(slot_.size(), false);
  // A bulk discard takes P0 for the cycle, and no memop of its warp goes
  // with it (V-23); it waits while P0 holds no MIU credit (MA-5).
  if (!discards_.empty() && !discardCredited(1u)) count("select.discard_no_credit");
  if (!discards_.empty() && discardCredited(1u)) {
    Memop d = discards_.front();
    discards_.pop_front();
    ++disc_sent_;
    d.port = 0;
    disc_grant_ |= 1u;
    // A coverage bin (OA 752, TI-957): the discard took the credit an
    // ordinary memop must leave.
    if (mcred_set_ && !(mcok_ & 1u)) {
      count("select.discard_reserved");
      ev("discard_reserved", d.warp);
    }
    busy |= 1u << kP0;
    const int si = slotOf(d.warp);
    if (si >= 0) memop_block[si] = true;
    out.memops.push_back(d);
  }
  auto ready = [&](unsigned e, bool order = true) -> bool {
    const RsEntry &x = rs_[e];
    if (!x.valid || x.eligible_at > now_ || (x.res & busy)) return false;
    if (x.sq_pend && !cfg_.inject_sq_grant) return false;   // OA 633 (A)
    // RA-239: SFU sharing, an SFU-class issue interval of sfu_interval.
    if (cfg_.sfu_interval > 1 && !cfg_.inject_sfu_interval_off && now_ < sfu_next_ && !x.copy &&
        robOf(x).u.attr.lat_class == kLatClsSfu) {
      count("issue.sfu_interval");
      return false;
    }
    if (rowHeld(e)) { count("issue.row_hold"); return false; }   // OI-90
    // ret_hold 2 (OA's rev 319, sched (b)): the held branch still requests;
    // a win is cancelled after the pick and its resource loses the slot.
    if (retHeld() && !x.copy && cfg_.ret_hold != 2) {   // OA's rev 293
      const RobEntry &rb = robOf(x);
      if (rb.u.attr.branch && !rb.u.attr.ret && x.cls == RsCls::kRcu) { count("issue.ret_hold"); return false; }
    }
    // The request register (OI-53): past rename, not issued, warp active
    // and a copy's confirmation, as an earlier cycle ended; the grant
    // register masks last cycle's grants until it captures them.
    if (cfg_.req_reg ? !req_q_[e] || req_gnt_q_[e] : x.issued) return false;
    const Slot &s = slot_[x.slot];
    if (!rowReadySel(e)) return false;
    const RobEntry &r = robOf(x);
    if (predHold(x.slot, r)) return false;
    if (cfg_.req_reg) {
      if (x.copy) return true;
    } else if (s.st != WarpState::kActive && !atomFinishing(x)) {
      return false;
    }
    // The copy's sources are confirmed before it issues, so it cannot be
    // cancelled once its load has gone (V-61).
    if (x.copy) return rowConfirmed(e);
    if (!atomIssueOk(e)) return false;
    if (x.cls != RsCls::kMiu) return true;
    if (memop_block[x.slot] || !rowConfirmed(e)) return false;
    // MA-5: a pipe of its footprint holds an MIU credit.
    // MA-40: grant = req & (credit | a3).
    if (!memopCredited(x.res >> kP0) && !a3Free(e)) { count("select.memop_no_credit"); return false; }
    // V-61: the copy went in an earlier cycle (or has confirmed and freed).
    if (r.copy && e == r.rs_main && r.rs_copy != kNoEntry &&
        (!rs_[r.rs_copy].issued || rs_[r.rs_copy].issue_at >= now_))
      return false;
    return !order || memopOrderOk(s, r);
  };
  std::vector<unsigned> cand;
  for (unsigned e = 0; e != n_; ++e)
    if (ready(e)) cand.push_back(e);
  // ooe_select's inputs as this select sees them, and its candidates.
  wlog_.sel_live = true;
  wlog_.sel_busy = busy;
  wlog_.sel_mig = mig;
  for (unsigned si = 0; si != slot_.size(); ++si) wlog_.sel_block |= unsigned(memop_block[si]) << si;
  for (unsigned e = 0; e != n_ && e < wlog_.sel_valid.size(); ++e) {
    const RsEntry &x = rs_[e];
    // ooe_rs's valid_out: an entry waiting on its branch squash's free is
    // not valid to select (sqdo, OA 633 (A)).
    wlog_.sel_valid[e] = x.valid && !x.sq_pend;
    if (!wlog_.sel_valid[e]) continue;
    const Slot &s = slot_[x.slot];
    const RobEntry &r = robOf(x);
    // What select used: the request term (the request register under
    // req_reg, else its terms live), the grant register, and the live
    // issued bit and confirmation a memop reads.
    wlog_.sel_iss[e] = x.issued;
    wlog_.sel_elig[e] = x.eligible_at <= now_;
    wlog_.sel_rq[e] = cfg_.req_reg ? bool(req_q_[e])
                                   : !x.issued && s.st == WarpState::kActive && (!x.copy || rowConfirmed(e));
    wlog_.sel_gnt[e] = cfg_.req_reg && req_gnt_q_[e];
    wlog_.sel_ready[e] = rowReadySel(e);
    wlog_.sel_conf[e] = rowConfirmed(e);
    wlog_.sel_slot[e] = uint8_t(x.slot);
    wlog_.sel_res[e] = x.res;
    wlog_.sel_copy[e] = x.copy;
    wlog_.sel_chas[e] = x.cls == RsCls::kMiu && r.copy && r.rs_copy != kNoEntry;
    wlog_.sel_cidx[e] = wlog_.sel_chas[e] ? r.rs_copy : 0;
    // ret_hold's terms (OA's rev 293): a ret, a branch or call on RCU, and
    // whether the hold took the entry this cycle.
    wlog_.sel_ret[e] = !x.copy && r.u.attr.ret;
    wlog_.sel_brk[e] = !x.copy && r.u.attr.branch && !r.u.attr.ret && x.cls == RsCls::kRcu;
    wlog_.sel_hold[e] = wlog_.sel_brk[e] && retHeld();
  }
  for (unsigned e : cand) wlog_.sel_cand[e] = 1;
  std::vector<PickReq> preq;
  for (unsigned e : cand) preq.push_back({pickRes(e), rs_[e].age});
  std::vector<unsigned> grant;
  unsigned lost = 0;
  const std::vector<bool> won = pickResources(preq, kRes, &lost, cfg_.pick_fallback);
  std::vector<size_t> held2;   // ret_hold 2's cancelled wins
  for (size_t i = 0; i != cand.size(); ++i) {
    if (!won[i]) continue;
    if (cfg_.ret_hold == 2 && retHeld() && !rs_[cand[i]].copy && rs_[cand[i]].cls == RsCls::kRcu) {
      const RobEntry &rb = slot_[rs_[cand[i]].slot].rob[rs_[cand[i]].rob];
      if (rb.u.attr.branch && !rb.u.attr.ret) {
        // Cancelled after the pick: nothing else takes its resource.
        count("issue.ret_hold_cancel");
        held2.push_back(i);
        continue;
      }
    }
    grant.push_back(cand[i]);
    wlog_.sel_grant[cand[i]] = 1;
  }
  if (!held2.empty()) {
    // The slots lost: what the pick would have granted had the held
    // branches not requested (ret_hold 1), less what it granted.
    std::vector<PickReq> p1;
    for (size_t i = 0; i != cand.size(); ++i)
      if (std::find(held2.begin(), held2.end(), i) == held2.end()) p1.push_back(preq[i]);
    unsigned l1 = 0, n1 = 0;
    for (bool w : pickResources(p1, kRes, &l1, cfg_.pick_fallback)) n1 += w;
    if (n1 > grant.size()) count("issue.ret_hold_lost_slot", n1 - grant.size());
  }
  if (lost) count("select.lost_resource", lost);   // won a section, lost another
  // The request register is never stale where it would grant (OI-53).
  if (cfg_.req_reg)
    for (unsigned e : cand)
      if (rs_[e].issued || (slot_[rs_[e].slot].st != WarpState::kActive && !atomFinishing(rs_[e])))
        err("OI-53: entry %u requests on a stale request register", e);
  // IS-9: lane grants that write a register (element work), and the cycles
  // a lane op writing none (a setp: loop control) holds sections.
  bool ctl_lanes = false;
  for (unsigned e : grant) {
    const RsEntry &x = rs_[e];
    if ((x.res & 0x10u) || !(x.res & 0xFu) || x.copy) continue;
    if (robOf(x).alloc_gpr) count("select.lane_elem");
    else ctl_lanes = true;
  }
  if (ctl_lanes) count("select.lane_ctl_cycles");
  std::sort(grant.begin(), grant.end(), [&](unsigned a, unsigned b) { return rs_[a].age < rs_[b].age; });
  // The PRF's read ports less a migration's (TI-21): oldest first, a grant
  // whose reads do not fit waits.
  if (cfg_.prf_read_ports) {
    const unsigned room = cfg_.prf_read_ports - std::min(cfg_.prf_read_ports, mig_reads_);
    unsigned used_reads = 0;
    std::vector<unsigned> kept;
    for (unsigned e : grant) {
      const unsigned n = readsOf(e);
      if (used_reads + n > room) { count("select.prf_read_ports"); continue; }
      used_reads += n;
      kept.push_back(e);
    }
    for (unsigned e : grant)
      if (std::find(kept.begin(), kept.end(), e) == kept.end()) wlog_.sel_grant[e] = 0;
    grant.swap(kept);
  }
  // inject_double_grant: the oldest lane op, and the oldest memop, left out
  // are granted anyway, onto sections or pipes a granted op holds.
  std::vector<unsigned> extra;
  if (cfg_.inject_double_grant) {
    unsigned held = 0;
    for (unsigned e : grant) held |= rs_[e].res;
    // A memop behind an older one granted this cycle is a candidate too, as
    // a select issuing the two in program order would make it.
    std::vector<unsigned> pool = cand;
    for (unsigned e = 0; e != n_; ++e)
      if (rs_[e].cls == RsCls::kMiu && std::find(cand.begin(), cand.end(), e) == cand.end() && ready(e, false))
        pool.push_back(e);
    for (unsigned grp : {0xFu, 0xFu << 5}) {
      unsigned x = kNoEntry;
      for (unsigned e : pool)
        if ((rs_[e].res & grp) && (rs_[e].res & held & grp) &&
            std::find(grant.begin(), grant.end(), e) == grant.end() &&
            (x == kNoEntry || rs_[e].age < rs_[x].age))
          x = e;
      if (x != kNoEntry) extra.push_back(x);
    }
    grant.insert(grant.end(), extra.begin(), extra.end());
  }
  const auto isExtra = [&](unsigned e) { return std::find(extra.begin(), extra.end(), e) != extra.end(); };
  unsigned used = busy, issued = 0, r_grants = 0;
  bool r_granted = false;
  for (unsigned e : grant) {
    if ((used & pickRes(e)) && !isExtra(e)) { err("V-60: a resource granted twice in a cycle"); continue; }
    used |= pickRes(e);
    r_granted |= (rs_[e].res >> kR) & 1;
    r_grants += (rs_[e].res >> kR) & 1;
    const RsEntry &x = rs_[e];
    const RobEntry &r = robOf(x);
    if (!x.copy && r.u.attr.lat_class == kLatClsSfu) sfu_next_ = now_ + cfg_.sfu_interval;   // RA-239
    unsigned port = unsigned(__builtin_ctz(x.res));
    // An injected second memop takes MIU's next slot, its pipes still held.
    if (isExtra(e) && (x.res >> 5)) port = kP0 + 1;
    const unsigned secs = unsigned(__builtin_popcount(x.res & 0xFu));
    if (secs) {
      const unsigned dw = r.alloc_gpr ? nameWidth(r.pnew) : 0;
      ++histograms["sections_per_op.w" + std::to_string(dw)][secs];
      // AR's split (OI-34): by bypass group (the copy apart), the footprint
      // beside the operands' own spread, so placement and the unit minimum
      // read separately.
      const std::string g = x.copy ? "copy" : "g" + std::to_string(r.u.attr.bypass_group & 7);
      const std::string k = g + ".w" + std::to_string(dw);
      ++histograms["foot." + k][secs];
      ++histograms["spread." + k][unsigned(__builtin_popcount(resEntry(e, false) & 0xFu))];
    }
    // V-63: every lane operand inside the footprint.
    if (!(x.res >> 4) && !cfg_.inject_narrow_footprint) {
      const unsigned want = resEntry(e) & 0xFu;
      if ((want & ~x.res) != 0) err("V-63: rob tag %u has an operand outside its footprint", tagOf(x.slot, x.rob));
    }
    // V-63 on a memop (RA 266, OA 722): its data, base and index inside the
    // pipes it holds.
    if (cfg_.sectioned && !x.copy && x.cls == RsCls::kMiu) {
      unsigned want = sectionsOf(dataName(r));
      for (unsigned i = 0; i != 3; ++i)
        if ((r.u.shape.gpr_reads >> i) & 1u) want |= sectionsOf(r.psrc[i]);
      if ((want & ~(x.res >> kP0)) != 0)
        err("V-63: memop rob tag %u has an operand outside its footprint", tagOf(x.slot, x.rob));
      // MA 653 (OA 736): a predicate transfer holds all four pipes.
      if (isPxfer(r) && ((x.res >> kP0) & 0xFu) != 0xFu)
        err("MA 653: predicate transfer rob tag %u holds pipes %x, not all four", tagOf(x.slot, x.rob),
            (x.res >> kP0) & 0xFu);
    }
    // MA-5: the memop goes on the lowest credited pipe of its footprint
    // (an injected second memop keeps its own).
    if (!x.copy && x.cls == RsCls::kMiu && !isExtra(e)) {
      unsigned cp = memopCredited(x.res >> kP0);
      // MA-40: a credit-free A3 goes on its footprint's lowest pipe, credited or not.
      if (!cp && a3Free(e)) cp = (x.res >> kP0) & 0xFu;
      memop_pick_ = cp ? unsigned(__builtin_ctz(cp)) : ~0u;
    }
    if (x.copy) issueCopy(x.slot, x.rob, port);
    else doIssue(e, port, false, 0);
    memop_pick_ = ~0u;
    req_gnt_now_[e] = 1;
    ++issued;
  }
  ++histograms["issue_per_cycle"][issued];
  // RA-29 (a): one of R's class a cycle, RCU-only or collective.
  if (r_grants > 1) {
    count("issue.r_class_pair");
    if (!cfg_.split_r_class) err("RA-29: %u ops of R's class (RCU-only, collective) granted in a cycle", r_grants);
  }
  r_idle_ = !r_granted;
  if (r_granted) count("issue.r");   // R's grants (RA-17's price)
  // The run counts R's grants whether or not a migration is in flight
  // (ooe_sched's run register needs no migration flop so), so a migration
  // that starts in a run has R held at once.
  r_run_q_ = r_run_;
  r_run_ = cfg_.idle_r_k && r_granted ? r_run_ + 1 : 0;
  if (mig && r_run_ >= cfg_.idle_r_k)
    err("RA-17: R granted %u cycles running while a migration is in flight", r_run_);
  ++histograms["sections_idle"][4 - unsigned(__builtin_popcount(used & 0xFu))];
  // OI-81's figure: GPR rows not in the pool (held, buffered or not, and on
  // their way back), each cycle.
  ++histograms["rows_in_use"][cfg_.phys_regs - unsigned(gfree_.rawSize())];
  if (cfg_.late_names) ++histograms["late.units_in_use"][cfg_.phys_regs - unsigned(gfree_.rawSize()) - late_n_];
  for (unsigned e : cand)
    if (!rs_[e].issued) {
      count("ready_not_selected");
      oev(OoeEv::kReadyNotSelected, slot_[rs_[e].slot].warp, e, 0, robOf(rs_[e]).u.tid);
    }
  rr_select_ = (rr_select_ + 1) % slot_.size();
}

void Core::select() {
  unsigned reads = 0;   // this cycle's PRF operand reads (the non-sectioned select's)
  memopCreditsLeft();   // MA-5
  // OA 752: a queued bulk discard leaves within discard_wait_max cycles of
  // reaching the queue's head (the reserved credit; control no-reserve).
  // OA 765: by kind. A discard whose squash had stores at MIU keeps
  // discard_wait_max (1); a store-less one (a demotion's discard_all) waits
  // only on a P0 credit's service, discard_wait_free_max (2). Every late
  // head is counted, not just the first.
  if (discards_.empty()) { disc_head_at_ = 0; disc_store_tids_.clear(); }
  else if (!disc_head_at_ || disc_sent_ != disc_sent_seen_) { disc_head_at_ = now_; disc_wait_late_ = false; }
  disc_sent_seen_ = disc_sent_;
  if (disc_head_at_) {
    const Memop &h = discards_.front();
    const bool st = disc_store_tids_.count(h.tid) != 0;
    const uint64_t w = now_ - disc_head_at_;
    if (!st) {
      uint64_t &wm = counters["discard.wait_free_max"];
      if (w > wm) { wm = w; ev("discard_wait_free_max", h.warp, w); }   // OA 766's drift report
    }
    const uint64_t bound = st ? cfg_.discard_wait_max : cfg_.discard_wait_free_max;
    if (w > bound && !disc_wait_late_) {
      disc_wait_late_ = true;
      count(st ? "discard.wait_late_store" : "discard.wait_late_free");
      ev("discard_wait_late", h.warp, w);
      err("OA 765: warp %u's %s bulk discard waited %llu cycles for a memop credit, over %llu (%s)", h.warp,
          st ? "store-carrying" : "store-less", (unsigned long long)w, (unsigned long long)bound,
          st ? "discard_wait" : "discard_wait_free");
    }
  }
  // An atomic's read issuable but for the head (AR-21's head wait).
  for (Slot &s : slot_)
    for (unsigned k = 0; k != s.count; ++k) {
      RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
      if (!r.valid || !r.atomic || r.atom_started || r.atom_waiting || r.rs_main == kNoEntry || k == 0) continue;
      if (rowReady(r.rs_main) && rowConfirmed(r.rs_main)) {
        r.atom_waiting = true;
        r.atom_ready_at = now_;
      }
    }
  if (cfg_.sectioned) { selectSectioned(); return; }
  unsigned ports = 0, mports = 0;
  std::vector<bool> memop_block(slot_.size(), false);
  // Bulk discards first: each takes a memop slot, and no memop of the same
  // warp goes in the same cycle (V-23).
  while (!discards_.empty() && mports != cfg_.memop_width && discardCredited(1u << mports)) {
    Memop d = discards_.front();
    discards_.pop_front();
    ++disc_sent_;
    if (mcred_set_ && !((mcok_ >> mports) & 1u)) {   // OA 752's bin, as above
      count("select.discard_reserved");
      ev("discard_reserved", d.warp);
    }
    disc_grant_ |= 1u << mports;
    d.port = mports++;
    const int si = slotOf(d.warp);
    if (si >= 0) memop_block[si] = true;
    out.memops.push_back(d);
  }

  // Ready entries per warp, oldest first, per class.
  auto ready = [&](unsigned e, bool miu) -> bool {
    const RsEntry &x = rs_[e];
    if (!x.valid || x.issued || x.copy || x.eligible_at > now_) return false;
    if (x.sq_pend && !cfg_.inject_sq_grant) return false;   // OA 633 (A)
    if (rowHeld(e)) { count("issue.row_hold"); return false; }   // OI-90
    if (retHeld() && !x.copy && cfg_.ret_hold != 2) {   // OA's rev 293
      const RobEntry &rb = robOf(x);
      if (rb.u.attr.branch && !rb.u.attr.ret && x.cls == RsCls::kRcu) { count("issue.ret_hold"); return false; }
    }
    const Slot &s = slot_[x.slot];
    if (s.st != WarpState::kActive && !atomFinishing(x)) return false;
    if (!rowReadySel(e)) return false;
    const RobEntry &r = robOf(x);
    if (predHold(x.slot, r)) return false;
    if (!atomIssueOk(e)) return false;
    if (!miu) return true;
    // A memop issues only once its sources are confirmed (V-17), in program
    // order within its warp (MIU orders memory; OOE does not disambiguate).
    if (!rowConfirmed(e)) return false;
    if (r.copy && e == r.rs_main && r.rs_copy != kNoEntry &&
        (rs_[r.rs_copy].issued || !rowReady(r.rs_copy) || !rowConfirmed(r.rs_copy)))
      return false;
    for (unsigned k = 0; k != s.count; ++k) {
      const RobEntry &o = s.rob[(s.head + k) % s.rob.size()];
      if (&o == &r) break;
      if (o.valid && o.atomic && !o.atom_final) return false;   // AR-21
      if (o.valid && o.is_mem && o.rs_main != kNoEntry && !rs_[o.rs_main].issued) return false;
    }
    return true;
  };
  auto oldest = [&](unsigned slot, bool miu) -> unsigned {
    const unsigned lo = miu ? cfg_.rs_rcu : 0, hi = miu ? n_ : cfg_.rs_rcu;
    unsigned best = kNoEntry;
    for (unsigned e = lo; e != hi; ++e)
      if (rs_[e].valid && rs_[e].slot == slot && ready(e, miu) &&
          (best == kNoEntry || rs_[e].age < rs_[best].age))
        best = e;
    return best;
  };


  // MIU class first, then RCU: each round gives every warp, from the
  // rotating priority, its oldest ready entry (Select).
  uint64_t cancelled = 0;   // ret_hold 2's warps, this cycle
  for (int pass = 0; pass != 2; ++pass) {
    const bool miu = pass == 0;
    for (bool progress = true; progress;) {
      progress = false;
      for (unsigned k = 0; k != slot_.size(); ++k) {
        const unsigned si = (rr_select_ + k) % slot_.size();
        if (ports == cfg_.issue_width) break;
        if (miu && (mports == cfg_.memop_width || memop_block[si])) continue;
        // MA-5: the memop leaves on its issue port's slot, which holds a credit.
        const bool port_credit = !(miu && ports < 4) || memopCredited(1u << ports);
        if (cancelled & (1ull << si)) continue;
        const unsigned e = oldest(si, miu);
        if (e == kNoEntry) continue;
        // MA-40: grant = req & (credit | a3).
        if (!port_credit && !a3Free(e)) { count("select.memop_no_credit"); continue; }
        const RobEntry &r = slot_[si].rob[rs_[e].rob];
        // ret_hold 2 (OA's rev 319, sched (b)): the held branch was picked;
        // cancelled, its port goes unused and its warp issues no more.
        if (cfg_.ret_hold == 2 && retHeld() && !miu && r.u.attr.branch && !r.u.attr.ret) {
          count("issue.ret_hold_cancel");
          count("issue.ret_hold_lost_slot");
          cancelled |= 1ull << si;
          ++ports;
          continue;
        }
        // A masked load's copy goes with it; an atomic's, with its first read.
        const bool with_copy = r.copy && e == r.rs_main && r.rs_copy != kNoEntry && !rs_[r.rs_copy].issued;
        const unsigned need = with_copy ? 2 : 1;
        if (ports + need > cfg_.issue_width) { count("stall.copy_port"); continue; }
        // The PRF's read ports less a migration's (TI-21).
        const unsigned nr = readsOf(e) + (with_copy ? 1 : 0);
        if (cfg_.prf_read_ports &&
            reads + nr > cfg_.prf_read_ports - std::min(cfg_.prf_read_ports, mig_reads_)) {
          count("select.prf_read_ports");
          continue;
        }
        reads += nr;
        const unsigned port = ports;
        ports += need;
        if (miu) ++mports;
        doIssue(e, port, with_copy, port + 1);
        req_gnt_now_[e] = 1;   // the grant register, as the sectioned select's
        progress = true;
      }
    }
  }
  ++histograms["issue_per_cycle"][ports];
  for (unsigned e = 0; e != n_; ++e) {
    const RsEntry &x = rs_[e];
    if (!x.valid || x.issued || x.copy || x.eligible_at > now_ ||
        slot_[x.slot].st != WarpState::kActive || !rowReady(e))
      continue;
    const bool miu = e >= cfg_.rs_rcu;
    if (miu && !x.ready_seen) {
      rs_[e].ready_seen = true;
      rs_[e].ready_since = now_;
    }
    // Counterfactual (Memory operations): a memop held only on an
    // unconfirmed source while an MIU slot went unused.
    const unsigned w = slot_[x.slot].warp;
    const uint64_t tid = robOf(x).u.tid;
    if (miu && !rowConfirmed(e) && mports != cfg_.memop_width) {
      count("memop.held_unconfirmed");
      oev(OoeEv::kMemopHeld, w, e, 0, tid);
    } else if (predHold(x.slot, robOf(x))) {
      count("hold.pred_window");
    } else {
      count("ready_not_selected");   // per entry per cycle (Events)
      oev(OoeEv::kReadyNotSelected, w, e, 0, tid);
    }
  }
  rr_select_ = (rr_select_ + 1) % slot_.size();
}

/// The issue a granted entry sends on ccv_ooe_rcu_issue.
Issue Core::makeIssue(unsigned slot, unsigned idx, unsigned port, unsigned step) const {
  const Slot &s = slot_[slot];
  const RobEntry &r = s.rob[idx];
  const Uop &u = r.u;
  Issue is;
  is.tid = u.tid;
  is.port = port;
  is.rob_tag = tagOf(slot, idx);
  is.row = uint8_t(step == 2 ? 2 : step == 3 ? 3 : 0);   // OI-85
  is.warp = s.warp;
  is.issue_mask = u.group_mask;          // V-54: the mask it arrived with
  for (unsigned i = 0; i != 3; ++i) is.psrc[i] = r.psrc[i];
  // No GPR destination names the zero register (TI-37): row 0 is a real
  // row, and nothing writes the zero register (A-64).
  is.pdst = r.alloc_gpr ? r.pnew : noGpr();
  is.merge = r.merge;
  is.pold = !r.alloc_gpr ? noGpr() : r.merge ? r.pold : 0;
  is.ppguard = r.ppguard;
  is.pred_neg = u.pred_neg;
  // Fixed-window mode names the window even unwritten, as the S1 stub did.
  is.ppdst = u.pred_we ? r.ppnew : cfg_.rename_preds ? 0 : cfg_.pred_window(s.warp, u.pred_dst);
  is.pred_we = u.pred_we;
  is.ppold = r.merge ? r.ppold : 0;
  is.opcode = u.opcode;
  // Each operand's own width (AR-24 (d)), not the warp's last chwidth.
  for (unsigned i = 0; i != 3; ++i) is.src_w[i] = r.wsrc[i];
  is.dst_w = r.alloc_gpr ? r.wdst : 0;
  is.guarded = u.shape.guard;
  is.pread = u.shape.guard || u.shape.pdata;
  is.gpr_reads = u.shape.gpr_reads;
  // The resource group and footprint. Sectioned: the entry's own resources
  // (resOf). Otherwise every op is full width.
  is.res = r.is_mem ? Issue::kMemop : u.attr.exec_rcu ? Issue::kRcuOp : Issue::kLaneOp;
  is.footprint = is.res == Issue::kRcuOp ? 0 : 0xF;
  if (cfg_.sectioned) {
    const unsigned m = resOf(r, false);
    is.res = m >> 5 ? Issue::kMemop : m >> 4 ? Issue::kRcuOp : Issue::kLaneOp;
    is.footprint = uint8_t(is.res == Issue::kMemop ? m >> 5 : is.res == Issue::kRcuOp ? 0 : m & 0xFu);
  }
  is.byp_group = uint8_t((u.attr_raw >> 14) & 7u);
  if (step) {
    // An atomic's step (AR-21). A1: the address source, into T, with the
    // copy's merge when it has one. A2: the lane op, T and the operands
    // into N, its opcode DEC's for the atomic, unexamined. A3: N, the
    // store data alone (MIU keeps A1's address and pass mask).
    // A1 the address, rbase and rindex (O-72); A2 T and the operands, rs or
    // a CAS's rs_cmp and rs_swap (TI-39).
    const uint8_t a1_reads = uint8_t(u.shape.gpr_reads & (cfg_.inject_a1_base_only ? 1u : 3u));
    const uint8_t a2_ops = uint8_t(u.cas ? u.cas_reads & 3u : (u.shape.gpr_reads >> 2) & 1u);
    is.psrc[0] = step == 1 ? r.psrc[0] : step == 2 ? r.atom_t : r.ptmp_n;
    is.psrc[1] = step == 1 ? r.psrc[1] : step == 2 ? (u.cas ? r.pcas[0] : r.psrc[2]) : 0;
    is.psrc[2] = step == 2 && u.cas ? r.pcas[1] : 0;
    // Widths: A1's address sources and its destination, the atomic's rd;
    // T and N are 32-bit temporaries; A2's operands their registers'.
    is.src_w[0] = step == 1 ? r.wsrc[0] : 0;
    is.src_w[1] = step == 1 ? r.wsrc[1] : step == 2 ? (u.cas ? r.wcas[0] : r.wsrc[2]) : 0;
    is.src_w[2] = step == 2 && u.cas ? r.wcas[1] : 0;
    is.dst_w = step == 1 && r.alloc_gpr ? r.wdst : 0;
    is.gpr_reads = uint8_t(step == 1 ? a1_reads : step == 2 ? 1u | (a2_ops << 1) : 1u);
    is.pdst = step == 1 ? r.atom_t : step == 2 ? r.ptmp_n : noGpr();
    is.merge = step == 1 && r.copy;
    is.pold = is.merge ? r.pold : 0;
    // A2 writes a CAS's pd (OI-127, OA rev 380): its renamed name,
    // pred_we and the old name for the A-43 merge, on every pass. merge
    // then covers A2's N as well, from row 0 (pold 0): N's inactive lanes
    // are never stored, since A3 runs under the same mask.
    const bool a2pd = step == 2 && u.pred_we;
    is.ppdst = a2pd ? r.ppnew : 0;
    is.pred_we = a2pd;
    is.ppold = a2pd && r.merge ? r.ppold : 0;
    if (a2pd) is.merge = r.merge;
    const unsigned m = resEntry(step == 1 ? r.rs_main : step == 2 ? r.rs_a2 : r.rs_a3);
    is.res = step == 2 ? Issue::kLaneOp : Issue::kMemop;
    is.footprint = uint8_t(!cfg_.sectioned ? 0xFu : step == 2 ? m & 0xFu : m >> 5);
    if (step == 2) {
      is.send_imm = true;
      is.imm = 0;
    }
    return is;
  }
  if (!r.is_mem) {
    is.send_imm = true;
    // srd: identity is OOE's to substitute (A-25): warp_base for %ctatid
    // (the lane ORs its index in), %ctaid for selector 1, and for selector
    // 2 (%lanectx, O-64) the hardware warp context, the core's index above
    // warp_id, shifted the same way. Selector 3 (%privoff, O-83) is a device
    // constant, the private run's offset from local_base in windows. A
    // call's link (RA-18, imm_kind 6) is the next instruction's address, the
    // low 32 bits of pc + bytes(ilen), as a branch's fall-through is formed.
    is.imm = u.shape.srd == 0 ? s.warp_in_cta << 5
           : u.shape.srd == 1 ? s.ctaid
           : u.shape.srd == 2 ? uint32_t(((cfg_.core_id << ccv::kWWarpId) | s.warp) << 5)
           : u.shape.srd == 3 ? uint32_t(3 * ccv::prov::kLaneContexts)
           : u.shape.call_link && !cfg_.inject_no_call_link ? uint32_t(u.pc + 2 * (u.ilen + 1))
           : u.imm;
    // Predicate logic's two sources, renamed: each physical predicate with
    // its negate above it, where DEC's qualifiers were (TI-1).
    if (u.shape.pred_logic) {
      constexpr unsigned w = ccv::prov::kWPhysPred;
      auto q = [&](unsigned pp, unsigned qual) { return pp | ((qual >> 2) & 1u) << w; };
      is.imm = q(r.pq[0], u.imm & 7) | q(r.pq[1], (u.imm >> 3) & 7) << (w + 1);
    }
  }
  return is;
}

/// The copy-only op's issue from its load's (issueCopy's form).
Issue Core::copyIssue(const RobEntry &r, const Issue &is, unsigned copy_port) const {
  Issue cp = is;
  cp.port = copy_port;
  cp.copy = true;
  cp.row = 1;                    // the copy's row (OI-85)
  cp.res = Issue::kLaneOp;       // the copy runs through a lane
  cp.footprint = uint8_t(cfg_.sectioned ? resOf(r, true) & 0xFu : 0xFu);
  cp.send_imm = true;
  cp.imm = 0;
  if (!r.u.shape.guard) {
    cp.ppguard = cfg_.pred_zero;
    cp.pred_neg = true;
  }
  return cp;
}

Issue Core::allocIssue(unsigned e, unsigned port) const {
  const RsEntry &x = rs_[e];
  const RobEntry &r = slot_[x.slot].rob[x.rob];
  Issue is = makeIssue(x.slot, x.rob, port);
  if (e == r.rs_copy) return copyIssue(r, is, port);   // the copy's chwidth stays 0, as issueCopy's
  // Its RS payload's chwidth (piece (h), OI-469): what select sets.
  is.chwidth = opWidth(is);
  return is;
}

/// The masked load's copy-only op (A-33, A-38): the load's issue under
/// CCV_OP_PRF_COPY. An unguarded load masked only by its issue mask names
/// the zero predicate negated: all ones.
void Core::issueCopy(unsigned slot, unsigned idx, unsigned copy_port) {
  Slot &s = slot_[slot];
  RobEntry &r = s.rob[idx];
  const Uop &u = r.u;
  const Issue is = makeIssue(slot, idx, copy_port);
  RsEntry &c = rs_[r.rs_copy];
  c.issued = true;
  c.issue_at = now_;
  c.ever_issued = true;
  setWakes(r.rs_copy);
  out.issues.push_back(copyIssue(r, is, copy_port));
  r.copy_pending = true;
  r.copy_land = now_ + cfg_.payload_stages + cfg_.lat_lane;
  roblog_.cpi.push_back(tagOf(slot, idx));
  ev("copy", s.warp, is.rob_tag, 0, u.tid);
  oev(OoeEv::kCopyIssue, s.warp, is.rob_tag, copy_port, u.tid);
  ev("issue", s.warp, copy_port, r.rs_copy, u.tid);
}

void Core::doIssue(unsigned e, unsigned port, bool with_copy, unsigned copy_port) {
  RsEntry &x = rs_[e];
  Slot &s = slot_[x.slot];
  RobEntry &r = robOf(x);
  const Uop &u = r.u;
  x.issued = true;
  x.issue_at = now_;
  x.hinted = false;
  // A grant on the registered ready alone: a stale bit (OI-51, OA-17).
  x.stale = !rowReady(e);
  if (x.stale) count("select.stale_grant");
  // Memop hold cycles (Events): from the first cycle its operands were all
  // woken to its issue, the cost of waiting for confirmation.
  if (x.cls == RsCls::kMiu) {
    const uint64_t held = x.ready_seen ? now_ - x.ready_since : 0;
    ++histograms["memop_hold_cycles"][held];
    oev(OoeEv::kMemopHoldCycles, s.warp, tagOf(x.slot, x.rob), held, u.tid);
  }
  const bool first = !x.ever_issued;
  x.ever_issued = true;
  setWakes(e);
  // V-05: merge_en = 0 only with a full mask and no guard.
  if (!r.merge && (u.group_mask != kFullMask || u.shape.guard))
    err("V-05: rob tag %u issues without merge under a partial mask or guard", tagOf(x.slot, x.rob));

  Issue is = makeIssue(x.slot, x.rob, port, x.atom);
  is.chwidth = opWidth(is);
  out.issues.push_back(is);
  if (r.u.attr.ret && !x.copy) ret_sel_at_ = now_;   // ret_hold
  const bool lane_step = x.atom == 2;
  if (lane_step || !r.is_mem || cfg_.memop_rcu_done) {
    ++r.rcu_dones_owed;
    {
      const unsigned row = lane_step ? 2u : 0u;
      if (++r.owed_row[row] > 3) err("OI-90: rob tag %u row %u has %u dones in flight", tagOf(x.slot, x.rob), row, r.owed_row[row]);
    }
    roblog_.owe.push_back(tagOf(x.slot, x.rob));
    roblog_.owe_row.push_back(x.atom == 2 ? 2u : 0u);
  }
  if (x.atom == 1) {
    // V-69: a read issues only at its warp's head, and each pass's read
    // follows the last pass's write.
    if ((r.squashed || !s.count || s.head != x.rob) && !cfg_.inject_atom_off_head)
      err("V-69: rob tag %u's atomic read issues away from its warp's head", is.rob_tag);
    if (r.atom_pass) err("V-69: rob tag %u's atomic reads again before its pass's write", is.rob_tag);
    // OA 782 (1) (i): no atomic's first A1 from a slot whose demotion is
    // accepted (dp: from acceptance to the squash; the slot is not Active
    // after it, until the restore completes).
    if (!r.atom_started && s.dp)
      err("OA 782: rob tag %u's atomic sends A1 after warp %u's demotion was accepted", is.rob_tag, s.warp);
    if (!r.atom_started) {
      ++histograms["atomic.head_wait"][r.atom_waiting ? now_ - r.atom_ready_at : 0];
      count("atomic");
    }
    r.atom_started = true;
    r.atom_pass = true;
    r.atom_pass_at = now_;
  }
  r.rcu_issue_at = now_;
  ev("issue", s.warp, port, e, u.tid);
  if (first) {
    if (r.merge) ev("merge", s.warp, is.rob_tag, 0, u.tid);
    for (unsigned i = 0; i != 3; ++i)
      if (((u.shape.gpr_reads >> i) & 1u) && isZeroName(r.psrc[i])) ev("zero_read", s.warp, i, 0, u.tid);
    if (r.merge && r.alloc_gpr && isZeroName(r.pold)) ev("zero_read", s.warp, 3, 0, u.tid);
  } else {
    count("reissue");
  }

  if (with_copy) issueCopy(x.slot, x.rob, copy_port);
  if (r.is_mem && !lane_step) {
    Memop m;
    m.tid = u.tid;
    // Sectioned: the pipe, P0-P3, the lowest credited one of its footprint
    // (MA-5).
    m.port = !cfg_.sectioned ? port : memop_pick_ != ~0u ? memop_pick_ : port - 5;
    m.rob_tag = is.rob_tag;
    m.warp = s.warp;
    m.cta_slot = cfg_.inject_cta_slot_zero ? 0 : s.cta_slot;
    m.rs_idx = e;
    m.row = uint8_t(x.atom == 3 ? 3 : 0);   // OI-85
    if (x.atom == 1) r.a1_held = true;
    if (x.atom == 3) {
      // MA-40 (AR 436 (d)): A3s in flight per warp never outnumber the A1
      // entries MIU keeps for them; each A3 lands in its own pass's.
      r.a3_out = true;
      unsigned a1 = 0, a3 = 0;
      for (unsigned k = 0; k != s.count; ++k) {
        const RobEntry &q = s.rob[(s.head + k) % s.rob.size()];
        a1 += q.valid && q.a1_held;
        a3 += q.valid && q.a3_out;
      }
      if (a3 > a1 || !r.a1_held)
        err("MA-40: warp %u has %u A3s in flight over %u A1 entries held (rob tag %u)", s.warp, a3, a1, is.rob_tag);
    }
    m.mem_op = u.mem_op;                 // DEC's, unexamined (A-68)
    m.issue_mask = u.group_mask;
    m.pdst = r.alloc_gpr ? r.pnew : noGpr();   // TI-37, as the issue
    m.ppred = u.pred_we ? r.ppnew : cfg_.rename_preds ? 0 : cfg_.pred_window(s.warp, u.pred_dst);
    m.disp = u.imm;
    m.scale_en = u.scale_en;
    m.space = u.space;
    m.ordering = u.ordering;
    m.slot_form = u.slot_form;           // DEC's, unexamined (TI-31)
    m.arg_slot = u.arg_slot;
    m.local_form = u.local_form;         // DEC's, unexamined (IS-19)
    m.xfer_size = u.xfer_size;           // O-80: DEC's, passed through
    m.xfer_signed = u.xfer_signed;
    // The data register's width (AR-24 (d)): a load's destination, a
    // store's first source, as resOf takes its pipes.
    m.chwidth = dataWidth(r);
    m.data_pos = cfg_.sectioned ? namePos(dataName(r)) : 0;
    // OA 723: the pipes field stays the data's sections, the widened
    // footprint OOE's reservation alone; the control sends the reservation.
    if (cfg_.inject_memop_pipes_wide && cfg_.sectioned && !x.atom) m.wide_pipes = uint8_t(memopFoot(r));
    if (x.atom) {
      // OOE's own codes (V-72): the read into T, at the address; the write,
      // its data alone.
      m.mem_op = x.atom == 1 ? kMemOpAtomicRead : kMemOpAtomicWrite;
      m.pdst = x.atom == 1 ? r.atom_t : noGpr();
      m.ppred = 0;
      m.disp = x.atom == 1 ? u.imm : 0;
      m.scale_en = x.atom == 1 && u.scale_en;
      r.miu_done = false;
    }
    out.memops.push_back(m);
    if (!r.at_miu) {
      roblog_.miu.push_back(tagOf(x.slot, x.rob));
      r.miu_at = now_;
      // OA 546 (MA rev 286): a late load takes a unit at its issue to MIU
      // if one has freed since rename; otherwise it goes nameless, fixed.
      if (cfg_.late_names >= 3 && r.alloc_gpr && !x.atom && late_name_[lateKey(r.pnew)]) {
        if (cfg_.inject_late_issue_overdraw || (budgetFree() - long(resAvail()) >= 1 && lateRoom())) {
          lateTake(r.pnew);
          count("late.issue_named");
        } else {
          r.nameless = true;
          count("late.nameless");
        }
      }
    }
    if (!r.mo_cnt && !r.miu_done) {   // OA 582: once a send; an atomic's write after its read completes
      ++slot_[x.slot].mo_out;
      r.mo_cnt = true;
    }
    r.at_miu = true;
  }
}

// ---- rename (Rename) ---------------------------------------------------------------------------

/// The settings audit: slot si's ROB room as the RTL's fits read it, the
/// room registered as the cycle started and this cycle's retirements.
unsigned Core::auditRobRoom(unsigned si) const {
  unsigned room = si < audit_room_.size() ? audit_room_[si] : 0;
  for (unsigned k = 0; k != cfg_.rob_depth; ++k) room += rob_prompt_[si * cfg_.rob_depth + k];
  return room;
}

std::array<unsigned, 4> Core::headNeed(uint16_t a) {
  // OI-80 (d): an atomic is two slots, one row a class and one name each.
  // Its first carries A1's MIU row, A2's RCU row and T's name; its second
  // A3's MIU row, the copy's RCU row and N's name.
  const unsigned at = (a >> 8) & 1u, first = (a >> 7) & 1u;
  return {(a & 1u) + ((a >> 2) & 1u) + (at & first), (a >> 1) & 1u, at ? 1u : (a >> 3) & 1u, (a >> 4) & 1u};
}

/// A head's need with its pair's second slot (OI-80 (d)): a run never ends
/// on a first slot, so a first slot's need is the pair's.
std::array<unsigned, 4> Core::pairNeed(const std::vector<uint16_t> &adm, size_t h) {
  std::array<unsigned, 4> n = headNeed(adm[h]);
  if (((adm[h] >> 7) & 1u) && h + 1 < adm.size()) {
    const std::array<unsigned, 4> m = headNeed(adm[h + 1]);
    for (unsigned r = 0; r != 4; ++r) n[r] += m[r];
  }
  return n;
}

uint16_t Core::admBits(const Uop &u) const {
  const SchedAttr &a = u.attr;
  const bool nop = u.shape.exit || u.cause || barNop(u, cfg_.inject_bar_nop_release) || hintNop(u, !cfg_.inject_reconv_real);
  const bool mem = !nop && a.rs_miu, atom = mem && a.mem_kind == kMemKAtomic;
  const bool wgpr = !nop && a.writes_gpr;
  const bool pred = !nop && u.pred_we && cfg_.rename_preds;
  // The copy is keyed on any destination (OA's rev 180, TI-36 (b)): a
  // predicate's (ld.pred) as a GPR's.
  // An atomic's copy is its second slot's, which names the destination.
  const bool copy = mem && (a.mem_kind == kMemKLoad || atom) && (wgpr || pred) &&
                    (u.group_mask != kFullMask || u.shape.guard);
  const bool serial = a.serial == kSerChwidth || convergedWait(u) || (cfg_.inject_parked_idle_hold && parkedIdle(u));
  // 7: an atomic pair's first slot (OI-79); 8: an atomic's slot, either,
  // which takes one GPR name whatever its destination (OI-80 (d), AR-21).
  return uint16_t((!nop && !mem) | (mem << 1) | (copy << 2) | (wgpr << 3) | (pred << 4) | ((!nop && a.branch) << 5) |
                  (serial << 6) | ((!nop && a.pair_first) << 7) | (atom << 8));
}

/// go_static: next cycle's ROB room, as the fits register it: this cycle's
/// free run less its take, and its retirements where the run reaches the
/// head; none for a slot squashed this cycle (decq shows it empty).
void Core::goRoomNext() {
  go_room_.assign(slot_.size(), 0);
  for (unsigned si = 0; si != slot_.size() && si < go_run_.size(); ++si) {
    unsigned ret = 0;
    for (unsigned k = 0; k != cfg_.rob_depth; ++k) ret += rob_prompt_[si * cfg_.rob_depth + k];
    // Its ROB entries: a CAS pair's second slot takes none (OI-79).
    const unsigned ent = si < took_.size() ? took_[si] - took2_[si] : 0u;
    const unsigned run = go_run_[si] - std::min(go_run_[si], ent);
    const bool sq_late = cfg_.squash_room_lag && si < squash_at_.size() && squash_at_[si] &&
                         now_ < squash_at_[si] + cfg_.squash_room_lag;
    go_room_[si] = ((si < audit_squash_.size() && audit_squash_[si]) || sq_late) ? 0 : run + (go_reach_[si] ? ret : 0);
  }
}

bool Core::tryRename(unsigned si, const Uop &u) {
  Slot &s = slot_[si];
  // go_static: the holds as the cycle started (the go's registered bit); a
  // hold that rises in the cycle is the next cycle's.
  if (cfg_.go_static && si < go_hold_.size()) {
    if (go_hold_[si]) {
      count("hold.registered");
      count(go_hold_why_[si]);   // the split (TI's rev 188), one per refusal as the total
      return false;
    }
    if (s.st != WarpState::kActive) err("go_static: slot %u renames while inactive", si);
  } else if (s.st != WarpState::kActive) { count("hold.inactive"); return false; }
  if (s.fault_stop && cfg_.go_static) count("go_static.after_fault_stop");
  else if (s.fault_stop) { count("hold.fault"); return false; }
  if (s.chwidth_hold && !cfg_.go_static) {
    count("hold.chwidth");
    oev(OoeEv::kChwidthHold, s.warp, tagOf(si, s.chwidth_rob), 0, u.tid);
    return false;
  }
  if (s.bar_hold && !cfg_.go_static) {
    count("hold.barrier");
    oev(OoeEv::kBarrierHold, s.warp, s.bar_id, 0, u.tid);
    return false;
  }
  // go_static: a chwidth or barrier uop taken this cycle ended the warp's
  // take, faulting or not (its serial admission bit).
  if (si < ren_serial_.size() && ren_serial_[si]) {
    count("hold.serial_this_cycle");
    return false;
  }
  // The settings audit: a refusal the registered room would have admitted.
  if ((s.count == cfg_.rob_depth || robHeld(si, s.tail)) && took_[si] + 1 <= auditRobRoom(si)) {
    count("audit.rob_refused_within_registered");
    count(s.count == cfg_.rob_depth ? "audit.rob_refused.full"
          : s.rob[s.tail].valid     ? "audit.rob_refused.tail_valid"
                                    : "audit.rob_refused.late_credit");
    if (si < audit_squash_.size() && audit_squash_[si]) count("audit.rob_refused.squash_cycle");
  }
  // go_static: the fits' ROB term, registered a cycle ahead (go_room_).
  if (cfg_.go_static && took_[si] - took2_[si] + 1 > (si < go_room_.size() ? go_room_[si] : 0u)) {
    count("stall.rob_registered");
    return false;
  }
  if (s.count == cfg_.rob_depth) {
    if (cfg_.go_static) err("go_static: slot %u's registered ROB room admits a take past a full ROB", si);
    count("stall.rob_full");
    oev(OoeEv::kRobFull, s.warp, s.count, 0, u.tid);
    return false;
  }
  if (robHeld(si, s.tail)) {
    if (cfg_.go_static) err("go_static: slot %u's registered ROB room admits a held tail slot", si);
    count(s.rob[s.tail].valid ? "stall.rob_slot_held" : "stall.rob_late_credit");
    oev(OoeEv::kRobSlotHeld, s.warp, tagOf(si, s.tail), 0, u.tid);
    return false;
  }
  const SchedAttr &a = u.attr;
  // F-BARRIER (IS-16, ISA v1.9 O-59): a barrier at or above its CTA's
  // count faults here, as a no-op, so it never reaches SYU. A bar.init
  // names its barrier in imm[5:0] (OA 733); its count is SYU's to judge.
  const unsigned bar_id = a.serial == kSerBarInit ? u.imm & ((1u << kBarInitIdBits) - 1u) : u.imm;
  const bool bar_fault = (a.serial == kSerBarrier || a.serial == kSerArrive || a.serial == kSerBarInit) &&
                         bar_id >= s.bar_count && !cfg_.inject_no_bar_fault;
  // F-WIDTH (ISA v1.9 section 12.3; OA's response OI-57): a memory access
  // whose data register is at chwidth 4, from the committed table: a load's
  // destination, a store's first source (as resOf takes it).
  bool width_fault = false;
  if (a.rs_miu && (a.mem_kind == kMemKLoad || a.mem_kind == kMemKStore) && !cfg_.inject_no_width_fault) {
    const unsigned rdata = a.mem_kind == kMemKStore ? u.src[0] : u.dst;
    width_fault = s.cw[rdata & 15] == 3;
    // O-80: a sized transfer (8 or 16 bits) wider than rdata's width.
    const unsigned xbits = u.xfer_size == 1 ? 8 : u.xfer_size == 2 ? 16 : 0;
    if (xbits > (32u >> s.cw[rdata & 15]) && !cfg_.inject_no_sized_fault) {
      width_fault = true;
      count("fault.width.sized");
    }
  }
  // O-81 (DA tab rev 91): a chwidth, or a chwidth.multi sibling, outside a
  // converged warp (FET's all_waiting mark on it is clear) faults, a no-op
  // that sets no width and holds nothing.
  if ((a.serial == kSerChwidth || a.commit_width) && !u.all_waiting && !cfg_.inject_no_converged_fault) {
    width_fault = true;
    count("fault.width.diverged_chwidth");
  }
  // F-FORMAT (ISA v1.9 section 12.3; OA's response OI-57): the op's format
  // code reserved at its operand's committed width, as DEC decoded it.
  const unsigned fmt_reg = u.fmt_opnd == 3 ? u.dst : u.src[u.fmt_opnd % 3];
  const bool format_fault = !width_fault && ((u.fmt_rsv >> s.cw[fmt_reg & 15]) & 1u) &&
                            !cfg_.inject_no_format_fault;
  const bool nop = u.shape.exit || u.cause || barNop(u, cfg_.inject_bar_nop_release) || hintNop(u, !cfg_.inject_reconv_real) || bar_fault || width_fault || format_fault;
  const bool mem = !nop && a.rs_miu;
  const bool full = u.group_mask == kFullMask;
  const bool merge = !nop && (!full || u.shape.guard);
  const bool wgpr = !nop && a.writes_gpr;
  // An atomic (AR-21) splits here: A1 and A3 take MIU entries, A2 an RCU
  // one, and it takes two names, T (rd's, or a temporary for red) and N.
  // A masked or guarded one that writes rd gets the copy for T's inactive
  // lanes, as a masked load does (A-38).
  const bool atomic = mem && a.mem_kind == kMemKAtomic;
  // The copy is keyed on any destination (OA's rev 180, TI-36 (b)): a load
  // whose only destination is a predicate (ld.pred) merges its inactive
  // lanes' bits through it as a GPR load does its lanes.
  const bool wpred = !nop && u.pred_we && cfg_.rename_preds;
  const bool copy = mem && (a.mem_kind == kMemKLoad || atomic) && (wgpr || (wpred && !cfg_.inject_pred_copy_lost)) && merge;
  const unsigned ngpr = atomic ? 2 : wgpr ? 1 : 0;
  // go_static: what the go charges against the warp's allowances, from the
  // uop's decode-time bits (a fault found here, or a shared row, unseen).
  const bool nop_d = u.shape.exit || u.cause || barNop(u, cfg_.inject_bar_nop_release) || hintNop(u, !cfg_.inject_reconv_real);
  const bool mem_d = !nop_d && a.rs_miu, atom_d = mem_d && a.mem_kind == kMemKAtomic;
  const bool wgpr_d = !nop_d && a.writes_gpr;
  const bool wpred_d = !nop_d && u.pred_we && cfg_.rename_preds;
  const bool copy_d = mem_d && (a.mem_kind == kMemKLoad || atom_d) && (wgpr_d || wpred_d) && (!full || u.shape.guard);
  const unsigned chg[4] = {
      cfg_.go_static ? (!nop_d && !mem_d ? 1u : 0u) + (copy_d ? 1u : 0u) + (atom_d ? 1u : 0u) : 0u,
      cfg_.go_static ? (mem_d ? (atom_d ? 2u : 1u) : 0u) : 0u,
      cfg_.go_static ? (atom_d ? 2u : wgpr_d ? 1u : 0u) : 0u,
      cfg_.go_static ? (!nop_d && u.pred_we && cfg_.rename_preds ? 1u : 0u) : 0u};
  // OA-21 (fits_conservative): a multi-warp go forms each warp's fits
  // against the cycle's shared credits less the rename width, so no
  // combination of warps oversubscribes them. The credits a warp sees are
  // the running ones plus what other warps took this cycle; its own takes
  // count against it.
  const unsigned margin = ren_margin_;
  auto others = [&](unsigned k) { return ren_tot_[k] - ren_slot_[si][k]; };
  unsigned need_rcu = 0, need_miu = 0;
  // go_static: the allowances charged with the decode-time needs, a
  // rename-time no-op's included.
  if (cfg_.go_static && shares_on_) {
    if ((chg[0] && share_[si][0] < ren_slot_[si][0] + chg[0]) || (chg[1] && share_[si][1] < ren_slot_[si][1] + chg[1])) {
      count("stall.share.rs");
      if (si < share_refused_.size()) share_refused_[si] = 1;
      return false;
    }
    if ((chg[2] && share_[si][2] < ren_slot_[si][2] + chg[2]) || (chg[3] && share_[si][3] < ren_slot_[si][3] + chg[3])) {
      count("stall.share.names");
      if (si < share_refused_.size()) share_refused_[si] = 1;
      return false;
    }
  }
  // go_static: the ceiling, a term of the go (OI-73 (3), OA's rev 207). The
  // fits for this cycle were formed last cycle, from the room registered at
  // its start, with the names the warp took then: this cycle's names must
  // fit what is left. Frees since only add room, so held never passes it.
  if (cfg_.go_static && !cfg_.inject_no_ceil_term && si < ceil_room_use_.size()) {
    const auto &room = ceil_room_use_[si], &prev = ceil_names_prev_[si];
    for (unsigned c = 0; c != 2; ++c)
      if (chg[2 + c] && prev[c] + ren_slot_[si][2 + c] + chg[2 + c] > room[c]) {
        count(c ? "stall.ceiling.pred" : "stall.ceiling.gpr");
        return false;
      }
  }
  // OA 535 B: a uop reading a buffered name joins the buffer, with no RS
  // row; one the buffer cannot take (not simple, or full) waits.
  bool to_buf = false;
  if (cfg_.opt_b && !nop && optbReads(si, u, merge, copy, wgpr, mem)) {
    if (copy || atomic || u.attr.pair_first || u.attr.pair_second || a.serial) {
      count("stall.optb_complex");
      return false;
    }
    if (mem && !cfg_.inject_optb_mem) {   // RH oa536: memops stay in program order, in RS
      count("stall.optb_mem");
      return false;
    }
    if (optb_q_.size() >= cfg_.opt_b) {
      count("stall.optb_full");
      return false;
    }
    to_buf = true;
  }
  // Reservation stations: class space and the per-warp cap (V-14).
  if (!nop && !to_buf) {
    unsigned free_rcu = 0, free_miu = 0;
    for (unsigned e = 0; e != cfg_.rs_rcu; ++e) free_rcu += !rsHeld(e);
    for (unsigned e = cfg_.rs_rcu; e != n_; ++e) free_miu += !rsHeld(e);
    need_rcu = (mem ? 0 : 1) + (copy ? 1 : 0) + (atomic ? 1 : 0);
    need_miu = mem ? (atomic ? 2 : 1) : 0;
    if (ren_late_frees_) {   // this cycle's prompt frees, unseen
      const unsigned cap = cfg_.ren_free_cap;
      free_rcu -= std::min(free_rcu, std::min(rs_prompt_[0], cap));
      free_miu -= std::min(free_miu, std::min(rs_prompt_[1], cap));
    }
    if (shares_on_ && !cfg_.go_static && ((need_rcu && share_[si][0] < ren_slot_[si][0] + need_rcu) ||
                       (need_miu && share_[si][1] < ren_slot_[si][1] + need_miu))) {
      count("stall.share.rs");
      // Fragmentation: the whole credit would have taken it.
      if (free_rcu >= need_rcu && free_miu >= need_miu) count("stall.share_frag");
      return false;
    }
    if (margin && ((need_rcu && free_rcu + others(0) < need_rcu + margin) ||
                   (need_miu && free_miu + others(1) < need_miu + margin))) {
      count("stall.fits_conservative.rs");
      return false;
    }
    if (free_rcu < need_rcu) {
      count("stall.rs_full.rcu");
      oev(OoeEv::kRsFull, s.warp, 0, free_rcu, u.tid);
      return false;
    }
    if (free_miu < need_miu) {
      count("stall.rs_full.miu");
      oev(OoeEv::kRsFull, s.warp, 1, free_miu, u.tid);
      return false;
    }
    // TI-21's fix (2): each class's own per-warp cap.
    if ((cfg_.rs_warp_cap_rcu && need_rcu && rsHeldIn(si, false) + need_rcu > cfg_.rs_warp_cap_rcu) ||
        (cfg_.rs_warp_cap_miu && need_miu && rsHeldIn(si, true) + need_miu > cfg_.rs_warp_cap_miu)) {
      count("stall.rs_warp_cap_class");
      oev(OoeEv::kRsWarpCap, s.warp, s.rs_held, 0, u.tid);
      return false;
    }
    const unsigned cap = cfg_.rs_warp_cap ? cfg_.rs_warp_cap : n_;
    if (s.rs_held + need_rcu + need_miu > cap) {
      count("stall.rs_warp_cap");
      oev(OoeEv::kRsWarpCap, s.warp, s.rs_held, cap, u.tid);
      return false;
    }
  }
  // OI-79 (b): a CAS pair at the cycle's last lane that the go's own terms
  // above admit is the width's cut, and the take ends at its lane, as the
  // RTL's go ends it. Its two names, charged at its first lane, must not
  // refuse it first: the go fits them over the pair's two lanes, so the
  // cycle's names short of two here are the width's, and a refusal would
  // hand the lane to a head the go ranks after the pair.
  if (ren_pair_last_) {
    ren_pair_cut_ = true;
    return false;
  }
  unsigned pos = 0, plan = 0;
  if (wgpr && cfg_.sectioned && !atomic) {
    // The decided form places on the merge source's read, which a copy's
    // half takes instead (OI-81: the RTL's attribute is that read).
    pos = placePos(si, u, merge && !(cfg_.cand && copy));
    plan = planSlice(si, allocWidth(si, u), pos, gprAllowed(si, 1));
  }
  // An atomic's names are whole rows when sectioned: 32-bit data.
  if (atomic ? !gprAllowed(si, 2) : wgpr && (cfg_.sectioned ? plan == 2 : !gprAllowed(si, 1))) {
    if (gfree_.empty() && gfree_.ready()) {
      count("stall.gpr_buffer");   // rows free, none buffered yet (OI-38)
      oev(OoeEv::kGprEmpty, s.warp, s.held_gpr, gfree_.size(), u.tid);
    } else if (gfree_.empty()) {
      count("stall.gpr_empty");
      oev(OoeEv::kGprEmpty, s.warp, s.held_gpr, gfree_.size(), u.tid);
    } else if (s.held_gpr + ngpr > kArchGprs + cfg_.ren_ceil) {
      // go_static: the go's ceiling term refuses first (OI-73 (3)).
      if (cfg_.go_static) err("V-04: slot %u's take passes its GPR ceiling, which the go's room admitted", si);
      count("stall.gpr_ceiling");
      oev(OoeEv::kRenameLimit, s.warp, 1, 0, u.tid);
    } else {
      count("stall.gpr_floor");
      oev(OoeEv::kRenameLimit, s.warp, 0, 0, u.tid);
    }
    return false;
  }
  if (shares_on_ && !cfg_.go_static && ((ngpr && share_[si][2] < ren_slot_[si][2] + ngpr) ||
                     (!nop && u.pred_we && cfg_.rename_preds && share_[si][3] < ren_slot_[si][3] + 1))) {
    count("stall.share.names");
    if ((!wgpr || !gfree_.empty()) && (!(!nop && u.pred_we && cfg_.rename_preds) || !pfree_.empty()))
      count("stall.share_frag");
    return false;
  }
  if (margin && ngpr && gfree_.size() + others(2) < ngpr + margin) {
    count("stall.fits_conservative.gpr");
    return false;
  }
  if (margin && !nop && u.pred_we && cfg_.rename_preds && pfree_.size() + others(3) < 1 + margin) {
    count("stall.fits_conservative.pred");
    return false;
  }
  if (!nop && u.pred_we && cfg_.rename_preds && !predAllowed(si, 1)) {
    if (pfree_.empty() && pfree_.ready()) {
      count("stall.pred_buffer");
      oev(OoeEv::kPredEmpty, s.warp, s.held_pred, 0, u.tid);
    } else if (pfree_.empty()) {
      count("stall.pred_empty");
      oev(OoeEv::kPredEmpty, s.warp, s.held_pred, 0, u.tid);
    } else {
      if (cfg_.go_static && s.held_pred + 1 > kArchPreds + cfg_.pred_ren_ceil)
        err("V-04: slot %u's take passes its predicate ceiling, which the go's room admitted", si);
      count("stall.pred_floor_ceiling");
      oev(OoeEv::kRenameLimit, s.warp, s.held_pred + 1 > kArchPreds + cfg_.pred_ren_ceil ? 1 : 0,
          1, u.tid);
    }
    return false;
  }
  if (!nop && a.branch) {
    if (u.ckpt >= cfg_.ckpts) { err("branch names checkpoint %u", u.ckpt); return false; }
    if (s.ckpt[u.ckpt].live) {
      err("V-07: warp %u branch takes checkpoint %u, which is live", s.warp, u.ckpt);
      return false;
    }
  }

  // The settings audit: what the RTL's registered fits could not have
  // admitted. A take past the slot's registered ROB room and this cycle's
  // retirements (the fits' ROB term, ret_n).
  if (took_[si] - took2_[si] + 1 > auditRobRoom(si)) count("audit.rob_past_registered");

  // A cycle's RS rows per class and GPR names stay within the width:
  // ooe_rs has that many allocation ports per class and the free list as
  // many, and fits_stale 6's allowances hold back at most the width. An
  // atomic takes two MIU rows and two names; it or a masked load with its
  // copy two RCU rows (AR-21).
  // An atomic pair's second slot's rows (OI-80 (d): A3's MIU row, the
  // copy's RCU row, N's name) reach the cycle's ports with its own lane, a
  // round later, so the first's lane counts the first's alone.
  const std::array<unsigned, 3> sec = {u.cas && copy ? 1u : 0u, u.cas ? 1u : 0u, u.cas ? 1u : 0u};
  if (ren_tot_[0] + need_rcu - sec[0] > cfg_.rename_width || ren_tot_[1] + need_miu - sec[1] > cfg_.rename_width ||
      ren_tot_[2] + ngpr - sec[2] > cfg_.rename_width) {
    count("stall.rename_ports");
    // OA 540: the stall a late fill's stolen port caused (none without it).
    if (late_stolen_ && ren_tot_[0] + need_rcu - sec[0] <= cfg_.rename_width &&
        ren_tot_[1] + need_miu - sec[1] <= cfg_.rename_width && ren_tot_[2] - late_stolen_ + ngpr - sec[2] <= cfg_.rename_width)
      count("late.fill_steal_stall");
    return false;
  }

  // ROB slice 5: the barrier side buffer (bar_buf_depth). Every barrier op
  // takes a place at rename, a faulting one too (the buffer cannot know).
  auto barOp = [](const Uop &x) {
    return x.attr.serial == kSerBarrier || x.attr.serial == kSerArrive || x.shape.exit || isWaitSer(x.attr.serial) ||
           x.attr.serial == kSerBarInit || x.attr.serial == kSerMonitor;
  };
  if (cfg_.bar_buf_depth && barOp(u)) {
    unsigned held = 0;
    for (unsigned k = 0; k < s.count; ++k) {
      const RobEntry &q = s.rob[(s.head + k) % s.rob.size()];
      if (q.valid && barOp(q.u)) ++held;
    }
    // bar_pend: a retired report not yet sent keeps its place (the RTL's
    // pending report is the buffer's oldest place, marked retired).
    if (s.bar_pv) ++held;
    if (held >= cfg_.bar_buf_depth) { count("stall.bar_buf"); return false; }
  }

  // -- commit the rename ---------------------------------------------------------------
  const unsigned idx = s.tail;
  RobEntry &r = s.rob[idx];
  r = RobEntry();
  r.valid = true;
  r.u = u;
  r.seq = s.next_seq++;
  r.alloc_at = now_;
  if (bar_fault || width_fault || format_fault) ++rlog_.faults;
  r.is_mem = mem;
  r.is_store = mem && a.mem_kind == kMemKStore;
  r.is_load = mem && a.mem_kind == kMemKLoad;
  r.atomic = atomic;
  r.copy = copy;
  r.merge = merge;          // merge_en: as the issue carries it (V-05)
  if (!nop) {
    // Sources and old destinations read the RAT before this uop's writes.
    for (unsigned i = 0; i != 3; ++i) r.psrc[i] = s.rat[u.src[i] & 15];
    if (u.cas)
      for (unsigned i = 0; i != 2; ++i) r.pcas[i] = s.rat[u.cas_src[i] & 15];
    for (unsigned i = 0; i != 3; ++i) r.wsrc[i] = s.cw[u.src[i] & 15];
    for (unsigned i = 0; i != 2; ++i) r.wcas[i] = u.cas ? s.cw[u.cas_src[i] & 15] : 0;
    r.wdst = uint8_t(dstWidth(si, u));
    r.pold = s.rat[u.dst & 15];
    r.ppguard = s.prat[u.pred_guard & 3];
    r.ppold = s.prat[u.pred_dst & 3];
    if (u.shape.pred_logic) {
      r.pq[0] = s.prat[u.imm & 3];
      r.pq[1] = s.prat[(u.imm >> 3) & 3];
    }
    if (wgpr) {
      r.pnew = cfg_.sectioned && !atomic ? allocSlice(si, allocWidth(si, u), pos) : allocGpr(si);
      r.alloc_gpr = true;
      // N-b (a): a plain load's name is an index only, its unit taken at the fill.
      if ((cfg_.late_names == 1 || cfg_.late_names >= 3) && r.is_load && !atomic && !u.pred_we && !u.attr.pair_first && !u.attr.pair_second &&
          !isZeroName(r.pnew) &&
          (cfg_.inject_late_masked || !(u.group_mask != kFullMask || u.shape.guard) || (count("late.ineligible_mask"), false)) && (lateWide(r.pnew) || (count("late.narrow"), false)) &&
          (lateOldOk(r.pold) || (count("late.ineligible_old"), false))) {
        if (lateCap(si)) {
          if (u.group_mask != kFullMask || u.shape.guard)
            err("RA-170: a late load in slot %u (p%u) has a copy half writing its rename-time name", si, r.pnew);
          lateMark(si, r.pnew);
          count("late.rename");
        } else {
          count("late.capped");
        }
      }
      s.rat[u.dst & 15] = r.pnew;
      if (si < grp_written_.size()) grp_written_[si] = uint16_t(grp_written_[si] | (1u << (u.dst & 15)));
    }
    if (atomic) {
      if (!wgpr) r.ptmp_t = allocGpr(si);
      r.ptmp_n = allocGpr(si);
      r.atom_t = wgpr ? r.pnew : r.ptmp_t;
    }
    if (u.pred_we) {
      r.ppnew = allocPred(si, u.pred_dst & 3);
      r.alloc_pred = cfg_.rename_preds;
      s.prat[u.pred_dst & 3] = r.ppnew;
    }
    if (a.branch) {
      // The RAT checkpoint, under FET's checkpoint ID (Q8, A-42).
      Ckpt &c = s.ckpt[u.ckpt];
      c.live = true;
      c.gpr = s.rat;
      c.pred = s.prat;
      r.ckpt_live = true;
    }
    {
      RatLog::Ren w;
      w.slot = si;
      for (unsigned i = 0; i != 3; ++i) { w.src[i] = u.src[i] & 15; w.psrc[i] = r.psrc[i]; }
      w.dst = u.dst & 15;
      w.pold = r.pold;
      w.gwe = wgpr;
      w.gname = r.pnew;
      w.pguard = u.pred_guard & 3;
      w.ppguard = r.ppguard;
      w.pdst = u.pred_dst & 3;
      w.ppold = r.ppold;
      w.pwe = u.pred_we;
      w.pname = r.ppnew;
      w.plogic = u.shape.pred_logic;
      w.pq[0] = u.imm & 3;
      w.pq[1] = (u.imm >> 3) & 3;
      w.pqn[0] = r.pq[0];
      w.pqn[1] = r.pq[1];
      w.br = a.branch;
      w.ckpt = u.ckpt;
      w.greads = uint8_t(u.shape.gpr_reads & 7u);
      w.gmerge = r.merge && r.alloc_gpr && !copy;
      w.pguse = u.shape.guard || u.shape.pdata;
      w.cguard = u.shape.guard;
      w.pmerge = u.pred_we && r.merge;
      w.cgroup = uint8_t(r.is_mem ? Config::kGrpAddr : u.attr.exec_rcu ? 7u : (u.attr.bypass_group & 7u));
      w.unit = uint8_t(u.attr.lat_class & 7u);
      w.pgroup = uint8_t(u.attr.bypass_group & 7u);
      w.nob = r.is_mem || u.attr.cross_lane;
      w.atomic = atomic;
      w.spec = cfg_.l1_spec && r.is_load && u.attr.lat_class == kLatClsL1 && u.space == 0;
      for (unsigned i = 0; i != 3; ++i) w.wsrc[i] = r.wsrc[i];
      w.wdst = r.wdst;
      w.wset = a.serial == kSerChwidth || a.commit_width;
      w.fx = u.shape.exit && u.shape.final_exit;   // an exit's only (OA 711)
      rlog_.ren.push_back(w);
    }
    if (a.serial == kSerChwidth) { s.chwidth_hold = true; s.chwidth_rob = idx; s.chwidth_rel = ~uint64_t(0); }
    if (to_buf) {
      // OA 535 B: no RS row; it waits in the buffer on the buffered names.
      rlog_.ren.back().main = kNoEntry;
      rlog_.ren.back().copy = kNoEntry;
      rlog_.ren.back().mem = mem;
      r.optb_buf = true;
      optb_q_.push_back({si, idx, r.seq});
      count("optb.renamed_in");
      if (wgpr) gprod_[r.pnew] = {kNoEntry, kNoEntry};
      if (u.pred_we) pprod_[r.ppnew] = {kNoEntry, kNoEntry};
      optbMark(r, 1);
    } else {
    // Reservation stations: the main entry, and a masked load's copy (A-38).
    r.rs_main = rsAlloc(mem ? RsCls::kMiu : RsCls::kRcu, si, idx, false);
    rs_[r.rs_main].produces = wgpr || u.pred_we;
    if (copy) {
      r.rs_copy = rsAlloc(RsCls::kRcu, si, idx, true);
      rs_[r.rs_copy].produces = true;
    }
    if (atomic) {
      // A1 reads into T, A2 computes N from T and the operands, A3 writes N.
      // Every step produces (A3 waits for its completion to confirm, and the
      // steps are held across passes), and consumers of T name A3, so they
      // wake once, on the last pass (V-71).
      r.rs_a2 = rsAlloc(RsCls::kRcu, si, idx, false);
      r.rs_a3 = rsAlloc(RsCls::kMiu, si, idx, false);
      rs_[r.rs_main].atom = 1;
      rs_[r.rs_a2].atom = 2;
      rs_[r.rs_a3].atom = 3;
      for (unsigned e : {r.rs_main, r.rs_a2, r.rs_a3}) rs_[e].produces = true;
      // O-72 (TI-39): A1's address is Format D's base+index, rbase (src0)
      // and rindex (src1); A2 takes T and the operands: rs (src2) for an
      // RMW, a CAS's rs_cmp and rs_swap from its second slot.
      for (unsigned i = 0; i != (cfg_.inject_a1_base_only ? 1u : 2u); ++i)
        if ((u.shape.gpr_reads >> i) & 1u) dep(r.rs_main, r.psrc[i], false, int(Config::kGrpAddr));
      if (u.shape.guard) dep(r.rs_main, r.ppguard, true, -1);
      if (copy) addDeps(r.rs_copy, r, true);
      gprod_[r.atom_t] = {r.rs_main, kNoEntry};
      dep(r.rs_a2, r.atom_t, false, int(Config::kGrpInt));
      if (u.cas) {
        for (unsigned i = 0; i != 2; ++i)
          if ((u.cas_reads >> i) & 1u) dep(r.rs_a2, r.pcas[i], false, int(Config::kGrpInt));
      } else if ((u.shape.gpr_reads >> 2) & 1u) {
        dep(r.rs_a2, r.psrc[2], false, int(Config::kGrpInt));
      }
      if (u.shape.guard) dep(r.rs_a2, r.ppguard, true, -1);
      // A2 merges a CAS's pd from the old one (A-43).
      if (u.pred_we && r.merge) dep(r.rs_a2, r.ppold, true, -1);
      gprod_[r.ptmp_n] = {r.rs_a2, kNoEntry};
      dep(r.rs_a3, r.ptmp_n, false, int(Config::kGrpAddr));
    } else {
      addDeps(r.rs_main, r, false);
      if (copy) addDeps(r.rs_copy, r, true);
    }
    rlog_.ren.back().main = r.rs_main;
    rlog_.ren.back().copy = copy ? r.rs_copy : kNoEntry;
    rlog_.ren.back().mem = mem;
    if (cfg_.sectioned) {
      rs_[r.rs_main].res = resEntry(r.rs_main);
      if (copy) rs_[r.rs_copy].res = resOf(r, true);
      if (atomic) {
        rs_[r.rs_a2].res = resEntry(r.rs_a2);
        rs_[r.rs_a3].res = resEntry(r.rs_a3);
      }
    }
    // OA-14: the rotating home advances at each taken backward branch. It is
    // a hint, not state: nothing checkpoints or restores it.
    if (a.branch && u.pred_taken && u.backward) s.home_ctr = (s.home_ctr + 1) & 3u;
    // This uop is now the producer of its destinations.
    if (wgpr) gprod_[r.pnew] = {atomic ? r.rs_a3 : r.rs_main, copy ? r.rs_copy : kNoEntry};
    // An atomic's pd, as its rd, wakes its consumers once, on A3's last
    // pass (V-71); A2's last write lands before A3 reads N.
    if (u.pred_we) pprod_[r.ppnew] = {atomic ? r.rs_a3 : r.rs_main, kNoEntry};
    }
  }
  if (u.cause) {
    // Fetch's or decode's, as DEC sent it (TI's 75b6a19).
    r.fault = true;
    r.fault_cause = u.cause;
  }
  if (width_fault) {
    r.fault = true;
    r.fault_cause = kCauseWidth;
    count("fault.width");
  }
  if (format_fault) {
    r.fault = true;
    r.fault_cause = kCauseFormat;
    count("fault.format");
  }
  // FA-30, OA 711 (1): FET never sends final_exit without all_waiting on a
  // wait, nor all_waiting alone on a timed or monitored one.
  if (isParkSer(a.serial) && u.shape.final_exit && !u.all_waiting)
    err("FA-30: warp %u's wait (serial %u) carries final_exit without all_waiting", s.warp, a.serial);
  if ((a.serial == kSerTWait || a.serial == kSerMWait) && u.all_waiting && !u.shape.final_exit)
    err("FA-30: warp %u's timed wait (serial %u) carries all_waiting without final_exit", s.warp, a.serial);
  // A converged wait (FET's all_waiting, final_exit clear) holds rename
  // behind it (TI-40), issued or not; a diverged wait, a parked-idle one
  // (FA-30) or an arrive holds nothing.
  if (!bar_fault && (convergedWait(u) || (cfg_.inject_parked_idle_hold && parkedIdle(u))) && !cfg_.inject_bar_no_hold) {
    s.bar_hold = true;
    s.bar_retired = false;
    s.bar_id = u.imm;   // A-75 names the field
  }
  if (bar_fault) {
    r.fault = true;
    r.fault_cause = kCauseBarrier;
    count("fault.barrier");
  }
  // A fault found here names the lanes that issued the uop, as ccv-sim does
  // (TI, O-81's divchw): only MIU's faults name a subset, from completion.
  if (r.fault) r.fault_lanes = u.group_mask;
  {
    RobLog::Alloc q;
    q.slot = si;
    q.idx = idx;
    q.nop = nop;
    q.gwe = r.alloc_gpr;
    q.dst = u.dst & 15;
    q.gname = r.pnew;
    q.gold = r.alloc_gpr ? r.pold : 0;
    q.gsec = r.alloc_gpr ? sectionsOf(r.pold) : 0;
    q.pwe = u.pred_we;
    q.pdst = u.pred_dst & 3;
    q.pname = r.ppnew;
    q.pold = r.ppold;
    q.mem = r.is_mem;
    q.pfree = u.pred_we && cfg_.rename_preds && r.ppold != cfg_.pred_zero;
    q.rs = (r.rs_main != kNoEntry) + (r.rs_copy != kNoEntry) + (r.rs_a2 != kNoEntry) + (r.rs_a3 != kNoEntry);
    q.gnsec = r.alloc_gpr ? sectionsOf(r.pnew) : 0;
    q.store = r.is_store;
    q.wc = u.attr.serial == kSerChwidth || u.attr.commit_width;   // piece (h): Rename 2's fill
    q.wv = u.imm & 3u;
    q.fx = u.shape.exit && u.shape.final_exit;   // an exit's only (OA 711)
    q.fxr = u.shape.final_exit;
    q.br = !nop && u.attr.branch;
    if (q.br) {
      q.ptaken = u.pred_taken;
      q.ret = u.attr.ret;
      q.ckpt = u.ckpt;
      q.gmask = u.group_mask;
      q.pcn = u.pc + 2 * (u.ilen + 1);
      q.tgt = q.pcn + uint64_t(2 * int64_t(int32_t(u.imm)));
      q.pchi = unsigned((u.pc >> 32) & 0xffffu);
    }
    q.fault = r.fault;
    q.cause = r.fault ? r.fault_cause : 0;
    q.pclo = uint32_t((u.pc >> 1) & 0x7fffffffu);
    q.epchi = unsigned((u.pc >> 32) & 0xffffu);
    q.egmask = u.group_mask;
    q.opcode = u.opcode;
    q.imm = u.imm;
    q.ilen = u.ilen;
    // imm_kind's code (stub.h: 1 pred srcs, 2-5 srd 0-3, 6 call link, 0
    // literal), from the shape DEC's code was decoded into.
    q.imm_kind = u.shape.pred_logic ? 1u : u.shape.srd >= 0 ? 2u + unsigned(u.shape.srd)
               : u.shape.call_link ? 6u : 0u;
    q.pred_neg = u.pred_neg;
    roblog_.alloc.push_back(q);
    if (r.atomic) robStop("atomic");
  }
  s.tail = (s.tail + 1) % cfg_.rob_depth;
  ++s.count;
  if (nop) {
    complete(si, idx);
    // rob_alloc_lag: the ROB's allocation flop shows a no-op to the head
    // window that many cycles after the earliest it retires now, the next
    // cycle's retire (retire() runs before rename()), whatever retire_lag.
    if (s.rob[idx].complete && cfg_.rob_alloc_lag) {
      s.rob[idx].ret_at = std::max<uint64_t>(s.rob[idx].ret_at, now_ + 1 + cfg_.rob_alloc_lag);
      s.rob[idx].alloc_held = true;
    }
  }
  ev("dispatch", s.warp, tagOf(si, idx), 0, u.tid);
  const unsigned took[4] = {need_rcu, need_miu, ngpr,
                            !nop && u.pred_we && cfg_.rename_preds ? 1u : 0u};
  for (unsigned k = 0; k != 4; ++k) {
    ren_tot_[k] += took[k] - (k < 3 ? sec[k] : 0u);
    ren_slot_[si][k] += cfg_.go_static ? chg[k] : took[k];
  }
  if (si < pair_tot_.size()) pair_tot_[si] = sec;
  if (cfg_.go_static && (a.serial == kSerChwidth || convergedWait(u) || (cfg_.inject_parked_idle_hold && parkedIdle(u))))
    ren_serial_[si] = 1;
  return true;
}

/// One cycle of restore-allocate (OA's response OI-41): the oldest accepted
/// restore takes up to rename_width GPRs and as many predicates from the
/// candidate buffers, through rename's ports. When both are done its map
/// goes to RCU, and V-64 holds it to ceil(16 / width) + 1 cycles.
/// restore_lag (OI-427): the restores due now join the queue, in order.
void Core::restoreDue() {
  while (!restore_pend_.empty() && restore_pend_.front().second <= now_) {
    const unsigned si = restore_pend_.front().first;
    restore_pend_.pop_front();
    restoreJoin(si);
  }
}

/// A restore joins restore_q_ (OA 605 (4), OA 719): V-64 counts from the
/// cycle it starts, taken from the queue (the RTL's, from its first), so a
/// restore that finds the queue empty starts now and one behind another
/// starts the cycle after the one ahead finishes (restoreStep). Its wait in
/// the queue is held to (CCV_RAU_MIG_MAX - 1) x V-64's bound: RAU has at
/// most CCV_RAU_MIG_MAX outstanding, so at most that many less one ahead.
/// v64-from-accept (the control) counts V-64 from joining instead, so a
/// restore queued behind another breaks V-64.
void Core::restoreJoin(unsigned si) {
  Slot &s = slot_[si];
  s.restore_join = now_;
  if (restore_q_.empty() || cfg_.inject_v64_from_accept) s.restore_at = now_;
  restore_q_.push_back(si);
  if (restore_q_.size() > ccv::kRauMigMax)
    err("restore_q: %zu restores queued, over CCV_RAU_MIG_MAX %u", restore_q_.size(),
        unsigned(ccv::kRauMigMax));
}

uint64_t Core::restoreBound() const {
  return (std::max(kArchGprs, kArchPreds) + cfg_.rename_width - 1) / cfg_.rename_width + 1;
}

void Core::restoreStep() {
  const unsigned si = restore_q_.front();
  Slot &s = slot_[si];
  const unsigned width = cfg_.rename_width;
  // The k-th GPR and the k-th predicate share rename port k (RatLog).
  const size_t base = rlog_.ren.size();
  auto port = [&](unsigned k) -> RatLog::Ren & {
    while (rlog_.ren.size() <= base + k) {
      RatLog::Ren w;
      w.slot = si;
      w.rst = true;
      rlog_.ren.push_back(w);
    }
    return rlog_.ren[base + k];
  };
  // OA 709 (A)(2): the first bind finds the whole need allocatable, every
  // free the decision counted landed. At lag 0 the restore may meet a free
  // still in flight: it waits a cycle for it, never borrows. A need still
  // short then (or at any lag over 0) is a free counted that lands after
  // the bind, or one counted that was never sent.
  if (s.restore_first) {
    const bool ok = gprReserved(si, kArchGprs) && (!cfg_.rename_preds || predReserved(si, kArchPreds));
    const bool seen = !cfg_.inject_restore_count_extra ? ok
                      : gprReserved(si, kArchGprs, true) && (!cfg_.rename_preds || predReserved(si, kArchPreds, true));
    if (!seen && !cfg_.restore_lag && !s.restore_waited) {
      s.restore_waited = true;
      count("restore.first_bind_wait");
      return;
    }
    if (!ok) err("V-30: restore for slot %u finds fewer allocatable names than its need at its first bind", si);
    s.restore_first = false;
  }
  // restore.alloc_wait (TI 361, AR 315): a cycle the restore has registers
  // left to allocate and the free pool gives it none.
  if ((s.restore_gpr && !gprAllowed(si, 1)) || (s.restore_pred && cfg_.rename_preds && !predAllowed(si, 1)))
    count("restore.alloc_wait");
  for (unsigned k = 0; k != width && s.restore_gpr && gprAllowed(si, 1); ++k, --s.restore_gpr) {
    const unsigned a = kArchGprs - s.restore_gpr;
    // TI-25: its own row, at its parked position and committed width.
    const Parked &pk = parked_[s.warp % kWarpIds];
    const bool lost = cfg_.inject_park_layout_lost;
    s.crat[a] = s.rat[a] = cfg_.sectioned ? allocSlice(si, lost || cfg_.full_rows ? 0 : pk.w[a], lost ? 0 : pk.pos[a], true)
                                          : allocGpr(si);
    RatLog::Ren &w = port(k);
    w.gwe = true;
    w.dst = a;
    w.gname = s.rat[a];
  }
  for (unsigned k = 0; k != width && s.restore_pred && (!cfg_.rename_preds || predAllowed(si, 1));
       ++k, --s.restore_pred) {
    const unsigned a = kArchPreds - s.restore_pred;
    s.cprat[a] = s.prat[a] = allocPred(si, a);
    RatLog::Ren &w = port(k);
    w.pwe = true;
    w.pdst = a;
    w.pname = s.prat[a];
  }
  if (s.restore_gpr || s.restore_pred) return;
  const uint64_t took = now_ - s.restore_at + 1;
  const uint64_t bound = restoreBound();
  if (took > bound)
    err("V-64: restore-allocate for slot %u took %llu cycles; the bound is %llu", si,
        (unsigned long long)took, (unsigned long long)bound);
  ++histograms["restore_cycles"][took];
  RatMap m;
  m.warp = s.warp;
  m.direction = 1;
  std::copy(s.crat.begin(), s.crat.end(), m.gpr.begin());
  std::copy(s.cw.begin(), s.cw.end(), m.w.begin());
  std::copy(s.cprat.begin(), s.cprat.end(), m.pred.begin());
  out.maps.push_back(m);
  s.restoring = false;
  restore_q_.pop_front();
  if (!restore_q_.empty()) {
    // The next starts next cycle (OA 605 (4)); its wait in the queue so far.
    Slot &n = slot_[restore_q_.front()];
    if (!cfg_.inject_v64_from_accept) n.restore_at = now_ + 1;
    const uint64_t waited = now_ + 1 - n.restore_join, most = (ccv::kRauMigMax - 1) * bound;
    ++histograms["restore_queue_wait"][waited];
    if (waited > most)
      err("V-64: restore-allocate for slot %u waited %llu cycles in restore_q; the bound is %llu", restore_q_.front(),
          (unsigned long long)waited, (unsigned long long)most);
  }
}

void Core::rename() {
  restoreDue();   // restore_lag (OI-427)
  if (cfg_.inject_rename_stall && now_ > 200) return;   // OA 593's control
  // The go's ceiling term (OI-73 (3)): last cycle's registered room and
  // names charged, and this cycle's room, registered now from held.
  {
    const unsigned ns = unsigned(slot_.size());
    ceil_room_use_ = ceil_room_reg_.size() == ns ? ceil_room_reg_ : std::vector<std::array<unsigned, 2>>();
    ceil_names_prev_.assign(ns, {0, 0});
    for (unsigned si = 0; si != ns && si < ren_slot_.size(); ++si)
      ceil_names_prev_[si] = {ren_slot_[si][2], ren_slot_[si][3]};
    // names_pool_lag (OI-76): last cycle's held as seen less the take
    // before it, and the takes of the last two cycles.
    pool_hl_prev_ = pool_hl_.size() == ns ? pool_hl_ : std::vector<std::array<unsigned, 2>>(ns, {0, 0});
    pool_hl_.assign(ns, {0, 0});
    pool_tk2_ = pool_tk1_;
    pool_tk1_ = {0, 0};
    for (unsigned si = 0; si != ns; ++si)
      for (unsigned k = 0; k != 2; ++k) {
        const unsigned h = heldSeen(si, k == 1);
        pool_hl_[si][k] = h - std::min(h, ceil_names_prev_[si][k]);
        pool_tk1_[k] += ceil_names_prev_[si][k];
      }
    ceil_room_reg_.assign(ns, {0, 0});
    for (unsigned si = 0; si != ns; ++si) {
      const unsigned cg = kArchGprs + cfg_.ren_ceil, cp = kArchPreds + cfg_.pred_ren_ceil;
      ceil_room_reg_[si] = {cg - std::min(cg, heldSeen(si, false)), cp - std::min(cp, heldSeen(si, true))};
    }
  }
  candStart();
  // unmet_reg (OI-114, OA's rev 358): the names each slot's take wrote last
  // cycle (none in a restore's), before this cycle's are counted.
  last_take_.assign(slot_.size(), {0, 0});
  for (unsigned si = 0; si != slot_.size() && si < ren_slot_.size(); ++si)
    last_take_[si] = {ren_slot_[si][2], ren_slot_[si][3]};
  ren_tot_.fill(0);
  // OA 540: a late fill pops its name through rename's last GPR port.
  if (cfg_.late_fill_steal && late_fills_now_ && !cfg_.inject_late_steal) {
    ren_tot_[2] = std::min(late_fills_now_, cfg_.rename_width);
    counters["late.fill_steal"] += ren_tot_[2];
  }
  late_stolen_ = ren_tot_[2];
  pair_tot_.assign(slot_.size(), {0, 0, 0});
  ren_slot_.assign(slot_.size(), {});
  ren_serial_.assign(slot_.size(), 0);
  if (cfg_.opt_b) optbReinsert();   // OA 535 B: older than the take, on its ports
  took_.assign(slot_.size(), 0);
  took2_.assign(slot_.size(), 0);
  share_refused_.assign(slot_.size(), 0);
  if (share_wait_.size() != slot_.size()) share_wait_.assign(slot_.size(), 0);
  // The go's inputs as the RTL holds them (GoLog).
  {
    GoLog &g = golog_;
    g.valid = true;
    g.restore = !restore_q_.empty();
    g.prio = rr_rename_;
    g.flush = decq_flushed_;
    const RenCredits rc = renCredits();
    for (unsigned r = 0; r != 4; ++r) g.cred[r] = rc.c[r];
    g.owed[0] = floorsOwed(false);
    g.owed[1] = floorsOwed(true);
    g.pin_set = false;
    const unsigned ns = unsigned(slot_.size());
    g.adm.assign(ns, {});
    g.run.assign(ns, 0); g.ret.assign(ns, 0); g.unmet_g.assign(ns, 0); g.unmet_p.assign(ns, 0);
    g.reach.assign(ns, 0); g.hold.assign(ns, 1);
    g.occ.assign(ns, 0);
    for (unsigned si = 0; si != ns; ++si) g.occ[si] = slot_[si].st != WarpState::kFree;
    g.room_g.assign(ns, 0); g.room_p.assign(ns, 0);
    for (unsigned si = 0; si != ns; ++si) {
      g.room_g[si] = ceil_room_reg_[si][0];
      g.room_p[si] = ceil_room_reg_[si][1];
    }
    for (unsigned si = 0; si != ns; ++si) {
      if (slot_[si].st != WarpState::kFree)
        for (const Uop &u : decq_)
          if (u.warp == slot_[si].warp) g.adm[si].push_back(admBits(u));
      g.run[si] = si < go_run_.size() ? go_run_[si] : 0;
      g.reach[si] = si < go_reach_.size() ? go_reach_[si] : 0;
      for (unsigned k = 0; k != cfg_.rob_depth; ++k) g.ret[si] += rob_prompt_[si * cfg_.rob_depth + k];
      g.hold[si] = si < go_hold_.size() ? go_hold_[si] : 1;
      if (slot_[si].st != WarpState::kFree) {
        g.unmet_g[si] = unmetFloor(si, false);
        g.unmet_p[si] = unmetFloor(si, true);
      }
    }
    // unmet_reg: the go reads last cycle's (ooe_rename's register) and the
    // names its last take wrote.
    g.lt_g.assign(ns, 0); g.lt_p.assign(ns, 0);
    g.unmet_on_g = g.unmet_g; g.unmet_on_p = g.unmet_p;
    if (cfg_.unmet_reg) {
      if (unmet_now_.size() != ns) unmet_now_.assign(ns, {0, 0});
      for (unsigned si = 0; si != ns; ++si) {
        std::swap(g.unmet_g[si], unmet_now_[si][0]);
        std::swap(g.unmet_p[si], unmet_now_[si][1]);
        g.lt_g[si] = last_take_[si][0];
        g.lt_p[si] = last_take_[si][1];
      }
    }
    g.took.assign(ns, 0);
  }
  // A restore-allocate in progress owns the allocation ports: no warp
  // renames until it is done (OA's response OI-41).
  if (!restore_q_.empty()) {
    // fits_stale 6: no split is registered while a restore owns the ports.
    // A split it drops that held an allowance costs the rotation's slot its
    // turn unless the rotation steps back one, so that slot is first again
    // when rename resumes (OA 652, OI-371): OI-80's bound holds through it.
    bool dropped = false;
    for (const auto &x : share_reg_) dropped = dropped || x[0] || x[1] || x[2] || x[3];
    if (dropped && !slot_.empty() && !cfg_.inject_no_rr_stepback) {
      rr_rename_ = (rr_rename_ + unsigned(slot_.size()) - 1) % unsigned(slot_.size());
      count("rename.restore_stepback");
      ev("restore_stepback", slot_[rr_rename_].warp);   // a coverage bin (OA-653)
    }
    for (auto &x : share_reg_) x = {0, 0, 0, 0};
    for (auto &x : share_hold_) x = {0, 0, 0, 0};
    for (auto &x : floor_held_) x = {0, 0};
    restoreStep();
    count("stall.restore");
    goRoomNext();
    return;
  }
  unsigned budget = cfg_.rename_width;
  std::vector<bool> blocked(slot_.size(), false);
  ren_margin_ = cfg_.fits_conservative == 1 && cfg_.rename_one_warp != 1 ? cfg_.rename_width : 0;
  // fits_conservative 2: while any shared credit is short of the width,
  // one warp takes (its fits, formed alone, are exact for it). 3, OA-22's
  // registered go: the test without this cycle's RS frees, RS RCU against
  // twice the width when a candidate head uop is a copy (it takes two);
  // the short cycle's warp takes without them too.
  bool short_credit = false;
  ren_late_frees_ = false;
  const unsigned fc = cfg_.fits_conservative;
  if (fc >= 2 && cfg_.rename_one_warp != 1) {
    unsigned free_rcu = 0, free_miu = 0;
    for (unsigned e = 0; e != cfg_.rs_rcu; ++e) free_rcu += !rsHeld(e);
    for (unsigned e = cfg_.rs_rcu; e != n_; ++e) free_miu += !rsHeld(e);
    const unsigned w = cfg_.rename_width;
    unsigned need_rcu = w;
    if (fc == 3) {
      // fits_stale: the last cycle's frees unseen too.
      const unsigned cap = cfg_.ren_free_cap, st = cfg_.fits_stale == 1;
      free_rcu -= std::min(free_rcu, std::min(rs_prompt_[0], cap) + st * std::min(rs_prompt_prev_[0], cap));
      free_miu -= std::min(free_miu, std::min(rs_prompt_[1], cap) + st * std::min(rs_prompt_prev_[1], cap));
      for (unsigned si = 0; si != slot_.size(); ++si) {
        if (slot_[si].st == WarpState::kFree) continue;
        unsigned k = 0;
        for (const Uop &u : decq_) {
          if (u.warp != slot_[si].warp) continue;
          if (k++ == w) break;
          const SchedAttr &a = u.attr;
          if (a.rs_miu && a.mem_kind == kMemKLoad && (a.writes_gpr || (u.pred_we && cfg_.rename_preds)) &&
              (u.group_mask != kFullMask || u.shape.guard))
            need_rcu = 2 * w;
        }
      }
    }
    short_credit = free_rcu < need_rcu || free_miu < w || gfree_.size() < w ||
                   (cfg_.rename_preds && pfree_.size() < w);
    if (cfg_.fits_stale == 2 && fc == 3) {
      // (a2): judged on the last cycle's credits, which this cycle's take
      // (at most the width) can lower: twice the width, three times for RCU
      // with a copy in a head.
      const unsigned prev[4] = {shr_prev_[0], shr_prev_[1], shr_prev_[2], shr_prev_[3]};
      shr_prev_[0] = free_rcu;
      shr_prev_[1] = free_miu;
      shr_prev_[2] = unsigned(gfree_.size());
      shr_prev_[3] = cfg_.rename_preds ? unsigned(pfree_.size()) : ~0u;
      const bool cp = shr_copy_prev_;
      shr_copy_prev_ = need_rcu > w;
      short_credit = prev[0] < (cp ? 3 : 2) * w || prev[1] < 2 * w || prev[2] < 2 * w || prev[3] < 2 * w;
    }
    if (short_credit) count("rename.one_warp_short");
    ren_late_frees_ = short_credit && fc == 3;
    // (a2): a short cycle's warp fits the shared credits less the width.
    if (short_credit && cfg_.fits_stale == 2) ren_margin_ = w;
  }
  // fits_stale 3: per-warp shares of each shared credit, no short path.
  shares_on_ = cfg_.fits_stale >= 3 && cfg_.fits_stale <= 7 && (cfg_.rename_one_warp != 1 || cfg_.fits_stale == 6);
  ren_floors_in_share_ = shares_on_ && cfg_.fits_stale == 6;
  if (shares_on_ && cfg_.fits_stale == 7) {
    short_credit = false;
    ren_late_frees_ = true;
    const unsigned ns = unsigned(slot_.size());
    if (share_.size() != ns || pend_a_.size() != ns) {
      share_.assign(ns, {0, 0, 0, 0});
      pend_a_.assign(ns, {0, 0, 0, 0});
      pend_b_.assign(ns, {0, 0, 0, 0});
      headless_.assign(ns, 0);
    }
    // A warp share_return cycles without a take returns its share; then the
    // split made two cycles ago reaches the shares, and last cycle's moves up.
    for (unsigned si = 0; si != ns; ++si)
      for (unsigned r = 0; r != 4; ++r) {
        if (headless_[si] >= cfg_.share_return) share_[si][r] = 0;   // what it held, not the split arriving
        share_[si][r] += pend_a_[si][r];
      }
    for (unsigned si = 0; si != ns; ++si) ++headless_[si];   // a take clears it
    std::swap(pend_a_, pend_b_);
    for (auto &x : pend_b_) x = {0, 0, 0, 0};
    const RenCredits rc = renCredits();
    std::vector<unsigned> with;
    for (unsigned k = 0; k != ns; ++k) {
      const unsigned si = (rr_rename_ + k) % ns;
      if (slot_[si].st != WarpState::kFree && slot_[si].decq) with.push_back(si);
    }
    for (unsigned r = 0; r != 4; ++r) {
      // The pool: the credit no share holds nor a split in flight.
      unsigned held = 0;
      for (unsigned si = 0; si != ns; ++si) held += share_[si][r] + pend_a_[si][r];
      // A draw outside rename's takes (a restore-allocate's names, while it
      // owns the ports and the go is idle) is taken back from the splits in
      // flight, then the shares, slot by slot.
      for (unsigned si = 0; si != ns && held > rc.c[r]; ++si)
        for (unsigned *x : {&pend_a_[si][r], &share_[si][r]}) {
          const unsigned q = std::min(*x, held - rc.c[r]);
          *x -= q;
          held -= q;
        }
      const unsigned pool = rc.c[r] - std::min(held, rc.c[r]);
      if (!with.empty()) {
        const unsigned each = pool / unsigned(with.size()), rem = pool % unsigned(with.size());
        for (unsigned si : with) pend_b_[si][r] = each;
        pend_b_[with[0]][r] += rem;
      }
    }
  } else if (shares_on_ && cfg_.fits_stale == 4) {
    short_credit = false;
    ren_late_frees_ = true;
    unsigned c[4] = {0, 0, unsigned(gfree_.size()), cfg_.rename_preds ? unsigned(pfree_.size()) : 1000u};
    for (unsigned e = 0; e != cfg_.rs_rcu; ++e) c[0] += !rsHeld(e);
    for (unsigned e = cfg_.rs_rcu; e != n_; ++e) c[1] += !rsHeld(e);
    const unsigned fcap = cfg_.ren_free_cap;
    c[0] -= std::min(c[0], std::min(rs_prompt_[0], fcap));
    c[1] -= std::min(c[1], std::min(rs_prompt_[1], fcap));
    if (share_.size() != slot_.size()) {
      share_.assign(slot_.size(), {0, 0, 0, 0});
      pool_ = {0, 0, 0, 0};
      headless_.assign(slot_.size(), 0);
    }
    std::vector<unsigned> with;
    for (unsigned k = 0; k != slot_.size(); ++k) {
      const unsigned si = (rr_rename_ + k) % slot_.size();
      const bool head = slot_[si].st != WarpState::kFree && slot_[si].decq;
      // Idle: no take in a cycle (headless_ counts them; a take clears it).
      ++headless_[si];
      if (head) with.push_back(si);
    }
    for (unsigned r = 0; r != 4; ++r) {
      unsigned held = pool_[r];
      for (unsigned si = 0; si != slot_.size(); ++si) held += share_[si][r];
      // Frees since the last cycle join the pool; a credit can also fall
      // (a restore-allocate or a fault draws outside rename's takes): it
      // comes from the pool, then from the shares, oldest warp first.
      if (c[r] >= held) pool_[r] += c[r] - held;
      else {
        unsigned owe = held - c[r];
        const unsigned p = std::min(owe, pool_[r]);
        pool_[r] -= p;
        owe -= p;
        for (unsigned si = 0; si != slot_.size() && owe; ++si) {
          const unsigned q = std::min(owe, share_[si][r]);
          share_[si][r] -= q;
          owe -= q;
        }
        count("rename.share_owed");
      }
      // A warp four cycles without a take returns its share.
      for (unsigned si = 0; si != slot_.size(); ++si)
        if (headless_[si] >= 4 && share_[si][r]) {
          pool_[r] += share_[si][r];
          share_[si][r] = 0;
        }
      if (!with.empty()) {
        const unsigned each = pool_[r] / unsigned(with.size()), rem = pool_[r] % unsigned(with.size());
        for (unsigned si : with) share_[si][r] += each;
        share_[with[0]][r] += rem;
        pool_[r] = 0;
      }
      unsigned sum = pool_[r];
      for (unsigned si = 0; si != slot_.size(); ++si) sum += share_[si][r];
      if (sum != c[r]) err("fits_stale 4: the shares and pool of credit %u sum to %u, the credit %u", r, sum, c[r]);
    }
  } else if (shares_on_) {
    short_credit = false;
    ren_late_frees_ = true;   // the shares are of the registered credits
    unsigned c[4] = {0, 0, unsigned(gfree_.size()), cfg_.rename_preds ? unsigned(pfree_.size()) : 1000u};
    for (unsigned e = 0; e != cfg_.rs_rcu; ++e) c[0] += !rsHeld(e);
    for (unsigned e = cfg_.rs_rcu; e != n_; ++e) c[1] += !rsHeld(e);
    const unsigned fcap = cfg_.ren_free_cap;
    c[0] -= std::min(c[0], std::min(rs_prompt_[0], fcap));
    c[1] -= std::min(c[1], std::min(rs_prompt_[1], fcap));
    if (cfg_.fits_stale == 6) {
      // Rename's counters (Core::renCredits): this cycle's frees unseen,
      // and last cycle's past ooe_rs's prompt count; names freed now unseen.
      const RenCredits rc = renCredits();
      for (unsigned r = 0; r != 4; ++r) c[r] = rc.c[r];
    }
    std::vector<unsigned> with;
    for (unsigned k = 0; k != slot_.size(); ++k) {
      const unsigned si = (rr_rename_ + k) % slot_.size();
      if (slot_[si].st != WarpState::kFree && slot_[si].decq) with.push_back(si);
    }
    // fits_stale 6: this cycle admits against the allowances split last
    // cycle (registered with the fits). The next are split from the credit
    // no allowance holds now, so no take is counted twice. Under one warp
    // every warp's allowance is the one whole pool, as only one takes.
    const bool one = cfg_.rename_one_warp == 1;
    unsigned pool[4] = {c[0], c[1], c[2], c[3]};
    if (cfg_.fits_stale == 6) {
      if (share_reg_.size() != slot_.size()) share_reg_.assign(slot_.size(), {0, 0, 0, 0});
      if (share_hold_.size() != slot_.size()) share_hold_.assign(slot_.size(), {0, 0, 0, 0});
      for (unsigned r = 0; r != 4; ++r) {
        // The allowances admitted against (each floor term less its slot's
        // own take in the split cycle, OI-114) never hold more than the
        // credit. The pool is split from the credit less the allowances as
        // split (the go's held register, formed before that take): never
        // less than those admitted against, so the pool only shrinks.
        unsigned adm = 0, held = 0;
        for (unsigned si = 0; si != slot_.size(); ++si) {
          adm = one ? std::max(adm, share_reg_[si][r]) : adm + share_reg_[si][r];
          held = one ? std::max(held, share_hold_[si][r]) : held + share_hold_[si][r];
        }
        // This cycle takes at most the width from each credit (a class's
        // ports; a name per uop), so no more need be held back.
        adm = std::min(adm, cfg_.rename_width);
        held = std::min(held, cfg_.rename_width);
        if (adm > c[r]) err("fits_stale 6: allowances of credit %u hold %u, the credit %u", r, adm, c[r]);
        pool[r] = c[r] - std::min(held, c[r]);
        // The names (OA's rev 138): the credit is held as two counts, each
        // slot's floor still unspent and the pool above every floor. The
        // shares split only the pool; each warp's allowance adds its own
        // floor (below), so the shares cannot break V-04.
        if (r >= 2 && cfg_.names_pool_lag) {
          // OI-76: the names above every floor as last cycle's held left
          // them, less the names taken since (the go's correction): the
          // pool of names no slot holds less the floors still owed, never
          // more than the exact one.
          const bool pr = r == 3;
          const unsigned want = pr ? kArchPreds + cfg_.pred_ren_floor : kArchGprs + cfg_.ren_floor;
          // N-b: the GPR names are the budget's units (the free list's hold
          // is what the index space has beyond them, and the reserves).
          long base = long(pr ? cfg_.pred_regs : cfg_.phys_regs - gfree_.hold()) - long(slot_.size()) * long(want);
          for (unsigned si = 0; si != slot_.size(); ++si)
            base -= pool_hl_prev_[si][pr] > want ? long(pool_hl_prev_[si][pr] - want) : 0;
          base -= long(pool_tk1_[pr]) + long(pool_tk2_[pr]);
          base -= long(std::min(held, c[r]));
          pool[r] = base > 0 ? unsigned(base) : 0;
        } else if (r >= 2) {
          pool[r] -= std::min(pool[r], cfg_.owed_lag ? floorsOwedLag(r == 3) : floorsOwed(r == 3));
        }
        // The go's pool register as rename gives it: the pool before the
        // allowances held (GoLog::pin).
        golog_.pin[r] = pool[r] + std::min(held, c[r]);
        golog_.pin_set = true;
        split_pool_[r] = pool[r];
      }
    }
    std::vector<std::array<unsigned, 4>> split(slot_.size(), {0, 0, 0, 0});
    // TI-21's fix (1): a warp stalled on a miss gets no share of RS room;
    // the bit is registered (last cycle's).
    std::vector<unsigned> with_rs;
    if (stall_bit_.size() != slot_.size()) stall_bit_.assign(slot_.size(), 0);
    for (unsigned si : with)
      if (!(cfg_.share_stall_aware && stall_bit_[si])) with_rs.push_back(si);
    if (cfg_.share_stall_aware && with_rs.size() != with.size()) count("share.stall_aware");
    for (unsigned si = 0; si != slot_.size(); ++si) stall_bit_[si] = missStalled(si);
    if (one)
      for (unsigned r = 0; r != 4; ++r)
        for (unsigned si : r < 2 ? with_rs : with) split[si][r] = pool[r];
    else
      for (unsigned r = 0; r != 4; ++r) {
        const std::vector<unsigned> &to = r < 2 ? with_rs : with;
        if (to.empty()) continue;
        // OI-80's liveness rule (OA's rev 244): the warp first in rotation
        // takes min(its head's need, the pool) before the even split, so a
        // head the credit covers is admitted within a rotation. Only the
        // rotation's own slot, when it has a head, and its need as the
        // rotation's last step saw its head (registered with the rotation):
        // a head left waiting is the same head.
        unsigned resv = 0;
        if (cfg_.fits_stale == 6 && !cfg_.inject_no_first_need && to[0] == rr_rename_)
          resv = first_need_[r] >= 2 ? std::min(2u, pool[r]) : 0;   // a need of one, the first's share covers
        const unsigned rest = pool[r] - resv;
        const unsigned each = rest / unsigned(to.size()), rem = rest % unsigned(to.size());
        for (unsigned si : to) split[si][r] = each;
        // fits_stale 5: equal shares, the remainder given to no warp.
        if (cfg_.fits_stale != 5) split[to[0]][r] += rem + resv;
      }
    if (cfg_.fits_stale == 6) {
      split_floor_.assign(slot_.size(), {0, 0});
      for (unsigned si : with) {
        if (cfg_.unmet_reg) {
          // The registered unmet less the names the last take wrote.
          const GoLog &g = golog_;
          split_floor_[si][0] = g.unmet_g[si] > g.lt_g[si] ? g.unmet_g[si] - g.lt_g[si] : 0;
          if (cfg_.rename_preds) split_floor_[si][1] = g.unmet_p[si] > g.lt_p[si] ? g.unmet_p[si] - g.lt_p[si] : 0;
        } else {
          split_floor_[si][0] = unmetFloor(si, false);
          if (cfg_.rename_preds) split_floor_[si][1] = unmetFloor(si, true);
        }
        if (cfg_.floor_held_gate && cfg_.floor_take_lag && si < floor_held_.size())
          for (unsigned b = 0; b != 2; ++b)
            if (floor_held_[si][b] && split_floor_[si][b]) {
              split_floor_[si][b] = 0;
              count(b ? "rename.floor_held_gate_pred" : "rename.floor_held_gate");
            }
        split[si][2] += split_floor_[si][0];
        split[si][3] += split_floor_[si][1];
      }
      floor_held_ = split_floor_;
      share_ = share_reg_;
      share_reg_ = split;
      share_hold_ = split;
      golog_.split = split;
    } else {
      share_ = split;
    }
  }
  const unsigned warps = short_credit ? 1 : cfg_.rename_one_warp;
  // A CAS pair's first slot taken, its second's lane owed at the warp's
  // next turn (OI-79 (b), OA's rev 239), per slot.
  std::vector<uint8_t> pend2(slot_.size(), 0);
  // Slot si's oldest uop: renamed (1), dropped as stale (2), or none or
  // refused (0, and the slot is blocked for the cycle).
  auto takeOne = [&](unsigned si) -> int {
    const unsigned w = slot_[si].warp;
    if (pend2[si]) {
      // The pair's second slot (OI-79 (b)): its own turn and lane, in the
      // warp's next round; renamed with its first, it takes no entry.
      auto it2 = std::find_if(decq_.begin(), decq_.end(), [&](const Uop &u) { return u.warp == w; });
      if (it2 == decq_.end() || !it2->attr.pair_second) {
        err("TI-39: warp %u's CAS second slot is not at its head after its first", w);
        blocked[si] = true;
        return 0;
      }
      decq_seq_.erase(decq_seq_.begin() + (it2 - decq_.begin()));
      ++decq_freed_;
      ++decq_take_now_;
      decq_.erase(it2);
      --slot_[si].decq;
      ++decq_slot_take_[si];
      --budget;
      for (unsigned k = 0; k != 3; ++k) ren_tot_[k] += pair_tot_[si][k];
      golog_.lanes.push_back({si, took_[si]});
      ++took_[si];
      ++took2_[si];
      sqTakeNote(si);
      cwTakeNote(si);
      pend2[si] = 0;
      count("rename.cas_pair");
      return 1;
    }
    auto it = std::find_if(decq_.begin(), decq_.end(), [&](const Uop &u) { return u.warp == w; });
    if (it == decq_.end()) return 0;
    // demote_walk (OA 451): a uop the demotion's walk holds is never taken;
    // the demote blocks the warp at the queue's head until the walk passes.
    if (it->walk_pass) {
      if (!cfg_.inject_walk_take_held) return 0;
      it->walk_pass = 0;   // taken below as stale; the walk loses it
    }
    // fits_stale: a uop that arrived after the last cycle's start is not in
    // the fits yet.
    const bool young = cfg_.fits_stale && decq_seq_[size_t(it - decq_.begin())] >= decq_seq_prev_;
    if (young && (cfg_.fits_stale == 1 || !cfg_.take_young)) {
      count("rename.too_young");
      return 0;
    }
    // V-53: no stale-epoch uop is renamed.
    if (it->fetch_epoch != epoch_[w] && !cfg_.inject_sq_keep_decq) {
      ev("epoch_drop", w, it->fetch_epoch, 0, it->tid);
      decq_seq_.erase(decq_seq_.begin() + (it - decq_.begin()));
      ++decq_freed_;
      ++decq_take_now_;
      decq_.erase(it);
      --slot_[si].decq;
      ++decq_slot_take_[si];
      return 2;
    }
    const bool branch = it->attr.branch;
    if (it->attr.pair_second && !cfg_.inject_cas_split) {
      err("TI-39: warp %u's CAS second slot (tid %llu) reaches rename without its first", w,
          (unsigned long long)it->tid);
      blocked[si] = true;
      return 0;
    }
    // A CAS pair (TI-39, OA's rev 189): one admission unit, two lanes and
    // one ROB entry. A take stops before it or after it, never between; a
    // pair with one lane left in the cycle waits. Its slots arrive together
    // (uop()), so the second is always behind the first.
    auto it2 = decq_.end();
    Uop cu;
    const bool pair = it->attr.pair_first && !cfg_.inject_cas_split;
    if (pair) {
      it2 = std::find_if(std::next(it), decq_.end(), [&](const Uop &u) { return u.warp == w; });
      if (it2 == decq_.end() || !it2->attr.pair_second || it2->tid != it->tid) {
        err("TI-39: warp %u's CAS first slot (tid %llu) is not followed by its second", w,
            (unsigned long long)it->tid);
        blocked[si] = true;
        return 0;
      }
      // The fits never end on a first slot (OI-79 (b)): a pair whose second
      // falls past the warp's R heads this cycle waits.
      if (took_[si] + 2 > cfg_.rename_width) {
        count("rename.pair_window");
        blocked[si] = true;
        return 0;
      }
      cu = *it;
      cu.cas = true;
      cu.dst = it2->dst;
      cu.w = it2->w;
      cu.attr.writes_gpr = it2->attr.writes_gpr;
      cu.attr_raw = (cu.attr_raw & ~(1u << 10)) | (it2->attr_raw & (1u << 10));
      for (unsigned i = 0; i != 2; ++i) cu.cas_src[i] = it2->src[i];
      cu.cas_reads = uint8_t(it2->shape.gpr_reads & 3u);
      // CAS's pd (OI-127; TI rev 366): DEC puts it in the second slot,
      // beside rd. The pair renames it with the rest.
      if (!cfg_.inject_cas_no_pd) {
        cu.pred_we = it2->pred_we;
        cu.pred_dst = it2->pred_dst;
      }
    }
    if (young) count("rename.refill");
    ren_pair_last_ = pair && budget < 2 && !cfg_.inject_pair_split;
    ren_pair_cut_ = false;
    const bool renamed = tryRename(si, pair ? cu : *it);
    ren_pair_last_ = false;
    if (ren_pair_cut_) {
      count("rename.pair_cut");
      budget = 0;
      return 0;
    }
    if (!renamed) {
      if (young) count("rename.refill_fail");
      blocked[si] = true;
      return 0;
    }
    if (pair) pend2[si] = 1;   // the second's lane at the warp's next turn
    // OI-56: a branch ends its rename group, so its checkpoint is the
    // RAT's state at the next edge. 1: the slot's group; 2: the cycle's.
    if (branch && cfg_.branch_ends_group == 1) blocked[si] = true;
    if (branch && cfg_.branch_ends_group == 2) budget = 1;   // the decrement below ends the cycle
    decq_seq_.erase(decq_seq_.begin() + (it - decq_.begin()));
    ++decq_freed_;
    ++decq_take_now_;
    decq_.erase(it);
    --slot_[si].decq;
    ++decq_slot_take_[si];
    --budget;
    golog_.lanes.push_back({si, took_[si]});
    ++took_[si];
    sqTakeNote(si);
    cwTakeNote(si);
    return 1;
  };
  auto takeAll = [&]() {
    if (warps) {
      // OI-63: a prefix of each of up to rename_one_warp warps, in the
      // rotating order, each warp's before the next's (the RTL's go over
      // rename's registered per-slot fits).
      unsigned used = 0;
      for (unsigned k = 0; k != slot_.size() && budget && used != warps; ++k) {
        const unsigned si = (rr_rename_ + k) % slot_.size();
        if (slot_[si].st == WarpState::kFree) continue;
        bool took = false;
        for (int r; budget && !blocked[si] && (r = takeOne(si)) != 0;) took = took || r == 1;
        used += took;
      }
    } else {
      for (bool progress = true; progress && budget;) {
        progress = false;
        for (unsigned k = 0; k != slot_.size() && budget; ++k) {
          const unsigned si = (rr_rename_ + k) % slot_.size();
          if (blocked[si] || slot_[si].st == WarpState::kFree) continue;
          if (takeOne(si)) {
            progress = true;
            // OI-84 (a), OA's rev 264: a pair's second takes the lane after
            // its first, a candidate of weight two; OI-79 (b)'s rounds put
            // it in the warp's next round, which can split an earlier pair
            // and, with as many warps at heads as lanes, deadlock.
            if (pend2[si] && budget && !cfg_.inject_pair_rounds) takeOne(si);
          }
        }
      }
    }
  };
  // OI-79 (b): the take stops before the first pair the width would split.
  // A cycle with a pair at a head takes from a snapshot; if the width cut a
  // pair (its first slot's lane taken, its second's not), the snapshot is
  // restored and the take capped at that first slot's lane. The cap can
  // split an earlier pair whose second falls past it in a later round, so
  // the cut repeats until no pair is split (OI-84: at most R / 2 times).
  bool pairs = false;
  for (const Uop &u : decq_) pairs = pairs || (u.attr.pair_first && !cfg_.inject_cas_split);
  if (!pairs) {
    takeAll();
  } else {
    const Core snap = *this;
    const unsigned budget0 = budget;
    const std::vector<bool> blocked0 = blocked;
    takeAll();
    for (unsigned cap = budget0, n = 0;; ++n) {
      unsigned cut = ~0u;
      for (unsigned si = 0; si != slot_.size(); ++si)
        if (pend2[si] && !cfg_.inject_pair_split)
          for (unsigned l = 0; l != golog_.lanes.size(); ++l)
            if (golog_.lanes[l].first == si && golog_.lanes[l].second + 1 == took_[si]) cut = std::min(cut, l);
      if (cut == ~0u) break;
      cap = std::min(cap, cut);
      *this = snap;
      budget = cap;
      blocked = blocked0;
      std::fill(pend2.begin(), pend2.end(), 0);
      takeAll();
      count("rename.pair_cut");
      if (n) count("rename.pair_cut_again");   // the counts the snapshot restored, again
    }
  }
  // OI-114 (OA's rev 334): a floor term is the slot's unmet floor less the
  // names its own take in the split cycle wrote (the go's: GPR and predicate
  // writes in the warp's first k heads, k its take), never below none. Held
  // misses that take until next cycle, so the term split from it alone
  // would count those names twice.
  if (cfg_.fits_stale == 6 && shares_on_ && split_floor_.size() == slot_.size() && !cfg_.inject_floor_pre_take &&
      !cfg_.floor_take_lag)
    for (unsigned si = 0; si != slot_.size(); ++si)
      for (unsigned b = 0; b != 2; ++b) {
        const unsigned less = std::min(split_floor_[si][b], ren_slot_[si][2 + b]);
        if (!less) continue;
        share_reg_[si][2 + b] -= less;
        golog_.split[si][2 + b] -= less;
        count("rename.floor_own_take");
      }
  ren_late_frees_ = false;
  ren_floors_in_share_ = false;
  if (shares_on_ && (cfg_.fits_stale == 4 || cfg_.fits_stale == 7))
    for (unsigned si = 0; si != slot_.size(); ++si) {
      for (unsigned r = 0; r != 4; ++r) share_[si][r] -= std::min(share_[si][r], ren_slot_[si][r]);
      if (took_[si]) headless_[si] = 0;
    }
  if (!budget) count("rename.full_width");
  // OI-80's liveness rule, checked: a head refused on its share while the
  // pool the split divides (the credit less the floors owed and the
  // allowances held) covers its need is admitted within a rotation and the
  // split's register (OA's rev 244).
  if (cfg_.go_static && shares_on_ && cfg_.fits_stale == 6) {
    for (unsigned si = 0; si != slot_.size(); ++si) {
      bool covered = false;
      if (share_refused_[si] && !took_[si])
        for (size_t q = 0; q != decq_.size(); ++q)
          if (decq_[q].warp == slot_[si].warp) {
            std::vector<uint16_t> two{admBits(decq_[q])};
            for (size_t q2 = q + 1; decq_[q].attr.pair_first && q2 != decq_.size(); ++q2)
              if (decq_[q2].warp == decq_[q].warp) { two.push_back(admBits(decq_[q2])); break; }
            const std::array<unsigned, 4> nd = pairNeed(two, 0);
            covered = true;
            for (unsigned r = 0; r != 4; ++r) covered = covered && split_pool_[r] >= nd[r];
            break;
          }
      share_wait_[si] = covered ? share_wait_[si] + 1 : 0;
      if (share_wait_[si]) ++histograms["share.head_wait"][share_wait_[si]];
      if (share_wait_[si] > slot_.size() + 1)
        err("OI-80: slot %u's head waited %u cycles on its share while the pool covered its need", si,
            share_wait_[si]);
    }
  }
  rr_rename_ = (rr_rename_ + 1) % slot_.size();
  // The need the new rotation's slot reserves next cycle: its head's as this
  // cycle's go saw it (OI-80).
  first_need_ = {0, 0, 0, 0};
  if (rr_rename_ < golog_.adm.size() && !golog_.adm[rr_rename_].empty())
    first_need_ = pairNeed(golog_.adm[rr_rename_], 0);
  goRoomNext();
  golog_.took = took_;
}

void Core::sendRedirect() {
  // Rate 1 (A-6): one redirect or epoch notice a cycle, oldest first.
  // demote_walk: the first redirect whose beat the walk has read, none of
  // its own slot's ahead of it (a slot's beats leave in walk order).
  auto pick = redirects_.begin();
  if (cfg_.demote_walk) {
    uint32_t ahead = 0;
    for (; pick != redirects_.end(); ++pick) {
      if (pick->ready <= now_ && !((ahead >> pick->slot) & 1u)) break;
      ahead |= 1u << pick->slot;
    }
    if (pick == redirects_.end() && !redirects_.empty()) count("stall.redirect_walk");
  }
  if (pick != redirects_.end()) {
    const Redirect r = *pick;
    redirects_.erase(pick);
    out.redirects.push_back(r);
    // OA 692: after a warp's epoch notice leaves, no redirect carries the
    // old epoch. After a demotion's, only its rewind beats, with the new
    // epoch; after a kill's, nothing until the warp takes a slot again.
    // (A later notice, a kill's after a demotion's, is a notice.)
    const unsigned nw = r.warp % kWarpIds;
    const bool notice = r.epoch_only && !r.rewind;
    if (after_notice_[nw] && !notice &&
        (after_notice_[nw] == 2 || !r.epoch_only || !r.rewind || r.epoch != notice_epoch_[nw])) {
      count("redirect.after_notice_bad");
      err("OA 692: warp %u sent a %s redirect of epoch %u after its %s epoch notice (epoch %u)", r.warp,
          r.rewind ? "rewind" : r.epoch_only ? "epoch-only" : "branch", r.epoch,
          after_notice_[nw] == 2 ? "kill's" : "demotion's", notice_epoch_[nw]);
    }
    // OA 696 (3): a kill notice leaves within S - 1 cycles of its kill
    // (CCV_OOE_KILL_NOTICE_BOUND less the RTL's two send stages).
    if (notice && r.kill) {
      const uint64_t wait = now_ - killed_at_[nw];
      uint64_t &wmax = counters["kill.notice_wait_max"];
      wmax = std::max(wmax, wait);
      if (wait + 1 > slot_.size()) {
        count("kill.notice_late");
        err("OA 696: warp %u's kill notice left %llu cycles after its kill, over %zu", r.warp,
            (unsigned long long)wait, slot_.size() - 1);
      }
    }
    if (notice) {
      after_notice_[nw] = r.kill ? 2 : 1;
      notice_epoch_[nw] = r.epoch;
    }
    const int si = slotOf(r.warp);
    if (r.epoch_only && si >= 0) {
      slot_[si].notice_sent = true;
      slot_[si].notice_lands = now_ + cfg_.redirect_lat + cfg_.redirect_send_lag;
      if (r.rewind && slot_[si].rewind_pending) --slot_[si].rewind_pending;
      if (r.walk_id) slot_[si].walk_sent[r.walk_id] = now_ + cfg_.redirect_send_lag;
    }
    if (!redirects_.empty()) {
      count("stall.redirect_busy", redirects_.size());
      oev(OoeEv::kRedirectBusy, redirects_.front().warp, redirects_.size(), 0, redirects_.front().tid);
    }
  }
  // Every checkpoint freed this cycle, in one message (A-56); under
  // ckpt_free_lag, the ones freed a cycle earlier (OA 427).
  if (cfg_.ckpt_free_lag) {
    // A slot resolving a mispredict now keeps its held frees (each older
    // than the branch: freeCkptsFrom dropped the younger) a cycle more.
    uint64_t keep = 0;
    for (unsigned si = 0; si != slot_.size(); ++si)
      if (free_pick_ >> si & 1) keep |= ((uint64_t(1) << cfg_.ckpts) - 1) << (si * cfg_.ckpts);
    if (free_held_ & keep) count("branch.free_kept");
    out.free_mask = free_held_ & ~keep;
    free_held_ = (free_held_ & keep) | free_mask_;
    if (free_mask_) count("branch.free_held");
    for (unsigned b = 0; b != 64; ++b)
      if (out.free_mask >> b & 1) roblog_.ckfree.push_back({b / cfg_.ckpts, b % cfg_.ckpts});
  } else {
    out.free_mask = free_mask_;
  }
  free_mask_ = 0;
  free_pick_ = 0;
  // redirect_send_lag (OA 447): both channels leave that many cycles later.
  if (cfg_.redirect_send_lag) {
    send_line_.push_back({std::move(out.redirects), out.free_mask});
    out.redirects.clear();
    out.free_mask = 0;
    if (send_line_.size() > cfg_.redirect_send_lag) {
      out.redirects = std::move(send_line_.front().first);
      out.free_mask = send_line_.front().second;
      send_line_.pop_front();
      if (!out.redirects.empty()) count("redirect.send_lagged");
    }
    if (cfg_.inject_send_free_late) std::swap(out.free_mask, send_free_late_);
  }
}

// ---- invariants -----------------------------------------------------------------------------------

void Core::checkInvariants() {
  static const unsigned kReportOnce = 1;
  std::map<std::string, unsigned> seen;
  auto bad = [&](const std::string &id, const std::string &what) {
    ++counters["invariant." + id];
    if (counters["invariant." + id] <= kReportOnce) err("%s: %s", id.c_str(), what.c_str());
  };
  char buf[256];
  // Each free list has rename_width allocation ports (ooe_freelist's A):
  // rename and restore-allocate share them, never both in a cycle (OI-41).
  for (const FreeVec *f : {&gfree_, &pfree_})
    if (f->cycleAllocs().size() > cfg_.rename_width) {
      std::snprintf(buf, sizeof buf, "%zu %s allocations in one cycle, %u ports", f->cycleAllocs().size(),
                    f == &gfree_ ? "GPR" : "predicate", cfg_.rename_width);
      bad("free-list-ports", buf);
    }
  // The ready path as the RTL builds it: a row is ready iff every cell it
  // depends on selects a raised wake line of its producer. Holding this
  // every cycle is what lets ooe_ready be checked against the model's
  // own state (test/ooe/ready_tb.cpp).
  if (pens_fit_)
    for (unsigned i = 0; i != n_; ++i) {
      if (!rs_[i].valid || rs_[i].sq_pend) continue;   // a squashed entry waiting on its free (OA 633 (A))
      bool st = true;
      for (unsigned j = 0; j != n_ && st; ++j)
        if (depBit(i, j)) {
          const unsigned k = cellCode(i, j);
          st = k < kWakeLines && wakeLine(j, k);
        }
      if (st != rowReady(i)) {
        std::snprintf(buf, sizeof buf, "entry %u: wake lines say %s, the model %s", i, st ? "ready" : "waiting",
                      rowReady(i) ? "ready" : "waiting");
        bad("ready-structure", buf);
      }
    }
  // V-01: free list + every slot's owned registers partition the pool, and
  // a slot owns exactly its committed map plus its in-flight destinations.
  std::vector<int> where(cfg_.phys_regs, -1);
  for (unsigned p = 0; p != cfg_.phys_regs; ++p)
    if (gfree_.has(p)) where[p] = 99;
  for (unsigned si = 0; si != slot_.size(); ++si) {
    const Slot &s = slot_[si];
    std::set<unsigned> own;
    for (unsigned p : s.crat) if (!isZeroName(p)) own.insert(p);
    for (const RobEntry &r : s.rob)
      if (r.valid && r.alloc_gpr) {
        if (isZeroName(r.pnew)) bad("V-29", "a write names the zero register");
        if (!own.insert(r.pnew).second) {
          std::snprintf(buf, sizeof buf, "slot %u: p%u is both committed and in flight", si, r.pnew);
          bad("V-01", buf);
        }
      }
    // An atomic's temporaries are in flight too (AR-21).
    for (const RobEntry &r : s.rob)
      if (r.valid && r.atomic)
        for (unsigned p : {r.ptmp_t, r.ptmp_n})
          if (p != kNoEntry && !own.insert(p).second) {
            std::snprintf(buf, sizeof buf, "slot %u: temporary p%u is also another name", si, p);
            bad("V-01", buf);
          }
    for (const auto &d : free_defer_)
      if (d.first == si) own.insert(d.second);   // ret_late: freed next cycle, live until then
    for (const NameFree &f : name_free_)
      if (f.slot == si && !f.pred) own.insert(f.name);   // release_names_lag: live until next cycle
    // OA 527: an overwrite's free of a name a retired load still owes its
    // fill waits for it, live until then; and that load's own name is still
    // the slot's (committed, or so held), never freed before its fill.
    for (const auto &d : lra_defer_)
      if (d.first == si) own.insert(d.second);
    for (unsigned e = 0; e != n_; ++e)
      if (rs_[e].valid && rs_[e].lra && rs_[e].slot == si && lra_rob_[e].alloc_gpr && !own.count(lra_rob_[e].pnew)) {
        std::snprintf(buf, sizeof buf, "slot %u: p%u freed before its load's fill (OA 527)", si, lra_rob_[e].pnew);
        bad("V-01", buf);
      }
    if (cfg_.sectioned) {
      // Sectioned (OI-29): the slot's live slices, by row. Every live section
      // of a row belongs to its owner (V-62), the row's section mask is
      // exactly its live slices', which never overlap, and the slot counts
      // its rows.
      std::map<unsigned, unsigned> rowsec;
      for (unsigned p : own) {
        const unsigned row = nameRow(p), m = sectionsOf(p);
        if (rowsec[row] & m) {
          std::snprintf(buf, sizeof buf, "slot %u: slices overlap in row %u", si, row);
          bad("V-01", buf);
        }
        rowsec[row] |= m;
      }
      for (const auto &rm : rowsec) {
        if (rm.first >= cfg_.phys_regs) continue;
        if (rowOwner_[rm.first] != si + 1 || rowSec_[rm.first] != rm.second) {
          std::snprintf(buf, sizeof buf, "row %u: owner %d, sections %x; slot %u lives in %x", rm.first,
                        int(rowOwner_[rm.first]) - 1, unsigned(rowSec_[rm.first]), si, rm.second);
          bad("V-62", buf);
        }
      }
      own.clear();
      for (const auto &rm : rowsec) own.insert(rm.first);
      for (unsigned r : cand_ret_)
        if (ret_owner_[r] == si + 1) own.insert(r);   // cand_return: held until returned
      for (unsigned r : ret_pend_)
        if (ret_owner_[r] == si + 1) own.insert(r);   // ret_late: held until it joins the pool
    }
    if (own.size() != s.held_gpr) {
      std::snprintf(buf, sizeof buf, "slot %u owns %zu registers but counts %u", si, own.size(), s.held_gpr);
      bad("V-01", buf);
    }
    for (unsigned p : own) {
      if (p >= cfg_.phys_regs) continue;
      if (where[p] != -1) {
        std::snprintf(buf, sizeof buf, "p%u is owned by slot %u and %s", p, si,
                      where[p] == 99 ? "free" : "another slot");
        bad("V-01", buf);
      }
      where[p] = int(si);
    }
    // V-04: at or under the ceiling.
    if (s.held_gpr > kArchGprs + cfg_.ren_ceil) bad("V-04", "a slot over its GPR ceiling");
    if (cfg_.rename_preds && s.held_pred > kArchPreds + cfg_.pred_ren_ceil)
      bad("V-04", "a slot over its predicate ceiling");
    // V-07: live checkpoints match unresolved branches one to one.
    unsigned live = 0;
    for (const Ckpt &c : s.ckpt) live += c.live;
    unsigned branches = 0;
    for (unsigned k = 0; k != s.count; ++k) {
      const RobEntry &r = s.rob[(s.head + k) % s.rob.size()];
      if (r.valid && r.ckpt_live) {
        ++branches;
        if (!s.ckpt[r.u.ckpt].live) bad("V-07", "a branch names a dead checkpoint");
      }
    }
    if (live != branches) bad("V-07", "live checkpoints and unresolved branches differ");
    // V-58 (OI-11): a ROB entry completes only after every RS entry of its
    // uop has confirmed and freed.
    for (const RobEntry &r : s.rob)
      if (r.valid && !r.squashed && r.complete &&
          (r.rs_main != kNoEntry || r.rs_copy != kNoEntry || r.rs_a2 != kNoEntry || r.rs_a3 != kNoEntry))
        bad("V-58", "a complete ROB entry still holds an RS entry");
    // V-70: no demotion under way while an atomic holds a line.
    for (const RobEntry &r : s.rob)
      if (r.valid && r.atom_pass && s.st == WarpState::kDemoting && !cfg_.inject_atom_demote_mid)
        bad("V-70", "a warp demotes with an atomic pass in flight");
    if (s.rs_held > (cfg_.rs_warp_cap ? cfg_.rs_warp_cap : n_)) bad("V-14", "a warp over its RS cap");
  }
  for (unsigned r : cand_ret_) where[r] = int(ret_owner_[r]) - 1;   // cand_return: a row its slot gives back
  for (unsigned r : ret_pend_) where[r] = int(ret_owner_[r]) - 1;   // ret_late: on its way back
  unsigned accounted = 0;
  for (int w : where) accounted += w != -1;
  if (accounted != cfg_.phys_regs) {
    std::snprintf(buf, sizeof buf, "%u of %u GPRs are neither free nor owned", cfg_.phys_regs - accounted,
                  cfg_.phys_regs);
    bad("V-01", buf);
  }
  // V-04: free registers cover every slot's unmet floor.
  unsigned owed = 0;
  for (const Slot &s : slot_) {
    const unsigned want = kArchGprs + cfg_.ren_floor;
    owed += s.held_gpr < want ? want - s.held_gpr : 0;
  }
  // Under N-b a fill takes a unit with no allocation, past the floors:
  // counted, not an error (the reserve, not the floors, keeps it live).
  if (gfree_.size() < owed) {
    if (cfg_.late_names) ++counters["late.floor_short"];
    else bad("V-04", "free GPRs no longer cover the slots' floors");
  }
  // N-b (OA 532): the budget never negative, the reserve held, and the late
  // count conserved across discard, redirect and kill: L is exactly the
  // owned, unfilled late names, and the units in use never exceed the budget.
  if (cfg_.late_names) {
    unsigned l = 0;
    for (unsigned p = 0; p != cfg_.phys_regs; ++p)
      if (late_name_[p]) {
        ++l;
        // Under ret_late an emptied late row is on its way back (ret_owner_),
        // its unit returned with it.
        const bool own = cfg_.sectioned ? (rowOwner_[p] && rowSec_[p] == 0xFu) || (cfg_.ret_late && ret_owner_[p])
                                        : gowner_[p];
        if (gfree_.has(p) || !own) bad("late-conserve", "a late name is free or unowned");
      }
    if (l != late_n_) {
      std::snprintf(buf, sizeof buf, "late count %u, late names %u", late_n_, l);
      bad("late-conserve", buf);
    }
    if (!cfg_.inject_late_uncapped && !cfg_.late_zero_old)
      for (unsigned si = 0; si != late_slot_n_.size(); ++si)
        if (late_slot_n_[si] > res_left_[si]) bad("late-cap", "a slot's unfilled late loads exceed its reserve left");
    if (budgetFree() < 0) bad("late-budget", "the name budget is negative");
    if (budgetFree() < long(resAvail())) bad("late-reserve", "free units no longer cover the slots' reserves");
    const unsigned used = cfg_.phys_regs - unsigned(gfree_.rawSize()) - l;
    if (used > cfg_.name_budget) bad("late-budget", "more names hold units than the budget");
  }
  if (cfg_.rename_preds) {
    // V-02, the predicate pool, by count.
    unsigned owned = 0, powed = 0;
    for (const Slot &s : slot_) {
      owned += s.held_pred;
      const unsigned want = kArchPreds + cfg_.pred_ren_floor;
      powed += s.held_pred < want ? want - s.held_pred : 0;
    }
    if (owned + pfree_.size() != cfg_.pred_regs) bad("V-02", "predicates neither free nor owned");
    if (pfree_.size() < powed) bad("V-04", "free predicates no longer cover the floors");
  }
  // V-10: dependencies only on older entries of the same warp, never self.
  for (unsigned i = 0; i != n_; ++i)
    for (unsigned j = 0; j != n_; ++j)
      if (cell(i, j) & 1) {
        if (!rs_[i].valid || !rs_[j].valid) bad("V-10", "a dependency on or from a free entry");
        else if (i == j) bad("V-10", "an entry depends on itself");
        else if (rs_[i].slot != rs_[j].slot) bad("V-10", "a dependency across warps");
        else if (rs_[j].age > rs_[i].age) bad("V-10", "a dependency on a younger entry");
      }
  // V-15: after a cancel settles, nothing issued and unconfirmed is waiting
  // on a withdrawn wake. While one spreads, a hop a cycle (V-59), the
  // entries it has not reached yet are exactly such entries; and an entry
  // granted on a stale ready bit (OA-17) waits for the next hop.
  for (unsigned i = 0; i != n_ && !cancel_live_; ++i)
    if (rs_[i].valid && rs_[i].issued && !rs_[i].confirmed && !rs_[i].stale && !rowReady(i))
      bad("V-15", "an issued entry's producer is no longer woken");
}

} // namespace ooe
} // namespace ccv
