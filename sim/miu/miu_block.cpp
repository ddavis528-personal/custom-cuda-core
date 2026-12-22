//===-- miu_block.cpp - the MIU model at the swap boundary ----------------===//
//
// MI's cycle-accurate model of the MIU (docs/miu-impl.md; MIU tab of the
// per-block specs, pinned at docs/design-snapshots/miu-spec.md). It reads
// only MIU's own receivers and writes only its own senders (stub.h); the
// oracle is consulted for checks, never for decisions.
//
// It starts as the stub's function (class Miu in sim/skel/kernel.cpp: the
// address forms, faults, windows, SPM and atomic passes, the st.pred drain,
// hints, replay, orphans and every control hook), and takes MA's Phase 1
// timing and structures in place of the stub's, step by step, each step run
// against every kernel and control. CCV_MIU_IMPL=model selects it (TI's
// makeMiu, MI-1); the stub stays the default until M0.
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "miu_res.h"
#include "miu_ids.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <list>
#include <unordered_map>
#include <map>
#include <memory>
#include <set>
#include <tuple>
#include <vector>

namespace ccv {
namespace skel {
namespace {

// AR 362, AR 364: ccv_miu_dcu_req's set-index lead, the lookup's physical
// address bits [log2 line + CCV_W_DCU_SET - 1 : log2 line] (as kernel.cpp's).
inline uint64_t indexLeadSet(uint64_t pa) {
  static_assert((1u << 7) == kLine, "a line is 128 bytes");
  return (pa >> 7) & ((uint64_t(1) << ccv::prov::kWDcuSet) - 1);
}

/// Whether a channel carries a field (a provisional one, read or sent only
/// where the schema has it), as ooe_block.cpp's.
bool hasField(unsigned chan, const char *n) {
  const ChanDesc &cd = kChans[chan];
  for (unsigned f = 0; f != cd.nfields; ++f)
    if (!std::strcmp(cd.fields[f].name, n)) return true;
  return false;
}

class MiuModel : public Stub {
public:
  MiuModel(int inst, Kernel &k)
      : Stub(inst, k), ids_(field(ch().miu_dcu, "req_id").width, kChans[ch().miu_dcu].rate, ccv::kMiuDcuIds, "CCV_MIU_DCU_IDS"), spm_ids_(ch().miu_spm) {
    ids_.borrow = envOn("CCV_MIU_IDS_BORROW");
  }
  const char *kind() const override { return "miu"; }
  ~MiuModel() override {
    if (!pbins_) return;
    std::fprintf(stderr, "MIUBINS");
    for (const char *n : {"credit_hold_other_bank", "slot_guar_held", "dcu_id_quarter_empty", "dcu_id_drop_held",
                          "l0_lookup", "l0_miss", "l0_refill_wait", "shared_neg_fault",
                          "miu_memop_rec_full", "pass_merged", "pass_room_hold", "pass_way1_drop", "pass_way1_sent", "s1_bypass", "pass_slot_hold", "pick_page_held", "pass_first_dropped", "pass_ra28_yield",
                          "pass_rcu_nocredit", "pass_a1_fp_hold", "pass_ecc_retry", "late_promised", "late_promise_refused", "late_cmpl_sent", "late_cmpl_thr_wait", "rsp_id_at_r2", "rsp_r2_hit",
                          "rec_passes_1", "rec_passes_2", "rec_passes_3_4", "rec_passes_5_8",
                          "rec_passes_9_up", "rec_b2b_pick", "rec_hash_defer", "safe_sent", "safe_yield", "discard_spares_safe", "ready_held_spared", "spared_per_discard_peak", "ready_spared_wait_peak", "replay_peak",
                          "mlc_miss_loads", "mlc_miss_multiline", "name_kept_partial",
                          "credit_at_record", "reask_after_free", "rec_alloc_2up", "pass_gate_hold", "discard_whole", "drain_same_uid", "drain_bit_rise", "fence_immediate",
                          "orphan_kill", "ready_nondemote", "ue_second_orphan", "ce_second_answer", "ue_on_ce_second", "ue_second_hit", "spm_empty", "discard_addr_pending",
                          "rec_a1_cycles", "rec_presel_short", "kill_free_unstarted", "kill_free_atomic",
                          "kill_free_store", "kill_free_inflight", "discard_after_kill", "retire_after_kill",
                          "kill_answer_late", "kill_flight_void", "kill_a3_accepted", "kill_keeps_held_atomic", "kill_a3_void", "kill_runs_atomic", "kill_free_noaddr", "kill_addr_late", "kill_noaddr_reused"}) {
      const auto it = pbin_.find(n);
      std::fprintf(stderr, " %s=%llu", n, (unsigned long long)(it == pbin_.end() ? 0 : it->second));
    }
    std::fprintf(stderr, " discard_replay_peak=%llu kill_quiesce_peak=%llu drain_count_peak=%u kill_flight_peak=%llu kill_cmpl_peak=%llu ready_owed_peak=%u",
                 (unsigned long long)disc_peak_, (unsigned long long)kq_peak_, dpeak_,
                 (unsigned long long)kf_peak_, (unsigned long long)kc_peak_, ro_peak_);
    // late_pass_lat (OA 547): a record's fill write to its completion;
    // miss_fill_lat, an unrecorded miss's (hinted, or completed as a miss).
    for (const auto &[n, l] : {std::pair<const char *, const Lat &>{"late_pass_lat", lat_rec_},
                               {"miss_fill_lat", lat_miss_}, {"ans_cmpl_lat", lat_ans_},
                               {"yield_repick_lat", lat_yield_}})
      std::fprintf(stderr, " %s_n=%llu %s_mean=%.2f %s_max=%llu", n, (unsigned long long)l.n, n,
                   l.n ? double(l.sum) / double(l.n) : 0.0, n, (unsigned long long)l.max);
    // MI-100 (20) (WA-24 (20)): discard to ready, kill_valid to kill_ack,
    // and the most orphans one warp had out at once.
    for (const auto &[n, l] : {std::pair<const char *, const Lat &>{"ready_lat", lat_ready_},
                               {"kill_ack", lat_kack_}})
      std::fprintf(stderr, " %s_n=%llu %s_mean=%.2f %s_max=%llu", n, (unsigned long long)l.n, n,
                   l.n ? double(l.sum) / double(l.n) : 0.0, n, (unsigned long long)l.max);
    std::fprintf(stderr, " orphan_peak=%u", orphan_peak_);
    std::fprintf(stderr, " reask_q_hw=%llu\n", (unsigned long long)reask_hw_);
  }

private:
  struct FillAt { uint64_t at = 0; bool rec = false; };
  std::map<uint64_t, FillAt> fill_at_;   ///< by load tid: its last fill write
  struct Lat { uint64_t n = 0, sum = 0, max = 0; };
  Lat lat_rec_, lat_miss_, lat_ans_, lat_yield_, lat_ready_;
  mutable Lat lat_kack_;   ///< kill_valid to kill_ack (killQuiet is const)
  static void addLat(Lat &l, uint64_t d) { ++l.n; l.sum += d; l.max = std::max(l.max, d); }
  /// MI-100 (20): each warp's owed readies' discard cycles, oldest first.
  std::map<unsigned, std::deque<uint64_t>> ready_disc_;
  unsigned orphan_peak_ = 0;
  /// MI-100 (19) (WA-24 (19)): each orphan's discard cycle, by its req_id
  /// (DCU's, then SPM's); its count must be home within 2 x CCV_P_TIMEOUT_MEM.
  std::map<unsigned, uint64_t> orphan_at_, spm_orphan_at_;
  /// MI-100 (16): CCV_MIU_ORPHAN_TRACE=<file> writes "cycle warp count" at
  /// every change of a warp's orphan count.
  std::FILE *otrace_ = [] {
    const char *f = std::getenv("CCV_MIU_ORPHAN_TRACE");
    return f && *f ? std::fopen(f, "w") : nullptr;
  }();
  void orphanTrace(unsigned w) {
    if (otrace_) std::fprintf(otrace_, "%llu %u %u\n", (unsigned long long)now_, w, orphans_[w]);
    orphan_peak_ = std::max(orphan_peak_, orphans_[w]);
  }
  uint64_t reask_hw_ = 0;   ///< MI-85: most passes awaiting a re-ask at once
  std::map<uint64_t, uint64_t> ans_at_;  ///< by record tid: its last line's DCU answer
  /// discarded: a bulk discard covered it before its address came, so the
  /// address ends it with a replay completion (TI-21).
  struct Memop { unsigned slot; Bits msg; uint64_t at; uint64_t tid; bool discarded = false; uint64_t disc_at = 0; };
  struct Addr { unsigned slot; Bits msg; uint64_t tid; };
  /// Path A (OA 528; MI-62): a memop is named by its rob_tag and its RS_MIU
  /// row, unique while the load holds the row, until its fill, so a rob_tag
  /// OOE reuses under early retirement names a new memop. Every table here
  /// is keyed by memKey; the ports carry robOf of it and rs_idx apart.
  static unsigned memKey(unsigned rob_tag, unsigned rs_idx) { return rs_idx << 16 | rob_tag; }
  static unsigned robOf(unsigned key) { return key & 0xffffu; }
  struct LineReq {
    uint64_t line; Line data{}; std::array<bool, kLine> mask{}; uint16_t sub;
    bool sent = false;               ///< its request has gone to DCU
    uint64_t room_at = 0;            ///< MA 670 (1a): a pair's way 1 dropped for room, asked again from here
    /// A record's pass (MIU spec rev 260, slice 2; MI-60): answered at
    /// ans_at under req_id rid, its data out at ans_at + kPassDelay or
    /// dropped and asked again; dsent once its data has gone.
    bool answered = false, dsent = false;
    uint64_t ans_at = 0;
    unsigned rid = 0;
    /// RA-28 (a), MI-80 (MA rev 308): its pass yielded at yield_at and is
    /// owed a new request (the forward-progress check, kYieldRepickMax).
    bool yielded = false;
    uint64_t yield_at = 0;
    /// MA-71 (MA rev 524): the cycles the RA-28 (a) and MI-85 bounds count,
    /// those in which the line's bank has a request credit.
    uint64_t yield_n = 0, reask_n = 0;
    uint64_t a1_hold_from = 0;       ///< MI-168 pricing: first cycle the A1 gate held it
    /// MI-85: dropped after DCU answered (a yield or no miu_rcu credit) and
    /// not yet asked again: what a re-ask queue by req_id would hold.
    bool reask = false;
    uint64_t reask_at = 0;           ///< when it was dropped (the progress bound)
  };
  struct Job {
    bool store = false;
    unsigned tag = 0, memop_slot = 0, addr_slot = 0, warp = 0;
    unsigned phys_dst = 0, phys_pred = 0;   ///< echoed on miu_rcu_data
    unsigned rs_idx = 0;                    ///< echoed on miu_ooe_cmpl (OA-23)
    unsigned dst_pos = 0, chw = 0;          ///< likewise: the slice a load writes
    uint32_t active = 0;             ///< lanes that may access memory
    uint64_t tid = 0;
    std::array<uint64_t, kLanes> addr{};
    std::vector<LineReq> lines;
    unsigned next = 0, back = 0;     ///< lines requested / answered
    /// The first pass (MA-4): each lane group's deduplicated leader line on
    /// the group's slot of the footprint, (slot, index into lines), sent at
    /// H+1. Empty for what has none (stores, atomics, SPM, drains).
    std::vector<std::pair<unsigned, unsigned>> fp;
    uint64_t h = 0;                  ///< its A1 cycle
    uint64_t issue_at = 0;           ///< the memop's arrival, for the no-hit's cycle
    bool first = false;              ///< its first pass is still to go
    std::map<uint64_t, Line> got;
    bool global = false;             ///< .global: the L1 contract applies
    bool hit = true;                 ///< every line hit in DCU
    int first_hit = -1;              ///< MI-170 pricing: its first pass's answers hit (1), one missed (0), none yet (-1)
    bool any_hit = false;            ///< MI-170 pricing: some answer of its lines hit
    bool mlc_miss = false;           ///< some line's fill missed MLC
    uint64_t due = 0;                ///< a global load's L1-contract cycle
    uint64_t serial = 0;             ///< names it to the DCU responses
    uint64_t promised = 0;           ///< a hinted completion's launch cycle, or 0 (OA-23)
    bool moot = false;               ///< a kill supplied lines DCU still owed: its data is moot
    bool frame = false;              ///< its lanes span windows: O-30 frames (AR-23)
    bool entry = false;              ///< a store holding its MQ entry until it drains
    bool walk = false;               ///< the walker's PTE read, not a memop
    /// A record (MIU spec rev 260, slice 2): a load off the hit path, its
    /// lines asked again from all-unsent, each line's lanes written to RCU
    /// as their own pass, the completion after the last.
    bool rec = false;
    int rid = -1;                    ///< its in-flight record's number (MA rev 338)
    unsigned dsent = 0, npass = 0;   ///< lines whose data has gone; requests made
    uint64_t last_data = 0;          ///< the cycle of its last pass's data
    uint64_t last_req = 0;           ///< a record's last line request
    uint64_t last_any = 0;           ///< any job's last line request (A2's launch)
    bool any_req = false;
    unsigned last_idx = 0;           ///< the line that request asked
    uint64_t rq_at = ~uint64_t(0);   ///< the cycle of its last ask (MA 627: up to rec_cap_ a cycle)
    unsigned rq_n = 0;               ///< lines it asked in that cycle
    bool cmpl_sent = false;          ///< control data-after: completed ahead of its last pass
    /// MA-4's eligibility lost from the address alone (lane group, page,
    /// bank): never an L1 hit, and MIU says so early with a no-hit (AR 356).
    bool inelig = false;
    /// A predicate transfer (TI-36): one word at lane 0's address. A store
    /// carries its predicate's word, merged into memory's after commit.
    bool pxfer = false;
    unsigned bytes = 4;              ///< per lane: the transfer
    unsigned xsize = 0;              ///< O-80's xfer_size, from the memop
    bool xsigned = false;            ///< and xfer_signed
    uint32_t pdata = 0;
    unsigned rmw = 0;                ///< a predicate store's drain: 1 reading, 2 writing
    unsigned atom = 0;               ///< an atomic's pass (AR-21): 1 its read, 3 its write
    /// .shared (TI's rev 230): SPM's, in passes of at most one word a bank,
    /// not DCU's lines. addr is the CTA-relative offset ccv-sim names, and
    /// paddr SPM's byte address. lines still name what it touches, keyed
    /// apart from .global's (kSpmKey), for the ordering checks.
    bool spm = false;
    struct Pass {
      std::array<uint16_t, ccv::kSpmBanks> word{};
      std::array<bool, ccv::kSpmBanks> used{};
      Line data{};
      std::array<bool, kLine> mask{};
    };
    std::vector<Pass> passes;
    std::array<uint8_t, kLanes> lane_pass{};
    std::array<uint64_t, kLanes> paddr{};
    unsigned pnext = 0, pback = 0;   ///< passes sent / answered
  };
  static_assert(kLine == 4 * ccv::kSpmBanks, "an SPM pass is a line's bytes, a word a bank");
  static constexpr uint64_t kSpmKey = uint64_t(1) << 63;
  /// The line a lane's access lies in, and its byte there: SPM's, keyed
  /// apart, for .shared.
  static uint64_t keyOf(const Job &j, unsigned l) {
    return j.spm ? kSpmKey | (j.paddr[l] / kLine * kLine) : j.addr[l] / kLine * kLine;
  }
  static unsigned offOf(const Job &j, unsigned l) {
    return unsigned((j.spm ? j.paddr[l] : j.addr[l]) % kLine);
  }
  /// A predicate transfer's oracle access: the uop's word, its sub-th of
  /// the instruction's, ascending (TI-36).
  static const MemAcc *xferAcc(const Record *r, uint64_t tid) {
    return r && uidSub(tid) < r->mem.size() ? &r->mem[uidSub(tid)] : nullptr;
  }
  /// A hit's completion and data, held for the contract cycle.
  struct Timed { uint64_t at; Q data, cmpl; bool data_only = false; };
  std::vector<Timed> held_;   ///< ineligible loads' completions, held past the contract (MA-4)
  /// L1 hits queued for their data's cycle, CCV_LAT_L1_ECC ahead of the
  /// completion's contract (AR 368). A line with a non-zero syndrome never
  /// gets here: its answer is withheld for DCU's second (DI-134).
  std::deque<Timed> timed_;

  std::map<unsigned, Memop> memop_;
  std::map<unsigned, Addr> addr_;
  std::map<unsigned, Addr> addr_wait_;   ///< by rob_tag: addresses ahead of their memop
  /// Each CTA slot's .shared region in SPM, its first and last bytes, from
  /// RAU; SPM's requests in flight, by req_id, their job and pass; and the
  /// ones a bulk discard abandoned, by req_id, their warp (TI-21).
  std::map<unsigned, std::pair<uint64_t, uint64_t>> spm_;
  IdPool spm_ids_;
  std::map<unsigned, std::pair<uint64_t, unsigned>> spm_out_;
  std::map<unsigned, unsigned> spm_orphan_;
  /// F-RO's .const range by CTA slot, [base, limit), from RAU (TI-26).
  std::map<unsigned, std::pair<uint64_t, uint64_t>> ro_;
  /// The lanes of a store F-RO refuses (AR's responses TI-26): any lane
  /// whose four bytes touch the launch window (address bits [47:16] equal
  /// to 2, the whole window) or the CTA's .const range. Compared on the
  /// effective address, which this MIU never maps. no-ro drops the check.
  uint32_t roLanes(const Job &j, unsigned cta) const {
    if ((!j.store && !j.atom) || !j.global || k_.brk == "no-ro") return 0;   // an atomic writes
    const auto r = ro_.find(cta);
    const uint64_t base = r == ro_.end() ? 0 : r->second.first;
    const uint64_t limit = r == ro_.end() ? 0 : r->second.second;
    uint32_t ro = 0;
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!(j.active >> l & 1u)) continue;
      const uint64_t a = j.addr[l];
      const bool launch = (a >> 16) == 2 || ((a + 3) >> 16) == 2;
      const bool cnst = a < limit && a + 4 > base;
      if (launch || cnst) ro |= 1u << l;
    }
    return ro;
  }
  /// The launch-slot windows (TI-31, AR's response): by CTA slot, the
  /// sixteen 32-bit words at launch_block_addr + 32 + 8k and their valid
  /// bits. Filled a line at a time on first use; cleared on the slot's
  /// rau_miu_cta and on a kill.
  /// gen counts the clears: a fill sent before one lands nothing.
  /// Entry kLocalBase is O-69's local_base, the word at byte 24 (IS-19).
  /// For the check that a CTA slot names one CTA: each slot's CTA and each
  /// CTA's slot, with the warp first seen naming it.
  std::map<unsigned, std::pair<unsigned, unsigned>> slot_cta_, cta_slot_;
  struct Windows {
    uint64_t block = 0;
    std::array<uint32_t, 17> w{};
    uint32_t valid = 0;
    unsigned gen = 0;
    void clear() { valid = 0; ++gen; }
  };
  std::map<unsigned, Windows> win_;
  /// Each memop's ROB row (OI-85), echoed on its completion.
  std::map<unsigned, unsigned> cmpl_row_;
  /// Each CTA slot's local_base, from its ccv_rau_miu_cta (TI-47).
  std::map<unsigned, uint64_t> lbase_;
  /// A window fill's request to DCU, by req_id: its CTA slot and line, and
  /// the table's gen when it was sent.
  struct Fill { unsigned cta; uint64_t line; unsigned gen; };
  std::map<unsigned, Fill> fills_;
  /// Memops that waited on a fill: an L1 miss, whatever DCU says.
  std::set<unsigned> win_miss_;
  static constexpr unsigned kLocalBase = 16;
  static uint64_t slotAddr(const Windows &t, unsigned k) {
    return k == kLocalBase ? t.block + 24 : t.block + 32 + 8 * k;
  }
  /// Every slot of `t` in `line`, filled from it.
  static void fillWindows(Windows &t, uint64_t line, const Line &d) {
    for (unsigned k = 0; k != 17; ++k) {
      const uint64_t a = slotAddr(t, k);
      if (a / kLine * kLine != line) continue;
      uint32_t v = 0;
      for (unsigned b = 0; b != 4; ++b) v |= uint32_t(d[a % kLine + b]) << (8 * b);
      t.w[k] = v;
      t.valid |= 1u << k;
    }
  }
  // CCV_MIU_KILL_QUIESCE (MA-59 (a), MA-62), TI's param: 2 x
  // CCV_P_TIMEOUT_MEM (a killed atomic past A1 ends its pass, a read and a
  // write) + CCV_MIU_KILL_CMPL_BOUND (every other masked memop completed
  // from the landing). The ack no longer waits for committed stores (the
  // drain level carries them). Read from the param (WA re:MI-149), no
  // longer derived here with MA-59's discard term (4,113).
  static constexpr uint64_t kKillQuiesce = ccv::prov::kMiuKillQuiesce;
  /// CCV_LAT_MEMOP_KILL_FLIGHT (MA-61; MA rev 361): cycles from kill_valid
  /// at MIU before the ack may go (KillFlight, miu_res.h, unit-tested with
  /// its one-short control). Read from the environment until TI's derive
  /// lands (TI-694); the OOE stop bound is OA's. kill_flight_peak reports
  /// the latest voided arrival seen.
  mutable miu::KillFlight kflight_{[] {
    const char *e = std::getenv("CCV_LAT_MEMOP_KILL_FLIGHT");
    return e ? std::strtoull(e, nullptr, 0) : 8ull;
  }()};
  /// kill_ack's crossing to RAU: the kill fabric's one flop, no repeater
  /// (TI-700, TI-698 I1).
  static constexpr uint64_t kKillAckLat = 1;
  /// CCV_LAT_READY_ACK_GAP (MA rev 374): max(0, lat(ccv_miu_rau_ready) -
  /// lat(kill_ack to RAU)), 1 today; from the environment until TI derives
  /// it (TI-700).
  uint64_t readyAckGap() const {
    if (const char *e = std::getenv("CCV_LAT_READY_ACK_GAP")) return std::strtoull(e, nullptr, 0);
    return miu::readyAckGap(crossing(ch().miu_ready), kKillAckLat);
  }
  /// MIU is quiet for a kill once it holds nothing for the killed warps
  /// (MA-59 (a); WA-24 (15): a partial kill's survivors may keep it busy):
  /// no memop of theirs unstarted or in flight, no atomic, no uncommitted
  /// store, nothing queued to OOE or RCU on their behalf. Their committed
  /// stores drain on, counted in the drain level, not here.
  bool holdsFor(uint32_t mask) const {
    const Ch &c = ch();
    auto in = [&](unsigned w) { return (mask >> (w & 31) & 1u) != 0; };
    auto tidIn = [&](uint64_t tid) {
      const auto t = tid_warp_.find(tid);
      return t != tid_warp_.end() && in(t->second);
    };
    for (unsigned tag : order_) {
      const auto mo = memop_.find(tag);
      if (mo != memop_.end() && in(unsigned(get(mo->second.msg, c.ooe_miu, "warp_id")))) return true;
    }
    for (const Job &j : jobs_)
      if (!j.walk && !j.store && in(j.warp)) return true;
    for (const auto &a : atom_) if (in(a.second.warp)) return true;
    // OA 598, MA rev 367 (MI-108): the ack waits for the A3 OOE still sends
    // for an A1 the kill ended unstarted (no read ran, so it writes
    // nothing). kill-a3-void: it does not, and the A3 lands after the ack.
    if (!ctl("kill-a3-void"))
      for (const auto &a : a3_void_) if (in(a.second)) return true;
    for (const auto &st : stores_) if (in(st.second.warp)) return true;
    for (const Q &q : to_ooe_) if (tidIn(q.tid)) return true;
    for (const Q &q : to_rcu_) if (tidIn(q.tid)) return true;
    for (const Timed &t : timed_) if (tidIn(t.cmpl.tid) || tidIn(t.data.tid)) return true;
    for (const Timed &t : held_) if (tidIn(t.cmpl.tid) || tidIn(t.data.tid)) return true;
    for (const Hint &h : hints_) if (tidIn(h.q.tid)) return true;
    for (const auto &f : late_faults_) if (tidIn(f.second.tid)) return true;
    for (unsigned w = 0; w != 32; ++w)
      if (in(w) && (rdy_.owed(w) || orphans_.count(w) && orphans_.at(w))) return true;
    return false;
  }
  /// kill_valid to kill_ack within CCV_MIU_KILL_QUIESCE (MA-59), from the
  /// oldest kill not yet acked. The ack leaves on the cycle MIU is quiet,
  /// and ends the kill's mask (kmask_). kill-hold-ack: holds the first ack
  /// one cycle past the bound. kill-waits-stores: the ack waits for
  /// committed stores too, as MA-57 had it.
  bool killQuiet(uint32_t) const override {
    const bool q = ctl("kill-waits-stores") ? !busy() : !holdsFor(kmask_);
    if (!q || kq_start_ == UINT64_MAX) return q;
    const uint64_t d = now_ - kq_start_;
    // MA-61: the ack waits out the OOE-to-MIU flight, so every memop OOE
    // sent before it saw the kill lands under the mask and is voided.
    // ack-before-flight: as before MA-61, the ack at quiet alone and no
    // arrival voided, so a memop sent before OOE saw the kill lands after
    // the ack and MA-55's check must fire.
    // MA rev 374 (re TI-700): and no sooner than CCV_LAT_READY_ACK_GAP after
    // the landing, so no ready for a killed warp lands at RAU after the ack.
    // ready-after-ack: a ready for a killed warp sent at the kill, and the
    // ack with no floor. At the flight alone it cannot fail today (the
    // flight, 8, is past the gap, 1); the unit test's negative covers a
    // flight under the gap (miu_test.cpp readyGap).
    const bool flown = ctl("ready-after-ack") || kflight_.mayAck(now_);
    if (!flown && !ctl("ack-before-flight")) return false;
    if (!kq_hold_done_ && ctl("kill-hold-ack")) {
      if (d <= kKillQuiesce) return false;
      kq_hold_done_ = true;
    }
    k_.peak("kill_quiesce_peak", d);
    kq_peak_ = std::max(kq_peak_, d);
    addLat(lat_kack_, d);
    if (d > kKillQuiesce)
      k_.fail("miu: kill_ack %llu cycles after kill_valid, past CCV_MIU_KILL_QUIESCE %llu (MA-59)",
              (unsigned long long)d, (unsigned long long)kKillQuiesce);
    // MA rev 374: no ready MIU sent for a killed warp lands at RAU after
    // this ack (RAU asserts the same at its end).
    for (unsigned w = 0; w != 32; ++w)
      if ((kmask_ >> w & 1u) && ready_at_.count(w) &&
          miu::readyAfterAck(ready_at_.at(w), crossing(ch().miu_ready), now_, kKillAckLat))
        k_.fail("miu: warp %u's ready (sent cycle %llu) lands at RAU after the kill's ack (cycle %llu; MA rev 374)",
                w, (unsigned long long)ready_at_.at(w), (unsigned long long)now_);
    kq_start_ = UINT64_MAX;
    kflight_.ack();
    kmask_ = 0;
    return q;
  }

  /// MA-59: a kill frees each killed warp's uncommitted memops as it lands.
  /// One not started completes now: with status replay, or an atomic's read
  /// still before A1 with its pass ended (more 0), as a fence completes;
  /// one whose address is on its way, when it lands (the discard's rule).
  /// A load in flight is replayed, its requests' answers dropped (an id
  /// only, kill_drop_); one sent safe or promised completes on its own path
  /// (OA 528; the hint's promise). An uncommitted store frees its entry,
  /// and a later retire or discard of it is a no-op. An atomic between
  /// passes ends; one in its pass finishes it (OA 436).
  void killFree(uint32_t mask) {
    const size_t queued = to_ooe_.size();
    killFreeQ(mask);
    // MA-62: every completion the kill queued is a kill completion, sent
    // ahead of live ones from its landing (kill_cmpl_at_).
    for (size_t i = queued; i < to_ooe_.size(); ++i) kill_cmpl_at_[to_ooe_[i].tid] = now_;
  }
  void killFreeQ(uint32_t mask) {
    const Ch &c = ch();
    auto in = [&](unsigned w) { return (mask >> (w & 31) & 1u) != 0; };
    std::vector<unsigned> now;
    for (unsigned tag : order_) {
      Memop &mo = memop_[tag];
      if (!in(unsigned(get(mo.msg, c.ooe_miu, "warp_id")))) continue;
      const unsigned amop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
      if (amop == kMemAtomicWrite) continue;   // its A1 went: the pass ends with it
      // kill-a1-runs (OA 598's reading, tried for MI-108): an unstarted
      // atomic read runs as a pass in flight; its read then leaves after the
      // landing, which kill-read-silent (MA-61) catches.
      if (amop == kMemAtomicRead && ctl("kill-a1-runs")) { pbin("kill_runs_atomic"); continue; }
      // OA 596 (OI-306): every memop of a killed warp completes now,
      // whatever its state, with no data: one whose address has not come
      // replays at once, and its address, if one still comes, is dropped
      // (kill_noaddr_). kill-waits-address: it waits for its address, as
      // before, so a memop whose address never comes holds the kill.
      if (addr_.count(tag) || amop == kMemAtomicRead) now.push_back(tag);
      else if (ctl("kill-waits-address")) { mo.discarded = true; mo.disc_at = now_; }
      else { kill_late_.kill(robOf(tag), uidSeq(mo.tid)); pbin("kill_free_noaddr"); now.push_back(tag); }
    }
    for (unsigned tag : now) {
      Memop mo = memop_[tag];
      const unsigned amop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
      disc_at_[mo.tid] = now_;
      if (amop != kMemAtomicRead) {
        // read-after-kill (MA-61's control): a freed load runs on, and its
        // read leaves after the landing, which kill-read-silent must catch.
        if (ctl("read-after-kill")) continue;
        addr_.erase(tag);
        // kill-drops-store-cmpl (OA 596's control): a killed store not yet
        // completed is freed with no completion, so OOE's entry waits on.
        if ((amop == kMemStore || amop == kMemPredStore) && ctl("kill-drops-store-cmpl")) {
          drainDown(mo.tid);
          order_.erase(std::find(order_.begin(), order_.end(), tag));
          tried_.erase(tag); memop_.erase(tag); win_miss_.erase(tag); lost_.erase(tag);
          continue;
        }
        replay(tag, mo); pbin("kill_free_unstarted"); continue;
      }
      Job f;
      f.tag = tag;
      f.memop_slot = mo.slot;
      f.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
      f.tid = mo.tid;
      Bits m = cmpl(f);
      put(m, c.miu_ooe, "more", 0);
      to_ooe_.push_back({f.memop_slot, m, f.tid});
      atom_.erase(robOf(tag));
      // OOE takes the A1's completion as the pass's read and sends its A3
      // still, with the pass already ended: kill_a3_void takes it.
      a3_void_[robOf(tag)] = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
      drainDown(atomKey(robOf(tag)));
      order_.erase(std::find(order_.begin(), order_.end(), tag));
      tried_.erase(tag);
      memop_.erase(tag);
      addr_.erase(tag);
      win_miss_.erase(tag);
      lost_.erase(tag);
      pbin("kill_free_atomic");
    }
    // An atomic between passes: OOE starts no further pass (kill_stops).
    for (auto it = atom_.begin(); it != atom_.end();) {
      bool live = false;
      for (const Job &j : jobs_) live = live || (j.atom && robOf(j.tag) == it->first);
      for (unsigned tag : order_) live = live || robOf(tag) == it->first;
      // A pass in flight (its A1 answered, its lines held) waits for its A3,
      // which OOE sent before it saw the kill: accepted, and the ack waits
      // for it (OA 594, MA rev 360). kill-ends-held-atomic (MA rev 362):
      // the kill ends it too, as before, and its A3 finds no pass.
      if (in(it->second.warp) && !live && !it->second.held.empty())
        pbin("kill_keeps_held_atomic");
      if (in(it->second.warp) && !live &&
          (it->second.held.empty() || ctl("kill-ends-held-atomic"))) {
        pbin("kill_free_atomic");
        drainDown(atomKey(it->first));
        it = atom_.erase(it);
      }
      else ++it;
    }
    for (auto it = stores_.begin(); it != stores_.end();)
      if (in(it->second.warp)) {
        storeGone(it->second);
        kill_freed_.insert(robOf(it->first));
        pbin("kill_free_store");
        it = stores_.erase(it);
      } else {
        ++it;
      }
    for (auto it = jobs_.begin(); it != jobs_.end();) {
      Job &j = *it;
      if (j.walk || j.store || j.atom || !in(j.warp) || j.promised || safe_.count(j.tag) ||
          ctl("read-after-kill")) { ++it; continue; }
      for (auto o = outstanding_.begin(); o != outstanding_.end();)
        if (o->second.first == j.serial) { kill_drop_.insert(o->first); o = outstanding_.erase(o); }
        else ++o;
      for (auto o = spm_out_.begin(); o != spm_out_.end();)
        if (o->second.first == j.serial) { spm_kill_drop_.insert(o->first); o = spm_out_.erase(o); }
        else ++o;
      if (k_.brk != "drop-replay") to_ooe_.push_back({j.memop_slot, replayMsg(j.tag, j.rs_idx), j.tid});
      disc_at_[j.tid] = now_;
      pbin("kill_free_inflight");
      it = jobs_.erase(it);
    }
    // OA 596's assertion: after its kill completions a killed warp holds no
    // memop at MIU but an atomic pass's A3 (OA 594, MI-106).
    if (!ctl("read-after-kill") && !ctl("kill-waits-address"))
      for (unsigned tag : order_) {
        const auto mo = memop_.find(tag);
        if (mo == memop_.end() || !in(unsigned(get(mo->second.msg, c.ooe_miu, "warp_id")))) continue;
        const unsigned op = unsigned(get(mo->second.msg, c.ooe_miu, "mem_op"));
        if (op == kMemAtomicWrite || op == kMemAtomicRead) continue;   // a pass in flight (OA 598)
        k_.fail("miu: killed warp %u still holds memop rob tag %u after its kill completions (OA 596)",
                unsigned(get(mo->second.msg, c.ooe_miu, "warp_id")), robOf(tag));
      }
  }

