//===-- fet_block.cpp - the FET model at the swap boundary ----------------===//
//
// Unpacks FET's channels into fet::Core's In and packs its Out. The core
// holds every structure, timing and decision; this file reads only FET's own
// receivers and writes only its own senders (stub.h). The oracle is read for
// checks only, never for a decision:
//   - each instruction's identity: the host names a uop per lane (TI-881,
//     Kernel::laneIdentify): a cursor per lane follows that lane's records
//     as FET fetches, and the uop's record is built from each lane's own.
//     Every lane's record must be at FET's PC, and agree with what FET
//     fetched (length, kind and decode-queue slots), else the run fails;
//   - a redirect's target and taken lanes against the branch's record, as
//     the stub checks them.
// Slices 1 and 2 (docs/fet-impl.md section 5): the core diverges to FET's
// spec (the registered tree, sticky streams, merges, the fairness override,
// parked waits and SYU's releases on ccv_syu_fet_rel). FET's groups need
// not be ccv-sim's records: the host follows each lane (FI-15, F15 (19)-(20),
// TI-881). Slice 3: the kill
// sideband (onKill gives the core the mask at kill_valid's t+1; the ack is
// the core's flop), ccv_rau_fet_mig, ccv_pca_fet_mig and ccv_fet_pca_mig.
// The trace identity a demotion's ccv_fet_pca_mig carries is the oldest
// rewind beat's uop, else none (check side); a restore's ccv_pca_fet_mig
// moves the lane cursors back to where they stood before the uop its
// identity names. The skeleton has no ccv_cru_fet_inval yet, so the
// invalidate (F9) runs in the unit tests only.
//
// Wrong-path fetch (FI-7, TI-860, TI-864): CCV_FET_HOLD=0, the default, runs
// F6 as written. The wrong path is fetched freely; the check side stamps
// what FET fetches past a branch ccv-sim's record says it mispredicts, and
// past a warp's faulting last record, with the wrong class (IdClass::kWrong),
// so no record is looked up for it, and TI's DEC stub turns a word whose row
// wrongPathRow refuses into one F-ILLEGAL uop (FET F15 (17)). CCV_FET_HOLD=1
// is F15 (13)'s interim mode: D waits at each guarded branch for its free or
// redirect; a jump never holds. CCV_FET_HOLD=rows is F15 (15)'s narrower
// mode: past an unresolved guarded branch only the rows wrongPathRow admits
// issue. Both are comparison modes only. Every run names the mode: the bin
// fet_mode_hold, fet_mode_rows or fet_mode_f6, and a FETMODE line on stderr.
//
// CCV_FET_IMPL=model selects this file (makeFet, kernel.cpp; FI-7 (3)).
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "fet_core.h"

// fet_bp.h's arrays are sized at compile time; F18 (10)'s params (TI-997)
// must say the same, or the build stops here.
static_assert(ccv::fet::bp::kTables == ccv::kFetTageTables, "CCV_FET_TAGE_TABLES");
static_assert(2 * ccv::fet::bp::kTageRows == ccv::kFetTageEntries, "CCV_FET_TAGE_ENTRIES");
static_assert(2 * ccv::fet::bp::kBaseRows == ccv::kFetTageBaseEntries, "CCV_FET_TAGE_BASE_ENTRIES");
static_assert(2 * ccv::fet::bp::kBaseRows == ccv::kFetChooserEntries, "CCV_FET_CHOOSER_ENTRIES");
static_assert(2 * ccv::fet::bp::kLocalPerSlot == ccv::kFetLphtEntries, "CCV_FET_LPHT_ENTRIES");
static_assert(2 * ccv::fet::bp::kLhRows == ccv::kFetLhtEntries, "CCV_FET_LHT_ENTRIES");
static_assert(ccv::fet::bp::kBtbSets * ccv::fet::bp::kBtbWays == ccv::kFetBtbWindows, "CCV_FET_BTB_WINDOWS");
static_assert(ccv::fet::bp::kBtbWays == ccv::kFetBtbWays, "CCV_FET_BTB_WAYS");
static_assert(ccv::fet::bp::kFilter == ccv::kFetUpdDedup, "CCV_FET_UPD_DEDUP");
static_assert(ccv::kFetTageTagBits == 10 && ccv::kFetBtbTagBits == 10, "fet_bp.h's tags are 10 bits");
static_assert(ccv::kFetGhistBits == 64 && ccv::kFetPathHistBits == 16 && ccv::kFetLhistBits == 16,
              "fet_bp.h's Hist holds 64 and 16 bits, a local history 16");

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <map>
#include <memory>
#include <optional>
#include <string>

