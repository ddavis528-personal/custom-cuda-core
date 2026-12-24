//===-- rau_block.cpp - the RAU model at the swap boundary ----------------===//
//
// Unpacks RAU's channels and the kill fabric into rau::Core's structs and
// packs its outputs back. The core holds every structure, timing and
// decision. This file reads only RAU's own receivers and fabric ends and
// writes only its own senders (stub.h); the oracle is read for checks and
// the kernel's check bookkeeping, never for a decision.
//
// What lives here rather than in the core:
//   - the knobs, from the environment, as the stub reads them;
//   - the kernel's check bookkeeping the stub keeps (Kernel::parked,
//     killed, kill_unacked, mce_done, snapshotFinal, cta_slot_of), driven
//     by the core's notes, in the same events the stub drives it;
//   - CCV_RAU_NOTES=1: the core's notes on stderr;
//   - EV_RAU_ADMIT, one per CTA (schema: grid tag, ctaid, CTA slot);
//   - the identity check: the skeleton binds a warp's oracle by its warp id
//     for the whole run, and RAU's warp id is the context its pick chose
//     (WA's C13, I15). A context admitted for a (ctaid, warp_in_cta) whose
//     oracle sits at another index fails here, named, until the host binds
//     oracles per warp lifetime (WI-26, TI).
// CCV_RAU_IMPL=model selects this file (makeRau, kernel.cpp).
//===----------------------------------------------------------------------===//
#include <string>
#include "stub.h"
#include "rau_core.h"

#include <cstdio>
#include <cstdlib>
#include <deque>
#include <map>
#include <memory>
#include <set>

namespace ccv {
namespace skel {
namespace {

namespace R = ccv::rau;

/// code_bounds (F7, FA-31 (2); TI-887): the first [31:0] and last [63:32]
/// code page's VPN, VA[47:16] of the grid descriptor's beats 3 and 4.
uint64_t codeBounds(uint64_t lo, uint64_t hi) {
  constexpr unsigned vw = 32, sh = ccv::kAddrBits - vw;
  const uint64_t m = (uint64_t(1) << vw) - 1;
  return ((lo >> sh) & m) | (((hi >> sh) & m) << vw);
}

std::string envs(const char *n, const char *d) {
  const char *v = std::getenv(n);
  return v && *v ? std::string(v) : std::string(d);
}
unsigned envu(const char *n, unsigned d) {
  const char *v = std::getenv(n);
  return v && *v ? unsigned(std::strtoul(v, nullptr, 0)) : d;
}

/// The gather's order of the kill acks, as the core reads them.
const Blk kAckOrder[R::kKillers] = {Blk::FET, Blk::DEC, Blk::OOE, Blk::RCU,
                                    Blk::MIU, Blk::SPM, Blk::SYU, Blk::PCA};

class RauModel : public Stub {
public:
  RauModel(int inst, Kernel &k) : Stub(inst, k), core_(knobs(k), hooks()) {
    k.restores = core_knobs_.restore;
  }
  const char *kind() const override { return "rau"; }
  // CCV_RAU_BINS=1 (as MIU's CCV_MIU_PBINS): every bin in R::kBins, zeros
  // included, on stderr at the end, kCoverBins or not (WI-19's list).
  ~RauModel() override {
    printStats();
    if (envs("CCV_RAU_BINS", "0") == "0") return;
    std::fprintf(stderr, "RAUBINS");
    for (const char *b : R::kBins) {
      const auto it = bins_.find(b);
      std::fprintf(stderr, " %s=%llu", b, (unsigned long long)(it == bins_.end() ? 0 : it->second));
    }
    std::fprintf(stderr, "\n");
    // CCV_RAU_STATS=1: the M0 result's RAU stats (WA's J4), every one by
    // name with its zero: the 19 counters of the CSR map's 0x40-0x88 row,
    // then rau.drain_wait, rau.mig_done_max, the sticky kill status and the
    // fault identity. A host result file is TI-691 (12)'s; until then, stderr.
  }