  void onKill(uint32_t mask, unsigned) override {
    if (kq_start_ == UINT64_MAX) kq_start_ = now_ - 1;   // kill_valid leads the mask
    kflight_.kill(now_ - 1);
    kflight_.gap(readyAckGap());
    for (auto &t : win_) t.second.clear();
    // OA 436 (TI-485 (5)(a), MA rev 104): MIU completes every memop of a
    // killed warp. A killed warp's atomic keeps its pass and its hold until
    // its write step, whose completion ends it (more 0) and lets the hold
    // go (atomDone); none starts a further pass (OOE's kill_stops).
    // Control kill-drop-atomic: the kill drops the atomic, as before, and
    // its write then finds no read.
    if (k_.brk == "kill-drop-atomic")
      for (auto it = atom_.begin(); it != atom_.end();)
        it = mask >> (it->second.warp & 31) & 1u ? atom_.erase(it) : std::next(it);
    killed_ |= mask;
    // MA-55 (WA-13 (3)): a kill clears each killed warp's orphan count, with
    // no ready, and an orphan's answer after it frees its id only.
    // kill-keeps-orphans: the count and the wait stand, as before MA-55.
    for (unsigned w = 0; w != 32; ++w) {
      if (!(mask >> w & 1u)) continue;
      kill_at_[w] = now_;
      if (ctl("kill-keeps-orphans")) continue;
      if (orphans_[w]) pbin("orphan_kill");
      for (auto it = orphan_.begin(); it != orphan_.end();)
        if (it->second == w) { kill_drop_.insert(it->first); orphan_at_.erase(it->first); it = orphan_.erase(it); }
        else ++it;
      for (auto it = spm_orphan_.begin(); it != spm_orphan_.end();)
        if (it->second == w) { spm_kill_drop_.insert(it->first); spm_orphan_at_.erase(it->first); it = spm_orphan_.erase(it); }
        else ++it;
      if (orphans_[w]) { orphans_[w] = 0; orphanTrace(w); }
      ready_disc_.erase(w);
      rdy_.kill(w);   // MA-63: a kill clears the owed count
      readyBooks(w);
    }
    kmask_ |= mask;
    // ready-after-ack: a ready for the lowest killed warp goes at the kill.
    if (ctl("ready-after-ack") && !ready_after_ack_done_)
      for (unsigned w = 0; w != 32; ++w)
        if (mask >> w & 1u) { rdy_.demote(w); ready_after_ack_done_ = true; break; }
    if (!ctl("kill-keeps-memops")) killFree(mask);
    // A killed warp's read still owed by DCU is taken as answered now, with
    // no data, and DCU's answer, if one comes, is dropped (kill_drop_):
    // each job, load, store or atomic, then ends on its own path (a
    // promised load at its promise), so MIU owes no killed warp anything.
    // DCU withholds the read a core-fatal UE hit (AR 389), and this is how
    // MIU completes it (OA 436; TI-487 option (3)). A walk belongs to no
    // warp and runs on.
    killAnswer(mask, false);
  }
  /// The kill's answers (above), at its landing and, under MA re DI-96, on
  /// every cycle until MIU's ack: a read a killed warp's job sends after
  /// the kill began (an atomic's pass, a drain's read) may take a second
  /// fatal UE and be withheld too, and OOE's ack waits on its completion.
  /// (MA-61: kill-answers-once left the gate, since no masked read leaves
  /// MIU after the landing; kill-read-silent asserts that instead.)
  void killAnswer(uint32_t mask, bool late) {
    for (Job &j : jobs_) {
      if (j.walk || !(mask >> (j.warp & 31) & 1u)) continue;
      // Only reads are withheld (AR 389; MA rev 328 (19)): a write's answer,
      // DCU's acceptance, always comes, and the drain level waits for it
      // (MA-59 (b)). A store's drain read (st.pred) is a read.
      if ((j.store && j.rmw != 1) || j.atom == 3) continue;
      for (auto o = outstanding_.begin(); o != outstanding_.end();)
        if (o->second.first == j.serial) {
          kill_drop_.insert(o->first);
          j.got[o->second.second] = Line{};
          ++j.back;
          j.moot = true;
          answered(j, o->second.second, o->first);
          k_.hit("kill_cmpl");
          if (late) pbin("kill_answer_late");
          o = outstanding_.erase(o);
        } else {
          ++o;
        }
    }
  }
  uint32_t killed_ = 0;                 ///< warps a kill has ended
  /// The warps a kill masks, from its landing to MIU's ack (MA-59; WA-24
  /// (4), (17)): what an atomic's more reads, and what the ack waits on.
  mutable uint32_t kmask_ = 0;
  std::set<unsigned> kill_freed_;       ///< rob tags of stores a kill freed
  /// MA-62: kill completions not yet sent, by trace id, with the cycle
  /// the kill (or the memop, arriving under the mask) landed. Each leaves
  /// within CCV_MIU_KILL_CMPL_BOUND, one a cycle per slot, ahead of that
  /// slot's live ones (MA rev 488).
  std::map<uint64_t, uint64_t> kill_cmpl_at_;
  bool kill_late_done_ = false;
  /// CCV_MIU_KILL_CMPL_BOUND (MA-62): 4 + CCV_MEMOP_CREDITS +
  /// CCV_MIU_MEMOPS_INFLIGHT + CCV_LAT_MIU_PAIR_LAG, 25 at 8 records. Here
  /// until TI derives it.
  static constexpr uint64_t kKillCmplBound =
      4 + ccv::prov::kMemopCredits + ccv::kMiuMemopsInflight + ccv::prov::kLatMiuPairLag;
  miu::LateAddr kill_late_;   ///< memops a kill completed before their address, by seq (OA 596, MA rev 372)
  std::set<uint64_t> late_addr_tids_;   ///< late addresses let through by late-addr-pairs
  /// The drain level's count per CTA slot (MA-59 (b)): each write-bearing
  /// memop of the slot, a store (global, .shared or st.pred) from its
  /// arrival to its write's answer, an atomic from A1's arrival to A3's
  /// answer; it falls too when a discard or a kill frees one. The bit of a
  /// slot is its count at 0, and no write of the slot issues while it is
  /// set. Keyed by the store's identity, an atomic's by its rob tag.
  std::map<unsigned, unsigned> dcount_;
  std::multimap<uint64_t, unsigned> dslot_;   ///< one entry per live instance
  bool uncounted_done_ = false;   ///< write-after-drain: one store left uncounted
  uint64_t drain_lvl_ = 0;     ///< the drain level last sent to RAU (MA-56)
  bool drain_sent_ = false;
  std::set<uint64_t> spm_skipped_;
  unsigned dpeak_ = 0;
  uint64_t kf_peak_ = 0;             ///< kill_flight_peak (MA-61)              ///< drain_count_peak (slice 7 addendum)  ///< drain-skips-spm: .shared stores never counted
  static uint64_t atomKey(unsigned rtag) { return (uint64_t(1) << 63) | rtag; }
  void drainUp(uint64_t key, unsigned cs) {
    // A demotion between a cracked store's uops (AR's response TI-36;
    // predswap at CCV_RAU_DEMOTE=at:72) resumes at the instruction: its
    // retired first uop still drains when the rerun sends it again, under
    // the same identity. Each counts. drain-key-once: the second is not
    // counted, as before, and its write must fail.
    if (dslot_.count(key)) {
      pbin("drain_same_uid");
      if (ctl("drain-key-once")) return;
    }
    dslot_.emplace(key, cs);
    k_.peak("drain_count_peak", ++dcount_[cs]);
    dpeak_ = std::max(dpeak_, dcount_[cs]);
  }
  void drainDown(uint64_t key) {
    const auto d = dslot_.find(key);
    if (d == dslot_.end()) return;
    if (!dcount_[d->second]--) k_.fail("miu: CTA slot %u's drain count falls below 0", d->second);
    dslot_.erase(d);
  }
  /// MA-59 (b): a write of slot s never issues while its drain bit is set.
  void drainWrite(uint64_t key, unsigned rtag) {
    if (spm_skipped_.count(key)) return;   // drain-skips-spm: WA-19's kernel must catch it
    const auto d = dslot_.find(key);
    if (d == dslot_.end() || !dcount_[d->second])
      k_.fail("miu: rob tag %u writes with its CTA slot's drain bit set, its count 0 (MA-59 (b))", rtag);
  }
  std::unordered_map<uint64_t, unsigned> tid_warp_;   ///< each memop's warp_id, by identity
  std::set<unsigned> kill_drop_;        ///< req_ids whose answer a kill made moot
  /// req_ids whose first answer carried a UE (a double-bit syndrome on any
  /// word): kept live for DCU's second answer from the refetch (AR 370; MIU
  /// tab rev 163, ECC; DCU tab slice 2 part 4).
  std::set<unsigned> ue_first_;
  /// Of those, the ones whose first answer was a CE (CCV_DCU_CE_SECOND,
  /// DI-134): their second is DCU's corrected re-read, clean, hit or not.
  /// With its first answer's cycle: the second is owed within
  /// CCV_P_TIMEOUT_MEM (MA rev 443), as the stub's (OI-330).
  std::map<unsigned, uint64_t> ce_first_;
  /// Always on since the flip (TI-728/729, MA rev 445 (2)): the MIU keeps
  /// only the flag (MI-151 (2)), so a CE's line is never corrected here.
  static constexpr bool ce_second_ = true;
  /// True when any word of the answer's line has a double-bit syndrome. No
  /// ue field rides dcu_miu_rsp: R2's syndrome is the only mark.
  static bool lineUe(const Bits &payload, uint32_t data_lsb, uint32_t chk_lsb) {
    const Line ln = getLine(payload, data_lsb);
    for (unsigned w = 0; w != kLineWords; ++w)
      if (secdedL1().decode(lineWord(ln, w), uint32_t(payload.get(chk_lsb + eccR() * w, eccR()))).ded)
        return true;
    return false;
  }
  /// An atomic in passes (AR-21, V-72), by rob tag: its lanes' addresses
  /// from its first read, the lanes still to run, this pass's, and the
  /// lines the pass holds from its read to its write's ack. Nothing else
  /// reaches a held line, so no access lands between a lane's read and its
  /// write; a pass takes, for each address, its lowest lane left, so lanes
  /// naming one address run in ascending order, as ccv-sim runs them.
  struct Atom {
    std::array<uint64_t, kLanes> addr{}, paddr{};
    uint32_t left = 0, pass = 0;
    int rid = -1;   ///< its record, from its first A1 to its last A3 (MA rev 426)
    bool global = false, spm = false;
    unsigned warp = 0, bytes = 4, passes = 0;
    std::vector<uint64_t> held;
  };
  std::map<unsigned, Atom> atom_;   ///< by rob tag: an atomic's read and write share it, not its RS row
  std::set<unsigned> owed_cmpl_;     ///< memKey of each memop owed its one completion (OA 598 (b))
  bool cmpl_twice_done_ = false;
  std::map<unsigned, unsigned> a3_void_;   ///< rob tag -> warp, whose A1 the kill ended unstarted: their A3 writes nothing, and the kill's ack waits for it (OA 598)
  /// Whether another atomic's pass holds one of `j`'s lines.
  bool held(const Job &j) const {
    for (const auto &a : atom_)
      if (a.first != robOf(j.tag))
        for (uint64_t h : a.second.held)
          for (const LineReq &b : j.lines)
            if (h == b.line) return true;
    return false;
  }
  std::deque<unsigned> order_;               ///< memops, as OOE issued them
  std::map<unsigned, Job> stores_;           ///< awaiting commit, by rob tag
  std::deque<Job> committed_;
  std::set<unsigned> fence_waited_;   ///< fences that waited on an unwritten store (AR-505)
  /// CCV_MIU_HOLD_STORE=n (model-only, default 0, off): each committed
  /// store's drain waits n cycles from its commit (MI-100 (14)).
  /// The RTL's late-completion credit threshold (MA rev 459, re:MI-158 (3))
  /// and its lagged count per completion slot, now and one and two cycles
  /// back. A late completion is held on it by default (MA rev 466, on
  /// MI-161's price: S1 +0.038%, coremark128 +0.27%); CCV_MIU_LATE_CMPL_THR=0
  /// sends past it, binning the cycles it would hold.
  static constexpr unsigned kLateCmplThr = 3;
  std::array<std::array<unsigned, 3>, ccv::kMiuPipes> cr_hist_{};
  /// A hit's on-time completion (past its ECC stages) never meets the
  /// threshold: miu_out spends for hits unchecked (MI-82), as the RTL does.
  /// CCV_MIU_THR_HITS=1 holds them as the model did before (pricing only).
  const bool thr_hits_ = envIs("CCV_MIU_THR_HITS", "1");
  std::set<uint64_t> ontime_cmpl_;   ///< on-time hit completions in to_ooe_, by identity
  const bool late_cmpl_thr_on_ = [] { const char *v = std::getenv("CCV_MIU_LATE_CMPL_THR"); return !v || !*v || *v != '0'; }();
  const uint64_t hold_store_ = [] { const char *v = std::getenv("CCV_MIU_HOLD_STORE"); return v ? std::strtoull(v, nullptr, 0) : 0ull; }();
  std::unordered_map<uint64_t, uint64_t> commit_at_;   ///< a held store's commit cycle, by identity
  /// A load's fault, held to its L1 contract cycle (V-44).
  std::vector<std::pair<uint64_t, Q>> late_faults_;
  /// Jobs in flight, oldest first, up to CCV_MIU_PIPES (AR-19): each sends
  /// its line requests and completes on its own, so DCU holds requests from
  /// more than one memop and a hit is not held behind an older miss. One
  /// starts a cycle, in issue order; a committed store's write never shares
  /// a line with a job in flight, and a load never with a store's write
  /// queued or in flight, so neither reads a line around the other.
  std::list<Job> jobs_;
  uint64_t serial_ = 0;
  bool dropped_ = false;
  /// DCU's req_ids, as rtl/miu/miu_ids.sv: slot s takes from quarter s
  /// (MI-28). Knobs for pricing: CCV_MIU_IDS_BORROW lets a slot borrow
  /// another quarter's id; CCV_MIU_IDS_DROPFREE launches a drop with no id.
  ccv_miu::MiuIds ids_;
  const bool ids_dropfree_ = envOn("CCV_MIU_IDS_DROPFREE");
  /// A take that slot s cannot make: MA's two bins (MI-28).
  void idStall(unsigned s) {
    if (!ids_.quarterEmpty(s)) return;
    if (ids_.anyFree()) pbin("dcu_id_quarter_empty");
    if (ids_.dropHeld(s)) pbin("dcu_id_drop_held");
  }
  /// The job and line of each request to DCU, by req_id.
  std::map<unsigned, std::pair<uint64_t, uint64_t>> outstanding_;
  std::map<unsigned, uint64_t> sent_at_;                   ///< a lookup id's send cycle (MI-76 (c))
  std::set<unsigned> noticed_;                             ///< ids a notice named, under CCV_MIU_RSP_R3=1
  std::vector<std::pair<uint64_t, Receiver::Msg>> rsp_late_;   ///< responses whose id reads at R2
  uint64_t hit_gap_ = 0;                                   ///< a contract hit's send-to-response cycles
  int rsp_r3_ = -1;
  int rspR3() {
    if (rsp_r3_ < 0) {
      const char *v = std::getenv("CCV_MIU_RSP_R3");
      rsp_r3_ = v && *v ? std::atoi(v) : 0;
    }
    return rsp_r3_;
  }
  std::deque<Q> to_rcu_, to_ooe_, to_dcu_, to_fet_;
  /// Hints promised to OOE (OA-23), each launched at its cycle; and the
  /// credits held back for hinted completions and their data, by slot.
  struct Hint { uint64_t at; Q q; bool no_hit = false; unsigned tag = 0; bool safe = false; };
  std::deque<Hint> hints_;
  std::map<std::pair<unsigned, unsigned>, unsigned> resv_;
  /// The replay drain (TI-21): requests a bulk discard abandoned at DCU, by
  /// req_id, and each warp's count of them. Their responses are dropped,
  /// and a warp is reported ready to RAU when its count returns to zero.
  std::map<unsigned, unsigned> orphan_;
  std::map<unsigned, unsigned> orphans_;
  /// MA-63 (MA rev 376; was MA-55's pending bit): each warp's owed-ready
  /// count, CCV_MIU_READY_OWED_BITS (2) wide: +1 per demotion discard, one
  /// ready per unit once the warp's orphans are home, cleared by a kill.
  /// Sent round robin from ready_rr_ on the credited channel (ReadyOwed,
  /// miu_res.h, with its books and the directed ready-merge case).
  miu::ReadyOwed rdy_;
  unsigned ro_peak_ = 0;   ///< ready_owed_peak (MA-63)
  bool anyOwed() const { return rdy_.any(); }
  void readyBooks(unsigned w) const {
    if (!rdy_.books(w))
      k_.fail("miu: warp %u's readies sent %llu + owed %u + killed %llu != its demotions %llu (MA-63)", w,
              (unsigned long long)rdy_.sentN(w), rdy_.owed(w), (unsigned long long)rdy_.cleared(w),
              (unsigned long long)rdy_.demos(w));
  }
  /// MA rev 374: each warp's last ready's send cycle, checked at a kill's ack.
  std::map<unsigned, uint64_t> ready_at_;
  bool ready_after_ack_done_ = false;
  bool orphan_lost_done_ = false;
  uint64_t lost_at_ = UINT64_MAX;   ///< orphan-lost's orphan: its discard cycle
  unsigned ready_rr_ = 0;
  /// A kill's orphans (MA-55): their answers free the id and nothing else.
  std::set<unsigned> spm_kill_drop_;
  /// MA-55 (WA-13 (7)): the cycle each CTA slot was last written by
  /// ccv_rau_miu_cta, and each warp's last kill; a memop's slot must have
  /// been written since its warp's last kill.
  std::map<unsigned, uint64_t> cta_wr_, kill_at_;
  // MA rev 330 (a): a discard's replays, by tid, with the discard's cycle;
  // each must complete within CCV_MIU_DISCARD_BOUND of it.
  std::map<uint64_t, uint64_t> disc_at_;
  // MA-57: kill_valid's cycle of the oldest kill not yet acked.
  mutable uint64_t kq_start_ = UINT64_MAX;
  mutable bool kq_hold_done_ = false;
  uint64_t disc_peak_ = 0;
  mutable uint64_t kq_peak_ = 0;
  uint64_t kc_peak_ = 0;   ///< kill_cmpl_peak (MA-62): landing to a kill completion's send
  bool replay_late_done_ = false;
  /// The slot-guarantee level from DCU (slot_guar; MA-67 rev 418, AR 497,
  /// MI-141, TI-718): standing at MIU's input in cycle t - 2, no
  /// ccv_miu_dcu_req lookup leaves in cycle t, on any slot. lvl_q_ is its
  /// boundary flop (CG-5: an input, flopped before it gates anything), and
  /// sg_held_ the value this cycle's sends obey. Hides Stub::can, so every
  /// lookup path obeys it; a first pass it holds loses its contract.
  /// Control miu-ignores-level sends anyway: the checker bank's level_hold.
  bool lvl_q_ = false, sg_held_ = false;
  uint64_t sg_cyc_ = ~0ull;
  bool can(unsigned chan, unsigned slot, unsigned inst = 0) {
    if (!Stub::can(chan, slot, inst)) return false;
    if (sg_held_ && chan == ch().miu_dcu && !ctl("miu-ignores-level")) {
      if (sg_cyc_ != now_) { sg_cyc_ = now_; pbin("slot_guar_held"); }
      return false;
    }
    return true;
  }
  /// A slot an ordinary message may use: a credit, and one more than the
  /// hinted completions hold back.
  bool free(unsigned chan, unsigned slot) {
    return can(chan, slot) && credits(chan, slot) > resv_[{chan, slot}];
  }
  bool spare(unsigned chan, unsigned slot) {
    return credits(chan, slot) > resv_[{chan, slot}];
  }

  /// A refill notice (OA-23): its refill's valid lands CCV_LAT_FILL_NOTICE
  /// cycles from now, its payload a cycle later, and a load waiting on
  /// nothing else completes as it lands. So the completion launches then
  /// and its hint CCV_LAT_CMPL_HINT + 1 cycles before, on the completion's
  /// slot, with that slot's credit, the hint's and the data's held back.
  void notice(unsigned id) {
    const Ch &c = ch();
    if (rspR3() >= 2) return;   // no notice read port (MI-76 (b), CCV_DCU_NOTICE=0)
    if (rspR3() == 1) noticed_.insert(id);
    auto o = outstanding_.find(id);
    if (o == outstanding_.end()) return;   // a notice names what DCU owes; nothing here to hint
    for (Job &j : jobs_) {
      if (j.serial != o->second.first) continue;
      // late_pass_lat (OA 547, MA rev 288): DCU's fill write, the refill's
      // valid CCV_LAT_FILL_NOTICE cycles from now; a load's last one counts.
      if (!j.store && !j.walk) {
        FillAt &f = fill_at_[j.tid];
        f.at = std::max(f.at, now_ + ccv::prov::kLatFillNotice);
        f.rec = j.rec;
      }
      if (j.walk || j.store || j.promised || j.next != j.lines.size() || j.back + 1 != j.lines.size())
        return;
      // A record is promised only its last pass: every other line's data
      // has gone (slice 2's miu_late).
      if (j.rec && j.dsent + 1 != j.lines.size()) {
        pbin("late_promise_refused");
        return;
      }
      const uint64_t at = now_ + ccv::prov::kLatFillNotice + 1;
      const uint64_t h = at - ccv::kLatCmplHint - 1;
      const unsigned ms = j.memop_slot, as = j.addr_slot;
      if (h < now_ + 1 || !spare(c.cmpl_hint, ms) || !spare(c.miu_ooe, ms) ||
          !spare(c.miu_rcu, as))
        return;
      // A slot carries one message a cycle: DCU may send up to
      // CCV_DCACHE_LOOKUPS notices in one cycle, and a second promise on a
      // slot already promised for that cycle (its hint, its completion or
      // its data) could never be kept. It goes unhinted and completes as a
      // miss; hint-same-slot, the control, promises it anyway.
      if (k_.brk != "hint-same-slot") {
        for (const Hint &o : hints_)
          if (!o.no_hit && o.at == h && o.q.slot == ms) { k_.hit("hint_slot_taken"); return; }
        for (const Job &o : jobs_)
          if (o.promised == at && (o.memop_slot == ms || o.addr_slot == as)) {
            k_.hit("hint_slot_taken");
            return;
          }
      }
      Bits m = msgOf(c.cmpl_hint);
      put(m, c.cmpl_hint, "rs_idx", j.rs_idx);
      put(m, c.cmpl_hint, "rob_tag", k_.brk == "hint-wrong-tag" ? robOf(j.tag) ^ 1u : robOf(j.tag));
      // safe-on-refill, as the stub's (DI-103): safe on this refill hint,
      // no_hit clear, which sendHint and the bank's payload_rule refuse.
      if (ctl("safe-on-refill") && hasField(c.cmpl_hint, "safe")) put(m, c.cmpl_hint, "safe", 1);
      hints_.push_back({h, {ms, m, j.tid}});
      ++resv_[{c.cmpl_hint, ms}];
      ++resv_[{c.miu_ooe, ms}];
      ++resv_[{c.miu_rcu, as}];
      j.promised = at;
      if (j.rec) pbin("late_promised");
      return;
    }
  }