namespace ccv {
namespace skel {
namespace {

namespace F = ccv::fet;

std::string envs(const char *n, const char *d) {
  const char *v = std::getenv(n);
  return v && *v ? std::string(v) : std::string(d);
}

class FetModel : public Stub {
public:
  FetModel(int inst, Kernel &k) : Stub(inst, k), core_(cfg(k)) {
    core_.on_fail = [this](const std::string &m) { k_.fail("%s", m.c_str()); };
    core_.on_bin = [this](const char *n, uint64_t v) { k_.hit(n, v); bins_[n] += v; };
    k_.lane_ids = true;   // uops named per lane (TI-881)
  }
  const char *kind() const override { return "fet"; }
  ~FetModel() override {
    std::fprintf(stderr, "FETMODE %s\n", mode_ == "rows" ? "rows (F15 (15) interim)"
                                          : mode_ == "0" ? "f6 (wp-fault, F15 (17))"
                                                         : "hold (F15 (13) interim)");
    // CCV_FET_BINS=1 (as RAU's CCV_RAU_BINS): every bin the model reached,
    // by name, on stderr at the end, kCoverBins or not (F16 (9)'s report).
    if (envs("CCV_FET_BINS", "0") == "0") return;
    std::fprintf(stderr, "FETBINS");
    for (const auto &b : bins_) std::fprintf(stderr, " %s=%llu", b.first.c_str(), (unsigned long long)b.second);
    std::fprintf(stderr, "\n");
    // F12's reason for each active slot's cycles at D, the first that held
    // (issued when D issued), all and warm (F17 (8)).
    std::fprintf(stderr, "FETSTALL");
    for (unsigned s = 0; s != unsigned(F::Stall::kN); ++s)
      std::fprintf(stderr, " %s=%llu", F::stallName(F::Stall(s)), (unsigned long long)core_.stalls(F::Stall(s)));
    std::fprintf(stderr, "\nFETSTALL_WARM");
    for (unsigned s = 0; s != unsigned(F::Stall::kN); ++s)
      std::fprintf(stderr, " %s=%llu", F::stallName(F::Stall(s)), (unsigned long long)core_.stallsWarm(F::Stall(s)));
    std::fprintf(stderr, "\n");
  }

private:
  std::string mode_;   ///< CCV_FET_HOLD: 1 (F15 (13)), rows (F15 (15)) or 0 (F6)
  std::map<std::string, uint64_t> bins_;   ///< the model's bins, for CCV_FET_BINS
  /// CCV_FET_PERFECT: the code image by VA (filled by cfg(), before core_).
  std::map<uint64_t, uint8_t> img_;
  /// Set by cfg(), which core_'s initializer runs: declared before it.
  uint64_t warm_pc_ = 0;
  F::Core core_;
  /// A warp's oracle cursor (check side): the record FET's next fetch for
  /// it must match, in the oracle the host bound to its context at launch.
  /// wrong: past a mispredicted branch until its redirect, or past a
  /// faulting last record until the kill; what FET fetches then is stamped
  /// with the wrong class. A redirect ends it by its epoch: what D issued
  /// before it lands leaves with the old one, the corrected path with the
  /// redirect's (redir_epoch, -1 for none).
  /// The record cursors are the host's, one per lane (TI-881: Kernel::
  /// laneIdentify): FET's groups need not be ccv-sim's records (F15 (19),
  /// (20)).
  struct Cursor { unsigned orc = ~0u; bool wrong = false; int redir_epoch = -1; };
  uint64_t wrong_seq_ = 0;   ///< wrong-path instructions fetched, for their ids
  std::map<unsigned, Cursor> cur_;
  /// F17 (8)'s warm region (counters only): the boundary PC, from
  /// CCV_FET_WARM_PC until the oracle carries kernel.cfg's WARM_PC (TI-985;
  /// FI rev 72); 0, no boundary and every resolution warm. bound_ caches
  /// each oracle's first record's seq at the PC (none: never reached, all
  /// cold); ck_warm_ is each tier-1 checkpoint's branch, marked when it is
  /// sent; warp_warm_ a warp that has sent a right-path uop in its region.
  /// A uop's record seq is ccv-sim's, the lowest lane's under TI-881's
  /// per-lane identity, so the test holds with either host.
  static constexpr uint64_t kNoBound = ~uint64_t(0);
  std::map<unsigned, uint64_t> bound_;
  std::vector<uint8_t> ck_warm_;
  std::map<unsigned, bool> warp_warm_;
  uint64_t boundOf(unsigned orc) {
    auto it = bound_.find(orc);
    if (it != bound_.end()) return it->second;
    uint64_t b = kNoBound;
    for (const Record &r : k_.orcs[orc].recs)
      if (r.pc == warm_pc_) { b = r.seq; break; }
    return bound_[orc] = b;
  }
  /// A demotion's check side, by warp: its oldest beat's uop and the lanes
  /// its beats named (trace-only, for the identity and the kernel's checks).
  std::map<unsigned, uint64_t> boundary_;
  std::map<unsigned, uint32_t> rewound_;
  // ---- FA-8 beat adapter (TI, TI-917; FI's terms, FI tab rev 54) ------------
  // The divergence state crosses ccv_fet_pca_mig and ccv_pca_fet_mig in beats
  // (migbeats.h). The core is unchanged: it sends one MigState per demotion
  // and takes one per restore. Out: the core may send while a whole state
  // fits (no beats of an earlier demotion left, a credit for the next beat);
  // the beats go one a cycle in order, and a kill cancels a killed warp's
  // queued beats. In: beats gather in order (checked), and the core sees the
  // state in the cycle the last lands (FET F16 (14), rev 141: a restore
  // counts from its last beat); a killed warp's open beats drop whole.
  struct MigBeats { Bits packed; uint64_t at; unsigned w; unsigned beat; };
  std::deque<MigBeats> mig_out_;
  ccv::mig::Gather mig_in_;
  bool migFree() { return mig_out_.empty() && can(ch().fet_pca, 0); }
  bool migBusy() const { return !mig_out_.empty(); }
  void migKill(uint32_t mask) {
    for (unsigned b = 0; b != 32; ++b)
      if (mask >> b & 1u) mig_in_.drop(b);
    for (auto it = mig_out_.begin(); it != mig_out_.end();)
      it = mask >> (it->w & 31) & 1u ? mig_out_.erase(it) : std::next(it);
  }
  /// Takes a beat if one is in; the whole state once its last has landed.
  std::optional<F::MigState> migReceive(uint64_t &tid) {
    const Ch &c = ch();
    if (!has(c.pca_fet, 0)) return std::nullopt;
    const Receiver::Msg mm = take(c.pca_fet, 0);
    const unsigned w = unsigned(get(mm.payload, c.pca_fet, "warp_id"));
    Bits packed;
    std::string err;
    const bool whole = mig_in_.take(w, unsigned(get(mm.payload, c.pca_fet, "mig_beat_idx")),
                                    migBeatData(mm.payload, c.pca_fet), packed, err);
    if (!err.empty()) k_.fail("fet model: PCA's restore beats: %s", err.c_str());
    if (!whole) return std::nullopt;
    const ccv::mig::State ms = ccv::mig::unpack(packed);
    F::MigState st;
    st.warp = w;
    for (unsigned l = 0; l != kLanes; ++l) st.pc[l] = ms.pc_upper << ccv::kWPcWindow | ms.lane_pc[l] << 1;
    st.live = ms.live;
    st.ptr = ms.fair_ptr;
    st.cnt = ms.fair_cnt;
    tid = mm.tid;
    return st;
  }
  /// A demotion's state: each lane's PC within the window, the upper bits
  /// every live lane shares (IS-17), queued as beats.
  void migQueue(const F::MigState &st, uint64_t at) {
    ccv::mig::State g;
    const uint64_t win = (uint64_t(1) << ccv::kWPcWindow) - 1;
    uint64_t upper = ~uint64_t(0);
    for (unsigned l = 0; l != kLanes; ++l) {
      g.lane_pc[l] = (st.pc[l] & win) >> 1;
      if (!(st.live >> l & 1u)) continue;
      if (upper != ~uint64_t(0) && upper != st.pc[l] >> ccv::kWPcWindow)
        k_.fail("fet model: warp %u's live lanes span two PC windows", st.warp);
      upper = st.pc[l] >> ccv::kWPcWindow;
    }
    g.pc_upper = upper == ~uint64_t(0) ? 0 : upper;
    g.live = st.live;
    g.fair_ptr = st.ptr;
    g.fair_cnt = st.cnt;
    mig_out_.push_back({ccv::mig::pack(g), at, st.warp, 0});
  }
  /// The beats, one a cycle in order, a credit each (WA rev 199).
  void migSend() {
    const Ch &c = ch();
    if (mig_out_.empty() || !can(c.fet_pca, 0)) return;
    MigBeats &o = mig_out_.front();
    send(c.fet_pca, 0, migBeatMsg(c.fet_pca, o.w, o.beat, o.packed), o.at);
    if (++o.beat == ccv::mig::kBeats) mig_out_.pop_front();
  }
  // ---- end of the FA-8 beat adapter ------------------------------------------
  std::optional<F::KillIn> kill_;   ///< the mask landed now (onKill runs before work)
  std::deque<Q> itlbs_, fills_;