  void printStats() const {
    if (envs("CCV_RAU_STATS", "0") == "0") return;
    static const char *const kJ4[] = {
        "launches", "admissions", "admit_wait_ctx", "admit_wait_cta", "admit_wait_spm", "admit_wait_bar",
        "admit_wait_dirty", "admit_hold_head", "admit_hold_kill_req", "demotions", "decline_occmo3", "decline_P", "decline_cmd_credit", "decline_place",
        "decline_mig_cap", "decline_kill", "restores", "fallbacks", "kills_host", "kills_fault", "kills_machine",
        "drain_wait", "mig_done_max", "pf57_max", "pf58_max", "first_beat", "reset_zero_done", "first_launch", "sticky_out", "sticky_origin", "fault_valid", "fault_tag", "fault_ctaid",
        "fault_warp_in_cta", "fault_warp_id", "fault_writes", "lat_wait_slot", "lat_wait_pick", "lat_wait_free", "lat_wait_activate", "lat_wait_bind", "lat_trig_delayed", "grant_lost",
        "stall.syu_alloc_credit.peak", "stall.syu_alloc_credit.sum"};
    const auto st = core_.stats();
    std::fprintf(stderr, "RAUSTATS");
    for (const char *n : kJ4) {
      const auto it = st.find(n);
      std::fprintf(stderr, " rau.%s=%llu", n, (unsigned long long)(it == st.end() ? 0 : it->second));
    }
    std::fprintf(stderr, "\n");
  }

private:
  std::map<std::string, uint64_t> bins_;   ///< every core bin hit (CCV_RAU_BINS)
  R::Knobs core_knobs_;
  R::Core core_;
  bool armed_ = false;
  uint64_t drain_level_ = ~uint64_t(0);   ///< the last drain level taken; all ones until MIU sends one
  uint64_t kill_lane_at_ = ~uint64_t(0);  ///< the cycle kill_valid lands (bin kill_lane)
  std::map<unsigned, uint64_t> launch_pc_;   ///< warp -> the start PC RAU sent it
  std::set<unsigned> restored_;              ///< restored at least once
  std::set<std::pair<unsigned, unsigned>> admitted_;   ///< (tag, ctaid) emitted
  std::set<unsigned> admitted_orcs_;         ///< oracle indices admitted
  bool dead_marked_ = false;
  // re:PI-14 (2) (WA rev 133): each demotion's pca_mig goes out no later than 2
  // cycles after its rcu_mig and fet_mig. mig_sent_ holds the cycle of each
  // rcu_mig/fet_mig pair not yet answered by a pca_mig (each channel in order);
  // CCV_RAU_PCA_LAG (a control's knob, default 0) holds pca_mig back n cycles.
  unsigned pca_lag_ = envu("CCV_RAU_PCA_LAG", 0);
  std::deque<uint64_t> mig_sent_;
  std::deque<std::pair<uint64_t, Bits>> pca_held_;
  // re:WI-65 (3) (c): every send leaves a cycle after its decision, the
  // credit counted at the decision (WI's scratch measurement knob).
  unsigned send_lat_ = envu("CCV_RAU_SEND_LAT", 0);
  // WI-130 (the RTL's stage table, pricing only): ooe_alloc and fet_launch
  // leave from rau_ctx's event flop (aov) CCV_RAU_AOV_LAT cycles after their
  // decision, the credit counted at the decision; rau_dcu_clr's beat moves
  // with the free's send (CCV_RAU_DCU_CLR_LAG). 0 each is the model as ruled.
  unsigned aov_lat_ = envu("CCV_RAU_AOV_LAT", 1);
  unsigned dcu_clr_lag_ = envu("CCV_RAU_DCU_CLR_LAG", 1);
  // WA rev 273 (B), pricing: B1 sends the restore-activate's ooe_alloc at its
  // decision (CCV_RAU_ACT_LEAD); B2 holds syu_alloc's restore (op 3) and
  // demote (op 2) to their pair's cycle (CCV_RAU_SYU_ACT_LAT, _SYU_DM_LAT);
  // CCV_RAU_DEMOTE_LAT holds ooe_demote. 0 each was table A; table A'
  // (WA rev 276) takes B2 (CCV_RAU_SYU_ACT_LAT=1), and WA rev 277 moves the
  // pairing to B2d: the demote's syu_alloc and ooe_demote are held a cycle
  // each too (CCV_RAU_SYU_DM_LAT=1, CCV_RAU_DEMOTE_LAT=1), as the RTL's a2.
  bool act_lead_ = envu("CCV_RAU_ACT_LEAD", 0) != 0;
  unsigned syu_act_lat_ = envu("CCV_RAU_SYU_ACT_LAT", 1);   // WA rev 276: B2 in table A'
  unsigned syu_dm_lat_ = envu("CCV_RAU_SYU_DM_LAT", 1);    // WA rev 277: B2d
  unsigned demote_lat_ = envu("CCV_RAU_DEMOTE_LAT", 1);    // WA rev 277: B2d
  std::deque<uint32_t> dcu_clr_q_;
  struct Held { uint64_t due; unsigned chan; Bits m; int free_ctx = -1; };
  // WA rev 276 (5): rau_dcu_clr names a context no earlier than its free
  // leaves on ooe_alloc (the same cycle or later; the free's send, H1). The
  // contexts whose ooe_alloc free is decided but held (CCV_RAU_AOV_LAT).
  uint32_t free_unsent_ = 0;
  std::deque<Held> sheld_;
  unsigned chanLat(unsigned chan) const {
    const Ch &c = ch();
    unsigned l = send_lat_;
    if (chan == c.rau_ooe || chan == c.rau_fet) l += aov_lat_;
    if (chan == c.rau_demote) l += demote_lat_;
    return l;
  }
  bool due(unsigned chan) const {
    for (const Held &h : sheld_)
      if (h.chan == chan && h.due <= now_) return true;
    return false;
  }
  unsigned held(unsigned chan) const {
    unsigned n = 0;
    for (const Held &h : sheld_) n += h.chan == chan;
    return n;
  }
  void sendPca(const Bits &q) {
    if (mig_sent_.empty()) {
      k_.fail("rau: pca_mig with no rcu_mig and fet_mig before it (re:PI-14 (2))");
    } else {
      if (now_ - mig_sent_.front() > 2)
        k_.fail("rau: pca_mig %llu cycles after its rcu_mig and fet_mig; the bound is 2 (re:PI-14 (2))",
                (unsigned long long)(now_ - mig_sent_.front()));
      mig_sent_.pop_front();
    }
    send(ch().rau_pca_mig, 0, q, makeUid(IdClass::kNone, 0));
  }