  void work() override {
    const Ch &c = ch();
    sg_held_ = lvl_q_;
    lvl_q_ = fabIn("slot_guar") & 1;
    // MA-59 (b): with nothing held, every slot's drain count is 0; one left
    // up is a write-bearing memop whose end was never counted down, which
    // would hold RAU's done for ever.
    if (kmask_) killAnswer(kmask_, true);
    // MI-100 (19) (WA-24 (19)): every orphan is answered within
    // 2 x CCV_P_TIMEOUT_MEM of its discard (a clean UE's two answers each
    // within the timeout), or a kill takes it. Control orphan-lost.
    {
      constexpr uint64_t kOrphanBound = 2ull * ccv::prov::kTimeoutMem;
      uint64_t oldest = lost_at_;
      for (const auto &[id, at] : orphan_at_) oldest = std::min(oldest, at);
      for (const auto &[id, at] : spm_orphan_at_) oldest = std::min(oldest, at);
      if (oldest != UINT64_MAX && now_ - oldest > kOrphanBound) {
        k_.fail("miu: an orphan discarded at cycle %llu is still out at %llu, past 2 x CCV_P_TIMEOUT_MEM (%llu; WA-24 (19))",
                (unsigned long long)oldest, (unsigned long long)now_, (unsigned long long)kOrphanBound);
        orphan_at_.clear(); spm_orphan_at_.clear(); lost_at_ = UINT64_MAX;   // fail once
      }
    }
    // MA-56: the drain level to RAU, bit s = (count[s] == 0), from a flop at
    // MIU's output: the counts as the last cycle left them. A level with no
    // credit; RAU holds the last value it took, so it goes when it changes.
    // Control drain-level-ones drives every slot drained, as the stub does:
    // RAU then frees, zeroes and finishes a CTA under its unanswered writes.
    {
      uint64_t lvl = 0;
      for (unsigned s = 0; s != ccv::prov::kMaxCta; ++s) {
        const auto d = dcount_.find(s);
        if (d == dcount_.end() || !d->second || ctl("drain-level-ones")) lvl |= uint64_t(1) << s;
      }
      if ((!drain_sent_ || lvl != drain_lvl_) && can(c.miu_rau_drain, 0)) {
        Bits d = msgOf(c.miu_rau_drain);
        put(d, c.miu_rau_drain, "drained_slots", lvl);
        send(c.miu_rau_drain, 0, d, makeUid(IdClass::kNone, 0));
        if (drain_sent_ && (lvl & ~drain_lvl_)) pbin("drain_bit_rise");
        drain_lvl_ = lvl;
        drain_sent_ = true;
      }
    }
    if (!dslot_.empty() && atom_.empty() && !busy())
      for (const auto &d : dcount_)
        if (d.second) {
          k_.fail("miu: MIU is idle, but CTA slot %u's drain count is %u (MA-59 (b))", d.first, d.second);
          dslot_.clear();
          dcount_.clear();
          break;
        }
    // A memop's credit stands for its queue entry (MA-5, AR rev 345): it
    // goes back when the memop's last completion leaves, a discard's as it
    // is taken. OOE's select waits for a credit (OI, efe09c78). The control
    // --break memop-credit-on-take returns it on take, as before MA-5: then
    // more memops hold a slot's queue entries than it has credits.
    if (!armed_) {
      armed_ = true;
      at_entry_ = k_.brk != "memop-credit-on-take";
      if (at_entry_) creditAtRelease(c.ooe_miu);
    }
    // MA-25: DCU's per-bank credit returns (ccv_dcu_miu_cred is fixed
    // latency). MIU's end is no-flop: the payload is captured the cycle it
    // lands and counted the cycle after, as miu_cred counts it (V+2), so a
    // return taken now is counted next cycle (cred_pend_). Every set bit
    // returns a credit MIU spent; one that would take a counter past its
    // reset value is refused by name.
    const uint64_t ent = cred_pend_ent_, std = cred_pend_std_;
    cred_pend_ent_ = cred_pend_std_ = 0;
    while (has(c.dcu_cred, 0)) {
      const Bits m = take(c.dcu_cred, 0).payload;
      cred_pend_ent_ |= get(m, c.dcu_cred, "ent_ret");
      cred_pend_std_ |= get(m, c.dcu_cred, "std_ret");
    }
    {
      for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
        if (ent >> b & 1u) {
          if (bent_[b] >= int(bqdepth_))
            k_.fail("miu: DCU returned an entry credit for bank %u, which holds all %u (MA-25)",
                    b, bqdepth_);
          else ++bent_[b];
        }
        if (std >> b & 1u) {
          if (bstd_[b] >= int(bstdata_))
            k_.fail("miu: DCU returned a store-data credit for bank %u, which holds all %u (MA-25)",
                    b, bstdata_);
          else ++bstd_[b];
        }
      }
    }
    for (unsigned b : a1_refund_) ++bent_[b];   // A2's drops a cycle ago (MA-27)
    a1_refund_.clear();
    for (unsigned s = 0; s != kChans[c.fill_ntc].rate; ++s)
      while (has(c.fill_ntc, s))
        notice(unsigned(get(take(c.fill_ntc, s).payload, c.fill_ntc, "req_id")));
    sent_hint_.clear();
    for (auto it = hints_.begin(); it != hints_.end();) {
      if (it->at != now_ || it->safe) { ++it; continue; }
      if (it->no_hit) {
        // A no-hit is advice, never a promise (OA 410): it holds no credit,
        // so a refill hint on its slot this cycle wins, and it is dropped
        // when its slot has no free credit or its load is no longer
        // outstanding (a no-hit on anything else is a protocol error).
        bool refill = false, live = false;
        for (const Hint &h : hints_) refill = refill || (!h.no_hit && !h.safe && h.at == now_ && h.q.slot == it->q.slot);
        for (const Job &j : jobs_) live = live || (!j.store && j.tag == it->tag);
        // Or still waiting at A2 (lost_), not yet started.
        live = live || lost_.count(it->tag);
        if (refill || !live || !free(c.cmpl_hint, it->q.slot)) {
          k_.hit("l1_nohit_drop");
        } else {
          sendHint(it->q);
          sent_hint_.insert(it->q.slot);
          k_.hit("l1_nohit");
        }
        it = hints_.erase(it);
        continue;
      }
      if (!can(c.cmpl_hint, it->q.slot))
        k_.fail("miu: the hint promised on slot %u at cycle %llu has no credit",
                it->q.slot, (unsigned long long)now_);
      else
        sendHint(it->q);
      sent_hint_.insert(it->q.slot);
      --resv_[{c.cmpl_hint, it->q.slot}];
      k_.hit("cmpl_hint");
      it = hints_.erase(it);
    }
    if (safe_on_) safeBeats();
    if (has(c.fet_miu, 0)) {
      // FET's ITLB miss: a walk on the shared walker (MA-8), which may wait
      // behind a data-side one; the refill names the page (identity).
      Receiver::Msg m = take(c.fet_miu, 0);
      const uint64_t vpn = get(m.payload, c.fet_miu, "virtual_page");
      // itlb-no-walk: FET's refill answered at once under a cold TLB.
      if (!tlb_on_ || k_.brk == "itlb-no-walk") {
        Bits r = msgOf(c.miu_fet);
        put(r, c.miu_fet, "itlb_refill", vpn | uint64_t(1) << 32);   // execute [32] (FA-31 (2), MA 600; TI applies, MI-215)
        to_fet_.push_back({0, r, m.tid});
      } else {
        fet_tid_.emplace(vpn, m.tid);
        walk_tid_.emplace(vpn, m.tid);
        walker_.request(vpn, miu::Walker::kItlb);
      }
    }
    if (has(c.rau_miu, 0)) {
      // A CTA's configuration: of it, F-RO's .const range (TI-26).
      const Bits m = take(c.rau_miu, 0).payload;
      const unsigned cta = unsigned(get(m, c.rau_miu, "cta_slot"));
      ro_[cta] = {get(m, c.rau_miu, "const_base"), get(m, c.rau_miu, "const_limit")};
      spm_[cta] = {get(m, c.rau_miu, "spm_base"), get(m, c.rau_miu, "spm_limit")};
      if (!ctl("cta-unwritten")) cta_wr_[cta] = now_;
      // And where its launch-slot windows come from; the old launch's go.
      Windows &t = win_[cta];
      t.block = get(m, c.rau_miu, "launch_block_addr");
      t.clear();
      // local_base (TI-47): O-69's spill base and O-83's W, from the CTA's
      // arrival, so neither waits for the launch block's line.
      lbase_[cta] = get(m, c.rau_miu, "local_base");
      // A CTA admitted to the slot (WI-26 (1)): the slot's last CTA, and
      // its pairing with the slot, are no longer the check's.
      if (auto o = slot_cta_.find(cta); o != slot_cta_.end()) {
        auto b = cta_slot_.find(o->second.first);
        if (b != cta_slot_.end() && b->second.first == cta) cta_slot_.erase(b);
        slot_cta_.erase(o);
      }
    }
    for (unsigned s = 0; s != kChans[c.ooe_miu].rate; ++s)
      while (has(c.ooe_miu, s)) {
        Receiver::Msg m = take(c.ooe_miu, s);
        const unsigned rtag = unsigned(get(m.payload, c.ooe_miu, "rob_tag"));
        const unsigned tag = memKey(rtag, unsigned(get(m.payload, c.ooe_miu, "rs_idx")));
        // OA 598 (b): one completion per memop, killed or not.
        if (get(m.payload, c.ooe_miu, "mem_op") != kMemBulkDiscard) owed_cmpl_.insert(tag);
        // The memop's pipe footprint (OI-33): its width's span of pipes, from
        // its data position. MIU sizes its per-pipe work by it. A bulk
        // discard's fields are reserved zero (A-41), pipes among them.
        const unsigned chw = unsigned(get(m.payload, c.ooe_miu, "chwidth"));
        const unsigned pos = unsigned(get(m.payload, c.ooe_miu, "dst_pos"));
        const unsigned pipes = unsigned(get(m.payload, c.ooe_miu, "pipes"));
        if (get(m.payload, c.ooe_miu, "mem_op") != kMemBulkDiscard && pipes != maskOf(chw, pos))
          k_.fail("miu: rob tag %u has pipes %x, but a %u-bit memop at position %u takes %x",
                  rtag, pipes, 32u >> chw, pos, maskOf(chw, pos));
        // Only a fence carries an ordering (IS-11; AR's response, 0xE).
        const unsigned ord = unsigned(get(m.payload, c.ooe_miu, "ordering"));
        if (ord != 0 && get(m.payload, c.ooe_miu, "mem_op") != kMemFence)
          k_.fail("miu: rob tag %u has ordering %u but is not a fence", rtag, ord);
        if (get(m.payload, c.ooe_miu, "mem_op") == kMemBulkDiscard) {
          release(c.ooe_miu, s);   // a discard holds no entry
          discard(m.payload);
          continue;
        }
        // AR 436 (MA-40, TI-619), under the run's declared exemptions: an
        // atomic's A1 keeps its queue entry and credit from its arrival until
        // its A3 completes, and the A3 lands in that entry credit-free (it
        // takes none, and is owed none). Off, every A3 spends a credit and
        // takes an entry, as any memop. a3-credit-return (control (ii))
        // takes the A3 as holding a credit (no exempt here, one returned at
        // its completion).
        const unsigned amop = unsigned(get(m.payload, c.ooe_miu, "mem_op"));
        const bool a3_free = k_.credit_exempt && amop == kMemAtomicWrite;
        if (a3_free) {
          auto kp = kept_.find(rtag);
          if (kp == kept_.end() || kp->second.a3)
            k_.fail("miu: rob tag %u's atomic-write arrived credit-free with no A1 entry kept for it (AR 436)",
                    rtag);
          else
            kp->second.a3 = true;
          if (!ctl("a3-credit-return")) exempt(c.ooe_miu, s);
          k_.hit("a3_credit_free");
        }
        if (k_.credit_exempt && amop == kMemAtomicRead) {
          if (kept_.count(rtag))
            k_.fail("miu: rob tag %u's atomic-read arrived with its last A1's entry still kept (AR 436)", rtag);
          kept_[rtag] = {s};
        }
        // The slot's queue entries: never more than its credits. A
        // credit-free A3 is in its A1's entry, counted on A1's slot.
        if (!a3_free) {
          k_.peak("memop_entries_peak", entries_[s] + 1);
          if (++entries_[s] > kChans[c.ooe_miu].credits)
            k_.fail("miu: %u memops hold queue entries on slot %u, over its %u credits (MA-5)",
                    entries_[s], s, unsigned(kChans[c.ooe_miu].credits));
        }
        if (uidClass(m.tid) != IdClass::kInstr)
          k_.fail("miu: rob tag %u is a memop with id class %u; only a discard may carry none",
                  rtag, unsigned(uidClass(m.tid)));
        // The CTA slot OOE stamps, RAU's for the warp (TI-34): the window
        // table, F-RO's range and the launch block are indexed by it.
        {
          const unsigned w = unsigned(get(m.payload, c.ooe_miu, "warp_id"));
          const unsigned cs = unsigned(get(m.payload, c.ooe_miu, "cta_slot"));
          // Its CTA slot was written since the warp's last kill (MA-55,
          // WA-13 (7)): miu_cta lands before the CTA's first launch.
          {
            const auto wr = cta_wr_.find(cs);
            const auto kl = kill_at_.find(w);
            // A killed atomic's write step still lands after the kill, in its
            // A1's entry (OA 436), so it is exempt: it is no new memop.
            const bool a3 = get(m.payload, c.ooe_miu, "mem_op") == kMemAtomicWrite;
            // MA-61: an arrival under the kill's mask, before MIU's ack, was
            // sent before OOE saw the kill: it is voided, and exempt.
            const bool kv = !a3 && (kmask_ >> (w & 31) & 1u) && !ctl("ack-before-flight");
            if (a3 && (kmask_ >> (w & 31) & 1u)) pbin("kill_a3_accepted");   // OA 594
            if (kv) {
              pbin("kill_flight_void");
              kf_peak_ = std::max(kf_peak_, now_ - kq_start_);
              // MI-100 (17): no memop of a masked warp lands past the kill's
              // flight before MIU's ack (a reused warp_id's, RAU relaunching
              // early, or OOE sending after it saw the kill).
              if (kflight_.pastFlight(now_))
                k_.fail("miu: rob tag %u of killed warp %u lands %llu cycles after its kill, past the flight %llu and before the ack (WA-24 (17))",
                        rtag, w, (unsigned long long)(now_ - kq_start_), (unsigned long long)kflight_.flight());
            }
            if (wr == cta_wr_.end() || (!kv && !a3 && kl != kill_at_.end() && wr->second <= kl->second))
              k_.fail("miu: rob tag %u (warp %u) names CTA slot %u, unwritten since %s (MA-55)",
                      rtag, w, cs, kl != kill_at_.end() ? "the warp's last kill" : "reset");
          }
          if (k_.cta_slot_of.count(w) && cs != k_.cta_slot_of[w]) {
            k_.fail("miu: rob tag %u (warp %u) names CTA slot %u; RAU gave it %u", rtag, w, cs,
                    k_.cta_slot_of[w]);
          }
          // A slot is one CTA's, and a CTA has one slot (CP-30): the warps
          // ccv-sim ran as one CTA share its state here, and no other's.
          // Checked once the slot is RAU's, so a memop is refused once.
          // By the oracle each context runs (WI-26 (1)): the pairs keep
          // oracle indices, which a reused context does not mix.
          else if (const unsigned o = k_.orcIdx(w); o < k_.cta_of.size()) {
            const unsigned cta = k_.cta_of[o];
            auto a = slot_cta_.emplace(cs, std::make_pair(cta, o)).first;
            auto b = cta_slot_.emplace(cta, std::make_pair(cs, o)).first;
            if (a->second.first != cta)
              k_.fail("miu: CTA slot %u holds warp %u of ctaid %u and warp %u of ctaid %u", cs,
                      a->second.second, k_.orcs[a->second.second].ctaid, o, k_.orcs[o].ctaid);
            else if (b->second.first != cs)
              k_.fail("miu: warps %u and %u of ctaid %u name CTA slots %u and %u", b->second.second,
                      o, k_.orcs[o].ctaid, b->second.first, cs);
          }
        }
        tried_.erase(tag);   // a new memop under this tag forms again
        memop_[tag] = {s, m.payload, now_, m.tid};
        tid_warp_[m.tid] = unsigned(get(m.payload, c.ooe_miu, "warp_id"));
        {
          const unsigned mop = unsigned(get(m.payload, c.ooe_miu, "mem_op"));
          const unsigned cs = unsigned(get(m.payload, c.ooe_miu, "cta_slot"));
          if (mop == kMemStore || mop == kMemPredStore) {
            // write-after-drain (slice 7 addendum): the first store is left
            // uncounted, so its write issues with the bit set, which must fail.
            // drain-skips-spm: no .shared store is counted, nor asserted on.
            if (!uncounted_done_ && ctl("write-after-drain")) uncounted_done_ = true;
            else if (get(m.payload, c.ooe_miu, "space") == kSpaceShared && ctl("drain-skips-spm"))
              spm_skipped_.insert(m.tid);
            else drainUp(m.tid, cs);
          } else if (mop == kMemAtomicRead) {
            if (get(m.payload, c.ooe_miu, "space") == kSpaceShared && ctl("drain-skips-spm"))
              spm_skipped_.insert(atomKey(rtag));
            else drainUp(atomKey(rtag), cs);
          }
        }
        kill_freed_.erase(rtag);   // the tag is live again
        if (kill_late_.owed(rtag)) pbin("kill_noaddr_reused");   // its late address has not come yet
        if (get(m.payload, c.ooe_miu, "mem_op") == kMemAtomicRead) a3_void_.erase(rtag);
        cmpl_row_[tag] = unsigned(get(m.payload, c.ooe_miu, "done_row"));   // OI-85
        order_.push_back(tag);
        auto aw = addr_wait_.find(rtag);
        if (aw != addr_wait_.end()) {
          addrMeets(rtag, aw->second.tid, m.tid);
          addr_[tag] = aw->second;
          addr_wait_.erase(aw);
        }
        {   // MA-61: voided as the kill frees it (replay, or more 0 for an A1)
          const unsigned w = unsigned(get(m.payload, c.ooe_miu, "warp_id"));
          if (get(m.payload, c.ooe_miu, "mem_op") != kMemAtomicWrite && (kmask_ >> (w & 31) & 1u) &&
              !ctl("ack-before-flight"))
            killFree(1u << (w & 31));
        }
      }
    for (unsigned s = 0; s != kChans[c.rcu_miu].rate; ++s)
      while (has(c.rcu_miu, s)) {
        Receiver::Msg m = take(c.rcu_miu, s);
        // The address carries rob_tag alone: it pairs with that tag's memop
        // still lacking an address, the one such, since a load is safe (and
        // its rob_tag free to reuse) only after its address (MI-62 (1)).
        const unsigned rtag = unsigned(get(m.payload, c.rcu_miu, "rob_tag"));
        unsigned tag = ~0u;
        for (unsigned t : order_)
          if (robOf(t) == rtag && !addr_.count(t)) {
            if (tag != ~0u)
              k_.fail("miu: an address for rob tag %u pairs with two memops (RS rows %u and %u)",
                      rtag, tag >> 16, t >> 16);
            tag = t;
          }
        // late-addr-pairs (MA rev 366 (c)'s control): a killed memop's late
        // address waits for the tag's next memop, as before OA 596, which
        // addrMeets must catch.
        // OA 596: an address of the memop the kill completed (its seq) is
        // late, and dropped; MA rev 366 (c), rev 372: it never lands while a
        // live memop holds its tag, and never meets one (addrMeets). Another
        // seq on the tag: that address never came (LateAddr).
        switch (kill_late_.land(rtag, uidSeq(m.tid), tag != ~0u)) {
          case miu::LateAddr::kFresh: break;
          case miu::LateAddr::kLateMeetsLive:
            k_.fail("miu: rob tag %u's late address (its memop ended at a kill) lands while a live memop holds the tag (MA rev 372)", rtag);
            [[fallthrough]];
          case miu::LateAddr::kLate:
            if (!ctl("late-addr-pairs")) { pbin("kill_addr_late"); continue; }
            late_addr_tids_.insert(m.tid);
            break;
        }
        if (tag == ~0u) {   // ahead of its memop: it pairs when the memop comes
          if (!addr_wait_.emplace(rtag, Addr{s, m.payload, m.tid}).second)
            k_.fail("miu: two addresses for rob tag %u wait for a memop", rtag);
          continue;
        }
        auto mo = memop_.find(tag);
        if (mo != memop_.end() && mo->second.discarded) {
          // MA rev 336: its replay is in the bound, the pair lag later.
          pbin("discard_addr_pending");
          disc_at_[mo->second.tid] = mo->second.disc_at;
          replay(tag, mo->second);   // a discarded memop's address: it ends here
          continue;
        }
        addrMeets(rtag, m.tid, mo == memop_.end() ? 0 : mo->second.tid);
        addr_[tag] = {s, m.payload, m.tid};
      }
    for (unsigned s = 0; s != kChans[c.ooe_ret].rate; ++s)
      while (has(c.ooe_ret, s)) {
        Receiver::Msg m = take(c.ooe_ret, s);
        const unsigned tag = unsigned(get(m.payload, c.ooe_ret, "rob_tag"));
        // Retirement is store-only, and a store never retires early, so its
        // rob_tag names one store (MA rev 260 (a): the retire match).
        auto it = stores_.begin();
        while (it != stores_.end() && robOf(it->first) != tag) ++it;
        if (it == stores_.end() && kill_freed_.erase(tag)) {
          pbin("retire_after_kill");   // MA-59: the kill freed it
          continue;
        }
        if (it == stores_.end()) {
          k_.fail("miu: retire for rob tag %u, which holds no store", tag);
          continue;
        }
        if (get(m.payload, c.ooe_ret, "commit_or_discard")) {
          if (k_.brk == "drop-store" && !dropped_) { dropped_ = true; storeGone(it->second); }
          else {
            committed_.push_back(it->second);
            if (hold_store_) commit_at_[it->second.tid] = now_;
          }
          // drain-early (slice 7 addendum): the count falls at commit, so the
          // bit is set while the store is still in the MQ; its write must fail.
          if (ctl("drain-early")) drainDown(it->second.tid);
        } else {
          storeGone(it->second);
        }
        stores_.erase(it);
      }
    // MA's ruling on MI-76 (c), CCV_MIU_RSP_R3: miu_ids reads a response's
    // id at R1 only for a hit at its lookup's contract offset (miu_hitq
    // names it); any other response reads it at R2 from miu_rcap's capture
    // and is handled a cycle later. 1 keeps a noticed response at R1 (the
    // CCV_DCU_NOTICE=1 read port); 2 builds no notice port, so no notice is
    // read and nothing is hinted from one; 3 reads every id at R1 with no
    // notice port (MI-77 (d), req_id a lead field); 0, today's model.
    std::vector<Receiver::Msg> rsp;
    for (auto d = rsp_late_.begin(); d != rsp_late_.end();)
      if (d->first <= now_) { rsp.push_back(d->second); d = rsp_late_.erase(d); }
      else ++d;
    for (unsigned s = 0; s != kChans[c.dcu_miu].rate; ++s)
      while (has(c.dcu_miu, s)) {
        Receiver::Msg m = take(c.dcu_miu, s);
        // MA-52 (A), DI-89, AR rev 455: the lead is the payload's req_id,
        // bit for bit (--break dcu-lead-req-id; DI-103).
        {
          const unsigned id = unsigned(get(m.payload, c.dcu_miu, "req_id"));
          const unsigned lid = unsigned(get(m.payload, c.dcu_miu, "lead_req_id"));
          if (lid != id) k_.fail("miu: slot %u response req_id %u has lead_req_id %u", s, id, lid);
        }
        if (rspR3() == 1 || rspR3() == 2) {
          const unsigned id = unsigned(get(m.payload, c.dcu_miu, "req_id"));
          auto sa = sent_at_.find(id);
          const uint64_t gap = sa == sent_at_.end() ? 0 : now_ - sa->second;
          const bool hit = get(m.payload, c.dcu_miu, "hit") != 0;
          if (hit && sa != sent_at_.end() && (hit_gap_ == 0 || gap < hit_gap_)) hit_gap_ = gap;
          const bool on = hit && sa != sent_at_.end() && gap == hit_gap_ && !ue_first_.count(id);
          const bool told = rspR3() == 1 && noticed_.count(id);
          noticed_.erase(id);
          if (!on && !told) {
            pbin(hit ? "rsp_r2_hit" : "rsp_id_at_r2");
            rsp_late_.push_back({now_ + 1, m});
            continue;
          }
        }
        rsp.push_back(m);
      }
    for (Receiver::Msg &m : rsp) {
      {
        // Matched by req_id, not by slot or arrival order: DCU may answer
        // four outstanding requests in any order.
        const unsigned id = unsigned(get(m.payload, c.dcu_miu, "req_id"));
        // A recovered UE is answered twice under one req_id. The first
        // answer's syndrome withholds the completion and the id stays live,
        // whatever owns it (a job, a window fill, a kill's drop, an orphan);
        // the second, from DCU's fill, is taken as the id's one answer.
        const bool ue = lineUe(m.payload, field(c.dcu_miu, "read_data").lsb,
                               field(c.dcu_miu, "check_bits").lsb);
        // A CE is answered twice too (DI-134; MA revs 441 (2), 443, 445):
        // the first answer's non-zero syndrome withholds the completion as a
        // UE's does, and the second, DCU's corrected re-read, carries no CE
        // syndrome. The MIU never corrects a line. Control ce-close-first
        // takes the CE's first answer as the id's one, its line uncorrected,
        // so its second finds no id.
        const bool ce = ce_second_ && !ue &&
                        !lineClean(getLine(m.payload, field(c.dcu_miu, "read_data").lsb), m.payload,
                                   field(c.dcu_miu, "check_bits").lsb);
        bool ue_second = false;
        if (ce_first_.erase(id)) {
          // A UE on the re-read takes the UE path (MA rev 445): the id stays
          // live (still in ue_first_) for DCU's fill. A CE on it is a CHECK.
          if (ue) {
            pbin("ue_on_ce_second");   // MA rev 445 (1)
            continue;
          }
          ue_first_.erase(id);
          if (!lineClean(getLine(m.payload, field(c.dcu_miu, "read_data").lsb), m.payload,
                         field(c.dcu_miu, "check_bits").lsb))
            k_.fail("miu: req_id %u's second answer after a CE has a CE syndrome (DI-134)", id);
          pbin("ce_second_answer");
        } else if (ue_first_.erase(id)) {
          ue_second = true;
          // A fill's, or a hit on the line refilled while the refetch
          // waited (DI-139, MA rev 447 (a)): never a UE syndrome.
          if (ue)
            k_.fail("miu: req_id %u's second answer after a UE carries a UE syndrome (AR 370; MA rev 447)",
                    id);
          if (get(m.payload, c.dcu_miu, "hit")) pbin("ue_second_hit");
          k_.hit("ue_second_answer");
        } else if (ue && k_.brk != "ue-close-first") {
          ue_first_.insert(id);
          continue;
        } else if (ce && !ctl("ce-close-first")) {
          ue_first_.insert(id);   // live, and the early take (rspR3) waits on it
          ce_first_.emplace(id, now_);
          continue;
        }
        auto fl = fills_.find(id);
        if (fl != fills_.end()) {
          // A window fill: every slot its line holds (TI-31).
          Windows &t = win_[fl->second.cta];
          const Line ln = getLine(m.payload, field(c.dcu_miu, "read_data").lsb);
          if (t.gen == fl->second.gen) fillWindows(t, fl->second.line, ln);
          fills_.erase(fl);
          ids_.release(id);
          continue;
        }
        if (k_.ue_withheld.count(id))
          k_.fail("miu: DCU answered req_id %u, a read a core-fatal UE withheld (AR 389)", id);
        if (kill_drop_.erase(id)) {   // a killed warp's read, completed at the kill
          ids_.release(id);
          continue;
        }
        if (rec_drop_.erase(id)) {    // a record's first-pass lookup (MI-60 (2))
          ids_.release(id);
          continue;
        }
        auto orph = orphan_.find(id);
        if (orph != orphan_.end()) {
          // An orphan's response: dropped, no data, no completion (TI-21).
          const unsigned w = orph->second;
          // orphan-lost: the first orphan's answer is taken for its id only,
          // and its count never falls; the 2 x CCV_P_TIMEOUT_MEM check fires.
          if (ctl("orphan-lost") && !orphan_lost_done_) {
            orphan_lost_done_ = true;
            lost_at_ = orphan_at_[id];
            orphan_.erase(orph);
            orphan_at_.erase(id);
            ids_.release(id);
            continue;
          }
          if (ue_second) pbin("ue_second_orphan");   // DI-95, WA-24 (19)
          orphan_.erase(orph);
          orphan_at_.erase(id);
          ids_.release(id);
          --orphans_[w];
          orphanTrace(w);
          if (orphans_[w] == 0) orphansHome(w);
          continue;
        }
        auto o = outstanding_.find(id);
        if (o == outstanding_.end()) {
          k_.fail("miu: a DCU response for req_id %u, which is not outstanding", id);
          continue;
        }
        const auto [serial, line] = o->second;
        outstanding_.erase(o);
        const bool was_first = first_ids_.count(id) != 0;
        first_ids_.erase(id);
        ids_.release(id);
        for (Job &j : jobs_)
          if (j.serial == serial) {
            // Every answer taken here is clean: a syndrome withheld it above
            // (a CE's re-read, a UE's fill).
            j.got[line] = getLine(m.payload, field(c.dcu_miu, "read_data").lsb);
            if (!get(m.payload, c.dcu_miu, "hit")) j.hit = false;
            {
              const bool h = get(m.payload, c.dcu_miu, "hit") != 0;
              if (h) j.any_hit = true;
              if (was_first) j.first_hit = !h ? 0 : (j.first_hit == 0 ? 0 : 1);
            }
            if (get(m.payload, c.dcu_miu, "mlc_miss")) {
              // name_kept_partial (OA 550, model-only): at a load's first
              // MLC-miss line, some line already answered, so under mode 2
              // it keeps its name; mlc_miss_loads counts every such load.
              if (!j.mlc_miss && !j.store && !j.walk) {
                pbin("mlc_miss_loads");
                if (j.lines.size() > 1) pbin("mlc_miss_multiline");
                if (j.back) pbin("name_kept_partial");
              }
              j.mlc_miss = true;
            }
            ++j.back;
            if (j.rec && ue_second) pbin("pass_ecc_retry");
            answered(j, line, id);
          }
      }
    }

    for (unsigned s = 0; s != kChans[c.spm_miu].rate; ++s)
      while (has(c.spm_miu, s)) {
        Receiver::Msg m = take(c.spm_miu, s);
        const unsigned id = unsigned(get(m.payload, c.spm_miu, "req_id"));
        if (spm_kill_drop_.erase(id)) {   // a killed warp's orphan: its id only (MA-55)
          spm_ids_.release(id);
          continue;
        }
        auto orph = spm_orphan_.find(id);
        if (orph != spm_orphan_.end()) {
          const unsigned w = orph->second;
          spm_orphan_.erase(orph);
          spm_orphan_at_.erase(id);
          spm_ids_.release(id);
          --orphans_[w];
          orphanTrace(w);
          if (orphans_[w] == 0) orphansHome(w);
          continue;
        }
        auto o = spm_out_.find(id);
        if (o == spm_out_.end()) {
          k_.fail("miu: an SPM response for req_id %u, which is not outstanding", id);
          continue;
        }
        const auto [serial, p] = o->second;
        spm_out_.erase(o);
        spm_ids_.release(id);
        if (get(m.payload, c.spm_miu, "conflict_serialization")) k_.hit("spm_wait");
        const Line rd = getLine(m.payload, field(c.spm_miu, "read_data").lsb);
        for (Job &j : jobs_)
          if (j.serial == serial) {
            // A load's lanes of this pass take their bytes, at their place
            // in the line, which is their bank's.
            for (unsigned l = 0; l != kLanes && !j.store; ++l)
              if ((j.active >> l & 1u) && j.lane_pass[l] == p) {
                Line &g = j.got[keyOf(j, l)];
                for (unsigned b = 0; b != j.bytes; ++b) g[offOf(j, l) + b] = rd[offOf(j, l) + b];
              }
            ++j.pback;
          }
      }

    // Every memop with its address starts (MA-4): misses and later passes
    // park in the memop queue, never in a pipe, so nothing caps the jobs in
    // flight but the queue's credits and DCU's req_ids.
    walkCycle();
    start();
    advance();
    // A hit's data leaves at the contract's data cycle and its completion
    // CCV_LAT_L1_ECC cycles later (AR 368, OA 426: the syndrome stages), or
    // not as a hit at all: if the data has no credit then, both go late and
    // OOE takes it for a miss (A-46), never a completion on time with its
    // data behind it. With no ECC stage the two leave together, as before.
    while (!timed_.empty() && timed_.front().at <= now_) {
      Timed t = timed_.front();
      timed_.pop_front();
      if (t.data_only) {                   // late-hit-data's data, behind
        to_rcu_.push_back(t.data);
        continue;
      }
      constexpr uint64_t kEcc = ccv::prov::kLatL1Ecc;
      if (t.at == now_ && free(c.miu_rcu, t.data.slot) &&
          (kEcc != 0 || free(c.miu_ooe, t.cmpl.slot))) {
        if (kEcc == 0) sendCmpl(t.cmpl.slot, t.cmpl.msg, t.cmpl.tid);
        else {
          late_faults_.push_back({now_ + kEcc, t.cmpl});
          if (!thr_hits_) ontime_cmpl_.insert(t.cmpl.tid);
        }
        if (k_.brk == "late-hit-data")
          // The data a cycle behind its contract: dependants woken by the
          // contract read the register before the load lands.
          timed_.push_front({now_ + 1, t.data, t.cmpl, true});
        else
          sendRcu(t.data.slot, t.data.msg, t.data.tid);
        k_.hit("l1_hit");
      } else {
        // Late: the data goes when it can, and the completion a cycle on,
        // past the contract. Queued for this cycle's drain, the completion
        // could leave in the contract cycle with its data still behind
        // (miu_rcu out of credit, miu_ooe not): OOE takes that for the hit
        // and its woken dependants read the register before the load lands
        // (AR 359 (4): coremark128priv's operand CHECKs).
        to_rcu_.push_back(t.data);
        late_faults_.push_back({now_ + ccv::prov::kLatL1Ecc + 1, t.cmpl});
        k_.hit("l1_late");
      }
    }

    // PF-55 option B (TI-650; MA revs 292-296; model-only,
    // CCV_MIU_CREDIT_AT_RECORD=1): a missed load's MQ entry and memop credit
    // free at its last line's send, every line sent and those outstanding
    // held in return records, not at its last completion. A load is a miss
    // once it is a record (it left the hit path) or has no hit past its
    // L1-contract cycle. A hit, store, atomic, fence or walk frees at
    // completion, as before.
    // memop-credit-one-early (DI-103, the stub's control): each miss's credit
    // goes back a cycle before MA-54's cycle, the entry still held to it;
    // vadd4's entries stay within 10, so only this witness sees it.
    if (credit_at_rec_ && ctl("memop-credit-one-early"))
      for (Job &j : jobs_)
        if (missFreeable(j) && now_ + 1 == missFreeAt(j) && cred_early_.insert(j.tid).second) {
          k_.fail("miu: memop rob tag %u's credit returned at cycle %llu, rule says %llu (MA-54)", robOf(j.tag),
                  (unsigned long long)now_, (unsigned long long)missFreeAt(j));
          release(c.ooe_miu, j.memop_slot);
        }
    if (credit_at_rec_)
      for (Job &j : jobs_)
        if (!j.store && !j.walk && !j.atom && !j.spm && !j.rmw && !j.cmpl_sent &&
            !j.lines.empty() && j.next == j.lines.size() &&
            // MA rev 312 (MA-53 (1)): once its last pass is past A2, so an
            // A1/A2 failure still finds the entry; the drop flop names a
            // failure at the launch + 2. CCV_MIU_FREE_AT_SEND=1 restores
            // the free at the send (model-only, for the comparison).
            (free_at_send_ || now_ + early_ >= j.last_any + kPastA2) &&
            (j.rec || (j.global && j.due && now_ + early_ > j.due && j.back < j.lines.size())) &&
            early_free_.insert(j.tid).second) {
          // MA-54 (MA rev 315): the exact cycle, checked apart from the
          // decision above. A record's entry and credit free no earlier than
          // its last pass's launch + 2; a non-record one-line miss no earlier
          // than max(contract + 1, launch + 2). Control free-early frees each
          // a cycle sooner and must fail here.
          if (!free_at_send_ && (now_ < j.last_any + kPastA2 || (!j.rec && now_ < j.due + 1)))
            k_.fail("miu: rob tag %u: its MQ entry and memop credit free at cycle %llu, before its last "
                    "pass's launch + 2 (%llu)%s (MA-54)",
                    robOf(j.tag), (unsigned long long)now_, (unsigned long long)(j.last_any + kPastA2),
                    j.rec ? "" : " or its L1 contract + 1");
          freeEntry(j.memop_slot, j.tid);
          pbin("credit_at_record");
          k_.hit("memop_entry_at_send");   // the stub's bins (DI-103)
          if (j.rec) k_.hit("memop_entry_at_record");
          if (ltrace_)
            std::fprintf(stderr, "LTRACE %llu early_free tag %u issue %llu a1 %llu launch %llu lines %zu rec %d\n",
                         (unsigned long long)now_, robOf(j.tag), (unsigned long long)j.issue_at,
                         (unsigned long long)j.h, (unsigned long long)j.last_any, j.lines.size(), int(j.rec));
        }
    // A record's passes, after the hits and promises (MI-60 (4)).
    passes();
    for (auto it = late_faults_.begin(); it != late_faults_.end();)
      if (it->first <= now_) { to_ooe_.push_back(it->second); it = late_faults_.erase(it); }
      else ++it;
    for (auto it = held_.begin(); it != held_.end();)
      if (it->at <= now_) {
        to_rcu_.push_back(it->data);
        to_ooe_.push_back(it->cmpl);
        it = held_.erase(it);
      } else {
        ++it;
      }
    // A completion never leaves ahead of its load's data: OOE wakes the
    // load's dependants on it, hit or miss (OA-23), and they would read the
    // register before the load lands (AR 359 (4)). to_rcu_ drains first, so
    // data and completion may still leave together.
    auto dataQueued = [&](uint64_t tid) {
      for (const Q &q : to_rcu_) if (q.tid == tid) return true;
      return false;
    };
    // A CE's second answer is owed within CCV_P_TIMEOUT_MEM of its first
    // (MA rev 443), as the stub's: ce-second-drop, DCU's control, never
    // sends it, and the model must say so, not wait (OI-330).
    for (auto it = ce_first_.begin(); it != ce_first_.end();)
      if (now_ - it->second > ccv::prov::kTimeoutMem) {
        k_.fail("miu: req_id %u's second answer after a CE never came (%u cycles)", it->first,
                unsigned(ccv::prov::kTimeoutMem));
        it = ce_first_.erase(it);
      } else
        ++it;
    // MA rev 459 (re:MI-158 (3)): the RTL's miu_late picks a late
    // completion from miu_out's credit count two cycles before it launches,
    // at a threshold of CCV_MIU_LATE_CMPL_THR (3). A cycle a late one could
    // leave here but that lagged count is under 3 is binned
    // (late_cmpl_thr_wait); with the knob set, it waits, to price the hold.
    for (unsigned s = 0; s < ccv::kMiuPipes; ++s) {
      cr_hist_[s][2] = cr_hist_[s][1];
      cr_hist_[s][1] = cr_hist_[s][0];
      cr_hist_[s][0] = credits(c.miu_ooe, s);
    }
    uint64_t thr_binned = 0;   // slots binned this cycle
    auto thrHeld = [&](unsigned slot) {
      if (cr_hist_[slot][2] >= kLateCmplThr) return false;
      if (!(thr_binned >> slot & 1u)) { thr_binned |= 1ull << slot; pbin("late_cmpl_thr_wait"); }
      return late_cmpl_thr_on_;
    };
    // MA re:MI-175 (rev 492): an on-time hit is exempt from the threshold
    // only on a slot with no late completion waiting. Where one waits, the
    // hit waits on the same lagged count, so it never takes the credits the
    // late one's 4-on/4-off turn needs (TI-772's hold term). Checked at the
    // send; hit-takes-late-turn (its control) lets the hit go.
    uint64_t late_wait = 0;
    for (const Q &q : to_ooe_)
      if (!ontime_cmpl_.count(q.tid)) late_wait |= 1ull << q.slot;
    const bool hit_steal = ctl("hit-takes-late-turn");
    auto hitHeld = [&](unsigned slot) {
      return late_cmpl_thr_on_ && (late_wait >> slot & 1u) && cr_hist_[slot][2] < kLateCmplThr;
    };
    // Slots holding a kill completion that has not left: no live
    // completion leaves on them this cycle (MA-62, per slot: MA rev 488).
    uint64_t kill_hold = 0;
    auto drain = [&](std::deque<Q> &q, unsigned chan) {
      for (auto it = q.begin(); it != q.end();)
        if (free(chan, it->slot) && !(chan == c.miu_ooe && dataQueued(it->tid)) &&
            !(chan == c.miu_ooe && replayLate(it->tid)) &&
            !(chan == c.miu_rcu && records_ && (rcuSecs(it->msg) & secsNow())) &&
            !(chan == c.miu_ooe && (kill_hold >> it->slot & 1u)) &&
            !(chan == c.miu_ooe && !ontime_cmpl_.count(it->tid) && thrHeld(it->slot)) &&
            !(chan == c.miu_ooe && !hit_steal && ontime_cmpl_.count(it->tid) && hitHeld(it->slot))) {
          if (chan == c.miu_ooe) {
            const bool ontime = ontime_cmpl_.erase(it->tid) != 0;
            if (ontime && hitHeld(it->slot))
              k_.fail("miu: an on-time hit leaves slot %u while a late completion waits there under the threshold "
                      "(MA re:MI-175)", it->slot);
            sendCmpl(it->slot, it->msg, it->tid);
            if (!ontime) pbin("late_cmpl_sent");
          }
          else if (chan == c.miu_rcu) sendRcu(it->slot, it->msg, it->tid);
          else send(chan, it->slot, it->msg, it->tid);
          it = q.erase(it);
        } else
          ++it;
    };
    drain(to_fet_, c.miu_fet);
    drain(to_rcu_, c.miu_rcu);
    // MA-62, per slot (MA rev 488, re:MI-171): each slot sends one kill
    // completion a cycle, on the memop's own slot, ahead of that slot's live
    // completions; while one waits on a slot, no live one leaves there. A
    // kill whose memops span slots then completes within the bound, which
    // counts one slot's queue. kill-cmpl-across-slots (its control): one a
    // cycle across all slots, every live one held, as before, which a host
    // kill over several warps' slots must catch (stream, '1940 kill 0').
    // kill-cmpl-late (MA-62's second control): the first waits to the
    // bound + 1, which the assertion must catch.
    const bool across = ctl("kill-cmpl-across-slots");
    uint64_t kill_sent = 0;
    for (auto it = to_ooe_.begin(); it != to_ooe_.end();) {
      const auto k = kill_cmpl_at_.find(it->tid);
      if (k == kill_cmpl_at_.end()) { ++it; continue; }
      const uint64_t bit = 1ull << it->slot;
      const uint64_t d = now_ - k->second;
      bool go = !(kill_hold & bit) && !(across && kill_sent) && free(c.miu_ooe, it->slot) &&
                !dataQueued(it->tid) && !replayLate(it->tid);
      if (go && ctl("kill-cmpl-late") && !kill_late_done_ && d <= kKillCmplBound) go = false;
      if (!go) {
        kill_hold |= across ? ~0ull : bit;
        ++it;
        continue;
      }
      kill_late_done_ = kill_late_done_ || ctl("kill-cmpl-late");
      k_.peak("kill_cmpl_peak", d);
      kc_peak_ = std::max(kc_peak_, d);
      if (d > kKillCmplBound)
        k_.fail("miu: a kill completion left %llu cycles after the kill landed, past "
                "CCV_MIU_KILL_CMPL_BOUND %llu (MA-62)",
                (unsigned long long)d, (unsigned long long)kKillCmplBound);
      sendCmpl(it->slot, it->msg, it->tid);
      kill_sent |= bit;
      kill_hold |= across ? ~0ull : bit;
      kill_cmpl_at_.erase(k);
      it = to_ooe_.erase(it);
    }
    for (const Q &q : to_ooe_)
      if (kill_cmpl_at_.count(q.tid)) kill_hold |= across ? ~0ull : 1ull << q.slot;
    drain(to_ooe_, c.miu_ooe);
    drain(to_dcu_, c.miu_dcu);
    sendReady();
    if (!l0_.empty()) l0Refill();
    a1GateFlop();
    ids_.tick();
  }