  F::Cfg cfg(Kernel &k) {
    const Ch &c = ch();
    F::Cfg g;
    g.per_warp = kChans[c.fet_dec].bind_group;
    g.slots = kChans[c.fet_dec].rate / g.per_warp;
    g.lanes = kLanes;
    g.line = kLine;
    g.ckpts = ccv::prov::kBrCkpts;
    // A knob to price fewer checkpoints than the interface carries (FA,
    // FET rev 234: 24 and 32 in all, under a CCV_P_BR_CKPTS of 8).
    if (getenv("CCV_FET_CKPTS")) {
      g.ck_use = unsigned(std::strtoul(getenv("CCV_FET_CKPTS"), nullptr, 0));
      if (g.ck_use == 0 || g.ck_use > g.ckpts) k.fail("fet model: CCV_FET_CKPTS=%u: 1 to %u", g.ck_use, g.ckpts);
      k.hit("fet_ckpts_knob");
    }
    g.decq_max = int(ccv::prov::kDecqWarpMax);
    g.held_ahead = ccv::prov::kHeldAhead;
    g.kill_ack_bound = ccv::prov::kFetKillAckBound;   // FA-23 (1); FI-24 (2)
    g.mig_wait_bound = ccv::prov::kFetMigWaitBound;   // FA-10 (4), TI-991
    g.fair_n = getenv("CCV_FAIR_N") ? unsigned(std::strtoul(getenv("CCV_FAIR_N"), nullptr, 0))
                                    : ccv::prov::kFairN;
    g.epoch_bits = ccv::prov::kWFetchEpoch;
    g.page_shift = ccv::kLPageShift;
    g.pc_window = ccv::kWPcWindow;
    g.fill_ids = 1u << field(c.fet_mlc, "req_id").width;
    g.warps = 32;
    g.vpn_bits = ccv::kAddrBits - ccv::kLPageShift;   // code_bounds' halves (FA-31 (2))
    // The I-cache, ITLB and queue sizes are the params (F15 (12)), and a
    // line's accesses are CCV_FET_ICACHE_LINE_ACCESSES (F16 (11) (7),
    // FA-36). CCV_FET_ICACHE_SETS is the sets knob, 32 to 256 (F16 (13)
    // (4)); under it the accesses follow from CCV_MACRO_SRAM_MIN_BYTES at
    // the knob's sets, and a reported figure names the setting it ran
    // under. A way stays inside the page offset (no alias, FA-36 (3)).
    g.icache_sets = ccv::prov::kFetIcacheSets;
    g.icache_ways = ccv::prov::kFetIcacheWays;
    g.itlb_entries = ccv::prov::kFetItlbEntries;
    g.chunk = ccv::prov::kFetChunkBytes;
    g.byteq = ccv::prov::kFetByteqBytes;
    g.sram_min = ccv::kMacroSramMinBytes;
    g.line_accesses = ccv::prov::kFetIcacheLineAccesses;
    if (const char *v = getenv("CCV_FET_ICACHE_SETS")) {
      const unsigned n = unsigned(std::strtoul(v, nullptr, 0));
      if (n != 32 && n != 64 && n != 128 && n != 256)
        k.fail("fet model: CCV_FET_ICACHE_SETS=%s: 32, 64, 128 or 256", v);
      else if (uint64_t(n) * g.line > (uint64_t(1) << g.page_shift))
        k.fail("fet model: CCV_FET_ICACHE_SETS=%s: a way past the page offset aliases", v);
      else if (n != g.icache_sets) { g.icache_sets = n; g.line_accesses = 0; k.hit("fet_icache_sets_knob"); }
    }
    mode_ = envs("CCV_FET_HOLD", "0");
    if (mode_ != "1" && mode_ != "rows" && mode_ != "0")
      k.fail("fet model: CCV_FET_HOLD=%s: 1 (F15 (13)), rows (F15 (15)) or 0", mode_.c_str());
    g.hold_at_branch = mode_ == "1";
    if (mode_ == "rows")
      g.row_ok = [](uint64_t w, unsigned len) {
        const OpEnc *e = encOfWord(w);
        return e && e->bytes == len && wrongPathRow(&kOps[e->opcode - 1]);
      };
    k.hit(mode_ == "rows" ? "fet_mode_rows" : mode_ == "0" ? "fet_mode_f6" : "fet_mode_hold");
    g.brk = k.brk;
    if (envs("CCV_FET_ICACHE_BANKS", "1") != "1")
      k.fail("fet model: CCV_FET_ICACHE_BANKS is not in the model yet");
    // Model-only knobs (fet-impl.md section 4), out of every reported run
    // but their own experiment: CCV_FET_PERFECT (F17 (2)) and
    // CCV_FET_PRED=nt|btfn (F17 (4), FA-37), over the predictor's param.
    if (envs("CCV_FET_PERFECT", "0") != "0") {
      for (const auto &o : k.orcs)
        for (size_t i = 0; i != o.code.size(); ++i) img_.emplace(o.code_base + i, o.code[i]);
      const unsigned line = g.line;
      g.perfect_line = [this, line](uint64_t va, std::vector<uint8_t> &d) {
        if (!img_.count(va) && !img_.count(va + line - 1)) return false;
        d.assign(line, 0);
        for (unsigned b = 0; b != line; ++b) {
          auto it = img_.find(va + b);
          if (it != img_.end()) d[b] = it->second;
        }
        return true;
      };
      k.hit("fet_perfect_knob");
    }
    // FET's v1 predictor is the param CCV_FET_PRED_BTFN (F17 (4), FA-37,
    // TI-920): 1, backward taken, forward not taken. CCV_FET_PRED=nt|btfn
    // overrides it for a comparison run only, and says so in a bin.
    // F18 is the param CCV_FET_PRED_F18 (TI-997), 0 until F18 (1)'s floors
    // are met; CCV_FET_PRED=f18 selects it for a comparison run.
    g.pred_btfn = ccv::prov::kFetPredBtfn != 0;
    g.f18 = ccv::kFetPredF18 != 0;
    const std::string pred = envs("CCV_FET_PRED", "");
    if (!pred.empty()) {
      if (pred != "nt" && pred != "btfn" && pred != "f18")
        k.fail("fet model: CCV_FET_PRED=%s: nt (F5), btfn (F17 (4)) or f18 (F18, FA-41)", pred.c_str());
      const bool f18 = pred == "f18";
      if (f18 != g.f18 || (pred == "btfn") != g.pred_btfn) k.hit("fet_pred_knob");
      g.f18 = f18;
      g.pred_btfn = pred == "btfn";
    }
    if (g.pred_btfn) k.hit("fet_pred_btfn");
    if (g.f18) {
      // F18 (FA-41): its sizes are F18 (10)'s params (TI-997, FI-27 (1));
      // CCV_FET_BP_LOOP 3, or 2 to price a faster loop (F18 (2)), a knob.
      k.hit("fet_pred_f18");
      g.ftq = ccv::kFetFtqBlocks;
      g.bp_pipes = ccv::kFetBpPipes;
      g.l0 = ccv::kFetL0Entries;
      g.upd_q = ccv::kFetUpdqEntries;
      g.ras = ccv::kFetRasEntries;
      g.bp_loop = unsigned(std::strtoul(envs("CCV_FET_BP_LOOP", std::to_string(ccv::kFetBpLoop).c_str()).c_str(), nullptr, 0));
      if (g.bp_loop != 3 && g.bp_loop != 2) k.fail("fet model: CCV_FET_BP_LOOP=%u: 3 or 2", g.bp_loop);
      if (g.bp_loop != ccv::kFetBpLoop) k.hit("fet_bp_loop_knob");
      // F18 (3)'s two sizes, for Daniel's choice (AR 618): 24k, or 12k.
      const std::string rung = envs("CCV_FET_BP_RUNG", "24k");
      if (rung != "24k" && rung != "12k") k.fail("fet model: CCV_FET_BP_RUNG=%s: 24k or 12k", rung.c_str());
      g.bp_small = rung == "12k";
      if (g.bp_small) k.hit("fet_bp_rung_12k");
      // FI-29 (6), rev 233: L0's history record, 4 branches, or 2 to price
      // it (a knob, out of reported runs; rev 235 keeps 4).
      g.l0_rec = unsigned(std::strtoul(envs("CCV_FET_L0_REC", "4").c_str(), nullptr, 0));
      if (g.l0_rec != 4 && g.l0_rec != 2) k.fail("fet model: CCV_FET_L0_REC=%u: 4 or 2", g.l0_rec);
      if (g.l0_rec != 4) k.hit("fet_l0_rec_knob");
    }
    // F17 (8)'s warm region for the counters (a check: the oracle answers),
    // from the kernel's oracle (TI-991, Oracle::warm_pc; 0: all warm);
    // CCV_FET_WARM_PC overrides it (a knob, out of reported runs).
    warm_pc_ = k.orcs.empty() ? 0 : k.orcs[0].warm_pc;
    if (getenv("CCV_FET_WARM_PC")) {
      warm_pc_ = std::strtoull(getenv("CCV_FET_WARM_PC"), nullptr, 0);
      k.hit("fet_warm_pc_knob");
    }
    if (warm_pc_) {
      k.hit("fet_warm_pc");
      g.ck_warm = [this](unsigned s, unsigned c) {
        const size_t k = size_t(s) * ccv::prov::kBrCkpts + c;
        return k < ck_warm_.size() ? ck_warm_[k] != 0 : true;
      };
      g.warp_warm = [this](unsigned warp) {
        auto it = warp_warm_.find(warp);
        return it != warp_warm_.end() && it->second;
      };
    }
    return g;
  }