  R::Knobs knobs(Kernel &k) {
    R::Knobs n;
    n.demote = envs("CCV_RAU_DEMOTE", "occmo3");
    n.evict_rule = envs("CCV_RAU_RULE", "occmo3") == "evict" && n.demote != "occmo3";
    n.swap_mode = envs("CCV_RAU_MODE", "evict") == "swap";
    n.restore = envs("CCV_RAU_RESTORE", "1") != "0";
    n.provisional = envs("CCV_RAU_READY", "1") == "0";
    n.P = envu("CCV_RAU_P", n.P);
    n.concurrent = envs("CCV_RAU_CONCURRENT", "1") != "0";
    // CCV_RAU_MIG_MAX may lower the cap for a run, never raise it (WA re:PI-19):
    // the PCA's restore queue and the RTL's counters are sized for the param.
    // Not concurrent, the cap is one migration whatever it says (the checks'
    // CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64 runs), so only then is it free.
    if (const unsigned m = envu("CCV_RAU_MIG_MAX", 0)) {
      if (n.concurrent && m > n.mig_max)
        k.fail("rau: CCV_RAU_MIG_MAX=%u is over the param's %u; it may only lower the cap", m, n.mig_max);
      else if (m <= n.mig_max)
        n.mig_max = m;
    }
    n.slot_order = envs("CCV_RAU_SLOT_ORDER", n.slot_order.c_str());
    n.places = envu("CCV_RAU_PLACES", n.places);
    n.kill_limit = envu("CCV_RAU_KILL_LIMIT_OVR", n.kill_limit);
    n.demotion_threshold = envu("CCV_RAU_DEMOTION_THRESHOLD", n.demotion_threshold);
    n.fallback = envs("CCV_RAU_FALLBACK", "on") != "off";
    n.bringup = envu("CCV_RAU_BRINGUP", n.bringup);
    n.admit_join = envu("CCV_RAU_ADMIT_JOIN", n.admit_join);
    n.self_zero = envs("CCV_RAU_SELF_ZERO", "0") != "0";
    if (const char *v = std::getenv("CCV_RAU_MIG_WAKE_LEAD")) {
      const unsigned m = unsigned(std::strtoul(v, nullptr, 0));
      if (m > n.mig_wake_lead) k.fail("rau: CCV_RAU_MIG_WAKE_LEAD=%u is over CCV_WAKE_LAT - 1 = %u; it may only lower it", m, n.mig_wake_lead);
      else n.mig_wake_lead = m;
    }
    n.decision_lat = envu("CCV_RAU_DECISION_LAT", n.decision_lat);
    n.fb_resv_lat = envu("CCV_RAU_FB_RESV_LAT", n.fb_resv_lat);
    n.fb_resv_clr_lat = envu("CCV_RAU_FB_RESV_CLR_LAT", n.fb_resv_clr_lat);
    n.grant_static = envs("CCV_RAU_GRANT_STATIC", "0") != "0";
    n.pick_stages = envu("CCV_RAU_PICK_STAGES", n.pick_stages);
    n.free_lat = envu("CCV_RAU_FREE_LAT", n.free_lat);
    n.syu_free_lat = envu("CCV_RAU_SYU_FREE_LAT", n.syu_free_lat);
    n.retire_lat = envu("CCV_RAU_RETIRE_LAT", n.retire_lat);
    n.pick_bypass = envu("CCV_RAU_PICK_BYPASS", n.pick_bypass);
    n.act_lead = envu("CCV_RAU_ACT_LEAD", 0) != 0;
    n.syu_act_lat = envu("CCV_RAU_SYU_ACT_LAT", n.syu_act_lat);
    n.syu_dm_lat = envu("CCV_RAU_SYU_DM_LAT", n.syu_dm_lat);
  n.fb_view = envu("CCV_RAU_FB_VIEW", n.fb_view);
    // MI-95's stopgap: an unowed MIU ready is dropped into its bin while on;
    // off once MI counts demotions only (MI-115), and then it fails.
    n.miu_strays = envs("CCV_RAU_MIU_STRAYS", "1") != "0";
    // CCV_RAU_BREAK=<control> (as MIU's CCV_MIU_BREAK): a core control
    // the host's --break list does not name runs in a kernel (MI-145's
    // ignore-drain under CCV_MIU_HOLD_STORE). --break wins when both are set.
    n.brk = (k.brk.empty() || k.brk == "none") ? envs("CCV_RAU_BREAK", "none") : k.brk;
    core_knobs_ = n;
    return n;
  }