  /// Whether rob_tag lies in a bulk discard's circular range (branch, tail]
  /// of the same ROB. branch == tail is the whole ROB: a squash to
  /// retirement of a full ROB, since a discard is never sent for an empty
  /// range.
  /// The index wraps at the ROB's depth, not at its field's power of two
  /// (OI-318: ROB 36 in a 6-bit index).
  static bool inRange(unsigned tag, unsigned branch, unsigned tail) {
    const unsigned w = ccv::prov::kWRobIdx, d = ccv::prov::kRobDepth, mask = (1u << w) - 1;
    if (tag >> w != branch >> w) return false;
    const unsigned b = branch & mask, t = tail & mask, x = tag & mask;
    const unsigned len = (t + d - b) % d;   // branch == tail: the whole ROB
    return (x + d - b - 1) % d < (len ? len : d);
  }

  /// A bulk discard (A-41; TI-21): the warp's stores in its range are
  /// dropped, and every memop in it that has not completed is completed now
  /// with status replay: one not started yet, or a load in flight, whose
  /// requests to DCU become orphans. A load whose completion is promised by
  /// a hint, or already on its way, completes as it would have: one
  /// completion either way.
  void discard(const Bits &m) {
    const Ch &c = ch();
    const unsigned w = unsigned(get(m, c.ooe_miu, "warp_id"));
    const unsigned branch = unsigned(get(m, c.ooe_miu, "rob_tag"));
    const unsigned tail =
        (branch & ~((1u << ccv::prov::kWRobIdx) - 1)) |
        unsigned(m.get(field(c.ooe_miu, "disp").lsb, ccv::prov::kWRobIdx));
    k_.hit("bulk_discard");
    // MA-59: a killed warp's discard finds nothing the kill did not free,
    // and sends no ready while the kill masks it (MA-59 (c)).
    if (kmask_ >> (w & 31) & 1u) { pbin("discard_after_kill"); return; }
    for (auto it = stores_.begin(); it != stores_.end();)
      if (it->second.warp == w && inRange(robOf(it->first), branch, tail)) {
        storeGone(it->second);
        it = stores_.erase(it);
      }
      else ++it;
    std::vector<unsigned> now;
    for (unsigned tag : order_) {
      Memop &mo = memop_[tag];
      if (unsigned(get(mo.msg, c.ooe_miu, "warp_id")) != w || !inRange(robOf(tag), branch, tail)) continue;
      // An atomic's step finishes its pass, as OOE's does (atomFinishing).
      const unsigned amop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
      if (amop == kMemAtomicRead || amop == kMemAtomicWrite) continue;
      if (addr_.erase(tag)) now.push_back(tag);
      else { mo.discarded = true; mo.disc_at = now_; }   // ended by its address, which is on its way
    }
    for (unsigned tag : now) { disc_at_[memop_[tag].tid] = now_; replay(tag, memop_[tag]); }
    uint64_t n_spared = 0;
    struct SparedPeak {
      MiuModel &s; const uint64_t &n;
      ~SparedPeak() { if (n) s.ppeak("spared_per_discard_peak", n); }
    } spared_peak{*this, n_spared};
    for (auto it = jobs_.begin(); it != jobs_.end();) {
      Job &j = *it;
      if (j.walk || j.store || j.atom || j.warp != w || j.promised || !inRange(robOf(j.tag), branch, tail)) { ++it; continue; }
      // A load sent safe runs to its completion, whatever is discarded
      // behind it (OA 528): MIU's own record, no range check needed.
      // discard-after-safe takes it all the same, which the check below
      // catches; safe-then-replay takes it past that check, for the one at
      // the completion.
      if (safe_.count(j.tag) && !ctl("discard-after-safe") && !ctl("safe-then-replay")) {
        pbin("discard_spares_safe");
        spared_[j.tid] = w;   // MA rev 389: holds the warp's ready until its last data write
        if (!spare_at_.count(w)) spare_at_[w] = now_;
        ++n_spared;
        ++it;
        continue;
      }
      if (safe_.count(j.tag) && !ctl("safe-then-replay"))
        k_.fail("miu: a bulk discard takes rob tag %u (RS row %u), which MIU sent safe (OA 528)",
                robOf(j.tag), j.rs_idx);
      for (auto o = outstanding_.begin(); o != outstanding_.end();)
        if (o->second.first == j.serial) {
          orphan_[o->first] = w;
          orphan_at_[o->first] = now_;
          ++orphans_[w];
          orphanTrace(w);
          k_.hit("orphan");
          o = outstanding_.erase(o);
        } else {
          ++o;
        }
      for (auto o = spm_out_.begin(); o != spm_out_.end();)
        if (o->second.first == j.serial) {
          spm_orphan_[o->first] = w;
          spm_orphan_at_[o->first] = now_;
          ++orphans_[w];
          orphanTrace(w);
          k_.hit("orphan");
          o = spm_out_.erase(o);
        } else {
          ++o;
        }
      if (k_.brk != "drop-replay") to_ooe_.push_back({j.memop_slot, replayMsg(j.tag, j.rs_idx), j.tid});
      disc_at_[j.tid] = now_;
      if (k_.brk == "replay-twice") to_ooe_.push_back({j.memop_slot, cmpl(j), j.tid});
      k_.hit("replay");
      it = jobs_.erase(it);
    }
    // MA-55 (WA-13 (2)) answers only a demotion's discard, told by branch ==
    // tail (the schema's encoding). OOE sends a demotion's range as (head - 1,
    // tail], equal only when its ROB is full or empty (ooe_core squashAfter),
    // so MIU cannot tell it from a mispredict's yet (MI-95): every discard is
    // answered, as before, once the warp's orphans are home. discard_whole
    // counts the discards that do carry branch == tail.
    // early-ready: reported at the discard, not when its orphans are home.
    if (branch == tail) pbin("discard_whole");
    // MI-100 (18) (WA-24 (18)): a ready owed by a discard that is no
    // demotion's (branch != tail): a mispredict's, until MI-95 tells them apart.
    else pbin("ready_nondemote");
    if (k_.brk != "no-ready") ready_disc_[w].push_back(now_);
    // MA-63: one ready owed per discard, sent once the orphans are home
    // (sendReady); early-ready sends it at once.
    ready(w);
  }

  /// A memop not started, ended by a discard: its replay completion.
  void replay(unsigned tag, const Memop &mo) {
    const Ch &c = ch();
    // An atomic's step is never replayed (schema text; OA's response re:TI
    // rev 365): a bulk discard exempts it.
    const unsigned mop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
    if (mop == kMemAtomicRead || mop == kMemAtomicWrite || atom_.count(robOf(tag)))
      k_.fail("miu: rob tag %u, an atomic's step, completed with status replay", robOf(tag));
    if (k_.brk != "drop-replay")
      to_ooe_.push_back(
          {mo.slot, replayMsg(tag, unsigned(get(mo.msg, c.ooe_miu, "rs_idx"))), mo.tid});
    k_.hit("replay");
    drainDown(mo.tid);   // an unstarted store, replayed: it never writes (MA-59 (b))
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    tried_.erase(tag);
    memop_.erase(tag);
    win_miss_.erase(tag);
    lost_.erase(tag);
  }

  // The fault lead (OI-125; AR's rev 314, MIU spec rev 61): lead_fault is
  // status == 1, set as the completion leaves, with its valid a cycle ahead
  // of the payload; a replay or a complete one never sets it. --break
  // lead-fault-replay sets it on a replay too (OA rev 376's first rule,
  // status nonzero), and --break lead-fault-drop never sets it on a fault;
  // OOE's equality must refuse both.
  /// A completion to OOE, on the memop's arrival slot. Every memop gets
  /// exactly one (ccv_miu_ooe), so it frees the memop's queue entry, and so
  /// its credit (MA-5). An atomic's more = 1 is not a second completion of
  /// this memop: OOE re-issues the steps as new memops (AR-21).

  // CCV_MIU_DISCARD_BOUND (MA rev 330 (a)), local until TI adds the param;
  // provisional until miu_out's RTL confirms it. From the discard landing to
  // its last replay's payload: the discard flopped (RST-1, CG-5), its
  // replays formed into the completion queue, every MQ entry of the slot's
  // completion ahead of the last, one a cycle (OOE never delays taking one:
  // fixed_latency, A-47), a data message already started first, and the
  // valid's lead (lead_fault), and a memop whose address is on its way at
  // the discard, ended when it lands (MIU's own pair lag; MA rev 336):
  // 2 + CCV_MEMOP_CREDITS + 1 + 1 + CCV_LAT_MIU_PAIR_LAG: TI's
  // CCV_MIU_DISCARD_BOUND. MA-64 (re:MI-125): under CCV_MIU_CREDIT_AT_RECORD
  // a slot also holds memops whose credits went home at their record, so
  // the bound adds the in-flight records, 4 + CCV_MEMOP_CREDITS +
  // CCV_MIU_MEMOPS_INFLIGHT + CCV_LAT_MIU_PAIR_LAG (25 at 8 records, 97 at
  // 80); the records are the run's, narrowed by the environment. Here until
  // TI derives it (MI-127). Replay order is unchanged.
  // TI-710 moves the parameter to the records form for every run; the
  // model keeps the switch, so it takes either form and derives its own.
  static constexpr unsigned kDiscardBase = 4 + ccv::prov::kMemopCredits + ccv::prov::kLatMiuPairLag;
  // MA re:MI-174 (TI-772): miu_out's late-completion threshold (MA rev 459)
  // sends a slot's replays CCV_CREDIT_DEPTH on, then idles a credit round
  // trip, so the bound adds RT x floor((N - 1) / D), N its replays (the
  // terms less the 4). RT is the param's, read back from its value; the
  // model's own hold is 4 on, 4 off (MI-174), and the assert holds the two
  // equal. Either form stands until TI's change lands.
  static constexpr unsigned kHoldSteps =
      (ccv::prov::kMemopCredits + ccv::kMiuMemopsInflight + ccv::prov::kLatMiuPairLag - 1) / ccv::kCreditDepth;
  static constexpr unsigned kHoldRt =
      ccv::prov::kMiuDiscardBound > kDiscardBase + ccv::kMiuMemopsInflight && kHoldSteps
          ? (ccv::prov::kMiuDiscardBound - kDiscardBase - ccv::kMiuMemopsInflight) / kHoldSteps
          : 0u;
  static_assert(ccv::prov::kMiuDiscardBound == kDiscardBase ||
                    ccv::prov::kMiuDiscardBound == kDiscardBase + ccv::kMiuMemopsInflight ||
                    (kHoldRt == 4 && ccv::prov::kMiuDiscardBound ==
                                         kDiscardBase + ccv::kMiuMemopsInflight + kHoldRt * kHoldSteps),
                "CCV_MIU_DISCARD_BOUND's derivation (MA rev 336, TI-710, TI-772)");
  unsigned discardBound() const {
    const unsigned recs = credit_at_rec_ ? recs_ : 0u;
    const unsigned n = ccv::prov::kMemopCredits + recs + ccv::prov::kLatMiuPairLag;
    const unsigned hold = late_cmpl_thr_on_ ? kHoldRt * ((n - 1) / ccv::kCreditDepth) : 0u;
    return kDiscardBase + recs + hold;
  }
  // replay-late: holds the first discard's replay one cycle past the bound.
  bool replayLate(uint64_t tid) {
    if (replay_late_done_ || !ctl("replay-late")) return false;
    const auto da = disc_at_.find(tid);
    if (da == disc_at_.end()) return false;
    if (now_ - da->second <= discardBound()) return true;
    replay_late_done_ = true;
    return false;
  }

  /// MA rev 366 (c): an address never meets a live job other than its own
  /// memop's, a killed memop's late address above all. Checked against
  /// ccv-sim's sequence number, which the address and its memop share.
  void addrMeets(unsigned rtag, uint64_t addr_tid, uint64_t memop_tid) {
    if (late_addr_tids_.erase(addr_tid))
      k_.fail("miu: rob tag %u's late address (its memop ended at a kill) meets a live job (MA rev 366 (c))", rtag);
    if (!addr_tid || !memop_tid || uidSeq(addr_tid) == uidSeq(memop_tid)) return;
    k_.fail("miu: rob tag %u's address (seq %llu) pairs with another instruction's memop (seq %llu) (MA rev 366 (c))",
            rtag, (unsigned long long)uidSeq(addr_tid), (unsigned long long)uidSeq(memop_tid));
  }
  /// The RS row MIU's own key holds for a completion: rs-echo corrupts the
  /// wire's copy only (OOE must refuse it), never MIU's bookkeeping (DI-103).
  unsigned rsOwn(const Bits &m) const {
    return unsigned(get(m, ch().miu_ooe, "rs_idx")) ^ (k_.brk == "rs-echo" ? 1u : 0u);
  }
  void sendCmpl(unsigned slot, const Bits &m, uint64_t tid) {
    const Ch &c = ch();
    // A load sent safe completes once, with status ok (MA rev 266; OA 533).
    if (!safe_.empty()) {
      const unsigned rt = unsigned(get(m, c.miu_ooe, "rob_tag"));
      const unsigned rs = rsOwn(m);
      if (safe_.erase(memKey(rt, rs))) {
        const unsigned st = unsigned(get(m, c.miu_ooe, "status"));
        if (st != kStatusComplete)
          k_.fail("miu: rob tag %u (RS row %u), sent safe, completes with status %u", rt, rs, st);
      }
    }
    {
      // OA 598 (b): one completion per memop, killed or not. cmpl-twice:
      // the first replay completion leaves twice, which must fail.
      const unsigned rt = unsigned(get(m, c.miu_ooe, "rob_tag"));
      const unsigned rs = rsOwn(m);
      if (!owed_cmpl_.erase(memKey(rt, rs)))
        k_.fail("miu: rob tag %u (RS row %u) completes with no memop owed one: a second completion (OA 598 (b))", rt, rs);
      if (!cmpl_twice_done_ && ctl("cmpl-twice") && get(m, c.miu_ooe, "status") == kStatusReplay) {
        cmpl_twice_done_ = true;
        sendCmpl(slot, m, tid);
        return;
      }
    }
    send(c.miu_ooe, slot, withLead(m), tid);
    if (auto da = disc_at_.find(tid); da != disc_at_.end()) {
      if (get(m, c.miu_ooe, "status") == kStatusReplay) {
        const uint64_t d = now_ - da->second;
        k_.peak("discard_replay_peak", d);
        ppeak("replay_peak", d);
        disc_peak_ = std::max(disc_peak_, d);
        if (d > discardBound())
          k_.fail("miu: rob tag %u's replay completes %llu cycles after its discard, past "
                  "the discard bound %u (CCV_MIU_DISCARD_BOUND, plus the records under credit-at-record; MA-64)",
                  unsigned(get(m, c.miu_ooe, "rob_tag")), (unsigned long long)d, discardBound());
      }
      disc_at_.erase(da);
    }
    if (auto fa = fill_at_.find(tid); fa != fill_at_.end()) {
      if (get(m, c.miu_ooe, "status") == kStatusComplete && now_ >= fa->second.at) {
        Lat &l = fa->second.rec ? lat_rec_ : lat_miss_;
        const uint64_t d = now_ - fa->second.at;
        ++l.n;
        l.sum += d;
        l.max = std::max(l.max, d);
      }
      fill_at_.erase(fa);
    }
    if (auto aa = ans_at_.find(tid); aa != ans_at_.end()) {
      if (get(m, c.miu_ooe, "status") == kStatusComplete) {
        const uint64_t d = now_ - aa->second;
        ++lat_ans_.n;
        lat_ans_.sum += d;
        lat_ans_.max = std::max(lat_ans_.max, d);
      }
      ans_at_.erase(aa);
    }
    if (ltrace_)
      std::fprintf(stderr, "LTRACE %llu cmpl tag %u\n", (unsigned long long)now_,
                   unsigned(get(m, c.miu_ooe, "rob_tag")));
    // AR 436 (b), under the run's declared exemptions: an A1's completion,
    // the first of its rob tag's two, keeps the entry and credit; its A3's,
    // the second, frees them: one credit, on A1's slot. An A1 that ends
    // otherwise (a fault or a replay: no A3 follows on this entry) frees as
    // any memop. Controls: a1-credit-at-cmpl returns A1's credit at its own
    // completion as well (iii); a3-credit-return one on A3's slot as well
    // (ii). Each is one credit too many on a slot.
    {
      const unsigned rt = unsigned(get(m, c.miu_ooe, "rob_tag"));
      if (auto kp = kept_.find(rt); kp != kept_.end()) {
        const unsigned st = unsigned(get(m, c.miu_ooe, "status"));
        if (!kp->second.a1_done && !kp->second.a3 && st != kStatusFault && st != kStatusReplay) {
          kp->second.a1_done = true;
          k_.hit("a1_entry_held");
          if (ctl("a1-credit-at-cmpl")) release(c.ooe_miu, kp->second.slot);
          return;
        }
        const unsigned a1 = kp->second.slot;
        const bool a3 = kp->second.a3;
        kept_.erase(kp);
        if (a3 && ctl("a3-credit-return")) release(c.ooe_miu, slot);
        slot = a1;   // the entry, and the credit, are A1's
      }
    }
    if (early_free_.erase(tid)) return;   // option B: freed at its last line's send
    if (!entries_[slot]) {
      k_.fail("miu: a last completion on slot %u, which holds no memop entry", slot);
      return;
    }
    if (keep_.erase(tid)) return;   // a store's entry stays until its drain
    freeEntry(slot, tid);
  }
  /// AR 436: an atomic's A1 entry, kept for its A3, by rob tag.
  struct Kept { unsigned slot = 0; bool a1_done = false, a3 = false; };
  std::map<unsigned, Kept> kept_;
  /// A load that frees at its last pass under option B once its cycle comes
  /// (the free loop's test without the cycle), and that cycle (MA-54).
  bool missFreeable(const Job &j) const {
    return !j.store && !j.walk && !j.atom && !j.spm && !j.rmw && !j.cmpl_sent && !j.lines.empty() &&
           j.next == j.lines.size() && (j.rec || (j.global && j.due && j.back < j.lines.size())) &&
           !early_free_.count(j.tid);
  }
  uint64_t missFreeAt(const Job &j) const {
    return j.rec ? j.last_any + kPastA2 : std::max(j.last_any + kPastA2, j.due + 1);
  }
  std::set<uint64_t> cred_early_;   ///< credits a control gave back before the entry freed
  /// A memop's MQ entry freed, and its credit returned, unless a drain that
  /// has waited past N_drain claims the credit (MIU tab, the drain): it is
  /// withheld until that drain goes.
  void freeEntry(unsigned slot, uint64_t tid = 0) {
    const Ch &c = ch();
    if (!entries_[slot]) {
      k_.fail("miu: an entry freed on slot %u, which holds none", slot);
      return;
    }
    --entries_[slot];
    if (tid && cred_early_.erase(tid)) return;   // its credit went back early (a control)
    for (auto &g : guard_)
      if (g.second < 0) {
        g.second = int(slot);
        k_.hit("drain_guard_withheld");
        return;
      }
    release(c.ooe_miu, slot);
  }
  /// A store's entry, when its life ends: discarded, or drained.
  void storeGone(const Job &j) {
    commit_at_.erase(j.tid);
    drainDown(j.tid);
    if (!j.entry) return;
    if (keep_.count(j.tid)) {
      // Its completion has not left yet: that frees the entry instead.
      keep_.erase(j.tid);
      return;
    }
    freeEntry(j.memop_slot);
  }
  std::set<uint64_t> keep_;             ///< stores whose completion keeps the entry
  // Translation (MIU tab, MA-8; Common tab rev 9): a 32-entry fully
  // associative TLB looked up in A2 on the memop's pages, and one walker,
  // shared with FET's ITLB, whose reads are DCU lookups on idle slots. Cold
  // at each kernel's start: the block is built per kernel. Translation is
  // the identity and a PTE's value is unused (AR 392), so a walk costs DCU
  // time and L1 capacity but never changes an address.
  /// CCV_MIU_TLB=cold: the TLB and walker as the MIU tab has them, cold at
  /// each kernel's start. Default warm: every page held, no walk, FET's
  /// ITLB answered at once, as the stub: a cold start moves every kernel's
  /// interleaving, which check-kernel's scenarios pin (open with MA).
  const bool tlb_on_ = [] {
    const char *v = std::getenv("CCV_MIU_TLB");
    return v && std::strcmp(v, "cold") == 0;
  }();
  miu::Tlb tlb_{miu::Pending::kTlbEntries};
  miu::Walker walker_{std::vector<unsigned>(std::begin(miu::Pending::kWalkBits),
                                            std::end(miu::Pending::kWalkBits)),
                      miu::Pending::kWalkBase, 16, miu::Pending::kPteBytes,
                      miu::Pending::kWalkExtra};
  bool walk_out_ = false;               ///< the walker's read is a job in flight
  std::map<uint64_t, uint64_t> walk_tid_;   ///< a page's walk, by the uid that asked first
  std::map<uint64_t, uint64_t> fet_tid_;    ///< FET's ITLB requests waiting on a walk
  std::set<unsigned> tlb_missed_;       ///< memops whose tlb_miss is counted
  /// A walk done: the data TLB filled, FET's refill sent.
  void walkDone() {
    const Ch &c = ch();
    const uint64_t vpn = walker_.doneVpn();
    const unsigned src = walker_.doneSrc();
    walk_tid_.erase(vpn);
    k_.hit("tlb_walk");
    if (src & miu::Walker::kData) tlb_.fill(vpn);
    if (src & miu::Walker::kItlb) {
      auto f = fet_tid_.find(vpn);
      Bits r = msgOf(c.miu_fet);
      put(r, c.miu_fet, "itlb_refill", vpn | uint64_t(1) << 32);   // execute [32] (FA-31 (2), MA 600; TI applies, MI-215)
      to_fet_.push_back({0, r, f == fet_tid_.end() ? 0 : f->second});
      if (f != fet_tid_.end()) fet_tid_.erase(f);
      k_.hit("itlb_walk");
    }
  }
  /// One cycle of the walker: its read, once due, starts as a DCU lookup on
  /// an idle slot (advance() sends it after the first passes).
  void walkCycle() {
    walker_.cycle();
    uint64_t a = 0;
    if (walk_out_ || !walker_.wantRead(a)) return;
    // walk-no-dcu: each level done without its read.
    if (k_.brk == "walk-no-dcu") {
      walker_.sent();
      if (walker_.got()) walkDone();
      return;
    }
    k_.hit("walk_reads");
    Job w;
    w.walk = true;
    w.tag = ~0u;
    w.warp = ~0u;
    const auto t = walk_tid_.find(walker_.curVpn());
    w.tid = t == walk_tid_.end() ? 0 : t->second;
    LineReq lr{a / kLine * kLine};
    lr.sub = 0;
    w.lines.push_back(lr);
    walker_.sent();
    walk_out_ = true;
    launch(w);
  }

  std::map<unsigned, int> guard_;       ///< drain guard by store tag: withheld slot, -1 not yet
  std::map<unsigned, uint64_t> head_at_;   ///< when a committed store became its warp's head
  bool armed_ = false, at_entry_ = false;
  std::array<unsigned, 8> entries_{};   ///< queue entries held, by memop slot

  /// AR 362: the lookup's set index leads it, from the formed address
  /// (the stub's line is its leader's); its bank is the index's low bits
  /// (AR 364). --break dcu-set-lead sends a wrong one, which DCU must refuse
  /// by name.
  void putIndexLead(Bits &r, uint64_t pa) {
    put(r, ch().miu_dcu, "lead_set_index", indexLeadSet(pa) ^ (k_.brk == "dcu-set-lead" ? 1u : 0u));
    // MA-30, AR 405: A2's fold of the lookup's PA (TI's hook; MI's to own).
    put(r, ch().miu_dcu, "pa_fold", paFold(pa) ^ (k_.brk == "miu-fold-flip" ? 1u : 0u));
  }

  Bits withLead(Bits m) {
    const Ch &c = ch();
    const unsigned st = unsigned(get(m, c.miu_ooe, "status"));
    put(m, c.miu_ooe, "lead_fault",
        (st == kStatusFault && k_.brk != "lead-fault-drop") ||
            (st == kStatusReplay && k_.brk == "lead-fault-replay"));
    return m;
  }

  Bits replayMsg(unsigned tag, unsigned rs_idx) {
    const Ch &c = ch();
    Bits m = msgOf(c.miu_ooe);
    put(m, c.miu_ooe, "rob_tag", robOf(tag));
    put(m, c.miu_ooe, "done_row", cmpl_row_[tag]);   // OI-85
    put(m, c.miu_ooe, "rs_idx", rs_idx);
    put(m, c.miu_ooe, "status", kStatusReplay);
    return m;
  }

  void ready(unsigned w) {
    if (k_.brk == "no-ready") return;
    // MA-63: no ready is lost; a second demotion before the first's ready
    // owes a second. ready-merge: the count kept as a bit, as MA-55 had it.
    if (!rdy_.demote(w, ctl("ready-merge")))
      k_.fail("miu: warp %u owes %u readies, past WA's bound %u (MA-63, MA rev 377)", w, rdy_.owed(w),
              miu::ReadyOwed::kMax);
    k_.peak("ready_owed_peak", rdy_.owed(w));
    ro_peak_ = std::max(ro_peak_, rdy_.owed(w));
    readyBooks(w);
  }
  /// MA rev 389 (re:MI-122): a load a bulk discard spares (OA 528) counts in
  /// its warp's orphan count for the ready only, from the discard until its
  /// last data write to RCU has left MIU; it keeps its data and completion,
  /// and the drain count is unchanged. Control ready-before-spared sends
  /// the ready anyway, which the check in sendReady catches.
  std::map<uint64_t, unsigned> spared_;   ///< spared loads by identity -> warp
  std::map<unsigned, uint64_t> spare_at_;  ///< warp -> its first sparing discard since its last ready
  unsigned sparedLive(unsigned w) {
    unsigned n = 0;
    for (auto it = spared_.begin(); it != spared_.end();) {
      const uint64_t t = it->first;
      bool live = false;
      for (const Job &j : jobs_) live = live || (!j.store && j.tid == t);
      for (const Q &q : to_rcu_) live = live || q.tid == t;
      for (const Timed &x : timed_) live = live || x.data.tid == t;
      for (const Timed &x : held_) live = live || x.data.tid == t;
      if (!live) { it = spared_.erase(it); continue; }
      n += it->second == w;
      ++it;
    }
    return n;
  }
  /// One pending ready a cycle, round robin over the warps (MA-55).
  void sendReady() {
    const Ch &c = ch();
    if (!anyOwed() || !free(c.miu_ready, 0)) return;
    for (unsigned i = 0; i != 64; ++i) {
      const unsigned w = (ready_rr_ + i) & 63u;
      if (!rdy_.owed(w)) continue;
      if (orphans_.count(w) && orphans_.at(w) && k_.brk != "early-ready") continue;
      const unsigned sp = sparedLive(w);
      if (sp && !ctl("ready-before-spared")) { pbin("ready_held_spared"); continue; }
      if (sp)
        k_.fail("miu: warp %u's ready goes with %u spared loads still to write (MA rev 389)", w, sp);
      if (const auto sa = spare_at_.find(w); sa != spare_at_.end()) {
        ppeak("ready_spared_wait_peak", now_ - sa->second);
        spare_at_.erase(sa);
      }
      Bits r = msgOf(c.miu_ready);
      put(r, c.miu_ready, "warp_id", w);
      send(c.miu_ready, 0, r, makeUid(IdClass::kNone, 0));
      ready_at_[w] = now_;
      if (auto rd = ready_disc_.find(w); rd != ready_disc_.end() && !rd->second.empty()) {
        addLat(lat_ready_, now_ - rd->second.front());
        rd->second.pop_front();
      }
      rdy_.sent(w);
      readyBooks(w);
      ready_rr_ = (w + 1) & 63u;
      return;
    }
  }
  /// A warp's orphan count fell to zero: its demotion, if one waits, is ready.
  void orphansHome(unsigned) {}   // MA-63: sendReady polls the count