  void onKill(uint32_t mask, unsigned epoch) override {
    kill_ = F::KillIn{mask, epoch};
    migKill(mask);   // FA-8 beat adapter
  }
  /// The ack leaves from the core's flop (F14 (1)).
  bool killQuiet(uint32_t) const override { return core_.killAcked(); }

  /// The trace identity of the record a lane set resumes at (check side).
  /// Per lane (TI-881) no one record names where the lanes resume: none,
  /// and a restore leaves the host's lane cursors where they stand.
  uint64_t cursorUid(unsigned) { return 0; }

  /// A held beat's check-side bookkeeping, as the stub keeps it (TI-40):
  /// its lanes resume at the converged wait, which runs again, so it is not
  /// counted retired until it retires again.
  uint64_t heldBeat(unsigned warp, uint32_t lanes, uint64_t wait_pc) {
    Cursor &w = cur_[warp];
    k_.hit("rewind_held");
    if (w.orc >= k_.orcs.size()) return 0;
    k_.parked[w.orc].held_lanes |= lanes;
    k_.parked[w.orc].held_pc = wait_pc;
    // The wait's uop, by its per-lane identity (TI-881), its latest.
    uint64_t btid = 0;
    for (size_t i = k_.lane_uops.size(); i-- != 0;) {
      const Kernel::LaneUop &u = k_.lane_uops[i];
      if (u.orc == w.orc && u.rec.op == "C_BAR_WAIT" && u.rec.pc == wait_pc) {
        btid = instrUid(warpSeq(w.orc, Kernel::kLaneSeqBase + uint32_t(i)));
        break;
      }
    }
    for (size_t i = k_.retire_order.size(); btid && i-- != 0;)
      if (seqWarp(uint32_t(k_.retire_order[i])) == w.orc) {
        if (k_.retire_order[i] == uidSeq(btid)) {
          k_.retire_order.erase(k_.retire_order.begin() + long(i));
          --k_.retired;
          k_.parked[w.orc].held_wait = true;
        }
        break;
      }
    return btid;
  }