  R::Hooks hooks() {
    R::Hooks h;
    h.fail = [this](const std::string &m) { k_.fail("rau: %s", m.c_str()); };
    h.hit = [this](const char *b) { k_.hit(b); ++bins_[b]; };
    h.note = [this](const char *what, unsigned v) { note(what, v); };
    h.drained = [this](const R::Drained &d) { drainedCheck(d); };
    return h;
  }

  /// The oracle index of (ctaid, warp_in_cta): checks and bookkeeping only.
  int orcOf(unsigned ctaid, unsigned wic) const {
    for (unsigned v = 0; v != k_.orcs.size(); ++v)
      if (k_.orcs[v].ctaid == ctaid && k_.orcs[v].warp_in_cta == wic) return int(v);
    return -1;
  }

  /// CCV_RAU_NOTES=1: the core's notes on stderr, a line each (debugging).
  const bool notes_ = envs("CCV_RAU_NOTES", "0") != "0";
  /// The oracle a context's current lifetime runs (from its admission):
  /// the kernel's lifetime records are keyed by oracle (WI-26 (1), TI-713),
  /// and a parked warp's context is unbound at its PARKING free, so the
  /// block keeps its own map. Bookkeeping only.
  std::map<unsigned, unsigned> ctx_orc_;
  unsigned orc(unsigned ctx) const {
    auto i = ctx_orc_.find(ctx);
    return i == ctx_orc_.end() ? ctx : i->second;
  }
  void note(const char *what, unsigned ctx) {
    const std::string n = what;
    const unsigned w = orc(ctx);
    if (notes_) std::fprintf(stderr, "RAU %llu %s %u (oracle %u)\n", (unsigned long long)now_, what, ctx, w);
    if (n == "exit") {
      k_.snapshotFinal(ctx);   // read through the context, bound to its oracle
    } else if (n == "fault") {
      k_.snapshotFinal(ctx);   // its state at the fault, before OOE releases it
    } else if (n == "demote") {
      const uint64_t kept = k_.parked.count(w) ? k_.parked[w].resume_pc : 0;
      k_.parked[w] = Kernel::Parked();
      k_.parked[w].resume_pc = kept;
    } else if (n == "refused") {
      k_.parked.erase(w);
    } else if (n == "parked") {
      k_.parked[w].done = true;
      k_.checkParked(w);
    } else if (n == "restored") {
      restored_.insert(ctx);
      k_.parked[w].restored = true;
    } else if (n == "killed") {
      k_.killed.insert(w);
    }
  }