  /// Committed stores first (they are older than anything still issuing),
  /// then the oldest memop whose address has arrived.
  void start() {
    const Ch &c = ch();
    // The drain (MA-11): committed stores in commit order per warp, so each
    // warp's oldest is the one that may go, the oldest of those first. One
    // waits only while a write to one of its lines is in flight (DCU keeps
    // a line's requests in order, and st.pred's read-merge-write keeps its
    // line to itself) or an atomic's pass holds one; never for a read, so
    // another warp's loads, which never wait (MA-11), cannot starve it.
    {
      // A warp's head that has waited N_drain cycles withholds one memop
      // credit until it goes (guard_), so stores cannot starve under
      // full-rate issue.
      std::set<unsigned> seen;
      for (auto it = committed_.begin(); it != committed_.end(); ++it) {
        if (!seen.insert(it->warp).second) continue;
        // CCV_MIU_HOLD_STORE=n (MI-100 (14), WA-24 (14)): the warp's head
        // waits n cycles from its commit, so a store outlives its CTA's last
        // exit and RAU's drain_wait must see the bit low (MI-101).
        if (hold_store_) {
          const auto ca = commit_at_.find(it->tid);
          if (ca != commit_at_.end() && now_ < ca->second + hold_store_) {
            k_.hit("store_held");
            continue;
          }
          if (ca != commit_at_.end()) commit_at_.erase(ca);
        }
        const uint64_t since = head_at_.emplace(it->tag, now_).first->second;
        const bool waits = inFlight(*it, kAnyWrite) || held(*it);
        if (waits) {
          if (held(*it)) k_.hit("atomic_hold_wait");
          if (now_ - since >= miu::Pending::kDrainWait && !guard_.count(it->tag)) {
            guard_[it->tag] = -1;
            k_.hit("drain_guard");
          }
          continue;
        }
        head_at_.erase(it->tag);
        auto g = guard_.find(it->tag);
        if (g != guard_.end()) {
          if (g->second >= 0) release(c.ooe_miu, unsigned(g->second));
          guard_.erase(g);
        }
        // Its write holds an in-flight record until its last line is
        // answered (MA-34, AR 419 (2)); with none free it waits at A1.
        if (recFull()) break;
        Job cj = *it;
        committed_.erase(it);
        // A predicate store drains as a read-merge-write of its word (MIU
        // spec rev 25, O-63): its line read and held, then the merged word
        // written. With no lane in its mask, nothing is read or written.
        if (cj.pxfer) cj.rmw = 1;
        if (!(cj.pxfer && cj.lines.empty())) launch(cj);
        else storeGone(cj);
        break;
      }
    }
  memops:
    // An atomic's write (AR-21) goes first, wherever it lies in order_ once
    // its data has come: its pass holds lines a memop ahead of it may wait
    // on, so it must never wait behind one.
    for (unsigned t : order_)
      if (addr_.count(t) && get(memop_[t].msg, c.ooe_miu, "mem_op") == kMemAtomicWrite) {
        // Its write uses the record its A1 took and kept (MA rev 426), so
        // it never waits for one behind loads on its held lines.
        atomWrite(t);
        break;
      }
    // Every memop with its address, in issue order. tryStart() takes it out
    // of order_ when it starts, so iterate a copy.
    // A global load that waits at its A2 has lost the L1 contract for a
    // reason A2 knows, and says so early (MA-4's no-hit; MIU tab, ordering).
    const std::deque<unsigned> ready(order_);
    std::set<unsigned> held_warps;   // warps with an older load held at A2
    for (unsigned t : ready) {
      if (!addr_.count(t)) continue;
      const bool ld = contracted(t);
      const unsigned w = unsigned(get(memop_[t].msg, c.ooe_miu, "warp_id"));
      const bool was_lost = lost_.count(t) != 0;
      // With every in-flight record taken (MA-34, AR 419 (2)) it waits
      // at A1, as any held memop: a global load loses its L1 hit.
      const bool full = recFull() && !atomHoldsRec(t);
      if (full) pbin("miu_memop_rec_full");
      if (!full && tryStart(t)) {
        // MI-3: a younger load passing its warp's held one (MA rev 123).
        if (ld && held_warps.count(w)) k_.hit("ld_pass_held");
        continue;
      }
      if (!memop_.count(t) || !ld) continue;
      held_warps.insert(w);
      if (was_lost) continue;
      lost_.insert(t);
      k_.hit("l1_held_lost");
      const Memop &mo = memop_[t];
      noHit(mo.at, mo.slot, t, unsigned(get(mo.msg, c.ooe_miu, "rs_idx")), addr_[t].tid);
    }
  }
  /// In-flight records (MA-34, AR 419 (2)): a memop past A1 with lines
  /// still owed holds one of CCV_MIU_MEMOPS_INFLIGHT until its last line
  /// is answered; the walker's PTE reads hold none. CCV_MIU_MEMOPS_INFLIGHT
  /// in the environment narrows it for a coverage run.
  const unsigned recs_ = [] {
    const char *v = std::getenv("CCV_MIU_MEMOPS_INFLIGHT");
    const unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : 0;
    return n >= 1 && n < ccv::kMiuMemopsInflight ? n : ccv::kMiuMemopsInflight;
  }();
  /// Whether memop `t` is an atomic's later A1 whose record its first
  /// pass took and keeps (MA rev 426): it needs no free one.
  bool atomHoldsRec(unsigned t) {
    if (get(memop_[t].msg, ch().ooe_miu, "mem_op") != kMemAtomicRead) return false;
    const auto a = atom_.find(robOf(t));
    return a != atom_.end() && a->second.rid >= 0;
  }
  bool recFull() {
    presel();
    if (a1_at_ != now_) { a1_at_ = now_; pbin("rec_a1_cycles"); }
    // Records held: memops past A1 with lines owed (a st.pred's from its
    // read to its write), and each atomic's from its first A1 to its last
    // A3 (MA rev 426), however many passes it takes.
    unsigned n = 0;
    for (const Job &j : jobs_)
      if (!j.walk && !j.atom && (j.rec || j.back < j.lines.size() || j.rmw == 1)) ++n;
    for (const auto &a : atom_) n += a.second.rid >= 0;
    if (n > recs_) k_.fail("miu: %u records held, over %u (MA rev 338)", n, recs_);
    if (n >= recs_) return true;
    if (ctl("presel-off")) return false;
    for (int p : ps_)
      if (p >= 0) return false;
    // Free records, none preselected yet: the cost of MA rev 338's rule.
    if (short_at_ != now_) { short_at_ = now_; pbin("rec_presel_short"); }
    return true;
  }
  /// The records in four quarters, each quarter's next free record
  /// preselected (MA rev 338, MIU tab rev 288; miu_rec's ps): a record
  /// freed this cycle is preselected from the next, and a taken
  /// preselection is refilled from the next cycle.
  int ps_[4] = {-1, -1, -1, -1};
  std::vector<bool> rbusy_prev_;
  uint64_t presel_at_ = ~uint64_t(0), a1_at_ = ~uint64_t(0), short_at_ = ~uint64_t(0);
  void presel() {
    if (presel_at_ == now_) return;
    presel_at_ = now_;
    std::vector<bool> busy(recs_, false);
    // An atomic's record is its Atom's, held from its first A1 to its last
    // A3. atom-rec-release-a1 frees it once its A1's lines are back, as a
    // load's would be, so its A3 finds none (the CHECK in atomWrite).
    for (auto &[tag, a] : atom_) {
      if (a.rid < 0) continue;
      if (ctl("atom-rec-release-a1") &&
          std::none_of(jobs_.begin(), jobs_.end(), [&, t = tag](const Job &j) {
            return j.atom && robOf(j.tag) == t && j.back < j.lines.size();
          })) {
        a.rid = -1;
        continue;
      }
      busy[unsigned(a.rid)] = true;
    }
    for (Job &j : jobs_) {
      if (j.rid < 0 || j.atom) continue;
      // A st.pred's read-merge-write keeps its record from the read to the
      // write (rmw 1 is its read, answered, before merge() raises the write).
      if (j.walk || !(j.rec || j.back < j.lines.size() || j.rmw == 1)) j.rid = -1;   // freed
      else busy[unsigned(j.rid)] = true;
    }
    if (rbusy_prev_.size() != recs_) rbusy_prev_.assign(recs_, false);
    const unsigned qn = (recs_ + 3) / 4;
    for (unsigned q = 0; q < 4; ++q) {
      if (ps_[q] >= 0) continue;
      for (unsigned r = q * qn; r < std::min(recs_, (q + 1) * qn); ++r)
        if (!busy[r] && !rbusy_prev_[r]) { ps_[q] = int(r); break; }
    }
    rbusy_prev_ = busy;
  }
  /// Memops that waited at A2: started later, never as hits.
  std::set<unsigned> lost_;
  /// Memops that have been through A1 and wait in the queue.
  std::set<unsigned> tried_;
  /// Whether memop `t` is a load under the L1-hit contract: .global, not a
  /// store, an atomic or a fence.
  bool contracted(unsigned t) {
    const Ch &c = ch();
    const Bits &m = memop_[t].msg;
    const unsigned op = unsigned(get(m, c.ooe_miu, "mem_op"));
    return get(m, c.ooe_miu, "space") == kSpaceGlobal &&
           (op == kMemLoad || op == kMemPredLoad);
  }