  bool busy() const override { return core_.busy() || !itlbs_.empty() || !fills_.empty() || migBusy(); }

  /// The end-of-run hook (FI-25): F13's conservation over the core, and
  /// nothing of the wrapper's own left in flight.
  void atEnd(bool finished) override {
    core_.endCheck(finished);
    if (finished && (!itlbs_.empty() || !fills_.empty()))
      k_.fail("fet model: at the end of the run %zu ITLB walks and %zu fills are still out", itlbs_.size(), fills_.size());
  }

  /// F17 (8): a uop is warm when its record (tid's) is at or past its
  /// warp's boundary record; a wrong-path uop is as warm as its warp's
  /// place. A branch, jump or ret keeps that on its checkpoint.
  uint64_t markWarm(const F::InstrOut &i, uint64_t tid) {
    if (!warm_pc_) return tid;
    bool &ww = warp_warm_[i.warp];
    if (uidClass(tid) == IdClass::kInstr) {
      const Cursor &w = cur_[i.warp];
      const Record *r = k_.bySeq(uidSeq(tid));
      const uint64_t b = w.orc < k_.orcs.size() ? boundOf(w.orc) : kNoBound;
      if (r && b != kNoBound && r->seq >= b) ww = true;
    }
    if (i.kind == F::Kind::Branch || i.kind == F::Kind::Jump || i.kind == F::Kind::Ret) {
      const size_t k = size_t(i.tier1) * ccv::prov::kBrCkpts + i.ckpt;
      if (k >= ck_warm_.size()) ck_warm_.resize(k + 1, 1);
      ck_warm_[k] = ww;
    }
    return tid;
  }