  /// The drained's resume PC, check-only (WA-22 (9)): as the stub keeps it.
  void drainedCheck(const R::Drained &d) {
    const unsigned w = orc(d.warp);
    if (d.refused || !k_.parked.count(w)) return;
    if (d.pc_kept && k_.brk != "rau-pc-from-drained") {
      if (restored_.count(d.warp)) {
        k_.hit("pc_kept_restore");
      } else {
        auto p = launch_pc_.find(d.warp);
        if (p != launch_pc_.end()) k_.parked[w].resume_pc = p->second;
        k_.hit("pc_kept_launch");
      }
    } else {
      k_.parked[w].resume_pc = d.resume_pc;
    }
  }

  void work() override {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (!armed_) {
      armed_ = true;
      // Credit on receipt on every receiving end (WA rev 62, the schema's
      // credit_on_receipt contracts): each input is taken the cycle it lands.
      for (unsigned x : {c.ooe_status, c.ooe_drained, c.pca_done, c.miu_ready, c.syu_rau, c.cru_rau_cfg,
                         c.cru_rau_grid, c.spm_zero_done, c.miu_rau_drain})
        creditAtLanding(x);
    }
    if (now_ == kill_lane_at_) {
      if (k_.lane_inflight_at[unsigned((now_ - 1) & 1)]) k_.hit("kill_lane");
      kill_lane_at_ = ~uint64_t(0);
    }

    R::In in;
    if (has(c.cru_rau_cfg, 0)) {
      const Bits m = take(c.cru_rau_cfg, 0).payload;
      R::Cfg f;
      f.demotion_threshold = unsigned(get(m, c.cru_rau_cfg, "demotion_threshold"));
      f.progress_threshold = unsigned(get(m, c.cru_rau_cfg, "progress_threshold"));
      f.launch_enable = get(m, c.cru_rau_cfg, "launch_enable") != 0;
      f.kill_req = get(m, c.cru_rau_cfg, "kill_req") != 0;
      f.kill_grid = unsigned(get(m, c.cru_rau_cfg, "kill_grid"));
      f.asid = unsigned(get(m, c.cru_rau_cfg, "asid"));
      in.cfg = f;
    }
    if (has(c.cru_rau_grid, 0)) {
      const Bits m = take(c.cru_rau_grid, 0).payload;
      R::Beat b;
      b.idx = unsigned(get(m, c.cru_rau_grid, "grid_beat_idx"));
      b.last = get(m, c.cru_rau_grid, "grid_beat_last") != 0;
      b.data = get(m, c.cru_rau_grid, "grid_beat_data");
      in.beat = b;
    }
    if (has(c.ooe_drained, 0)) {
      const Bits m = take(c.ooe_drained, 0).payload;
      R::Drained d;
      d.warp = unsigned(get(m, c.ooe_drained, "warp_id"));
      d.refused = get(m, c.ooe_drained, "refused") != 0;
      d.arch_state_ready = get(m, c.ooe_drained, "arch_state_ready") != 0;
      d.pc_kept = get(m, c.ooe_drained, "pc_kept") != 0;
      d.resume_pc = get(m, c.ooe_drained, "resume_pc");
      in.drained = d;
    }
    if (has(c.ooe_status, 0)) {
      const Bits m = take(c.ooe_status, 0).payload;
      R::Status s;
      s.warp = unsigned(get(m, c.ooe_status, "warp_id"));
      s.retired = unsigned(get(m, c.ooe_status, "retired_since_restore"));
      s.memops_out = unsigned(get(m, c.ooe_status, "memops_out"));
      s.fault_taken = get(m, c.ooe_status, "fault_taken") != 0;
      s.stalled = get(m, c.ooe_status, "stalled") != 0;
      s.mlc_miss_seen = get(m, c.ooe_status, "mlc_miss_seen") != 0;
      s.exited = get(m, c.ooe_status, "exited") != 0;
      s.waiting = get(m, c.ooe_status, "waiting") != 0;
      in.status = s;
    }
    if (has(c.pca_done, 0)) {
      const Bits m = take(c.pca_done, 0).payload;
      R::MigDone d;
      d.warp = unsigned(get(m, c.pca_done, "warp_id"));
      d.direction = unsigned(get(m, c.pca_done, "direction"));
      d.ue = get(m, c.pca_done, "ue") != 0;
      in.mig_done = d;
    }
    if (fabIn("cru_twake_valid")) in.twake = unsigned(fabIn("cru_twake_id"));
    if (fabIn("dcu_mwake_valid")) in.mwake = unsigned(fabIn("dcu_mwake_id"));
    if (has(c.syu_rau, 0)) in.syu_ready = unsigned(get(take(c.syu_rau, 0).payload, c.syu_rau, "warp_id"));
    if (has(c.miu_ready, 0)) in.miu_ready = unsigned(get(take(c.miu_ready, 0).payload, c.miu_ready, "warp_id"));
    if (has(c.spm_zero_done, 0))
      in.zero_done = unsigned(get(take(c.spm_zero_done, 0).payload, c.spm_zero_done, "spm_base"));
    if (has(c.miu_rau_drain, 0))
      drain_level_ = get(take(c.miu_rau_drain, 0).payload, c.miu_rau_drain, "drained_slots");
    in.drain_level = unsigned(drain_level_);
    const FabDesc &acks = Stub::fab("kill_ack");
    for (unsigned i = 0; i != acks.nblks; ++i)
      for (unsigned j = 0; j != R::kKillers; ++j)
        if (acks.blks[i] == kAckOrder[j]) {
          in.ack[j] = fabIn("kill_ack", i) != 0;
          in.ack_epoch[j] = unsigned(fabIn("kill_ack_epoch", i));
        }
    const unsigned outs[R::kNumChans] = {c.rau_ooe, c.rau_demote, c.rau_fet, c.rau_miu, c.rau_syu,
                                         c.rau_rcu_mig, c.rau_fet_mig, c.rau_pca_mig, c.rau_cru_evt,
                                         c.rau_spm_zero};
    for (unsigned j = 0; j != R::kNumChans; ++j)
      in.credits[j] = chanLat(outs[j]) || held(outs[j]) ? (credits(outs[j], 0) > held(outs[j]) ? 1 : 0) : (can(outs[j], 0) ? 1 : 0);
    in.busy_ao = due(c.rau_ooe);
    in.busy_sy = due(c.rau_syu);

    const R::Out o = core_.cycle(in);

    // ---- the sends ----
    auto dispatch = [&](unsigned ch_, const Bits &m) {
      if (ch_ == c.rau_pca_mig) { sendPca(m); return; }
      if (ch_ == c.rau_rcu_mig) mig_sent_.push_back(now_);
      send(ch_, 0, m, none);
    };
    // Held sends in decision order; one channel's latency is fixed, so each
    // channel leaves in order (the channels' latencies differ: scan them all).
    for (auto i = sheld_.begin(); i != sheld_.end();) {
      if (i->due <= now_) {
        dispatch(i->chan, i->m);
        if (i->free_ctx >= 0) free_unsent_ &= ~(1u << i->free_ctx);
        i = sheld_.erase(i);
      } else {
        ++i;
      }
    }
    auto sndl = [&](unsigned ch_, const Bits &m, unsigned l) {
      if (l) sheld_.push_back({now_ + l, ch_, m});
      else dispatch(ch_, m);
    };
    auto snd = [&](unsigned ch_, const Bits &m) { sndl(ch_, m, chanLat(ch_)); };
    if (o.alloc) {
      Bits m = msgOf(c.rau_ooe);
      put(m, c.rau_ooe, "warp_id", o.alloc->warp);
      put(m, c.rau_ooe, "tier1_id", o.alloc->tier1);
      put(m, c.rau_ooe, "alloc_op", o.alloc->op);
      put(m, c.rau_ooe, "ctaid", o.alloc->ctaid);
      put(m, c.rau_ooe, "warp_in_cta", o.alloc->warp_in_cta);
      put(m, c.rau_ooe, "barrier_count", o.alloc->barrier_count);
      put(m, c.rau_ooe, "cta_slot", o.alloc->cta_slot);
      const unsigned al = act_lead_ && o.alloc->op == R::kOpRestoreActivate ? send_lat_ : chanLat(c.rau_ooe);
      sndl(c.rau_ooe, m, al);
      if (al && o.alloc->op == R::kOpFree) {
        sheld_.back().free_ctx = int(o.alloc->warp);
        free_unsent_ |= 1u << o.alloc->warp;
      }
      if (notes_)
        std::fprintf(stderr, "RAU %llu alloc op %u warp %u tier1 %u\n", (unsigned long long)now_, o.alloc->op,
                     o.alloc->warp, o.alloc->tier1);
    }
    if (o.demote) {
      Bits m = msgOf(c.rau_demote);
      put(m, c.rau_demote, "warp_id", *o.demote);
      put(m, c.rau_demote, "squash_to_retirement", 1);
      snd(c.rau_demote, m);
    }
    if (o.fet_launch) {
      const R::FetLaunch &f = *o.fet_launch;
      Bits m = msgOf(c.rau_fet);
      put(m, c.rau_fet, "warp_id", f.warp);
      put(m, c.rau_fet, "tier1_id", f.tier1);
      put(m, c.rau_fet, "start_pc", f.start_pc);
      put(m, c.rau_fet, "asid", f.asid);
      put(m, c.rau_fet, "cta_slot", f.cta_slot);
      put(m, c.rau_fet, "live_mask", f.live_mask);
      put(m, c.rau_fet, "code_bounds", codeBounds(f.code_lo, f.code_hi));
      snd(c.rau_fet, m);
      launch_pc_[f.warp] = f.start_pc;
    }
    if (o.miu_cta) {
      const R::MiuCta &a = *o.miu_cta;
      Bits m = msgOf(c.rau_miu);
      put(m, c.rau_miu, "cta_slot", a.cta_slot);
      put(m, c.rau_miu, "spm_base", a.spm_base);
      put(m, c.rau_miu, "spm_limit", a.spm_limit);
      put(m, c.rau_miu, "launch_block_addr", a.launch_block);
      put(m, c.rau_miu, "const_base", a.const_base);
      put(m, c.rau_miu, "const_limit", a.const_limit);
      put(m, c.rau_miu, "local_base", a.local_base);
      snd(c.rau_miu, m);
    }
    if (o.syu) {
      const R::SyuAlloc &s = *o.syu;
      Bits m = msgOf(c.rau_syu);
      put(m, c.rau_syu, "cta_slot", s.cta_slot);
      put(m, c.rau_syu, "barrier_base", s.barrier_base);
      put(m, c.rau_syu, "barrier_count", s.barrier_count);
      put(m, c.rau_syu, "syu_alloc_op", s.op);
      put(m, c.rau_syu, "warp_mask", s.warp_mask);
      put(m, c.rau_syu, "warp_id", s.warp);
      put(m, c.rau_syu, "last_lanes", s.last_lanes);
      sndl(c.rau_syu, m,
           chanLat(c.rau_syu) + (s.op == R::kSyuRestore ? syu_act_lat_ : s.op == R::kSyuDemote ? syu_dm_lat_ : 0));
    }
    if (o.mig) {
      const R::Mig &g = *o.mig;
      Bits r = msgOf(c.rau_rcu_mig);
      put(r, c.rau_rcu_mig, "warp_id", g.warp);
      put(r, c.rau_rcu_mig, "direction", g.direction);
      snd(c.rau_rcu_mig, r);
      Bits f = msgOf(c.rau_fet_mig);
      put(f, c.rau_fet_mig, "warp_id", g.warp);
      put(f, c.rau_fet_mig, "tier1_id", g.tier1);
      put(f, c.rau_fet_mig, "direction", g.direction);
      if (g.direction == 1) {   // valid on direction 1 only, in the launch's form (TI-887)
        put(f, c.rau_fet_mig, "asid", g.asid);
        // mig-bad-bounds (check-kernel's control): the last page one past the code's.
        const uint64_t bad = k_.brk == "mig-bad-bounds" ? uint64_t(1) << 32 : 0;
        put(f, c.rau_fet_mig, "code_bounds", codeBounds(g.code_lo, g.code_hi) + bad);
      }
      snd(c.rau_fet_mig, f);
      Bits q = msgOf(c.rau_pca_mig);
      put(q, c.rau_pca_mig, "warp_id", g.warp);
      put(q, c.rau_pca_mig, "direction", g.direction);
      put(q, c.rau_pca_mig, "pca_place", g.place);
      if (send_lat_) sheld_.push_back({now_ + send_lat_ + pca_lag_, c.rau_pca_mig, q});
      else {
        if (pca_lag_ == 0) sendPca(q);
        else pca_held_.emplace_back(now_ + pca_lag_, q);
      }
    }
    while (!pca_held_.empty() && pca_held_.front().first <= now_) {
      sendPca(pca_held_.front().second);
      pca_held_.pop_front();
    }
    if (o.grid_evt) {
      Bits m = msgOf(c.rau_cru_evt);
      put(m, c.rau_cru_evt, "grid_evt", o.grid_evt->evt);
      put(m, c.rau_cru_evt, "grid_tag", o.grid_evt->tag);
      put(m, c.rau_cru_evt, "grid_cause", o.grid_evt->cause);
      send(c.rau_cru_evt, 0, m, none);
      if (o.grid_evt->evt == R::kEvtKilled) markUnlaunchedKilled();
    }
    if (o.spm_zero) {
      Bits m = msgOf(c.rau_spm_zero);
      put(m, c.rau_spm_zero, "spm_base", o.spm_zero->base);
      put(m, c.rau_spm_zero, "spm_limit", o.spm_zero->limit);
      send(c.rau_spm_zero, 0, m, none);
    }

    // ---- the kill fabric: a valid pulse, the mask and epoch held ----
    if (o.kill.valid) {
      fabOut("kill_valid", 1);
      kill_lane_at_ = now_ + 1;
    }
    fabOut("kill_warp_mask", o.kill.mask);
    uint32_t clr = o.dcu_clr;
    if (dcu_clr_lag_) {
      dcu_clr_q_.push_back(o.dcu_clr);
      clr = dcu_clr_q_.size() > dcu_clr_lag_ ? dcu_clr_q_.front() : 0;
      if (dcu_clr_q_.size() > dcu_clr_lag_) dcu_clr_q_.pop_front();
    }
    // WA rev 276 (5), the check: no context's clear before its free's send.
    if (clr & free_unsent_)
      k_.fail("rau: rau_dcu_clr %08x names contexts %08x before their free leaves on ooe_alloc (WA rev 276 (5))",
              clr, clr & free_unsent_);
    fabOut("rau_dcu_clr", clr);
    fabOut("kill_epoch", o.kill.epoch);
    // The kernel's view of the acks still out (the stub's kill_unacked).
    uint32_t unacked = 0;
    if (core_.killActive()) {
      for (unsigned i = 0; i != acks.nblks; ++i) {
        if (core_.killKind() == R::kCauseMachine && acks.blks[i] == Blk::MIU) continue;
        if (!(fabIn("kill_ack", i) && fabIn("kill_ack_epoch", i) == o.kill.epoch)) unacked |= 1u << i;
      }
    }
    k_.kill_unacked = unacked;
    if (core_.isDead() && !core_.killActive() && !dead_marked_) {
      dead_marked_ = true;
      k_.mce_done = true;
      markUnlaunchedKilled();
    }

    // ---- admissions: the identity check and EV_RAU_ADMIT, one per CTA ----
    for (const R::Out::Admit &a : o.admits) {
      const int v = orcOf(a.ctaid, a.warp_in_cta);
      if (v < 0) {
        k_.fail("rau: admits ctaid %u warp_in_cta %u, which the run has no oracle for", a.ctaid,
                a.warp_in_cta);
      } else {
        // A new lifetime of the context (WI-26 (1)): the host binds it to v at
        // its launch on ccv_rau_ooe_alloc; the block's own records follow.
        if (!admitted_orcs_.insert(unsigned(v)).second)
          k_.fail("rau: ctaid %u warp_in_cta %u admitted twice", a.ctaid, a.warp_in_cta);
        if (a.ctx != unsigned(v)) k_.hit("rau_ctx_reuse");
        ctx_orc_[a.ctx] = unsigned(v);
        restored_.erase(a.ctx);
      }
      k_.cta_slot_of[a.ctx] = a.cta_slot;
      if (admitted_.insert({a.tag, a.ctaid}).second)
        emit(now_, 0, EV_RAU_ADMIT, UNIT_RAU, a.tag, a.ctaid, a.cta_slot);
    }
  }

  /// A grid ended killed, or the core died: every warp of the run never
  /// admitted is killed for the kernel's end-of-run count (the stub's
  /// k_.killed of its waiting warps). Bookkeeping only.
  void markUnlaunchedKilled() {
    for (unsigned v = 0; v != k_.orcs.size(); ++v)
      if (!admitted_orcs_.count(v)) k_.killed.insert(v);
  }

  bool busy() const override {
    bool clr = false;
    for (uint32_t v : dcu_clr_q_) clr = clr || v;
    return core_.busy() || !sheld_.empty() || clr;
  }
};

}  // namespace

std::unique_ptr<Block> makeRauModel(int inst, Kernel &k) { return std::make_unique<RauModel>(inst, k); }

}  // namespace skel
}  // namespace ccv