  /// One memop's A1/A2: its address, faults and eligibility, then its
  /// lookups or its wait. False: it waits (a window fill, a fence, an older
  /// store of its warp, an atomic's hold), and tries again next cycle.
  bool tryStart(unsigned tag) {
    const Ch &c = ch();
    auto a = addr_.find(tag);
    if (a == addr_.end()) return false;
    // A1 is once: a memop held at A2 tries again from its queue entry, and
    // a bin A1 reaches counts once a memop (tried_ marks it counted), on
    // whichever try first reaches it.
    // A fence not yet complete holds its warp's younger memops (IS-11):
    // they issued after it, in program order per warp (OI-15).
    {
      const unsigned w = unsigned(get(memop_[tag].msg, c.ooe_miu, "warp_id"));
      for (unsigned t : order_) {
        if (t == tag) break;
        const Bits &om = memop_[t].msg;
        if (get(om, c.ooe_miu, "mem_op") == kMemFence && unsigned(get(om, c.ooe_miu, "warp_id")) == w) {
          k_.hit("fence_hold");
          return false;
        }
      }
    }
    const Memop mo = memop_[tag];   // a copy: memop_[tag] is erased below (DI-9)
    // The launch-slot form (TI-31): its window must be in the table. If not,
    // the memop waits, and every one behind it, while its line is read: an
    // L1 miss, never a hit (AR's response). no-window-fill: the table is
    // taken as filled, its words zero.
    const bool slot = get(mo.msg, c.ooe_miu, "slot_form") != 0;
    // The interleaved local form (IS-19) takes local_base from the CTA's
    // ccv_rau_miu_cta (TI-47), so it never waits for the line.
    const bool local = get(mo.msg, c.ooe_miu, "local_form") != 0;
    const unsigned cta = unsigned(get(mo.msg, c.ooe_miu, "cta_slot"));
    const unsigned k = unsigned(get(mo.msg, c.ooe_miu, "arg_slot"));
    if (slot && k_.brk != "no-window-fill" && !(win_[cta].valid >> k & 1u)) {
      const uint64_t line = slotAddr(win_[cta], k) / kLine * kLine;
      win_miss_.insert(tag);
      for (const auto &f : fills_)
        if (f.second.cta == cta && f.second.line == line && f.second.gen == win_[cta].gen)
          return false;                                         // on its way
      // Its read needs its bank's entry credit (MA-25), as any lookup.
      if (!bankCan(bankOf(line), false)) {
        fill_held_.insert(tag);
        k_.hit("credit_hold");
        return false;
      }
      // One lookup a bank a cycle (MA-27; DCU's CHECK): the fill yields to
      // a bank this cycle's first passes or an earlier fill took, and
      // advance() keeps later passes off the fill's (wf_banks_; TI-544).
      if ((firstPassBanks() | wf_banks_) >> bankOf(line) & 1u) {
        k_.hit("window_fill_bank_wait");
        return false;
      }
      const uint32_t owned = firstPassSlots();
      for (unsigned s = 0; s != kChans[c.miu_dcu].rate; ++s) {
        if ((owned >> s & 1u) || !free(c.miu_dcu, s)) continue;
        if (!ids_.any(s)) { idStall(s); continue; }
        bankTake(bankOf(line), false);
        wf_banks_ |= 1u << bankOf(line);
        if (fill_held_.erase(tag)) k_.hit("credit_hold_then_sent");
        Bits r = msgOf(c.miu_dcu);
        const unsigned id = ids_.take(s);
        put(r, c.miu_dcu, "req_id", id);
        put(r, c.miu_dcu, "phys_addr", line);
        putIndexLead(r, line);
        put(r, c.miu_dcu, "size", kSizeLine);
        put(r, c.miu_dcu, "coh_op", kCohRead);
        send(c.miu_dcu, s, r, makeUid(IdClass::kTxn, uidSeq(mo.tid), 0, /*owned=*/true));
        fills_[id] = {cta, line, win_[cta].gen};
        k_.hit("window_fill");
        k_.hit("dcu_lookups");
        break;
      }
      return false;
    }
    // A fence (IS-11): every older store of its warp written to DCU before
    // it completes, so what follows it, a barrier arrive among them (TI-40),
    // comes after those writes are visible to every warp. Memops arrive in
    // program order per warp, so the warp's stores still uncommitted here are
    // all older; one committed but not yet written waits in committed_ or in
    // flight. No kernel here can see a fence that does not wait: this MIU
    // also holds any load while a store to its line is in flight.
    if (get(mo.msg, c.ooe_miu, "mem_op") == kMemFence) {
      const unsigned w = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
      // MA 652 (MI-234): a fence's pipes are 0xF, so its address rides slot
      // 0, its issue slot and ctz(pipes) alike. Checked on its first visit
      // only (a waiting fence comes back here each cycle); control
      // addr-slot fails it as it fails every other checked memop.
      if (!fence_waited_.count(tag)) {
        // Control fence-pipes drops pipe 3 from what the check reads.
        const unsigned pp = unsigned(get(mo.msg, c.ooe_miu, "pipes")) & (ctl("fence-pipes") ? 0x7u : 0xFu);
        const unsigned lead = ctl("addr-slot") ? 1u : 0u;
        if (pp != 0xFu)
          k_.fail("miu: rob tag %u, a fence, has pipes %x, not f (MA 652)", robOf(tag), pp);
        else if (a->second.slot != lead)
          k_.fail("miu: rob tag %u, a fence, has its address on slot %u, not slot %u (MA 652)",
                  robOf(tag), a->second.slot, lead);
      }
      bool pending = false;
      for (const auto &st : stores_) pending = pending || st.second.warp == w;
      for (const Job &cj : committed_) pending = pending || cj.warp == w;
      for (const Job &f : jobs_) pending = pending || (f.store && f.warp == w);
      if (pending) { k_.hit("fence_wait"); fence_waited_.insert(tag); return false; }
      // AR-505 (4): one with nothing unwritten completes at its A1.
      if (!fence_waited_.erase(tag)) pbin("fence_immediate");
      Job f;
      f.tag = tag;
      f.warp = w;
      f.memop_slot = mo.slot;
      f.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
      f.tid = a->second.tid;
      to_ooe_.push_back({f.memop_slot, cmpl(f), f.tid});
      order_.erase(std::find(order_.begin(), order_.end(), tag));
      tried_.erase(tag);
      memop_.erase(tag);
      addr_.erase(a);
      k_.hit("fence");
      return true;
    }
    Job j;
    j.tag = tag;
    const unsigned mop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
    j.store = mop == kMemStore || mop == kMemPredStore;
    j.atom = mop == kMemAtomicRead ? 1u : 0u;
    j.pxfer = mop == kMemPredLoad || mop == kMemPredStore;
    j.memop_slot = mo.slot;
    j.warp = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
    j.phys_dst = unsigned(get(mo.msg, c.ooe_miu, "phys_dst"));
    j.phys_pred = unsigned(get(mo.msg, c.ooe_miu, "phys_pred"));
    j.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
    j.dst_pos = unsigned(get(mo.msg, c.ooe_miu, "dst_pos"));
    j.chw = unsigned(get(mo.msg, c.ooe_miu, "chwidth"));
    j.xsize = unsigned(get(mo.msg, c.ooe_miu, "xfer_size"));
    j.xsigned = get(mo.msg, c.ooe_miu, "xfer_signed") != 0;
    j.addr_slot = a->second.slot;
    j.tid = a->second.tid;
    // MA 642 (RI-119, OA 730): a load's, an atomic's or a GPR store's address
    // rides rcu_miu_addr on its data's lowest pipe, ctz(pipes). RTL miu_pair
    // pairs by that slot, so a wrong one mispairs there, while this model,
    // pairing by rob tag, would stay silent. A fence's is checked where it
    // is handled, above (MA 652). A predicate transfer (ld.pred, st.pred,
    // and their LOCAL forms) holds all four pipes (MA 653, OI-458) with its
    // address on P0 (RI-131), so its pipes must read 0xF and it is then
    // checked as the rest are; control pxfer-pipes drops pipe 3 from what
    // that reads.
    if (j.pxfer) {
      const unsigned pp = unsigned(get(mo.msg, c.ooe_miu, "pipes")) & (ctl("pxfer-pipes") ? 0x7u : 0xFu);
      if (pp != 0xFu)
        k_.fail("miu: rob tag %u (mem_op %u), a predicate transfer, has pipes %x, not f (MA 653)",
                robOf(tag), mop, pp);
    }
    if (mop == kMemLoad || mop == kMemStore || mop == kMemAtomicRead || mop == kMemAtomicWrite || j.pxfer) {
      // Control addr-slot takes the lead a pipe up (mod 4), which every
      // checked memop must then fail.
      const unsigned pp = unsigned(get(mo.msg, c.ooe_miu, "pipes"));
      const unsigned lead = pp ? (unsigned(__builtin_ctz(pp)) + (ctl("addr-slot") ? 1u : 0u)) % 4u : 0u;
      if (pp != 0 && j.addr_slot != lead)
        k_.fail("miu: rob tag %u (mem_op %u) has its address on slot %u, but its pipes %x put it on slot %u "
                "(MA 642)",
                robOf(tag), mop, j.addr_slot, pp, lead);
    }
    // The L1 contract (A-46, A-61): a hit's completion reaches OOE at its
    // issue + CCV_LAT_L1_CMPL. The memop's arrival says when OOE issued it,
    // since it left on that cycle and the link is fixed, so the completion
    // must leave MIU CCV_LAT_L1_CMPL less both crossings after it arrived.
    // Timed from the issue, not from when MIU got to it: a load MIU starts
    // late cannot be a hit, and one whose address came early is not early.
    j.due = mo.at + ccv::prov::kLatL1Cmpl - crossing(c.ooe_miu) - crossing(c.miu_ooe) -
            (k_.brk == "early-hit" ? 1 : 0);
    const Bits am = a->second.msg;   // a copy: addr_ is erased below (DI-9)
    // Two DIFFERENT masks: the issue mask from OOE, and active = issue AND
    // guard from RCU. They differ for any predicated op, correctly; what
    // must hold is that no lane is active outside the issue group.
    j.active = uint32_t(get(am, c.rcu_miu, "active_mask"));
    const uint32_t issue = uint32_t(get(mo.msg, c.ooe_miu, "issue_mask"));
    // The AGU (§5.1): .global is (base << 16) + (index << scale) + disp, and
    // the scale is log2 of the element size, from chwidth, when enabled.
    // .shared has no window shift. disp is sign-extended from CCV_W_DISP.
    const FieldDesc &df = field(c.ooe_miu, "disp");
    const uint64_t draw = get(mo.msg, c.ooe_miu, "disp");
    const int64_t disp = int64_t(draw << (64 - df.width)) >> (64 - df.width);
    const unsigned chw = unsigned(get(mo.msg, c.ooe_miu, "chwidth"));
    // O-80: a sized form's transfer is its opcode's, else rdata's width;
    // the scale, alignment and bytes moved all follow the transfer.
    // xfer-ignored: the transfer taken from rdata's width alone.
    const unsigned xs = k_.brk == "xfer-ignored" ? 0u : j.xsize;
    const unsigned nb = k_.brk == "wide-xfer" ? 4u : xs == 1 ? 1u : xs == 2 ? 2u : spanOf(chw);
    j.bytes = nb;
    const unsigned sh = get(mo.msg, c.ooe_miu, "scale_en") ? (nb == 4 ? 2u : nb == 2 ? 1u : 0u) : 0;
    const bool global = get(mo.msg, c.ooe_miu, "space") == kSpaceGlobal;
    j.global = global;
    // The base is per lane (TI-32), or a launch slot's window (TI-31).
    // window-from-base: a slot form's window taken from base_per_lane.
    if (win_miss_.count(tag)) j.hit = false;
    const bool from_win = slot && k_.brk != "window-from-base";
    if (slot && tried_.insert(tag).second) k_.hit("slot_form");
    // O-69's address (IS-19): lane l's byte b of the warp's spill frame is
    // ((local_base + CCV_LANE_CONTEXTS) << 16) + (ctx << 22) + 128 (b / 4)
    // + 4l + b % 4, ctx the warp's hardware context, which MIU forms from
    // the memop's warp_id and its core's index (OA's proposal IS-19).
    // local-no-ctx: ctx taken as 0, so every warp spills to one frame.
    // local-base-slot: local_base taken from the wrong word, launch slot 0's,
    // which is 0 here.
    const uint64_t lbase = k_.brk == "local-base-slot" ? 0 : lbase_[cta];
    const uint64_t ctx = k_.brk == "local-no-ctx"
                             ? 0 : (uint64_t(ccv::prov::kCoreId) << ccv::kWWarpId) | j.warp;
    auto localAddr = [&](uint64_t b, unsigned l) {
      return ((lbase + ccv::prov::kLaneContexts) << 16) + (ctx << 22) + 128 * (b / 4) + 4 * l + b % 4;
    };
    // A predicate transfer has one address, lane 0's base whether or not
    // lane 0 is active (O-62), and moves a predicate's word: every active
    // lane names it, so F-RO's lanes and a fault's are the issue mask's.
    // xfer-low-lane: the lowest active lane's base, the slot that moves
    // when a group splits.
    if (j.pxfer) {
      const unsigned bl = k_.brk == "xfer-low-lane" && j.active ? __builtin_ctz(j.active) : 0;
      // In the local form, warp-scoped: the formula's address with l = 0.
      const uint64_t a =
          local ? localAddr(uint64_t(disp), 0)
                : (uint64_t(getLane(am, c.rcu_miu, "base_per_lane", bl)) << (global ? 16 : 0)) +
                      uint64_t(disp);
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l) & 1u) j.addr[l] = a;
      j.pdata = getLane(am, c.rcu_miu, "store_data", 0);
    }
    for (unsigned l = 0; l != kLanes && !j.pxfer; ++l)
      if ((j.active >> l) & 1u && local) {
        j.addr[l] = localAddr(uint64_t(disp), l);
      } else if ((j.active >> l) & 1u) {
        const uint64_t b = from_win ? uint64_t(win_[cta].w[k])
                                    : uint64_t(getLane(am, c.rcu_miu, "base_per_lane", l));
        j.addr[l] = (b << (global ? 16 : 0)) +
                    (uint64_t(getLane(am, c.rcu_miu, "index_per_lane", l)) << sh) +
                    uint64_t(disp);
      }
    // O-83 (option W, DA tab rev 95; ISA section 5.9): a .global access in a
    // form that takes rbase is interleaved when lane d's rbase lies in the
    // private run, d the lowest lane of the ISSUE mask whether or not its
    // predicate is set. W = local_base + %privoff, local_base from the CTA's
    // ccv_rau_miu_cta (TI-47). Each lane's offset b is its own, from
    // its own rbase; lane l's byte b is at R(ctx) + 128 (b / 4) + 4l + b % 4,
    // past the run's own windows, and b outside [0, L) is F-ADDR, as is an
    // ordinary access into the run's own windows, which name logical offsets
    // only. ld.pred/st.pred: lane d's b with l = 0. The launch-slot and
    // local forms, and .shared, are never interleaved.
    // priv-lane0: the decision on lane 0's rbase (ccv-sim's
    // -ccv-test-priv-lane0), which a diverged group with lane 0 off gets wrong.
    // priv-no-ctx: R(ctx) taken at ctx 0, so every warp shares one region.
    uint32_t pbad = 0;
    if (global && issue) {
      const uint64_t W = lbase_[cta] + 3ull * ccv::prov::kLaneContexts;
      const unsigned pk = unsigned(__builtin_ctz(ccv::prov::kPrivWindows));
      const int64_t L = int64_t(ccv::prov::kPrivWindows) << 16;
      const unsigned d = k_.brk == "priv-lane0" ? 0u : unsigned(__builtin_ctz(issue));
      const uint64_t rbd = getLane(am, c.rcu_miu, "base_per_lane", d);
      if (!slot && !local && (rbd >> pk) == (W >> pk)) {
        const uint64_t pctx = k_.brk == "priv-no-ctx" ? 0 : ctx;
        const uint64_t R = ((W + ccv::prov::kPrivWindows) << 16) + pctx * 32 * uint64_t(L);
        auto bOf = [&](unsigned l, bool idx) {
          const int64_t rb = int64_t(getLane(am, c.rcu_miu, "base_per_lane", l));
          const int64_t ix = idx ? int64_t(uint64_t(getLane(am, c.rcu_miu, "index_per_lane", l)) << sh) : 0;
          return ((rb - int64_t(W)) << 16) + ix + disp;
        };
        auto cell = [&](int64_t b, unsigned l) {
          return R + 128 * uint64_t(b / 4) + 4 * uint64_t(l) + uint64_t(b % 4);
        };
        const int64_t bd = bOf(d, false);
        for (unsigned l = 0; l != kLanes; ++l) {
          if (!((j.active >> l) & 1u)) continue;
          const int64_t b = j.pxfer ? bd : bOf(l, true);
          if (b < 0 || b >= L) pbad |= 1u << l;
          else j.addr[l] = cell(b, j.pxfer ? 0u : l);
        }
        if (tried_.insert(tag).second) k_.hit("priv_form");
      } else {
        for (unsigned l = 0; l != kLanes; ++l)
          if ((j.active >> l & 1u) && !local && (j.addr[l] >> 16 >> pk) == (W >> pk)) pbad |= 1u << l;
      }
    }
    // .shared (CP-33): the offset into the CTA's region, modulo 2^32, which
    // ccv-sim names; SPM's byte address is the region's first byte plus it.
    // An SPM access is never an L1 hit. ccv-sim keeps the carry (task: CP-33),
    // so no kernel here crosses 2^32.
    j.spm = !global;
    if (j.spm) {
      j.hit = false;
      const auto sp = spm_.find(cta);
      const uint64_t sbase = sp == spm_.end() ? 0 : sp->second.first;
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l) & 1u) {
          j.addr[l] &= 0xffffffffu;
          j.paddr[l] = sbase + j.addr[l];
        }
    }
    // Lines touched by ACTIVE lanes, in first-touch order; each lane moves
    // the transfer above (AR-24 (d): its data register's width, 4, 2 or 1
    // bytes, or O-80's sized form's). An inactive lane's address is never
    // looked at. wide-xfer: every access moves four bytes, as the
    // 32-bit-only stubs did.
    std::map<uint64_t, size_t> at;
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!((j.active >> l) & 1u)) continue;
      // one-line: MIU takes the warp's access to lie in the line its first
      // active lane falls in, so the lanes past a line boundary are wrong.
      const uint64_t line = k_.brk == "one-line" && !j.lines.empty() ? j.lines[0].line : keyOf(j, l);
      if (!at.count(line)) {
        at[line] = j.lines.size();
        j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
      }
      if (j.store && !j.pxfer) {   // a predicate store's word lands at its drain's merge
        LineReq &lr = j.lines[at[line]];
        const uint32_t v = getLane(am, c.rcu_miu, "store_data", l);
        for (unsigned b = 0; b != nb; ++b) {
          const unsigned off = offOf(j, l) + b;
          lr.data[off] = uint8_t(v >> (8 * b));
          lr.mask[off] = true;
        }
      }
    }
    // MA-27 (AR 400): A1 launches a contracted load's leader lookups, one a
    // group on the footprint's slots, before A2 knows whether they stand;
    // A2 sets drop on those it finds a TLB miss, a fault, a page split, a
    // lane off its leader's line, a bank conflict or a duplicate leader on
    // (dropAll, planFirstPass). Only on the load's first A1 (lost_ marks a
    // retry). Holds A1 knows from flopped state (a write in flight, an
    // atomic's hold, a fence) launch nothing; an older store's overlap,
    // found at A2, drops them (drop_held; MI-19 (3c), MA rev 147).
    std::vector<std::pair<unsigned, uint64_t>> leads;
    if (!j.store && !j.atom && j.global && j.active && contracted(tag) && !lost_.count(tag))
      leads = leadersOf(j, unsigned(get(memop_[tag].msg, c.ooe_miu, "pipes")));
    auto dropAll = [&](const char *why) {
      for (const auto &[s, line] : leads) drops_.push_back({now_ + 1, s, line, j.tid, why});
      leads.clear();
    };
    // A load waits, and every memop behind it, while a write of its warp to
    // one of its lines is in flight (MA-11: own warp only; DCU keeps a
    // line's requests in arrival order, so another warp's write needs none).
    if (!j.store && inFlight(j, kOwnWrite)) return false;   // (MI-19: no drop launched)
    // It also waits while an OLDER store of its warp to one of its lines
    // has not committed (MIU's disambiguation, MIU spec): this MIU forwards
    // nothing, so the load reads the line once the store's write has
    // landed. Memops issue in program order per warp (OI-15), so every
    // older store is already here; a younger one's write the load must not
    // see, and is not waited for (spinwait: lane 0's flag load behind lane
    // 1's store; AR's response TI-27 (d)).
    // no-st-wait: the load reads past the older store, and sees the flag
    // still clear.
    if (!j.store && k_.brk != "no-st-wait" && olderStore(j)) {
      // Found at A2 from this load's address, after A1 launched its
      // lookups: they drop (MI-19 (3c), MA rev 147). The holds above and
      // below come from flopped state A1 reads, and launch nothing.
      dropAll("drop_held");
      k_.hit("st_ld_wait");
      return false;
    }
    // And while an atomic's pass holds one of its lines (V-72). A store
    // waits at its drain.
    if (!j.store && held(j)) { k_.hit("atomic_hold_wait"); return false; }
    // A2's TLB (MA-8), under CCV_MIU_TLB=cold: every page the active lanes
    // touch must be held; a page that is not starts a walk and the memop
    // waits in its queue entry (a contracted load loses its contract:
    // start() sends its no-hit). Before any bin counts, so a retry counts
    // nothing twice. A memop with a faulting lane (F-ADDR, the private
    // run's) never walks: its fault comes first. No .global address may fall
    // in the page tables (Common tab rev 9).
    bool two_page = false;
    if (tlb_on_ && j.global && j.active && !pbad) {
      std::set<uint64_t> pages;
      bool faults = false;
      for (unsigned l = 0; l != kLanes; ++l)
        if (j.active >> l & 1u) {
          const uint64_t va = j.addr[l];
          if (va >> ccv::kAddrBits) faults = true;
          if (va >= miu::Pending::kWalkBase && va - miu::Pending::kWalkBase < walker_.span())
            k_.fail("miu: rob tag %u lane %u's address %llx lies in the page tables", tag, l,
                    (unsigned long long)va);
          pages.insert(va >> 16);
        }
      bool missing = false;
      // walk-before-faddr: the fault's pages walked first, as if F-ADDR came
      // after translation; a page past the 48-bit VA then reaches the walker.
      if (!faults || k_.brk == "walk-before-faddr")
        for (uint64_t vpn : pages)
          if (!tlb_.holds(vpn)) {
            if (vpn >> (ccv::kAddrBits - 16))
              k_.fail("miu: rob tag %u walks page %llx, past the 48-bit VA (F-ADDR comes first)",
                      tag, (unsigned long long)vpn);
            missing = true;
            walk_tid_.emplace(vpn, a->second.tid);
            walker_.request(vpn, miu::Walker::kData);
          }
      if (missing) {
        if (tlb_missed_.insert(tag).second) k_.hit("tlb_miss");
        dropAll("drop_tlb");
        return false;
      }
      if (!faults) for (uint64_t vpn : pages) tlb_.lookup(vpn);
      if (faults && k_.brk == "walk-before-faddr")
        for (uint64_t vpn : pages) if (!tlb_.holds(vpn)) return false;
      tlb_missed_.erase(tag);
      two_page = !faults && pages.size() > 1;
      if (two_page) k_.hit("tlb_two_page");
    }
    if (j.active & ~issue)
      k_.fail("miu: rob tag %u has active lanes %08x outside its issue group",
              tag, j.active & ~issue);
    check(j, am);
    if (j.spm && !j.atom) formPasses(j, am);   // an atomic's, by its pass
    if (j.pxfer) k_.hit("pred_xfer");
    if (local) k_.hit("local_form");
    if (j.lines.size() > 1) k_.hit("line_split");
    // AR-23's measure: an access whose active lanes lie in more than one
    // 64 KiB window, as every O-30 frame access does.
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l & 1u) && j.global &&
          j.addr[l] >> 16 != j.addr[__builtin_ctz(j.active)] >> 16)
        j.frame = true;
    k_.peak("lines_peak", j.lines.size());
    if (j.store)
      for (const LineReq &lr : j.lines)
        if (std::count(lr.mask.begin(), lr.mask.end(), true) != int(kLine)) k_.hit("partial_line");
    // F-ADDR (O-75): a .global address is the exact sum, never wrapped, and
    // one outside [0, 2^48) maps nothing; per lane, after F-ALIGN and before
    // F-RO, so where any lane has it, it is the instruction's cause (section
    // 12.5). addr-wrap: the sum taken modulo 2^48, so nothing faults.
    uint32_t bad = 0;
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l & 1u) && j.global && j.addr[l] >> ccv::kAddrBits && k_.brk != "addr-wrap")
        bad |= 1u << l;
    if (pbad) k_.hit("priv_fault");
    bad |= pbad;
    // F-SHARED (section 12.5): a .shared access with a byte past its CTA's
    // region, after F-ADDR, which no .shared access raises. ccv-sim bounds
    // no .shared access, so no kernel here can reach it yet.
    uint32_t sbad = 0;
    if (j.spm) {
      const auto sp = spm_.find(cta);
      // Signed (MA-55, WA-13 (5)): limit < base is an empty region, size 0
      // or less, and every access faults. empty-unsigned: the size wraps.
      int64_t ssz = sp == spm_.end() ? 0 : int64_t(sp->second.second) - int64_t(sp->second.first) + 1;
      if (sp != spm_.end() && ssz <= 0) pbin("spm_empty");
      if (ctl("empty-unsigned") && sp != spm_.end()) ssz = int64_t(sp->second.second - sp->second.first + 1);
      const uint64_t size = ssz > 0 ? uint64_t(ssz) : 0;
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l & 1u) && miu::sharedFault(j.addr[l], j.pxfer ? 4u : j.bytes, size)) {
          sbad |= 1u << l;
          if (miu::sharedNegative(j.addr[l])) pbin("shared_neg_fault");
        }
    }
    const uint32_t fl = bad ? bad : sbad;
    const uint32_t ro = fl ? 0u : roLanes(j, unsigned(get(mo.msg, c.ooe_miu, "cta_slot")));
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    tried_.erase(tag);
    memop_.erase(tag);
    win_miss_.erase(tag);
    addr_.erase(a);
    if (fl || ro) {   // a faulting store or atomic read writes nothing (MA-59 (b))
      if (j.store) drainDown(j.tid);
      if (j.atom == 1) drainDown(atomKey(robOf(j.tag)));
    }
    if (fl) {
      dropAll("drop_fault");
      // safe-then-fault: the beat sent ahead of the verdict, which the
      // completion's check must catch.
      if (safe_on_ && ctl("safe-then-fault") && !j.store && !j.atom) safe_.insert(j.tag);
      // As F-RO's: no lane has any effect, and the completion is the fault,
      // with the lowest faulting lane's address in full (section 12.6).
      Bits m = cmpl(j);
      put(m, c.miu_ooe, "status", kCmplFault);
      put(m, c.miu_ooe, "cause", bad ? kFaultAddr : kFaultShared);
      put(m, c.miu_ooe, "lane_mask", fl);
      put(m, c.miu_ooe, "address", j.addr[__builtin_ctz(fl)]);
      // A load's completion never comes before the L1 contract's cycle (A-46,
      // V-44), a fault's included: OOE would have woken nothing on it, and
      // takes an early one for a broken contract.
      if (!j.store && j.due > now_) late_faults_.push_back({j.due, {j.memop_slot, m, j.tid}});
      else to_ooe_.push_back({j.memop_slot, m, j.tid});
      k_.hit(bad ? "addr_fault" : "shared_fault");
      return true;
    }
    if (ro) {
      // F-RO: the store has no effect on any lane, so nothing waits for
      // retirement. The completion is the fault: its lanes, and the lowest
      // one's address (section 12.6). OOE takes it at retirement.
      Bits m = cmpl(j);
      put(m, c.miu_ooe, "status", kCmplFault);
      put(m, c.miu_ooe, "cause", kFaultRo);
      put(m, c.miu_ooe, "lane_mask", ro);
      put(m, c.miu_ooe, "address", j.addr[__builtin_ctz(ro)]);
      to_ooe_.push_back({j.memop_slot, m, j.tid});
      k_.hit("ro_fault");
      return true;
    }
    if (j.atom) { atomRead(j, am); return true; }
    if (j.store) {
      // Translated and checked; the write waits for retirement. Its
      // completion leaves now, but its MQ entry stays until it drains or
      // is discarded (MIU tab: committed stores throttle new memops).
      j.entry = true;
      keep_.insert(j.tid);
      stores_[tag] = j;
      to_ooe_.push_back({j.memop_slot, cmpl(j), j.tid});
      return true;
    }
    j.issue_at = mo.at;
    if (lost_.erase(tag)) {
      // It waited at A2: the contract went then, with its no-hit (start()).
      j.hit = false;
      j.inelig = true;
    } else if (j.global && j.active) {
      const char *why = eligibility(j, mo);
      if (ltrace_)
        std::fprintf(stderr, "LTRACE %llu a2 tag %u issue %llu %s\n", (unsigned long long)now_, tag,
                     (unsigned long long)mo.at, why ? why : "elig");
      if (why) dropAll(why);
      // Lanes over two pages leave the hit path (MIU tab, translation).
      // two-page-hit: such a load keeps its contract. Never happens
      // (MA rev 606, re MI-219): eligibility's drop_split took the load
      // first; split-blind (CCV_MIU_BREAK) hides the page test from it, and
      // this check firing is the signal to reopen the bin.
      if (!j.inelig && two_page && k_.brk != "two-page-hit") {
        k_.fail("miu: tag %u spans two pages past eligibility's drop_split (MA rev 606)", tag);
        loseFirstPass(j, "tlb_two_page_lost");
        dropAll("drop_split");
      }
      if (!j.inelig) planFirstPass(j, unsigned(get(mo.msg, c.ooe_miu, "pipes")));
    }
    if (j.inelig) makeRecord(j);
    launch(j);
    return true;
  }

  /// MA-4's eligibility for the L1-hit contract (MIU tab, MA's Phase 1
  /// draft; AR 356): a global load keeps it only if every active lane's
  /// line is its group's leader's, the access stays in one page, and its
  /// leaders' lookups meet no bank conflict (DCU's CCV_DCU_BANKS banks by
  /// the line address's low bits, [9:7] at 8; AR 364); a tag miss is not known from the address, and stays the
  /// contract's miss. The memop's F pipes split the warp into F groups of
  /// 32/F consecutive lanes, a group's leader its lowest active lane. A
  /// load that loses it is never an L1 hit, and A2 says so early: a no-hit
  /// on ccv_miu_ooe_cmpl_hint, payload at I + CCV_LAT_L1_NOHIT, on the
  /// memop's slot (OA 410, MA 56). no-nohit: none is sent, so l1_nohit is
  /// never reached.
  const char *eligibility(Job &j, const Memop &mo) {
    const Ch &c = ch();
    const unsigned pipes = unsigned(get(mo.msg, c.ooe_miu, "pipes"));
    const unsigned f = pipes ? unsigned(__builtin_popcount(pipes)) : 1u;
    const unsigned per = kLanes / f;
    const uint64_t page = j.addr[__builtin_ctz(j.active)] >> ccv::kLPageShift;
    std::vector<uint64_t> leads;
    const char *why = nullptr;   // the drop's cause, the first found
    for (unsigned g = 0; g != f; ++g) {
      bool have = false;
      uint64_t lead = 0;
      for (unsigned l = g * per; l != (g + 1) * per; ++l) {
        if (!(j.active >> l & 1u)) continue;
        const uint64_t line = keyOf(j, l);
        if (j.addr[l] >> ccv::kLPageShift != page && !why && !ctl("split-blind")) why = "drop_split";
        if (!have) {
          have = true;
          lead = line;
          if (lead_pos_ && l != g * per && !why) why = "drop_lead_pos";
          if (std::find(leads.begin(), leads.end(), line) == leads.end()) leads.push_back(line);
        } else if (line != lead && !why) {
          why = "drop_line";
        }
      }
    }
    for (size_t a = 0; a != leads.size(); ++a)
      for (size_t b = a + 1; b != leads.size(); ++b)
        if ((leads[a] / kLine) % ccv::kDcuBanks == (leads[b] / kLine) % ccv::kDcuBanks && !why)
          why = "drop_bank";
    // MI-30 pricing (MA rev 198): CCV_MIU_L0=n, an n-entry L0 TLB per lookup
    // slot at A2, the 32-entry TLB behind it at A3. A leader's page missing
    // from its slot's L0 drops the first pass (drop_l0); A3 fills the L0.
    if (!l0_.empty() && !why) {
      unsigned slot_bits = pipes ? pipes : 1u;
      for (unsigned g = 0; g != f; ++g) {
        const unsigned slot = unsigned(__builtin_ctz(slot_bits));
        slot_bits &= slot_bits - 1;
        const uint32_t grp = uint32_t((uint64_t(1) << per) - 1) << (g * per);
        if (!(j.active & grp)) continue;
        pbin("l0_lookup");
        if (!l0_[slot].lookup(page)) {
          pbin("l0_miss");
          // The refill, as rtl/miu/miu_tlb.sv: pending from A2's flop, granted
          // two cycles on through CCV_MIU_TLB_PORTS read ports (default 4)
          // shared by the slots, the L0 entry readable three cycles after.
          bool queued = false;
          for (const L0Fill &q : l0_q_) queued = queued || (q.slot == slot && q.page == page);
          for (const L0Fill &q : l0_w_) queued = queued || (q.slot == slot && q.page == page);
          if (!queued) l0_q_.push_back({now_ + 2, slot, page});
          if (!why) why = "drop_l0";
        }
      }
    }
    if (!why) return nullptr;
    j.inelig = true;
    j.hit = false;
    k_.hit("l1_inelig");
    noHit(mo.at, mo.slot, j.tag, j.rs_idx, j.tid);
    return why;
  }
  /// Every group's leader lookup A1 launches for a contracted load (MA-4's
  /// first pass, before A2 deduplicates or drops any): (slot, line) for
  /// each group with an active lane, its lowest one's line.
  std::vector<std::pair<unsigned, uint64_t>> leadersOf(const Job &j, unsigned pipes) const {
    std::vector<std::pair<unsigned, uint64_t>> v;
    const unsigned f = pipes ? unsigned(__builtin_popcount(pipes)) : 1u;
    const unsigned per = kLanes / f;
    unsigned slot_bits = pipes ? pipes : 1u;
    for (unsigned g = 0; g != f; ++g) {
      const unsigned slot = unsigned(__builtin_ctz(slot_bits));
      slot_bits &= slot_bits - 1;
      const uint32_t grp = uint32_t((uint64_t(1) << per) - 1) << (g * per);
      if (j.active & grp) v.push_back({slot, keyOf(j, unsigned(__builtin_ctz(j.active & grp)))});
    }
    return v;
  }
  /// The early no-hit (MA-4): payload at I + CCV_LAT_L1_NOHIT on the
  /// memop's slot of ccv_miu_ooe_cmpl_hint. no-nohit: none is sent.
  void noHit(uint64_t mo_at, unsigned slot, unsigned tag, unsigned rs_idx, uint64_t tid) {
    const Ch &c = ch();
    if (k_.brk == "no-nohit") return;
    const uint64_t issue = mo_at - crossing(c.ooe_miu);
    const uint64_t at = issue + ccv::prov::kLatL1Nohit - crossing(c.cmpl_hint);
    if (at <= now_) {   // MIU reached it too late to say so in time
      k_.hit("l1_nohit_drop");
      return;
    }
    Bits m = msgOf(c.cmpl_hint);
    put(m, c.cmpl_hint, "rs_idx", rs_idx);
    put(m, c.cmpl_hint, "rob_tag", robOf(tag));
    put(m, c.cmpl_hint, "no_hit", 1);
    hints_.push_back({at, {slot, m, tid}, true, tag});
  }

  /// A .shared access's passes (TI's rev 230): each active lane, in
  /// ascending order, joins the first pass whose bank for it is free or
  /// already holds its word, so a pass is at most one word a bank and lanes
  /// naming one word share it. A store's bytes go in its pass by bank, the
  /// highest lane last, as ccv-sim writes them. Its lines stay as DCU's
  /// would be, keyed apart, and need no request: they mark it done.
  /// spm-one-pass: every lane in pass 0, a bank's last word taken for all.
  void formPasses(Job &j, const Bits &am) {
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!((j.active >> l) & 1u)) continue;
      const uint64_t w = j.paddr[l] / 4;
      const unsigned bank = unsigned(w % ccv::kSpmBanks);
      const uint16_t bw = uint16_t(w / ccv::kSpmBanks);
      size_t p = 0;
      if (k_.brk != "spm-one-pass")
        while (p != j.passes.size() && j.passes[p].used[bank] && j.passes[p].word[bank] != bw) ++p;
      if (p == j.passes.size()) j.passes.emplace_back();
      Job::Pass &ps = j.passes[p];
      ps.used[bank] = true;
      ps.word[bank] = bw;
      j.lane_pass[l] = uint8_t(p);
      const uint32_t v = j.store ? getLane(am, ch().rcu_miu, "store_data", l) : 0;
      for (unsigned b = 0; b != j.bytes; ++b) {
        const unsigned off = offOf(j, l) + b;
        if (j.store) ps.data[off] = uint8_t(v >> (8 * b));
        ps.mask[off] = true;
      }
    }
    j.next = j.back = unsigned(j.lines.size());
    for (LineReq &l : j.lines) l.sent = true;
    if (j.passes.size() > 1) k_.hit("spm_conflict");
    k_.peak("spm_passes_peak", j.passes.size());
  }

  /// An atomic's read (AR-21), translated and checked: its pass, the lowest
  /// lane left of each address, read with ownership (DCU's AcquireData) and
  /// held until its write is acked. A later pass's read is the same memop
  /// again, re-issued by OOE; its lanes come from what is left.
  /// atom-one-pass: every lane left in one pass, so lanes naming one
  /// address all read the value before any of them writes.
  /// atom-descending: the highest lane of each address first, the order the
  /// ISA rules out; only atomf's rounding tells it apart.
  void atomRead(Job j, const Bits &am) {
    auto it = atom_.find(robOf(j.tag));
    if (it == atom_.end()) {
      Atom a;
      a.addr = j.addr;
      a.paddr = j.paddr;
      a.left = j.active;
      a.global = j.global;
      a.spm = j.spm;
      a.warp = j.warp;
      a.bytes = j.bytes;
      it = atom_.emplace(robOf(j.tag), a).first;
      k_.hit("atomic");
    }
    Atom &a = it->second;
    // atom-descending: the highest lane left of each address goes first.
    const bool desc = k_.brk == "atom-descending";
    uint32_t pass = 0;
    for (unsigned i = 0; i != kLanes; ++i) {
      const unsigned l = desc ? kLanes - 1 - i : i;
      if (!(a.left >> l & 1u)) continue;
      bool dup = false;
      for (unsigned m = 0; m != kLanes && k_.brk != "atom-one-pass"; ++m)
        dup = dup || (m != l && (pass >> m & 1u) &&
                      (j.spm ? j.paddr[m] == j.paddr[l] : j.addr[m] == j.addr[l]));
      if (!dup) pass |= 1u << l;
    }
    if (a.passes++) k_.hit("atomic_repass");
    a.pass = pass;
    j.active = pass;
    j.hit = false;   // never the L1 contract (A-46)
    j.lines.clear();
    a.held.clear();
    for (unsigned l = 0; l != kLanes; ++l)
      if (pass >> l & 1u) {
        const uint64_t line = keyOf(j, l);
        if (std::find(a.held.begin(), a.held.end(), line) == a.held.end()) {
          a.held.push_back(line);
          j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
        }
      }
    if (j.spm) formPasses(j, am);
    // Its first pass takes a quarter's preselected record and keeps it to
    // its last A3; a later pass finds it by rob_tag (MA rev 426).
    if (a.rid < 0 && !ctl("presel-off")) {
      for (int &p : ps_)
        if (p >= 0) { a.rid = p; p = -1; break; }
      if (a.rid < 0) k_.fail("miu: rob tag %u starts with no preselected record (MA rev 338)", robOf(j.tag));
    }
    j.rid = a.rid;
    launch(j);
  }

  /// An atomic's write (AR-21): the pass's new values, from A2 by RCU's
  /// store_data, to the lines its read holds, checked against ccv-sim's
  /// writes. Its ack completes it, with more while lanes are left.
  void atomWrite(unsigned tag) {
    const Ch &c = ch();
    const Memop mo = memop_[tag];
    const auto ad = addr_.find(tag);
    const Bits am = ad->second.msg;
    Job j;
    j.tag = tag;
    j.tid = ad->second.tid;
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    tried_.erase(tag);
    memop_.erase(tag);
    addr_.erase(ad);
    j.memop_slot = mo.slot;
    j.addr_slot = 0;
    j.warp = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
    j.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
    const auto st = atom_.find(robOf(tag));
    // The A3 of a pass whose A1 the kill ended unstarted (killFree, more 0):
    // OOE sent it on that completion. Its read never ran, so nothing is
    // held and nothing is written; it completes, more 0 (MI-107).
    const auto av = a3_void_.find(robOf(tag));
    if (st == atom_.end() && av != a3_void_.end()) {
      pbin("kill_a3_void");
      if (!(kmask_ >> (av->second & 31) & 1u))
        k_.fail("miu: rob tag %u's A3 landed after its kill's ack; the ack waits for it (OA 598)", robOf(tag));
      a3_void_.erase(av);
      Bits m = cmpl(j);
      put(m, c.miu_ooe, "more", 0);
      to_ooe_.push_back({j.memop_slot, m, j.tid});
      return;
    }
    if (st == atom_.end()) {
      k_.fail("miu: rob tag %u's atomic write has no read before it", robOf(tag));
      return;
    }
    const Atom &a = st->second;
    j.store = true;
    j.atom = 3;
    j.hit = false;
    j.global = a.global;
    j.spm = a.spm;
    j.bytes = a.bytes;
    j.addr = a.addr;
    j.paddr = a.paddr;
    j.active = a.pass;
    std::map<uint64_t, size_t> at;
    const Record *r = rec(j.tid, "miu");
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!(j.active >> l & 1u)) continue;
      const uint64_t line = keyOf(j, l);
      if (!at.count(line)) {
        at[line] = j.lines.size();
        j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
      }
      LineReq &lr = j.lines[at[line]];
      const uint32_t v = getLane(am, c.rcu_miu, "store_data", l);
      for (unsigned b = 0; b != j.bytes; ++b) {
        lr.data[offOf(j, l) + b] = uint8_t(v >> (8 * b));
        lr.mask[offOf(j, l) + b] = true;
      }
      // The new value against ccv-sim's write of this lane.
      if (r)
        for (const MemAcc &w : r->mem)
          if (w.write && w.lane == l && w.val != v && !(killed_ >> (j.warp & 31) & 1u))
            k_.fail("miu: seq %llu lane %u atomic write %08x, oracle %08x",
                    (unsigned long long)r->seq, l, v, w.val);
    }
    if (j.spm) formPasses(j, am);
    // A3 writes under the record its A1 took (MA rev 426).
    if (a.rid < 0 && !ctl("presel-off"))
      k_.fail("miu: rob tag %u's A3 finds no record held from its A1 (MA rev 426)", robOf(tag));
    j.rid = a.rid;
    k_.hit("atomic_write");
    launch(j);
  }

  /// An atomic write's ack: its completion, more while lanes are left, and
  /// its lines let go. atom-no-more: more never set, so one pass ends it.
  void atomDone(const Job &j) {
    const Ch &c = ch();
    Bits m = cmpl(j);
    const auto st = atom_.find(robOf(j.tag));
    bool more = false;
    if (st != atom_.end()) {
      st->second.left &= ~st->second.pass;
      st->second.held.clear();
      // A killed warp's atomic ends with this write (OA 436): no more passes.
      more = st->second.left != 0 && !(kmask_ >> (st->second.warp & 31) & 1u);
      if (!more) atom_.erase(st);
    }
    drainDown(atomKey(robOf(j.tag)));
    put(m, c.miu_ooe, "more", more && k_.brk != "atom-no-more" ? 1 : 0);
    to_ooe_.push_back({j.memop_slot, m, j.tid});
  }

  void launch(Job j) {
    // A memop that holds an in-flight record takes the first valid
    // quarter's preselected one (MA rev 338); recFull held it back if none.
    // presel-off (CCV_MIU_BREAK, pricing only): any free record, as before.
    if (j.rid < 0 && !j.atom && !j.walk && (j.rec || j.back < j.lines.size()) && !ctl("presel-off")) {
      for (int &p : ps_)
        if (p >= 0) { j.rid = p; p = -1; break; }
      if (j.rid < 0) k_.fail("miu: rob tag %u starts with no preselected record (MA rev 338)", robOf(j.tag));
    }
    j.serial = ++serial_;
    j.h = now_;
    j.first = !j.fp.empty();
    // OA 613 (re:MI-123): OOE holds the RS entry until the data is in, so
    // (rob_tag, rs_idx) names one live load. load-key-stale keeps every
    // load's key live once its load has gone (a free that never comes),
    // which the key's next owner must fail.
    if (!j.store && !j.walk) {
      bool dup = stale_keys_.count(j.tag) != 0;
      for (const Job &o : jobs_) dup = dup || (!o.store && !o.walk && o.tag == j.tag);
      if (dup)
        k_.fail("miu: rob tag %u (RS row %u) names two live loads (OA 613)", robOf(j.tag), j.rs_idx);
      if (ctl("load-key-stale")) stale_keys_.insert(j.tag);
    }
    jobs_.push_back(std::move(j));
  }
  std::set<unsigned> stale_keys_;   ///< load-key-stale: every load's key, kept

  /// A contracted load's first pass (MA-4): its F pipes split the warp into
  /// F groups of 32/F lanes, group g's lookup the line of its lowest active
  /// lane, on the footprint's g-th slot; a leader equal to an earlier
  /// group's is dropped, its slot idle. Eligibility already holds every
  /// active lane to its leader's line, so the first pass covers the load.
  void planFirstPass(Job &j, unsigned pipes) {
    const unsigned f = pipes ? unsigned(__builtin_popcount(pipes)) : 1u;
    const unsigned per = kLanes / f;
    unsigned slot_bits = pipes ? pipes : 1u;
    for (unsigned g = 0; g != f; ++g) {
      const unsigned slot = unsigned(__builtin_ctz(slot_bits));
      slot_bits &= slot_bits - 1;
      const uint32_t grp = uint32_t((uint64_t(1) << per) - 1) << (g * per);
      if (!(j.active & grp)) continue;
      const uint64_t line = keyOf(j, unsigned(__builtin_ctz(j.active & grp)));
      unsigned idx = 0;
      while (idx != j.lines.size() && j.lines[idx].line != line) ++idx;
      if (idx == j.lines.size()) idx = 0;   // one-line: every lane in line 0
      bool dup = false;
      for (const auto &e : j.fp) dup = dup || e.second == idx;
      if (!dup) j.fp.push_back({slot, idx});
      else if (!dup_ideal_) drops_.push_back({now_ + 1, slot, line, j.tid, "drop_dup"});   // MA-27: A2 drops it
    }
  }

  // ---- Records (MIU spec rev 260, slice 2; MA's MI-60 rulings, rev 255) ----
  // A global load whose first pass does not stand (an A2 drop, a bank
  // loser, the A1 hold, no req_id, held at A2) leaves the hit path and takes
  // a record. It starts all-unsent: an answer to a first-pass lookup it
  // launched is dropped (pass_first_dropped), and every line is asked again
  // in lane order. Each answer's lanes go to RCU as their own pass at the
  // answer's R1 + the hit path's R1-to-launch delay, or are dropped and
  // asked again: on a GPR section another write of that cycle holds
  // (RA-28 (a); a hit, a promise, a lower req_id's pass), or with no
  // miu_rcu credit. The completion goes a cycle after the last pass at the
  // earliest, an ineligible load's past its contract's cycle.
  // CCV_MIU_RECORDS=0 (model-only) keeps the single late message.
  const bool records_ = [] {
    const char *v = std::getenv("CCV_MIU_RECORDS");
    return !(v && *v == '0');
  }();
  /// The hit path's R1-to-launch delay: a hit's data leaves at its
  /// contract's data cycle, kLatL1Ecc after the R1 of DCU's nominal answer
  /// (the DCU model's own hits, every kernel).
  static constexpr uint64_t kPassDelay = ccv::prov::kLatL1Ecc;
  /// RA-28 (a) forward progress (MI-80): the most cycles from a pass's
  /// yield to its line's new request. miu_rec's S1 asks the lowest unsent
  /// lane, one line each CCV_MIU_REC_REQ_GAP cycles, so a yielded lane waits
  /// behind at most 31 others (93 cycles), plus id and bank waits; every
  /// kernel measures 1 (rope's two yields, yield_repick_lat).
  static constexpr uint64_t kYieldRepickMax = 256;
  /// The slice-2 controls, by --break once TI registers them, until then
  /// by CCV_MIU_BREAK (model-only): pass-over-hit (a pass ignores RA-28),
  /// pass-over-pass (two passes slotted at A1 share a section; MI-166),
  /// yield-norepick (a yielded pass is never requested again; MI-80),
  /// data-after (a record completes before its last pass's data),
  /// reask-lose (a pass dropped after DCU answered is never asked again;
  /// MI-85), free-early (an option-B free a cycle before MA-54's; MA rev 315),
  /// hit-takes-late-turn (an on-time hit passes a late completion held by
  /// the threshold on its slot; MA re:MI-175), split-blind (eligibility
  /// misses a two-page load) and first-late (first passes a cycle past
  /// H + 1), the never-happens controls of MA rev 606, merge-overlap (a
  /// merged pass write's masks overlap; MA 620), addr-slot (the lead
  /// pipe the address check expects taken one up; MA 642), fence-pipes
  /// (a fence's pipes read without pipe 3; MA 652), pxfer-pipes (a
  /// predicate transfer's pipes read without pipe 3; MA 653) and pick-many (later
  /// passes of a second MQ entry in a cycle; MA 627).
  bool ctl(const char *n) const {
    if (k_.brk == n) return true;
    const char *v = std::getenv("CCV_MIU_BREAK");
    return v && std::strcmp(v, n) == 0;
  }
  /// miu_rec's three stages (MA rev 272, after revs 264 and 270): S1 picks
  /// the lowest unsent lane whose line is in none of the stages, exactly
  /// against vn and rq and by a 4-bit hash against nx (VA[10:7]), so a
  /// record asks one line a cycle at best and never a line twice. The hash
  /// holds back a line that shares the low bits of the line asked just
  /// before it; another line goes first, or, with none, the record skips a
  /// cycle (rec_hash_defer). CCV_MIU_REC_HASH=0 (model-only) prices it
  /// without.
  const bool rec_hash_ = !envIs("CCV_MIU_REC_HASH", "0");
  /// MA 627/628 (shape A, MI-229..232): a record asks up to rec_cap_ lines a
  /// cycle, through miu_pass's one pick (one MQ entry, one TLB page a cycle).
  /// CCV_MIU_REC_CAP, default 1, MA rev 272's one line a cycle, as the RTL
  /// builds (MA 681: cap 2 is held for DA, S1 +0.48% with the room; it was
  /// the default under MA 628). Above 1, S1 splits, so a record's later
  /// passes start at H + 2, not H + 1.
  const unsigned rec_cap_ = [] {
    const char *v = std::getenv("CCV_MIU_REC_CAP");
    const long n = v && *v ? std::strtol(v, nullptr, 10) : 1;
    return unsigned(n < 1 ? 1 : n);
  }();
  /// miu_pass's room (MA 670 (1a), MA 680: in the RTL at cap 1, so the model's
  /// default). CCV_MIU_PASS_ROOM=0 turns it off; CCV_MIU_PASS_HOLD
  /// is a line's cycles from pick to take, CCV_MIU_PASS_DROP a dropped way
  /// 1's cycles until it is asked again.
  static unsigned envU(const char *n, unsigned d) {
    const char *v = std::getenv(n);
    return v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : d;
  }
  const bool pass_room_ = !envIs("CCV_MIU_PASS_ROOM", "0");
  const unsigned pass_hold_ = envU("CCV_MIU_PASS_HOLD", 4);
  const unsigned pass_drop_ = envU("CCV_MIU_PASS_DROP", 3);
  const unsigned kPassRegs = envU("CCV_MIU_PASS_REGS", 4);  ///< miu_pass candidate registers
  /// MA 680: miu_pass picks one entry and asks one line a pick (pick_one); a
  /// job's further lines go on later picks, so by default a job that is not a
  /// record asks one line a pick; CCV_MIU_PASS_ONE=0 lets it ask more (as before).
  const bool pass_one_ = !envIs("CCV_MIU_PASS_ONE", "0");
  /// MA 685, model-only: 1, a record with no same-page pair among its unsent
  /// lines; 2, only a record with one unsent line; 3, only a record whose
  /// unsent lines share one hash (VA[10:7]), the RTL's test (MA 694: miu_snd's
  /// one-hot found set off the write).
  const unsigned s1_bypass_ = envU("CCV_MIU_S1_BYPASS", 0);
  /// MA 696: register r is on lookup slot r % 4, and a pass's line takes the
  /// lowest free register (miu_pass.sv: a TLB hit's f0), so it goes on that
  /// register's slot or waits (pass_slot_hold); 0 lets a line take any slot.
  /// 2 (an upper bound): the lowest free register whose slot is open this
  /// cycle; 3: the next free register after the last one taken (round robin);
  /// 4: the lowest and the highest free register in turn (a flop's toggle);
  /// 5: the RTL's round robin (miu_pass.sv tm): a pick's first line the next
  /// free register at or after the pointer, which moves past it, and a later
  /// line (a pair's way 1) the last free one in that order.
  const unsigned pass_bind_ = envU("CCV_MIU_PASS_BIND", 0);
  unsigned pass_rr_ = 0;
  std::vector<uint64_t> pass_regs_;     ///< each register's release cycle (free at or before now)
  /// The lowest free register, or -1.
  int passFree() const {
    for (unsigned r = 0; r != pass_regs_.size(); ++r)
      if (pass_regs_[r] <= now_) return int(r);
    return -1;
  }
  /// The record has asked its rec_cap_ lines this cycle.
  bool recCapped(const Job &j) const { return j.rec && j.rq_at == now_ && j.rq_n >= rec_cap_; }
  static bool envIs(const char *n, const char *v) {
    const char *e = std::getenv(n);
    return e && std::strcmp(e, v) == 0;
  }
  static unsigned lineHash(uint64_t line) { return unsigned(line / kLine) & 15u; }
  std::set<unsigned> first_ids_;   ///< req_ids a first pass took (cleared when the id is reused)
  std::set<unsigned> rec_drop_;    ///< a record's first-pass lookups: their answers are dropped
  bool recOk(const Job &j) const {
    return records_ && j.global && j.active && !j.store && !j.walk && !j.atom && !j.rmw &&
           !j.spm && !j.pxfer && !j.moot;
  }
  // DA rev 137 (PF-55 option B), as the stub and the skeleton have it (TI-710:
  // no switch there): on by default since DI-103; CCV_MIU_CREDIT_AT_RECORD=0
  // keeps the free at the last completion, model-only, for comparison.
  const bool credit_at_rec_ = [] {
    const char *v = std::getenv("CCV_MIU_CREDIT_AT_RECORD");
    return !(v && *v == '0');
  }();
  /// The cycles from a pass's launch (A2) to the drop flop that names its
  /// A2 failure: an option-B early free waits for it (MA rev 312).
  static constexpr uint64_t kPastA2 = 2;
  const bool free_at_send_ = envOn("CCV_MIU_FREE_AT_SEND");
  /// Control free-early (MA-54): every option-B free a cycle sooner.
  const uint64_t early_ = ctl("free-early") ? 1 : 0;
  uint64_t rec_alloc_at_ = ~uint64_t(0);
  unsigned rec_alloc_n_ = 0;
  const uint64_t rec_gap_ = [] {
    const char *v = std::getenv("CCV_MIU_REC_GAP");
    return v ? std::max<uint64_t>(1, std::strtoull(v, nullptr, 0)) : uint64_t(1);
  }();
  std::set<uint64_t> early_free_;   ///< loads whose entry freed at their record
  void makeRecord(Job &j) {
    if (j.rec || !recOk(j)) return;
    j.rec = true;
    // MA-53 (2): records allocated in one cycle (an RF's one write port).
    if (rec_alloc_at_ != now_) { rec_alloc_at_ = now_; rec_alloc_n_ = 0; }
    if (++rec_alloc_n_ == 2) pbin("rec_alloc_2up");
    dropFirsts(j);
    if (safe_on_) markSafe(j);
  }
  /// "Sent safe" (MA revs 265-266, OA 533; MI-62 (3), OI-260): a load
  /// leaving the hit path is sent safe at its record's creation, past its
  /// no-fault verdict at A3 (faults are all decided on the VAs there;
  /// translation never faults, and nothing in MIU replays a load for
  /// ordering). The beat is a cmpl_hint with safe set, a cycle later at the
  /// earliest: it yields its slot's cycle to a refill hint or a no_hit and
  /// goes the next cycle. Once it has gone, MIU completes the load exactly
  /// once, with data and status ok, and a bulk discard spares it (OA 528).
  /// Opt-in (AR 491, MA rev 384, OA 606; MI-119): off unless
  /// CCV_MIU_SAFE=1, whatever the schema, until Daniel decides on early
  /// retirement; the beat cost stream half its bandwidth (OI-310, OI-313).
  /// With ccv_miu_ooe_cmpl_hint's safe field (OI-260) the beat goes; without
  /// it, loads are marked sent safe with no beat (model-only).
  const bool safe_field_ = hasField(ch().cmpl_hint, "safe");
  // The controls that need the beat turn it on themselves (DI-103: with the
  // beat opt-in, safe-on-refill sent nothing to catch).
  const bool safe_on_ = [this] {
    const char *v = std::getenv("CCV_MIU_SAFE");
    return (v && *v == '1') || ctl("safe-on-refill") || ctl("safe-then-fault");
  }();
  std::set<unsigned> safe_;   ///< memKeys sent safe, until their completion
  void markSafe(const Job &j) {
    Bits m = msgOf(ch().cmpl_hint);
    put(m, ch().cmpl_hint, "rs_idx", j.rs_idx);
    put(m, ch().cmpl_hint, "rob_tag", robOf(j.tag));
    // The beat rides a no_hit (MA rev 268): {no_hit 1, safe 1} promises
    // no completion. safe-on-refill sends it bare, which sendHint catches.
    if (!ctl("safe-on-refill")) put(m, ch().cmpl_hint, "no_hit", 1);
    if (safe_field_) put(m, ch().cmpl_hint, "safe", 1);
    hints_.push_back({now_ + 1, {j.memop_slot, m, j.tid}, false, j.tag, true});
  }
  /// Every cmpl_hint MIU sends: safe=1 requires no_hit=1 (MA rev 268;
  /// control safe-on-refill).
  void sendHint(const Q &q) {
    const Ch &c = ch();
    if (safe_field_ && get(q.msg, c.cmpl_hint, "safe") && !get(q.msg, c.cmpl_hint, "no_hit"))
      k_.fail("miu: rob tag %u (RS row %u): a cmpl_hint with safe set and no_hit clear (MA rev 268)",
              unsigned(get(q.msg, c.cmpl_hint, "rob_tag")), unsigned(get(q.msg, c.cmpl_hint, "rs_idx")));
    send(c.cmpl_hint, q.slot, q.msg, q.tid);
  }
  /// This cycle's safe beats, after every refill hint and no_hit has gone.
  void safeBeats() {
    const Ch &c = ch();
    for (auto it = hints_.begin(); it != hints_.end();) {
      if (!it->safe || it->at > now_) { ++it; continue; }
      bool live = false;
      for (const Job &j : jobs_) live = live || (!j.store && j.tag == it->tag);
      if (!live) { it = hints_.erase(it); continue; }   // completed first: no beat
      if (sent_hint_.count(it->q.slot) || (safe_field_ && !free(c.cmpl_hint, it->q.slot))) {
        pbin("safe_yield");
        ++it;
        continue;
      }
      if (safe_field_) sendHint(it->q);
      safe_.insert(it->tag);
      pbin("safe_sent");
      it = hints_.erase(it);
    }
  }
  std::set<unsigned> sent_hint_;   ///< slots a hint went on this cycle
  /// A record's first-pass lookups still owed: their answers are dropped
  /// and their lines asked again (MI-60 (2)).
  void dropFirsts(Job &j) {
    for (auto o = outstanding_.begin(); o != outstanding_.end();)
      if (o->second.first == j.serial && first_ids_.count(o->first)) {
        for (LineReq &lr : j.lines)
          if (lr.line == o->second.second && lr.sent && !lr.answered) {
            lr.sent = false;
            --j.next;
            if (early_free_.count(j.tid)) pbin("reask_after_free");   // MA-53 (1)
          }
        rec_drop_.insert(o->first);
        first_ids_.erase(o->first);
        pbin("pass_first_dropped");
        o = outstanding_.erase(o);
      } else {
        ++o;
      }
  }
  /// The lanes of job j on line `line`.
  uint32_t lanesOn(const Job &j, uint64_t line) const {
    // one-line: every lane taken to lie in the first active lane's line, as
    // the job's line list has it, so the lanes past the boundary load from
    // it and the load check below names them (DI-103, the stub's form).
    const bool one = ctl("one-line") && !j.lines.empty();
    uint32_t m = 0;
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l & 1u) && (one ? j.lines[0].line : keyOf(j, l)) == line) m |= 1u << l;
    return m;
  }
  /// A record's line answered (or supplied by a kill).
  void answered(Job &j, uint64_t line, unsigned id) {
    if (!j.rec) return;
    for (LineReq &lr : j.lines)
      if (lr.line == line) {
        lr.answered = true;
        lr.ans_at = now_;
        ans_at_[j.tid] = now_;   // ans_cmpl_lat: the record's last answer
        lr.rid = id;
      }
  }
  /// GPR sections a miu_rcu message writes (RA-28 (a)): RCU's secMask of
  /// its width at its position; none for a predicate-only write.
  unsigned rcuSecs(const Bits &m) const {
    const Ch &c = ch();
    if (get(m, c.miu_rcu, "phys_dst") == ccv::prov::kPhysZero) return 0;
    const unsigned w = unsigned(get(m, c.miu_rcu, "dst_width"));
    const unsigned pos = unsigned(get(m, c.miu_rcu, "dst_pos"));
    const unsigned span = w == 0 ? 4u : w == 1 ? 2u : 1u;
    return ((1u << span) - 1u) << pos;
  }
  /// A load's footprint: the GPR sections its data messages write.
  unsigned footSecs(const Job &j) const {
    if (j.phys_dst == ccv::prov::kPhysZero) return 0;
    const unsigned span = j.chw == 0 ? 4u : j.chw == 1 ? 2u : 1u;
    return ((1u << span) - 1u) << j.dst_pos;
  }
  /// The full A1 gate is the default (Daniel's ruling (b), DA tab rev 142;
  /// MIU tab rev 327; MA re:MI-180): later passes are gated at A1 by
  /// footprint. CCV_MIU_A1_FP=0 is R2's yield among later passes, kept as a
  /// parameter with its controls. MI-166..168 pricing knobs (model-only):
  /// CCV_MIU_A1_FP_FIRSTS=0 leaves first passes out of it; CCV_MIU_A1_HOLD=n
  /// holds an overlapping pass at most n cycles, then sends it (option c);
  /// CCV_MIU_A1_REASK=1 gates only re-asked passes, the known hits (option d).
  const bool a1_fp_ = !envIs("CCV_MIU_A1_FP", "0");
  const bool a1_fp_firsts_ = !envIs("CCV_MIU_A1_FP_FIRSTS", "0");
  const uint64_t a1_hold_ = [] {
    const char *v = std::getenv("CCV_MIU_A1_HOLD");
    return v && *v ? uint64_t(std::strtoull(v, nullptr, 10)) : uint64_t(0);
  }();
  const bool a1_reask_ = envIs("CCV_MIU_A1_REASK", "1");
  /// CCV_MIU_A1_E=1: the gate only for a memop whose first pass hit (MA
  /// rev 487 (e)); =2: once any answer of its lines hit (MI-170).
  const unsigned a1_e_ = [] {
    const char *v = std::getenv("CCV_MIU_A1_E");
    return v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : 0u;
  }();
  /// The sections this cycle's miu_rcu writes hold, every slot.
  unsigned rcu_secs_ = 0;
  uint64_t rcu_secs_at_ = ~uint64_t(0);
  unsigned &secsNow() {
    if (rcu_secs_at_ != now_) { rcu_secs_at_ = now_; rcu_secs_ = 0; }
    return rcu_secs_;
  }
  void sendRcu(unsigned slot, const Bits &m, uint64_t tid) {
    secsNow() |= rcuSecs(m);
    send(ch().miu_rcu, slot, m, tid);
  }
  /// This cycle's passes, lowest req_id first, after the hits and promises
  /// (MI-60 (4)). A loser drops: its lanes are asked again.
  void passes() {
    const Ch &c = ch();
    // Forward progress (MI-80, MA rev 308): a pass that yielded to a hit is
    // requested again within kYieldRepickMax cycles. MA-71 (MA rev 524): this
    // bound and MI-85's count only the cycles in which the line's bank has a
    // request credit (DCU's credit wait is DI's bound); the pass gate's
    // cycles still count. Control credit-blind-count counts every cycle
    // again (the bound before MA-71), and must fail where DCU holds credit.
    // The count is CreditedWait's (miu_res.h), unit-tested with its control.
    for (Job &j : jobs_)
      for (LineReq &lr : j.lines)
        if (lr.yielded || lr.reask) {
          miu::CreditedWait w{lr.yielded, lr.reask, lr.yield_n, lr.reask_n};
          w.tick(bankCan(bankOf(lr.line), j.store && j.rmw != 1), ctl("credit-blind-count"));
          lr.yield_n = w.yield_n;
          lr.reask_n = w.reask_n;
        }
    for (Job &j : jobs_)
      for (LineReq &lr : j.lines)
        if (miu::CreditedWait{lr.yielded, false, lr.yield_n, 0}.yieldOver(kYieldRepickMax)) {
          k_.fail("miu: rob tag %u: the pass of line %llx, yielded and waiting since cycle %llu, was not "
                  "requested again within %llu cycles with a bank credit (RA-28 (a) forward progress)",
                  robOf(j.tag), (unsigned long long)lr.line, (unsigned long long)lr.yield_at,
                  (unsigned long long)kYieldRepickMax);
          lr.yield_n = 0;   // once a bound, not every cycle
        }
    // MI-85 (MA rev 314): no re-ask is lost. A pass dropped after DCU
    // answered (a yield or no ccv_miu_rcu_data credit) keeps its req_id and
    // is asked again within kYieldRepickMax cycles; a lost one never is.
    // Control reask-lose: the dropped lane keeps sent, so it is never asked.
    for (Job &j : jobs_)
      for (LineReq &lr : j.lines)
        if (miu::CreditedWait{false, lr.reask, 0, lr.reask_n}.reaskOver(kYieldRepickMax)) {
          k_.fail("miu: rob tag %u: the pass of line %llx, dropped after DCU answered at cycle %llu, was "
                  "not asked again within %llu cycles with a bank credit (MI-85: a re-ask lost or starved)",
                  robOf(j.tag), (unsigned long long)lr.line, (unsigned long long)lr.reask_at,
                  (unsigned long long)kYieldRepickMax);
          lr.reask_n = 0;
        }
    std::vector<std::pair<Job *, unsigned>> cand;
    for (Job &j : jobs_)
      if (j.rec && !j.promised)
        for (unsigned i = 0; i != j.lines.size(); ++i) {
          const LineReq &lr = j.lines[i];
          if (lr.answered && !lr.dsent && now_ >= lr.ans_at + kPassDelay) cand.push_back({&j, i});
        }
    std::stable_sort(cand.begin(), cand.end(), [](const auto &x, const auto &y) {
      return x.first->lines[x.second].rid < y.first->lines[y.second].rid;
    });
    for (auto &[jp, i] : cand) {
      Job &j = *jp;
      LineReq &lr = j.lines[i];
      if (lr.dsent) continue;   // merged into an earlier write this cycle
      // Shape A (MA 620, MI-229): a record's passes ready this cycle write
      // once, masks ORed, on the one slot RA-28 (a) gives the load; RCU
      // sees one write (0 RCU cost, RA 263/264; AR 576: merged within a
      // cycle only, no hold buffer). Each lane sits on one line, so the
      // masks are disjoint; a merged write whose masks overlap is a CHECK.
      // Control merge-overlap folds the first line's lanes into its first
      // mate's, which the check must catch.
      std::vector<unsigned> mates;
      uint32_t mlanes = lanesOn(j, lr.line);
      for (auto &[jq, k] : cand)
        if (jq == jp && k != i && !j.lines[k].dsent && j.lines[k].answered) {
          uint32_t ml = lanesOn(j, j.lines[k].line);
          if (mates.empty() && ctl("merge-overlap")) ml |= lanesOn(j, lr.line);
          if (ml & mlanes)
            k_.fail("miu: rob tag %u: a merged pass write's masks overlap on lanes %08x (lines %llx and %llx; "
                    "MA 620)",
                    robOf(j.tag), ml & mlanes, (unsigned long long)lr.line,
                    (unsigned long long)j.lines[k].line);
          mates.push_back(k);
          mlanes |= ml;
        }
      const Bits d = dataMsg(j, mlanes);
      const auto sent = [&] {
        lr.dsent = true;
        ++j.dsent;
        j.last_data = now_;
        for (unsigned k : mates) {
          LineReq &m = j.lines[k];
          m.dsent = true;
          ++j.dsent;
          m.reask = m.yielded = false;
          pbin("pass_merged");
        }
      };
      if (j.moot) {   // a kill supplied it: no data to hold to anything
        to_rcu_.push_back({j.addr_slot, d, j.tid});
        sent();
        continue;
      }
      const char *lost = nullptr;
      if (rcuSecs(d) & secsNow()) {
        // Control pass-over-hit: the pass is written beside the hit, on
        // another free slot when the hit holds its own, so two slots write
        // its sections in one cycle and RCU's RA-28 check must catch it.
        const unsigned kSlotsRcu = kChans[c.miu_rcu].rate;
        unsigned other = kSlotsRcu;
        if (ctl("pass-over-hit") || ctl("pass-over-pass"))
          for (unsigned s2 = 0; s2 != kSlotsRcu && other == kSlotsRcu; ++s2)
            if (s2 != j.addr_slot && free(c.miu_rcu, s2)) other = s2;
        if (other != kSlotsRcu && !free(c.miu_rcu, j.addr_slot)) {
          sendRcu(other, d, j.tid);
          sent();
          continue;
        }
        if (!ctl("pass-over-hit") && !ctl("pass-over-pass")) lost = "pass_ra28_yield";
      }
      if (!lost && !free(c.miu_rcu, j.addr_slot)) lost = "pass_rcu_nocredit";
      if (lost) {
        pbin(lost);
        if (!lr.reask) {   // MI-85: the re-ask queue's occupancy, scanned (drops are rare)
          lr.reask = true;
          lr.reask_at = now_;
          lr.reask_n = 0;
          uint64_t q = 0;
          for (const Job &o : jobs_)
            for (const LineReq &x : o.lines) q += x.reask;
          reask_hw_ = std::max(reask_hw_, q);
        }
        if (std::strcmp(lost, "pass_ra28_yield") == 0 && !lr.yielded) {   // pass_ra28_yield: owed a new request
          lr.yielded = true;
          lr.yield_at = now_;
          lr.yield_n = 0;
        }
        lr.answered = false;
        // Control yield-norepick (MI-80): the yielded lane keeps sent, so it
        // is never asked again; the forward-progress check must catch it.
        lr.sent = (lr.yielded && ctl("yield-norepick")) || ctl("reask-lose");
        --j.next;
        // MA-53 (1): under option B the entry may have freed at the last
        // send; the lane is unsent again and its line is asked again.
        if (early_free_.count(j.tid)) pbin("reask_after_free");
        --j.back;
        j.got.erase(lr.line);
        continue;
      }
      sendRcu(j.addr_slot, d, j.tid);
      sent();
    }
  }

  /// A contracted load that loses its first pass at A2 (a bank conflict in
  /// slot order, no credit or req_id on its slot): a miss from here, said
  /// early with the no-hit.
  void loseFirstPass(Job &j, const char *why) {
    k_.hit(why);
    makeRecord(j);
    if (j.inelig) return;
    j.inelig = true;
    j.hit = false;
    noHit(j.issue_at, j.memop_slot, j.tag, j.rs_idx, j.tid);
  }

  /// The banks this cycle's first passes look up (drops look up none).
  uint32_t firstPassBanks() const {
    uint32_t m = 0;
    for (const Job &j : jobs_)
      if (j.first && j.h + 1 == now_)
        for (const auto &e : j.fp) m |= 1u << bankOf(j.lines[e.second].line);
    return m;
  }
  uint32_t wf_banks_ = 0;   ///< banks this cycle's window fills took, cleared in advance()
  /// The slots this cycle's first passes own: none of them is idle.
  uint32_t firstPassSlots() const {
    uint32_t m = 0;
    for (const Job &j : jobs_)
      if (j.first && j.h + 1 == now_)
        for (const auto &e : j.fp) m |= 1u << e.first;
    for (const Drop &d : drops_)
      if (d.at == now_) m |= 1u << d.slot;
    return m;
  }

  /// Whether a store of load `j`'s warp that has not drained, older than
  /// it, touches one of its lines (MIU tab, ordering: the compare of a
  /// load's lines against the MQ's undrained stores of its warp). An
  /// uncommitted store counts if it is older; a committed one always is.
  /// Another warp's never does (MA-11).
  bool olderStore(const Job &j) const {
    const uint32_t ls = uidSeq(j.tid);
    auto overlaps = [&](const Job &st) {
      // The wide bit: a store over more than 4 lines holds every younger
      // load of its warp until it drains (MIU tab, ordering).
      if (st.lines.size() > kWideLines) { k_.hit("st_wide_hold"); return true; }
      for (const LineReq &a : st.lines)
        for (const LineReq &b : j.lines)
          if (a.line == b.line) return true;
      return false;
    };
    for (const auto &st : stores_) {
      const uint32_t ss = uidSeq(st.second.tid);
      if (seqWarp(ss) != seqWarp(ls) || seqIndex(ss) >= seqIndex(ls)) continue;
      if (overlaps(st.second)) return true;
    }
    for (const Job &st : committed_)
      if (st.warp == j.warp && overlaps(st)) return true;
    return false;
  }

  /// Whether a job in flight of the kind asked touches one of `j`'s lines:
  /// any job, a write of `j`'s warp (what a load waits for: MA-11, other
  /// warps never wait), or any warp's write (what a drain waits for).
  enum Flight { kAny, kOwnWrite, kAnyWrite };
  static constexpr size_t kWideLines = 4;
  bool inFlight(const Job &j, Flight k) const {
    for (const Job &f : jobs_)
      if (k == kOwnWrite && f.store && f.warp == j.warp && f.lines.size() > kWideLines) return true;
    for (const Job &f : jobs_)
      if (k == kAny || (f.store && (k == kAnyWrite || f.warp == j.warp)))
        for (const LineReq &a : f.lines)
          for (const LineReq &b : j.lines)
            if (a.line == b.line) return true;
    return false;
  }

  /// The addresses and store data MIU computed from what it was SENT, against
  /// what ccv-sim says the instruction accessed.
  void check(const Job &j, const Bits &am) {
    const Record *r = rec(j.tid, "miu");
    if (!r) return;
    if (j.pxfer) {
      // One word per uop (TI-36): its address, and a store's data, which is
      // the predicate's 32 bits. The word it writes, merged, is checked at
      // the drain; the one a load reads, where it lands.
      const MemAcc *a = xferAcc(r, j.tid);
      if (!a || !j.active) {
        if (!a) k_.fail("miu: seq %llu uop %u has no predicate word in ccv-sim's record",
                        (unsigned long long)r->seq, unsigned(uidSub(j.tid)));
        return;
      }
      const uint64_t at = j.addr[__builtin_ctz(j.active)];
      if (a->addr != at || a->bytes != 4)
        k_.fail("miu: seq %llu uop %u address %llx, oracle %llx", (unsigned long long)r->seq,
                unsigned(uidSub(j.tid)), (unsigned long long)at, (unsigned long long)a->addr);
      if (j.store) {
        const unsigned p = r->xferPred(uidSub(j.tid));
        for (const RegVal &u : r->uses)
          if (u.pred && u.idx == p && u.p != j.pdata)
            k_.fail("miu: seq %llu P%u's word %08x, oracle %08x", (unsigned long long)r->seq, p,
                    j.pdata, u.p);
      }
      return;
    }
    if (j.atom) {
      // An atomic (AR-21): each lane's read and write at its address.
      uint32_t lanes = 0;
      for (const MemAcc &a : r->mem) {
        lanes |= 1u << a.lane;
        if (a.addr != j.addr[a.lane] || a.shared == j.global)
          k_.fail("miu: seq %llu lane %u atomic address %llx, oracle %llx",
                  (unsigned long long)r->seq, a.lane,
                  (unsigned long long)j.addr[a.lane], (unsigned long long)a.addr);
      }
      if (lanes != j.active)
        k_.fail("miu: seq %llu active_mask %08x, but ccv-sim's atomic touched lanes %08x",
                (unsigned long long)r->seq, j.active, lanes);
      return;
    }
    uint32_t lanes = 0;
    for (const MemAcc &a : r->mem) lanes |= 1u << a.lane;
    if (lanes != j.active || r->store != j.store) {
      k_.fail("miu: seq %llu active_mask %08x, but ccv-sim's %s touched lanes %08x",
              (unsigned long long)r->seq, j.active, r->store ? "store" : "load", lanes);
      return;
    }
    for (const MemAcc &a : r->mem) {
      if (a.addr != j.addr[a.lane] || a.shared == j.global)
        k_.fail("miu: seq %llu lane %u address %llx, oracle %llx",
                (unsigned long long)r->seq, a.lane,
                (unsigned long long)j.addr[a.lane], (unsigned long long)a.addr);
      else if (a.bytes != j.bytes)
        k_.fail("miu: seq %llu lane %u moves %u bytes, oracle %u", (unsigned long long)r->seq,
                a.lane, j.bytes, a.bytes);
      // A narrow store sends its register's row; only its element is data.
      const uint32_t bm = j.bytes == 4 ? ~0u : (1u << (8 * j.bytes)) - 1;
      if (j.store && r->kind != "fault" &&
          (getLane(am, ch().rcu_miu, "store_data", a.lane) & bm) != (a.val & bm))
        k_.fail("miu: seq %llu lane %u store data %08x, oracle %08x",
                (unsigned long long)r->seq, a.lane,
                getLane(am, ch().rcu_miu, "store_data", a.lane) & bm, a.val & bm);
    }
  }

  Bits cmpl(const Job &j) {
    const Ch &c = ch();
    Bits m = msgOf(c.miu_ooe);
    put(m, c.miu_ooe, "rob_tag", robOf(j.tag));
    put(m, c.miu_ooe, "done_row", cmpl_row_[j.tag]);   // the memop's row (OI-85)
    // The RS entry, echoed from the memop as phys_dst is to RCU, so MIU holds
    // no table of it and OOE wakes the entry with no lookup (OA-23).
    put(m, c.miu_ooe, "rs_idx", k_.brk == "rs-echo" ? j.rs_idx ^ 1u : j.rs_idx);
    put(m, c.miu_ooe, "lane_mask", j.active);
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l) & 1u) { put(m, c.miu_ooe, "address", j.addr[l]); break; }
    put(m, c.miu_ooe, "mlc_miss", j.mlc_miss ? 1 : 0);
    return m;
  }

  /// A whole crossing of a channel: CCV_LAT_HOP plus its repeater stages and
  /// a flopped receiving end's cycle, bnd_rx (AR's revs 300 and 301).
  static unsigned crossing(unsigned chan) {
    for (const ChanInst &ci : kChanInsts)
      if (ci.chan == chan) return kLatHop + ci.stages + ci.bnd_rx;
    return kLatHop;
  }

  void advance() {
    const Ch &c = ch();
    const unsigned rate = kChans[c.miu_dcu].rate;
    // This cycle's first passes (MA-4), each on its own slot, in slot order:
    // a lookup whose bank an earlier slot's took loses its first pass and
    // its contract, never the earlier one's (DCU's 8 banks by [9:7]). Then
    // every slot no first pass used carries later passes, drains and
    // atomics' passes, the oldest job's first, one lookup a bank a cycle.
    bool want = false;
    for (const Job &j : jobs_) want = want || j.next != j.lines.size();
    if (want && !ids_.anyFree()) k_.hit("dcu_id_wait");
    uint32_t used = 0;
    std::set<unsigned> banks;
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b)
      if (wf_banks_ >> b & 1u) banks.insert(b);
    wf_banks_ = 0;
    auto request = [&](Job &job_, unsigned idx, unsigned s, bool first = false) {
      LineReq &lr = job_.lines[idx];
      lr.sent = true;
      lr.reask = false;
      job_.last_any = now_;
      // memop-credit-early (DI-103, the stub's control): a load's credit goes
      // back at its first line's launch, at least two cycles before MA-54's,
      // the entry still held to its cycle: OOE then sends more memops on the
      // slot than MIU has entries for (MA-5's check).
      if (credit_at_rec_ && ctl("memop-credit-early") && idx == 0 && !job_.store && !job_.walk &&
          !job_.atom && !job_.spm && !job_.rmw && cred_early_.insert(job_.tid).second)
        release(c.ooe_miu, job_.memop_slot);
      if (lr.yielded) {   // RA-28 (a): the yielded pass is asked again
        const uint64_t age = now_ - lr.yield_at;
        ++lat_yield_.n;
        lat_yield_.sum += age;
        lat_yield_.max = std::max(lat_yield_.max, age);
        lr.yielded = false;
      }
      if (job_.rec) {
        ++job_.npass;
        if (job_.any_req && job_.last_req + 1 == now_) pbin("rec_b2b_pick");
        job_.last_req = now_;
        job_.any_req = true;
        job_.last_idx = idx;
        if (job_.rq_at != now_) job_.rq_at = now_, job_.rq_n = 0;
        ++job_.rq_n;
      }
      ++job_.next;
      used |= 1u << s;
      banks.insert(bankOf(lr.line));
      Bits r = msgOf(c.miu_dcu);
      const unsigned id = ids_.take(s);
      put(r, c.miu_dcu, "req_id", id);
      put(r, c.miu_dcu, "phys_addr", lr.line);
      putIndexLead(r, lr.line);
      put(r, c.miu_dcu, "size", kSizeLine);
      const bool wr = job_.store && job_.rmw != 1;   // a drain's read first
      // kill-read-silent (MA-61): no read of a masked warp leaves MIU between
      // the kill's landing and MIU's ack; a committed store's drain is no
      // masked memop's read, so a store is exempt.
      if (!wr && !job_.walk && !job_.store && (kmask_ >> (job_.warp & 31) & 1u))
        k_.fail("miu: rob tag %u (warp %u) sends a read after the kill's landing, before MIU's ack "
                "(kill-read-silent, MA-61)", robOf(job_.tag), job_.warp);
      bankTake(bankOf(lr.line), wr);
      if (pass_gate_ && !first) a1_used_now_ |= 1u << bankOf(lr.line);   // used counts a pass (RTL)
      if (bank_held_.erase({job_.serial, idx})) k_.hit("credit_hold_then_sent");
      put(r, c.miu_dcu, "coh_op", wr ? kCohWrite : job_.atom == 1 ? kCohAcquireData : kCohRead);
      if (wr) {
        drainWrite(job_.atom == 3 ? atomKey(robOf(job_.tag)) : job_.tid, robOf(job_.tag));
        putLine(r, field(c.miu_dcu, "write_data").lsb, lr.data);
        const uint32_t mlsb = field(c.miu_dcu, "byte_mask").lsb;
        for (unsigned k = 0; k != kLine; ++k) r.setBit(mlsb + k, lr.mask[k]);
      }
      const uint64_t tid =
          makeUid(IdClass::kTxn, uidSeq(job_.tid), lr.sub, /*owned=*/true);
      send(c.miu_dcu, s, r, tid);
      if (ltrace_)
        std::fprintf(stderr, "LTRACE %llu req tag %u slot %u line %llx\n", (unsigned long long)now_,
                     job_.tag, s, (unsigned long long)lr.line);
      outstanding_[id] = {job_.serial, lr.line};
      sent_at_[id] = now_;
      if (first) first_ids_.insert(id);
      else first_ids_.erase(id);
      k_.hit("dcu_lookups");
      if (job_.frame) k_.hit("frame_lookups");
    };
    std::vector<std::tuple<unsigned, Job *, unsigned>> firsts;
    for (Job &j : jobs_)
      if (j.first && j.h + 1 + (ctl("first-late") ? 1 : 0) <= now_) {
        for (const auto &e : j.fp) firsts.push_back({e.first, &j, e.second});
        j.first = false;
      }
    // A2's drops of lookups A1 launched last cycle (MA-27) take their slots
    // in the same order: a null job.
    for (size_t d = 0; d != drops_.size(); ++d)
      if (drops_[d].at == now_) firsts.push_back({drops_[d].slot, nullptr, unsigned(d)});
    std::stable_sort(firsts.begin(), firsts.end(),
                     [](const auto &x, const auto &y) { return std::get<0>(x) < std::get<0>(y); });
    // MA-25: a line an older request is held on for a credit, and a bank an
    // older store is held on, block younger requests; first passes are the
    // youngest of all. A first pass without its bank's entry credit loses
    // its contract like one without a slot, and is held for the credit.
    std::set<uint64_t> older_held_lines;
    std::set<unsigned> older_held_banks;   // a request held on the bank: the credit is its first
    for (const Job &j : jobs_)
      for (unsigned idx = 0; idx != j.lines.size(); ++idx)
        if (!j.lines[idx].sent && bank_held_.count({j.serial, idx})) {
          older_held_lines.insert(j.lines[idx].line);
          older_held_banks.insert(bankOf(j.lines[idx].line));
        }
    // A dropped lookup (MA-27, AR 400): the valid and lead A1 launched, the
    // payload with drop set; no req_id (don't-care, 0), no data. Its valid
    // spent its bank's entry credit and miu_cred refunds it a cycle on. A1's
    // gate and holds apply as to any first pass: held, nothing launches.
    // dcu-drop-answers (the DCU stub's control) answers it, and the answer
    // is refused as a response to no outstanding request.
    auto sendDrop = [&](unsigned s, const Drop &d) {
      const unsigned fb = bankOf(d.line);
      if (older_held_lines.count(d.line) || older_held_banks.count(fb) || !a1Gate(fb) ||
          !bankCan(fb, false) || !can(c.miu_dcu, s) || (used >> s & 1u)) {
        return;   // held at A1: nothing launches
      }
      // The launch takes slot s's id (miu_lead's launch flop, the take) and
      // the drop gives it back three cycles on (MI-28); held at A1 if the
      // quarter holds none.
      unsigned rid = 0;
      if (!ids_dropfree_) {
        if (!ids_.any(s)) {
          idStall(s);
          return;
        }
        rid = ids_.take(s, /*drop=*/true);
      }
      a1_used_now_ |= 1u << fb;
      bankTake(fb, false);
      a1_refund_.push_back(fb);
      used |= 1u << s;
      Bits r = msgOf(c.miu_dcu);
      put(r, c.miu_dcu, "req_id", rid);
      put(r, c.miu_dcu, "phys_addr", d.line);
      putIndexLead(r, d.line);
      put(r, c.miu_dcu, "size", kSizeLine);
      put(r, c.miu_dcu, "coh_op", kCohRead);
      put(r, c.miu_dcu, "drop", 1);
      send(c.miu_dcu, s, r, makeUid(IdClass::kTxn, uidSeq(d.tid), uint16_t(0xff00u | s), /*owned=*/true));
      k_.hit(d.why);
      k_.hit("dcu_drops");
    };
    for (auto &[s, jp, idx] : firsts) {
      if (!jp) { sendDrop(s, drops_[idx]); continue; }
      Job &j = *jp;
      // Never happens (MA rev 606, re MI-219): start() sets h and advance()
      // takes the first passes at h + 1, every cycle. first-late
      // (CCV_MIU_BREAK) takes them a cycle later; this check firing is the
      // signal to reopen the bin.
      if (j.h + 1 != now_) {
        k_.fail("miu: tag %u's first pass at cycle %llu, not at H + 1 (%llu; MA rev 606)", j.tag,
                (unsigned long long)now_, (unsigned long long)(j.h + 1));
        loseFirstPass(j, "l1_first_late");
        continue;
      }
      const uint64_t fl = j.lines[idx].line;
      const unsigned fb = bankOf(fl);
      // A1 (H): the gate on flops alone (a1Gate), and an older request held
      // on the line or bank. A gate passed with no credit left is a spend
      // past the count in RTL: reported, and held here.
      if (a1Gate(fb) && !bankCan(fb, false) && !a1_short_++)
        std::fprintf(stderr, "miu: A1 gate passed for bank %u with %d entry credits (cycle %llu)\n",
                     fb, bent_[fb], (unsigned long long)now_);
      if (older_held_lines.count(fl) || older_held_banks.count(fb) || !a1Gate(fb) || !bankCan(fb, false)) {
        bank_held_.insert({j.serial, idx});
        k_.hit("credit_hold");
        // MI-27 (1)'s price: held only because another bank is short, the
        // leader's own gate (and everything else) sufficient.
        if (gate_all_ && !older_held_lines.count(fl) && !older_held_banks.count(fb) &&
            leaderGate(fb) && bankCan(fb, false))
          pbin("credit_hold_other_bank");
        loseFirstPass(j, "l1_first_held");
        continue;
      }
      if (!can(c.miu_dcu, s)) { loseFirstPass(j, "l1_first_held"); continue; }
      if (!ids_.any(s)) {
        idStall(s);
        loseFirstPass(j, "l1_first_held");
        continue;
      }
      // A2 (H+1): the valid launched from A1 and spent its bank's credit;
      // a bank-conflict loser is dropped (MA-27, AR 400) and miu_cred
      // refunds the credit from A2's flopped drop a cycle on (a1_refund_).
      if (banks.count(fb)) {
        loseFirstPass(j, "l1_bank_loser");
        sendDrop(s, {now_, s, fl, j.tid, "drop_bank"});
        continue;
      }
      a1_used_now_ |= 1u << fb;
      request(j, idx, s, true);
      k_.hit("l1_first_pass");
    }
    // A load that lost a first pass on one slot drops what its others
    // launched (MI-60 (2)), whichever slot came first.
    for (Job &j : jobs_)
      if (j.rec) dropFirsts(j);
    drops_.erase(std::remove_if(drops_.begin(), drops_.end(),
                                [&](const Drop &d) { return d.at <= now_; }),
                 drops_.end());
    // Later passes, oldest job first: what a held request blocks is built
    // as the walk goes, so it blocks only younger ones, never itself.
    std::set<uint64_t> held_lines;
    std::set<unsigned> held_store_banks;
    // RA-28 (a) at A1 (MA rev 248, AR 433): a load pass takes a slot only in
    // a cycle whose first passes, and whose passes already given a slot, have
    // no footprint on its memop's sections, so a pass that hits reaches R2
    // with its data cycle clear by construction.
    unsigned a1_secs = 0;
    // MI-167 pricing (model-only): CCV_MIU_A1_FP_FIRSTS=0 gates later passes
    // only among themselves, a first pass's footprint left to R2's yield.
    if (a1_fp_firsts_)
      for (auto &[s, jp, idx] : firsts)
        if (jp && jp->lines[idx].sent) a1_secs |= footSecs(*jp);
    // miu_pass picks one MQ entry a cycle through one TLB port (MI-52 (1);
    // MA 627): one job's later passes a cycle, every line on one page.
    // Control pick-many lets a second job's go, which the check names.
    const Job *pick_job = nullptr;
    uint64_t pick_page = 0;
    // MA 670 (1a), MA 680: miu_pass's room (miu_pass.sv room_cm02h). Each
    // line a pick asks holds one of its kPassRegs candidate registers from
    // the pick to its take (pass_hold_ cycles); a pick waits while all are
    // held, and a pair's later line goes only while the spare rule holds
    // (free >= reserved + 3: two registers left beyond it), else it is
    // dropped as at A2 and asked again pass_drop_ cycles on (tx1).
    pass_regs_.resize(kPassRegs, 0);
    unsigned room_occ = 0;
    for (uint64_t t : pass_regs_) room_occ += t > now_;
    for (Job &j : jobs_) {
      if (pick_job && !ctl("pick-many")) break;
      // No pass leaves before A2's flops (h + 1), where a first pass leaves:
      // a load that lost its contract at A2 (drop_l0, drop_split, ...)
      // sends its lines from the same flops, never a cycle ahead of the
      // first pass it lost (MI-31 trace; MA rev 199 (3)).
      if (j.first || j.next == j.lines.size() || now_ < j.h + 1) continue;
      if (pass_room_ && room_occ >= kPassRegs) {
        pbin("pass_room_hold");
        break;
      }
      // A record asks rec_cap_ lines a cycle at best (miu_rec: MA rev 272,
      // one; MA 627), a line whose hash matches the one asked just before it
      // after another. Above one line, S1 splits: H + 2.
      if (recCapped(j)) continue;
      // MA 685 (DA): CCV_MIU_S1_BYPASS=1 (model-only, at cap 2) lets a record
      // whose unsent lines hold no same-page pair ask its one line at cap 1's
      // timing, H + 1; only a same-page pair takes S1's split.
      bool s1_byp = false;
      if (j.rec && rec_cap_ > 1 && now_ < j.h + 2) {
        bool pair = false;
        if (s1_bypass_) {
          std::map<uint64_t, unsigned> pg;
          unsigned left = 0;
          for (const LineReq &lr : j.lines)
            if (!lr.sent && (s1_bypass_ == 3 ? ++pg[lineHash(lr.line)] == 1 && ++left > 1
                                             : ++pg[lr.line >> 16] > 1 || (s1_bypass_ == 2 && ++left > 1))) { pair = true; break; }
        }
        if (!s1_bypass_ || pair) continue;
        s1_byp = true;
      }
      // MA-53 (3) pricing (model-only): CCV_MIU_REC_GAP=n spaces a record's
      // requests n cycles apart, as an RF read in front of its search would.
      if (j.rec && j.any_req && now_ < j.last_req + rec_gap_) continue;
      int hdef = -1;   // the hash held back this cycle
      if (j.rec && rec_hash_ && j.any_req) {
        const unsigned h = lineHash(j.lines[j.last_idx].line);
        miu::HashDefer hd;   // miu_res.h, unit-tested with its control
        // MA-71 (MA rev 524, amending rev 272): a line of another hash counts
        // only if it can be asked this cycle (its bank free of a first pass,
        // with a credit and the pass gate open); deferring behind lines DCU
        // holds back starves this one. Two asks of one hash stay spaced.
        // Control defer-blind restores the old defer (every unsent line).
        for (const LineReq &lr : j.lines)
          if (!lr.sent) {
            const unsigned b = bankOf(lr.line);
            hd.line(lineHash(lr.line), h,
                    !banks.count(b) && bankCan(b, j.store && j.rmw != 1) && passGate(b),
                    ctl("defer-blind"));
          }
        if (hd.held()) {
          hdef = int(h);
        } else if (hd.same && j.last_req + 1 == now_) {
          pbin("rec_hash_defer");
          continue;
        }
      }
      // The record's own passes this cycle merge into one write (shape A,
      // MA 620): the A1 gate sees only the footprints slotted before it.
      const unsigned a1_pre = a1_secs;
      unsigned got = 0;
      for (unsigned idx = 0; idx != j.lines.size(); ++idx) {
        if (j.lines[idx].sent || banks.count(bankOf(j.lines[idx].line))) continue;
        if (recCapped(j)) break;
        if (s1_byp && got) break;
        if (pass_room_ && j.lines[idx].room_at > now_) continue;
        if (hdef >= 0 && lineHash(j.lines[idx].line) == unsigned(hdef)) continue;
        const uint64_t ln = j.lines[idx].line;
        // Two asks of one hash stay spaced within a cycle too.
        if (j.rec && rec_hash_ && j.rq_at == now_ && lineHash(ln) == lineHash(j.lines[j.last_idx].line)) continue;
        if (got && (ln >> 16) != pick_page) {
          pbin("pick_page_held");
          continue;
        }
        const bool st = j.store && j.rmw != 1;
        const bool gh = !passGate(bankOf(ln));
        if (gh && bankCan(bankOf(ln), st)) pbin("pass_gate_hold");
        if (held_lines.count(ln) || (st && held_store_banks.count(bankOf(ln))) || !bankCan(bankOf(ln), st) || gh) {
          held_lines.insert(ln);
          if (st) held_store_banks.insert(bankOf(ln));
          bank_held_.insert({j.serial, idx});
          k_.hit("credit_hold");
          continue;   // its other lines, to other lines and banks, may go
        }
        unsigned s = 0, open = rate;
        int preg = pass_room_ ? passFree() : -1;
        if (pass_room_ && preg >= 0 && pass_bind_ == 2) {
          for (unsigned r = 0; r != pass_regs_.size(); ++r) {
            const unsigned t = r % rate;
            if (pass_regs_[r] <= now_ && !(used >> t & 1u) && can(c.miu_dcu, t) && ids_.any(t)) { preg = int(r); break; }
          }
        } else if (pass_room_ && preg >= 0 && pass_bind_ == 4 && (pass_rr_ & 1u)) {
          for (unsigned r = unsigned(pass_regs_.size()); r-- != 0;)
            if (pass_regs_[r] <= now_) { preg = int(r); break; }
        } else if (pass_room_ && preg >= 0 && pass_bind_ == 5) {
          const unsigned n = unsigned(pass_regs_.size());
          for (unsigned i = 0; i != n; ++i) {
            const unsigned r = got ? (pass_rr_ + n - 1 - i) % n : (pass_rr_ + i) % n;
            if (pass_regs_[r] <= now_) { preg = int(r); break; }
          }
        } else if (pass_room_ && preg >= 0 && pass_bind_ == 3) {
          for (unsigned i = 0; i != pass_regs_.size(); ++i) {
            const unsigned r = (pass_rr_ + i) % unsigned(pass_regs_.size());
            if (pass_regs_[r] <= now_) { preg = int(r); break; }
          }
        }
        if (pass_room_ && pass_bind_ && preg >= 0) {
          // The line's register binds its slot (MA 696).
          s = unsigned(preg) % rate;
          if ((used >> s & 1u) || !can(c.miu_dcu, s) || !ids_.any(s)) {
            if (!(used >> s & 1u) && can(c.miu_dcu, s)) idStall(s);
            pbin("pass_slot_hold");
            break;
          }
        } else {
          while (s != rate && ((used >> s & 1u) || !can(c.miu_dcu, s) || !ids_.any(s))) {
            if (open == rate && !(used >> s & 1u) && can(c.miu_dcu, s)) open = s;
            ++s;
          }
          if (s == rate) {
            if (open != rate) idStall(open);
            break;
          }
        }
        // The A1 gate (default; CCV_MIU_A1_FP=0 turns it off): a pass that overlaps is
        // skipped, not a stop, so a later disjoint one may go. Control
        // pass-over-pass skips the gate, so two slotted passes share a
        // section; MIU's check below and RCU's RA-28 check catch it.
        if (a1_fp_ && j.rec && (footSecs(j) & a1_pre) && !ctl("pass-over-pass")) {
          LineReq &lq = j.lines[idx];
          bool gate = !a1_reask_ || lq.yielded;
          if (a1_e_ == 1 && j.first_hit != 1) gate = false;
          if (a1_e_ == 2 && !j.any_hit) gate = false;
          if (gate && a1_hold_) {
            if (!lq.a1_hold_from) lq.a1_hold_from = now_;
            if (now_ - lq.a1_hold_from >= a1_hold_) gate = false;
          }
          if (gate) {
            pbin("pass_a1_fp_hold");
            continue;
          }
        }
        if (a1_fp_ && j.rec && !a1_hold_ && !a1_reask_ && !a1_e_ && (footSecs(j) & a1_pre))
          k_.fail("miu: cycle %llu: a pass slotted at A1 shares GPR sections %x with a first pass or a pass "
                  "slotted before it (MIU tab rev 319, MI-166)",
                  (unsigned long long)now_, footSecs(j) & a1_pre);
        j.lines[idx].a1_hold_from = 0;
        if (pass_one_ && got && !j.rec) break;
        if (pass_room_ && got && room_occ + got + 2 > kPassRegs) {
          j.lines[idx].room_at = now_ + pass_drop_;
          pbin("pass_way1_drop");
          continue;
        }
        request(j, idx, s);
        if (pass_room_ && preg >= 0) {
          pass_regs_[unsigned(preg)] = now_ + pass_hold_;
          if (pass_bind_ == 4) ++pass_rr_;
          else if (pass_bind_ != 5 || !got) pass_rr_ = (unsigned(preg) + 1) % unsigned(pass_regs_.size());
        }
        if (got) pbin("pass_way1_sent");
        if (s1_byp) pbin("s1_bypass");
        if (!got++) pick_page = ln >> 16;
        if (j.rec) a1_secs |= footSecs(j);
      }
      if (got) {
        if (pick_job)
          k_.fail("miu: cycle %llu: later passes of two MQ entries in one cycle, rob tags %u and %u "
                  "(miu_pass picks one, MI-52 (1))",
                  (unsigned long long)now_, robOf(pick_job->tag), robOf(j.tag));
        else
          pick_job = &j;
      }
    }
    // Up to one pass per SPM slot per cycle, likewise.
    const unsigned srate = kChans[c.miu_spm].rate;
    unsigned ss = 0;
    for (Job &jb : jobs_)
      for (; ss != srate && jb.pnext != jb.passes.size(); ++ss) {
        if (!can(c.miu_spm, ss) || !spm_ids_.any()) continue;
        const unsigned p = jb.pnext++;
        const Job::Pass &ps = jb.passes[p];
        Bits r = msgOf(c.miu_spm);
        const unsigned id = spm_ids_.take();
        put(r, c.miu_spm, "req_id", id);
        const uint32_t alsb = field(c.miu_spm, "bank_addr").lsb;
        for (unsigned b = 0; b != ccv::kSpmBanks; ++b)
          r.set(alsb + ccv::kWSpmWord * b, ccv::kWSpmWord, ps.word[b]);
        putLine(r, field(c.miu_spm, "write_data").lsb, ps.data);
        const uint32_t mlsb = field(c.miu_spm, "byte_mask").lsb;
        for (unsigned k = 0; k != kLine; ++k) r.setBit(mlsb + k, ps.mask[k]);
        put(r, c.miu_spm, "spm_op", jb.store ? kSpmWrite : kSpmRead);
        if (!jb.store && (kmask_ >> (jb.warp & 31) & 1u))
          k_.fail("miu: rob tag %u (warp %u) sends an SPM read after the kill's landing, before "
                  "MIU's ack (kill-read-silent, MA-61)", robOf(jb.tag), jb.warp);
        if (jb.store) drainWrite(jb.atom == 3 ? atomKey(robOf(jb.tag)) : jb.tid, robOf(jb.tag));
        send(c.miu_spm, ss, r, makeUid(IdClass::kTxn, uidSeq(jb.tid), p, /*owned=*/true));
        spm_out_[id] = {jb.serial, p};
        k_.hit("spm_pass");
      }
    for (auto it = jobs_.begin(); it != jobs_.end();) {
      if (it->rec && !it->promised) {
        // A record completes a cycle after its last pass at the earliest,
        // an ineligible load past its contract's cycle (MA-4), and frees
        // with its completion.
        // data-after: the completion goes with one pass still to come.
        if (ctl("data-after") && !it->cmpl_sent && it->dsent + 1 == it->lines.size() && it->dsent) {
          it->cmpl_sent = true;
          to_ooe_.push_back({it->memop_slot, cmpl(*it), it->tid});
        }
        if (it->dsent != it->lines.size()) { ++it; continue; }
        if (it->cmpl_sent) { it = jobs_.erase(it); continue; }
        uint64_t at = it->last_data + 1;
        if (it->inelig) at = std::max(at, it->due + 1);
        late_faults_.push_back({at, {it->memop_slot, cmpl(*it), it->tid}});
        const unsigned n = it->npass;
        pbin(n <= 1 ? "rec_passes_1" : n <= 2 ? "rec_passes_2" : n <= 4 ? "rec_passes_3_4"
             : n <= 8 ? "rec_passes_5_8" : "rec_passes_9_up");
        it = jobs_.erase(it);
        continue;
      }
      if (it->back != it->lines.size() || it->pback != it->passes.size()) { ++it; continue; }
      // A hinted load the kill supplied keeps its promise's cycle (OA-23).
      if (it->moot && it->promised && now_ < it->promised) { ++it; continue; }
      if (it->rmw == 1) { merge(*it); ++it; continue; }
      if (it->walk) {
        walk_out_ = false;
        if (walker_.got()) walkDone();
        it = jobs_.erase(it);
        continue;
      }
      if (it->rec) {
        // A promised record: the promised line's pass with the completion.
        uint32_t lanes = 0;
        for (const LineReq &lr : it->lines)
          if (!lr.dsent) lanes |= lanesOn(*it, lr.line);
        complete(*it, lanes);
      } else if (!it->store) complete(*it);
      else if (it->atom == 3) atomDone(*it);
      else storeGone(*it);
      it = jobs_.erase(it);
    }
  }

  /// A predicate store's drain, its line read: the word merged under its
  /// mask, new = (old & ~m) | (d & m), and held to ccv-sim's; then written.
  /// m is active_mask, the issue mask (st.pred has no guard). The line stays
  /// in flight from the read to the write, so nothing reaches it between.
  /// stpred-whole-word: every lane's bit stored, the group's or not.
  void merge(Job &j) {
    LineReq &lr = j.lines[0];
    const uint64_t a = j.addr[__builtin_ctz(j.active)];
    const unsigned off = unsigned(a % kLine);
    const Line &old_line = j.got.at(lr.line);
    uint32_t old = 0;
    for (unsigned b = 0; b != 4; ++b) old |= uint32_t(old_line[off + b]) << (8 * b);
    const uint32_t m = k_.brk == "stpred-whole-word" ? ~0u : j.active;
    const uint32_t v = (old & ~m) | (j.pdata & m);
    if (const MemAcc *o = xferAcc(rec(j.tid, "miu"), j.tid))
      if (o->val != v)
        k_.fail("miu: seq %llu P%u merged %08x into %llx, oracle %08x",
                (unsigned long long)uidSeq(j.tid),
                rec(j.tid, "miu")->xferPred(uidSub(j.tid)), v, (unsigned long long)a, o->val);
    for (unsigned b = 0; b != 4; ++b) {
      lr.data[off + b] = uint8_t(v >> (8 * b));
      lr.mask[off + b] = true;
    }
    k_.hit("pred_merge");
    j.rmw = 2;
    j.next = j.back = 0;
    for (LineReq &l : j.lines) l.sent = false;
    j.got.clear();
  }

  /// A load with every line back: its data to RCU and its completion to OOE,
  /// at the L1 contract if every line hit in time, else as a miss.
  /// A load's data to RCU: lanes `lanes` of its active ones (a record's
  /// pass writes the lanes of its line), each held to ccv-sim's value.
  Bits dataMsg(const Job &job_, uint32_t lanes) {
    const Ch &c = ch();
    Bits d = msgOf(c.miu_rcu);
    {
      put(d, c.miu_rcu, "rob_tag", robOf(job_.tag));
      put(d, c.miu_rcu, "active_mask", job_.active & lanes);
      put(d, c.miu_rcu, "phys_dst",
          job_.phys_dst + (k_.brk == "corrupt-echo" && uidSeq(job_.tid) == 12 ? 1u : 0u));
      put(d, c.miu_rcu, "dst_pos", job_.dst_pos);
      put(d, c.miu_rcu, "dst_width", job_.chw);
      put(d, c.miu_rcu, "phys_pred", job_.phys_pred);
      put(d, c.miu_rcu, "pred_we", 0);          // a load writes no predicate
      // A killed warp's line the kill supplied holds no data: nothing to
      // hold to ccv-sim's.
      const Record *r = job_.moot ? nullptr : rec(job_.tid, "miu");
      if (job_.pxfer && job_.active) {
        // A predicate load (TI-36): its word is the predicate, lane i's bit
        // for lane i, written by RCU under active_mask (O-62), the copy op
        // writing the rest. No GPR: phys_dst is the zero register.
        // ldpred-whole-word: every lane's bit written, the group's or not.
        const uint64_t a = job_.addr[__builtin_ctz(job_.active)];
        const Line &ln = job_.got.at(a / kLine * kLine);
        uint32_t v = 0;
        for (unsigned b = 0; b != 4; ++b) v |= uint32_t(ln[a % kLine + b]) << (8 * b);
        if (const MemAcc *o = xferAcc(r, job_.tid))
          if (o->val != v)
            k_.fail("miu: seq %llu P%u loaded %08x from %llx, oracle %08x",
                    (unsigned long long)uidSeq(job_.tid), r->xferPred(uidSub(job_.tid)), v,
                    (unsigned long long)a, o->val);
        put(d, c.miu_rcu, "pred_we", 1);
        put(d, c.miu_rcu, "pred_result", v);
        put(d, c.miu_rcu, "phys_dst", ccv::prov::kPhysZero);   // no GPR: RCU writes none
        if (k_.brk == "ldpred-whole-word") put(d, c.miu_rcu, "active_mask", ~0u);
      }
      for (unsigned l = 0; l != kLanes && !job_.pxfer; ++l) {
        if (!((job_.active & lanes) >> l & 1u)) continue;
        const Line &ln = job_.got.at(k_.brk == "one-line" ? job_.lines[0].line : keyOf(job_, l));
        const unsigned off = offOf(job_, l);
        uint32_t v = 0;
        for (unsigned b = 0; b != job_.bytes; ++b) v |= uint32_t(ln[off + b]) << (8 * b);
        // What came back from memory, against what ccv-sim loaded.
        if (r)
          for (const MemAcc &a : r->mem)
            if (a.lane == l && !a.write && a.val != v)
              k_.fail("miu: seq %llu lane %u loaded %08x, oracle %08x",
                      (unsigned long long)r->seq, l, v, a.val);
        // A sized load is zero- or sign-filled to rdata's width (O-80; MIU
        // spec rev 38), which RCU writes at dst_width as ever.
        if (job_.bytes != 4 && job_.xsigned && (v >> (8 * job_.bytes - 1) & 1u))
          v |= ~0u << (8 * job_.bytes);
        v &= elemMask(job_.chw);
        if (k_.brk == "corrupt-load" && r && r->seq == 13 && l == 5) v ^= 1;
        putLane(d, c.miu_rcu, "load_data", l, v);
      }
    }
    return d;
  }

  void complete(const Job &job_, uint32_t lanes = ~0u) {
    const Ch &c = ch();
    {
      const Bits d = dataMsg(job_, lanes);
      if (job_.promised) {
        // Hinted: the completion and its data leave now, on the credits held
        // back for them, or the promise is broken and the bank says so.
        --resv_[{c.miu_ooe, job_.memop_slot}];
        --resv_[{c.miu_rcu, job_.addr_slot}];
        if (now_ != job_.promised)
          k_.fail("miu: rob tag %u's hinted completion due at cycle %llu is ready at %llu",
                  job_.tag, (unsigned long long)job_.promised, (unsigned long long)now_);
        if (k_.brk == "late-cmpl") {
          // The hinted completion a cycle after its promise, with its data.
          timed_.push_back({now_ + 1, {job_.addr_slot, d, job_.tid},
                            {job_.memop_slot, cmpl(job_), job_.tid}});
        } else if (now_ == job_.promised && can(c.miu_ooe, job_.memop_slot) &&
                   can(c.miu_rcu, job_.addr_slot)) {
          sendCmpl(job_.memop_slot, cmpl(job_), job_.tid);
          sendRcu(job_.addr_slot, d, job_.tid);
        } else {
          to_rcu_.push_back({job_.addr_slot, d, job_.tid});
          to_ooe_.push_back({job_.memop_slot, cmpl(job_), job_.tid});
        }
      } else if (job_.hit && job_.global && now_ + ccv::prov::kLatL1Ecc <= job_.due) {
        // Queued for the data's cycle, CCV_LAT_L1_ECC ahead of the
        // completion's contract (AR 368).
        timed_.push_back({job_.due - ccv::prov::kLatL1Ecc, {job_.addr_slot, d, job_.tid},
                          {job_.memop_slot, cmpl(job_), job_.tid}});
      } else if (job_.inelig && now_ <= job_.due) {
        // An ineligible load completes past the contract's cycle, never on
        // or before it (MA-4: no completion at H+7; A-46, V-44).
        held_.push_back({job_.due + 1, {job_.addr_slot, d, job_.tid},
                         {job_.memop_slot, cmpl(job_), job_.tid}});
      } else {
        // A hit DCU answered past the contract's data cycle: a way
        // mispredict re-read on the bank-conflict loser's path, due + 2 at
        // the earliest (DI-2; AR 390, OA-442), or any other late answer. MIU
        // cannot tell which from its ports; either way it is a miss to OOE.
        if (job_.hit) {
          k_.hit("l1_late");
          k_.hit("l1_dcu_late");
        }
        to_rcu_.push_back({job_.addr_slot, d, job_.tid});
        // Past the data's cycle but not the completion's (CCV_LAT_L1_ECC
        // apart): the completion still goes past the contract, or OOE takes
        // it for a hit whose dependants read the register before the data.
        if (job_.global && now_ <= job_.due)
          late_faults_.push_back({job_.due + 1, {job_.memop_slot, cmpl(job_), job_.tid}});
        else
          to_ooe_.push_back({job_.memop_slot, cmpl(job_), job_.tid});
      }
    }
  }

  // DCU's per-bank credits (MA-25; MIU tab, bank credits), reset full: a
  // lookup goes only with its bank's entry credit, a store's write only with
  // that and a store-data credit, both spent at send and returned on
  // ccv_dcu_miu_cred. A request without its credits is held, oldest first:
  // a held request blocks every younger one to its line, a held store every
  // younger store to its bank. The params are the defaults, and the
  // environment's CCV_DCU_BANK_QDEPTH and CCV_DCU_BANK_STDATA override them,
  // as in both stubs and the DCU model. --break bank-credit-ignore sends
  // without them (the counts go negative), which DCU must refuse by name.
  static unsigned bankEnv(const char *name, unsigned dflt) {
    const char *v = std::getenv(name);
    const unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : dflt;
    return n >= 1 ? n : dflt;
  }
  static unsigned bankOf(uint64_t line) { return unsigned((line / kLine) % ccv::kDcuBanks); }
  const unsigned bqdepth_ = bankEnv("CCV_DCU_BANK_QDEPTH", ccv::prov::kDcuBankQdepth),
                 bstdata_ = bankEnv("CCV_DCU_BANK_STDATA", ccv::prov::kDcuBankStdata);
  uint64_t cred_pend_ent_ = 0, cred_pend_std_ = 0;   // returns captured, counted next cycle
  std::vector<int> bent_ = std::vector<int>(ccv::kDcuBanks, int(bqdepth_)),
                   bstd_ = std::vector<int>(ccv::kDcuBanks, int(bstdata_));
  /// Requests held for a credit, by (job serial, line index); a window fill
  /// held for one, by its memop's rob tag. Each counts credit_hold_then_sent
  /// when it goes.
  std::set<std::pair<uint64_t, unsigned>> bank_held_;
  std::set<unsigned> fill_held_;
  bool bankCan(unsigned b, bool store) const {
    return k_.brk == "bank-credit-ignore" || (bent_[b] > 0 && (!store || bstd_[b] > 0));
  }
  void bankTake(unsigned b, bool store) {
    --bent_[b];
    if (store) --bstd_[b];
  }
  // The A1 gate on a first pass's bank (MA-27 (2), MI-17; MIU tab rev 149):
  // A1 decides the valid that launches at H+1 from flops alone. miu_cred
  // flops ge1[b] (count >= CCV_DCACHE_LOOKUPS) and ge2[b] (>= 2x) from its
  // count net of every spend launched and every return that cycle; miu_lead
  // flops used[b], a first pass it launched to bank b. A first pass that
  // launches now was decided at A1 a cycle ago, reading the flops the cycle
  // before that: ge from the counts after cycle now-2, used from cycle now-1
  // (the launch the flops did not yet see). The gate is used ? ge2 : ge1;
  // below it the load is held at A1 and loses its contract (l1_first_held,
  // credit_hold), and goes in a later pass. A gate passed with no credit left
  // would be a spend past the count in RTL; the model reports it on stderr.
  // No kernel yet puts two first passes on one bank in a cycle (MI-9 (3)),
  // so the gate's control waits for that kernel.
  std::vector<uint8_t> ge1_a_ = std::vector<uint8_t>(ccv::kDcuBanks, 1),
                       ge2_a_ = std::vector<uint8_t>(ccv::kDcuBanks, 1),
                       ge1_b_ = std::vector<uint8_t>(ccv::kDcuBanks, 1),
                       ge2_b_ = std::vector<uint8_t>(ccv::kDcuBanks, 1);
  uint32_t a1_used_now_ = 0, a1_used_prev_ = 0;   // first passes launched, by bank
  unsigned a1_short_ = 0;                          // gates passed with no credit
  /// A lookup A1 launched and A2 drops (MA-27, AR 400): on the wire at H+1
  /// with drop set, on its slot, spending its bank's entry credit, which
  /// miu_cred refunds from A2's flopped drop a cycle on (a1_refund_).
  struct Drop { uint64_t at; unsigned slot; uint64_t line; uint64_t tid; const char *why; };
  std::vector<Drop> drops_;
  /// CCV_MIU_DUP_IDEAL=1: a duplicate leader's valid never launches, an
  /// oracle with no RTL meaning, to price an A1 dedupe (MI-19 (3a), MA rev
  /// 147). 0, the default: A1 launches every group leader and A2 drops the
  /// duplicates, as slice 1's RTL does.
  const bool dup_ideal_ = [] {
    const char *v = std::getenv("CCV_MIU_DUP_IDEAL");
    return v && std::strtoul(v, nullptr, 0) != 0;
  }();
  std::vector<unsigned> a1_refund_;                // dropped first passes' banks, refunded next cycle
  bool a1Gate(unsigned b) const {
    if (gate_all_) {   // MI-27 (1): every bank's gate, whatever the leader's
      for (unsigned x = 0; x != ccv::kDcuBanks; ++x)
        if (!((a1_used_prev_ >> x & 1u) ? ge2_b_[x] : ge1_b_[x])) return false;
      return true;
    }
    return leaderGate(b);
  }
  /// MI-92 pricing (model-only, MA rev 325): CCV_MIU_PASS_GATE=1 takes a
  /// later pass on rev 235's flopped gate (used ? ge2 : ge1), 2 on the RTL's
  /// (!used && ge2; MI-91 (5)), used then counting passes as the RTL does;
  /// unset, a pass goes on the exact count (bankCan) alone. A pass the gate
  /// holds while the count would take it counts pass_gate_hold.
  const unsigned pass_gate_ = [] {
    const char *v = std::getenv("CCV_MIU_PASS_GATE");
    return v ? unsigned(std::strtoul(v, nullptr, 0)) : 0u;
  }();
  bool passGate(unsigned b) const {
    const bool used = a1_used_prev_ >> b & 1u;
    if (pass_gate_ == 1) return used ? ge2_b_[b] : ge1_b_[b];
    if (pass_gate_ == 2) return !used && ge2_b_[b];
    return true;
  }
  bool leaderGate(unsigned b) const {
    const bool used = a1_used_prev_ >> b & 1u;
    return used ? ge2_b_[b] : ge1_b_[b];
  }
  /// MI-27 pricing aids (model-only knobs, default off). CCV_MIU_GATE_ALL=1:
  /// A1's credit gate holds a first pass when any bank is short, not only
  /// its leader's. CCV_MIU_LEAD_POS=1: a group's leader is its first lane by
  /// position; a group with active lanes whose first lane is inactive loses
  /// the contract at A2 (drop_lead_pos).
  static bool envOn(const char *n) {
    const char *v = std::getenv(n);
    return v && std::strtoul(v, nullptr, 0) != 0;
  }
  const bool gate_all_ = envOn("CCV_MIU_GATE_ALL");
  const bool lead_pos_ = envOn("CCV_MIU_LEAD_POS");
  /// Pricing bins outside the kernel's COVER list (model-only): counted
  /// here as well, and printed as one MIUBINS line at the end of the run
  /// under CCV_MIU_PBINS=1.
  std::map<std::string, uint64_t> pbin_;
  /// A peak among the MIU bins (MA rev 386's per-demotion figures).
  void ppeak(const char *n, uint64_t v) {
    k_.peak(n, v);
    pbin_[n] = std::max(pbin_[n], v);
  }
  void pbin(const char *n) {
    k_.hit(n);
    ++pbin_[n];
  }
  const bool pbins_ = envOn("CCV_MIU_PBINS");
  /// CCV_MIU_LTRACE=1 (model-only): each load's A2 eligibility and each completion, to stderr.
  const bool ltrace_ = envOn("CCV_MIU_LTRACE");
  /// MI-30 pricing aid (model-only, default off): CCV_MIU_L0=n gives each
  /// lookup slot an n-entry round-robin L0 TLB in front of the leaders (eligibility).
  struct L0Fill { uint64_t at; unsigned slot; uint64_t page; };
  std::deque<L0Fill> l0_q_, l0_w_;   // pending a grant; granted, awaiting the L0 write
  const bool l0_bcast_ = envOn("CCV_MIU_L0_BCAST");
  const unsigned tlb_ports_ = [] {
    const char *v = std::getenv("CCV_MIU_TLB_PORTS");
    return v ? unsigned(std::strtoul(v, nullptr, 0)) : 4u;
  }();
  /// A3: up to tlb_ports_ refills a cycle, oldest first.
  void l0Refill() {
    while (!l0_w_.empty() && l0_w_.front().at <= now_) {
      if (l0_bcast_)   // CCV_MIU_L0_BCAST=1: a refill writes every slot's L0
        for (miu::Tlb &t : l0_) t.fill(l0_w_.front().page);
      else
        l0_[l0_w_.front().slot].fill(l0_w_.front().page);
      l0_w_.pop_front();
    }
    unsigned n = 0;
    for (auto it = l0_q_.begin(); it != l0_q_.end() && it->at <= now_;) {
      if (n == tlb_ports_) { pbin("l0_refill_wait"); ++it; continue; }
      l0_w_.push_back({now_ + 3, it->slot, it->page});
      ++n;
      it = l0_q_.erase(it);
    }
  }
  /// CCV_MIU_L0_LRU=1 (pricing aid, MA rev 203 (3)): the L0 replaces its
  /// least recently used entry, a hit refreshing it; else round robin.
  std::vector<miu::Tlb> l0_ = [] {
    const char *v = std::getenv("CCV_MIU_L0");
    const unsigned n = v ? unsigned(std::strtoul(v, nullptr, 0)) : 0u;
    return n ? std::vector<miu::Tlb>(ccv::prov::kDcacheLookups, miu::Tlb(n, !envOn("CCV_MIU_L0_LRU")))
             : std::vector<miu::Tlb>();
  }();
  void a1GateFlop() {
    ge1_b_ = ge1_a_;
    ge2_b_ = ge2_a_;
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
      ge1_a_[b] = bent_[b] >= int(ccv::prov::kDcacheLookups);
      ge2_a_[b] = bent_[b] >= 2 * int(ccv::prov::kDcacheLookups);
    }
    a1_used_prev_ = a1_used_now_;
    a1_used_now_ = 0;
  }
  bool busy() const override {
    return cred_pend_ent_ || cred_pend_std_ || !jobs_.empty() || !drops_.empty() || !late_faults_.empty() || !held_.empty() || !order_.empty() || !stores_.empty() || !timed_.empty() ||
           !hints_.empty() || !orphan_.empty() || anyOwed() || !ue_first_.empty() ||
           !rec_drop_.empty() || !addr_wait_.empty() ||
           !spm_out_.empty() || !spm_orphan_.empty() ||
           !committed_.empty() || !to_rcu_.empty() || !to_ooe_.empty() ||
           !to_dcu_.empty() || !to_fet_.empty();
  }
};

} // namespace

std::unique_ptr<Block> makeMiuModel(int inst, Kernel &k) { return std::make_unique<MiuModel>(inst, k); }

} // namespace skel
} // namespace ccv