  /// The record FET's instruction must be, and its uid. Fails, naming the
  /// difference, when FET fetched something ccv-sim never issued there.
  uint64_t identify(const F::InstrOut &i) {
    Cursor &w = cur_[i.warp];
    if (w.orc >= k_.orcs.size()) {
      k_.fail("fet model: warp %u fetches with no oracle bound", i.warp);
      return makeUid(IdClass::kNone, 0);
    }
    // Past a faulting last record FET fetches on, as a FET that cannot see
    // the fault does, until the fault's kill (FI-10, F15 (17)).
    if (w.wrong && w.redir_epoch >= 0 && i.epoch == unsigned(w.redir_epoch)) w.wrong = false;
    if (!w.wrong && k_.laneFaultFetched(w.orc)) w.wrong = true;
    if (w.wrong) {
      k_.hit(i.fault ? "fet_wrong_fault" : "wrong_path_fetched");
      return makeUid(IdClass::kWrong, uint32_t(warpSeq(w.orc, wrong_seq_++)));
    }
    // Each lane's own next record (TI-881): the host names the uop, its
    // record built from its lanes' records, which it checks are at i.pc.
    const uint64_t tid = k_.laneIdentify(w.orc, i.pc, i.group);
    const Record *rp = tid ? k_.bySeq(uidSeq(tid)) : nullptr;
    if (!rp) return makeUid(IdClass::kNone, 0);
    const Record &r = *rp;
    const unsigned bytes = 2 * (i.len_code + 1);
    F::Kind want = F::Kind::None;
    if (r.kind == "branchpred") want = F::Kind::Branch;
    else if (r.kind == "branch") want = F::Kind::Jump;
    else if (r.kind == "return") want = F::Kind::Ret;
    else if (r.kind == "exit") want = F::Kind::Exit;
    const bool kind_ok = want == F::Kind::None ? i.kind != F::Kind::Branch && i.kind != F::Kind::Jump &&
                                                     i.kind != F::Kind::Ret && i.kind != F::Kind::Exit
                                               : i.kind == want;
    if (r.size != bytes || !kind_ok || r.uops() != i.slots)
      k_.fail("fet model: warp %u fetched %llx for lanes %08x (%u bytes, %s, %u slots); ccv-sim's "
              "seq %llu is %s at %llx (%u bytes, %s, %u slots)",
              i.warp, (unsigned long long)i.pc, i.group, bytes, F::kindName(i.kind), i.slots,
              (unsigned long long)r.seq, r.op.c_str(), (unsigned long long)r.pc, r.size,
              r.kind.c_str(), unsigned(r.uops()));
    // F7: a fault on the right path is a fault ccv-sim ran.
    if (i.fault && r.kind != "fault")
      k_.fail("fet model: warp %u faults fetching %llx; ccv-sim's seq %llu ran %s there", i.warp,
              (unsigned long long)i.pc, (unsigned long long)r.seq, r.op.c_str());
    // A mispredict: FET's path is wrong until the redirect (FET predicts
    // a guarded branch not taken, a jump taken; F5).
    if (want == F::Kind::Branch && ((r.taken != 0 && !i.pred_taken) || (i.pred_taken && r.taken != r.mask))) {
      w.wrong = true;
      w.redir_epoch = -1;
    }
    return tid;
  }

  void work() override {
    const Ch &c = ch();
    F::In in;
    if (has(c.rau_fet, 0)) {
      const Bits m = take(c.rau_fet, 0).payload;
      F::LaunchIn l;
      l.warp = unsigned(get(m, c.rau_fet, "warp_id"));
      l.tier1 = unsigned(get(m, c.rau_fet, "tier1_id"));
      l.asid = unsigned(get(m, c.rau_fet, "asid"));
      l.start_pc = get(m, c.rau_fet, "start_pc");
      l.code_bounds = get(m, c.rau_fet, "code_bounds");
      l.live = uint32_t(get(m, c.rau_fet, "live_mask"));
      // Check side: the cursor starts at the oracle the host bound.
      warp_warm_[l.warp] = false;   // F17 (8): a launch starts before its boundary
      Cursor &w = cur_[l.warp];
      w.orc = k_.orcIdx(l.warp);
      w.wrong = false;
      w.redir_epoch = -1;
      if (w.orc < k_.orcs.size()) k_.laneLaunch(w.orc);
      if (w.orc >= k_.orcs.size() || k_.orcs[w.orc].recs.empty() ||
          k_.orcs[w.orc].recs[0].pc != l.start_pc)
        k_.fail("fet model: warp %u launches at %llx, where ccv-sim never began it", l.warp,
                (unsigned long long)l.start_pc);
      in.launch = l;
    }
    if (has(c.ooe_fet, 0)) {
      const Receiver::Msg m = take(c.ooe_fet, 0);
      F::RedirectIn r;
      r.warp = unsigned(get(m.payload, c.ooe_fet, "warp_id"));
      r.tier1 = unsigned(get(m.payload, c.ooe_fet, "tier1_id"));
      r.ckpt = unsigned(get(m.payload, c.ooe_fet, "checkpoint_id"));
      r.epoch = unsigned(get(m.payload, c.ooe_fet, "fetch_epoch"));
      r.taken = uint32_t(get(m.payload, c.ooe_fet, "taken_mask"));
      r.target = get(m.payload, c.ooe_fet, "target_pc");
      r.epoch_only = get(m.payload, c.ooe_fet, "epoch_only") != 0;
      r.rewind = get(m.payload, c.ooe_fet, "rewind") != 0;
      r.rewind_held = get(m.payload, c.ooe_fet, "rewind_held") != 0;
      r.held_long = get(m.payload, c.ooe_fet, "held_long") != 0;
      r.own_pc = get(m.payload, c.ooe_fet, "own_pc") != 0;
      r.stay = get(m.payload, c.ooe_fet, "stay") != 0;
      if (r.epoch_only && r.rewind) {
        // A beat (check side): the oldest beat's uop is where the warp resumes.
        uint64_t btid = uidClass(m.tid) == IdClass::kInstr ? m.tid : 0;
        if (r.rewind_held) {
          const uint64_t own = r.own_pc ? core_.ownPc(r.warp, r.taken) : r.target;
          if (const uint64_t h = heldBeat(r.warp, r.taken, own - (r.held_long ? 4 : 2))) btid = h;
        }
        rewound_[r.warp] |= r.taken;
        auto b = boundary_.find(r.warp);
        if (btid && (b == boundary_.end() || seqIndex(uidSeq(btid)) < seqIndex(uidSeq(b->second))))
          boundary_[r.warp] = btid;
      }
      if (!r.epoch_only && cur_[r.warp].wrong) cur_[r.warp].redir_epoch = int(r.epoch);   // the wrong path ends
      // OOE squashes the warp's uops younger than the redirecting one, and
      // FET fetches their lanes again: their cursors step back (TI-881).
      if (!r.epoch_only) k_.laneRedirect(uidSeq(m.tid));
      if (!r.epoch_only)
        if (const Record *x = rec(m.tid, "fet"))
          // With no lane taken the target is not FET's: every lane goes to
          // its checkpoint's fall-through (F6; F17 (3), OA 726).
          if ((r.taken != 0 && r.target != x->target) || r.taken != x->taken)
            k_.fail("fet model: seq %llu redirect to %llx for lanes %08x; ccv-sim %llx for %08x",
                    (unsigned long long)x->seq, (unsigned long long)r.target, r.taken,
                    (unsigned long long)x->target, x->taken);
      in.redirect = r;
    }
    for (unsigned s = 0; s != kChans[c.ooe_cred].rate; ++s)
      while (has(c.ooe_cred, s)) {
        const Bits m = take(c.ooe_cred, s).payload;
        const unsigned t = unsigned(get(m, c.ooe_cred, "tier1_id"));
        if (t != s) k_.fail("fet model: a credit return names tier-1 slot %u on slot %u", t, s);
        in.credits.push_back({t, unsigned(get(m, c.ooe_cred, "credit_count")),
                              get(m, c.ooe_cred, "released") != 0});
      }
    for (unsigned s = 0; s != kChans[c.syu_fet].rate; ++s)
      while (has(c.syu_fet, s)) {
        const Bits m = take(c.syu_fet, s).payload;
        in.releases.push_back({unsigned(get(m, c.syu_fet, "warp_id")),
                               uint32_t(get(m, c.syu_fet, "lane_mask"))});
      }
    if (has(c.rau_fet_mig, 0)) {
      const Bits m = take(c.rau_fet_mig, 0).payload;
      in.mig_cmd = F::MigCmdIn{unsigned(get(m, c.rau_fet_mig, "warp_id")),
                               unsigned(get(m, c.rau_fet_mig, "tier1_id")),
                               get(m, c.rau_fet_mig, "direction") != 0,
                               unsigned(get(m, c.rau_fet_mig, "asid")),
                               get(m, c.rau_fet_mig, "code_bounds")};
    }
    uint64_t mig_tid = 0;
    if (std::optional<F::MigState> mst = migReceive(mig_tid)) {   // FA-8 beat adapter
      const F::MigState &st = *mst;
      // Check side: the cursor resumes at the record the identity names,
      // in the oracle the restore bound (WI-26 (1)).
      Cursor &w = cur_[st.warp];
      w.orc = k_.orcIdx(st.warp);
      w.wrong = false;
      w.redir_epoch = -1;
      if (uidClass(mig_tid) == IdClass::kInstr) k_.laneRestore(uidSeq(mig_tid));
      in.mig = st;
    }
    if (kill_) { in.kill = kill_; kill_.reset(); }
    in.pca_free = migFree();   // FA-8 beat adapter: a whole state fits
    if (has(c.ooe_free, 0)) in.ckpt_free = get(take(c.ooe_free, 0).payload, c.ooe_free, "free_mask");
    if (has(c.miu_fet, 0)) in.itlb_refill = get(take(c.miu_fet, 0).payload, c.miu_fet, "itlb_refill");
    if (has(c.mlc_fet, 0)) {
      const Bits m = take(c.mlc_fet, 0).payload;
      F::FillIn f;
      f.req_id = unsigned(get(m, c.mlc_fet, "req_id"));
      const Line l = getLine(m, field(c.mlc_fet, "line_data").lsb);
      f.data.assign(l.begin(), l.end());
      in.fill = f;
    }
    // The link's credits for D, net of what U sends this cycle.
    const unsigned nchan = kChans[c.fet_dec].rate;
    in.link_free.resize(nchan);
    for (unsigned s = 0; s != nchan; ++s)
      in.link_free[s] = credits(c.fet_dec, s) > (core_.sendPending(s) ? 1u : 0u);

    F::Out out;
    core_.step(now_, in, out);

    for (const F::InstrOut &i : out.instrs) {
      if (!can(c.fet_dec, i.chan)) {
        k_.fail("fet model: warp %u's instruction at %llx on slot %u with no link credit", i.warp,
                (unsigned long long)i.pc, i.chan);
        continue;
      }
      Bits f = msgOf(c.fet_dec);
      put(f, c.fet_dec, "warp_id", i.warp);
      put(f, c.fet_dec, "tier1_id", i.tier1);
      put(f, c.fet_dec, "pc", i.pc);
      put(f, c.fet_dec, "instr", i.instr);
      put(f, c.fet_dec, "length", i.len_code);
      put(f, c.fet_dec, "group_mask", i.group);
      put(f, c.fet_dec, "fetch_epoch", i.epoch);
      put(f, c.fet_dec, "checkpoint_id", i.ckpt);
      put(f, c.fet_dec, "pred_taken", i.pred_taken);
      put(f, c.fet_dec, "fetch_fault", i.fault);
      put(f, c.fet_dec, "final_exit", i.final_exit);
      put(f, c.fet_dec, "all_waiting", i.all_waiting);
      send(c.fet_dec, i.chan, f, markWarm(i, identify(i)));
      if (!k_.fetched) { k_.fetched = true; k_.first_fetch = now_; }
    }
    if (out.itlb) {
      Bits r = msgOf(c.fet_miu);
      put(r, c.fet_miu, "virtual_page", out.itlb->vpage);
      itlbs_.push_back({0, r, makeUid(IdClass::kTxn, g_unowned_txn++)});
    }
    if (out.ifill) {
      Bits r = msgOf(c.fet_mlc);
      put(r, c.fet_mlc, "req_id", out.ifill->req_id);
      put(r, c.fet_mlc, "phys_addr", out.ifill->pa);
      fills_.push_back({0, r, makeUid(IdClass::kTxn, g_unowned_txn++)});
    }
    if (out.pca_mig) {
      // A demotion's state to PCA (IS-17), as beats (the FA-8 adapter).
      const F::MigState &st = *out.pca_mig;
      Cursor &w = cur_[st.warp];
      if (w.orc < k_.orcs.size()) {
        k_.parked[w.orc].rewound = rewound_[st.warp] == ~0u;
        if (k_.parked[w.orc].rewound) k_.hit("rewound");
      }
      auto b = boundary_.find(st.warp);
      const uint64_t at = b != boundary_.end() ? b->second : cursorUid(st.warp);
      migQueue(st, at);   // FA-8 beat adapter
      boundary_.erase(st.warp);
      rewound_.erase(st.warp);
    }
    migSend();   // FA-8 beat adapter
    if (!itlbs_.empty() && can(c.fet_miu, 0)) {
      send(c.fet_miu, 0, itlbs_.front().msg, itlbs_.front().tid);
      itlbs_.pop_front();
    }
    if (!fills_.empty() && can(c.fet_mlc, 0)) {
      send(c.fet_mlc, 0, fills_.front().msg, fills_.front().tid);
      fills_.pop_front();
    }
  }
};

} // namespace

/// The model symbol makeFet (kernel.cpp) links weakly (FI-7 (3)).
std::unique_ptr<Block> makeFetModel(int inst, Kernel &k) {
  return std::make_unique<FetModel>(inst, k);
}

} // namespace skel
} // namespace ccv
