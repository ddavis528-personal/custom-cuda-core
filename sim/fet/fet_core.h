//===-- fet_core.h - FET's cycle model, at its ports -----------------------===//
//
// FET's cycle-accurate model (FET tab F1 to F15; docs/fet-impl.md). This core
// holds every structure, timing and decision; it sees only what lands on
// FET's receivers and says only what leaves its senders, a cycle at a time.
// fet_block.cpp unpacks the skeleton's channels into In and packs Out.
//
// Slice 1 (fet-impl.md section 5): the stream (P, A, A1 to A3, D, U), the
// byte queue, the line buffer with a valid bit per half (F15 (8)), the
// I-cache and its one 1RW port (F2), the ITLB (F3), fills with the
// generation bit, the issue gate and the decode-queue counters (F14 (2)),
// checkpoints with the age matrix (F14 (7)), jumps (F15 (5): a checkpoint,
// pred_taken 1), redirects and epochs (F6, F14 (3)), launch.
// Slice 2: divergence. Per-lane PCs, the min-PC tree registered a cycle
// late (F14 (5)), sticky streams and switches (F1, F14 (4)), merges
// (FI-6 (3)), the fairness override and its bound assertion (F1, F13),
// checkpoints of the full F4 state, the redirect pick (F6, F14 (6)), ret
// stops (F5), diverged and timed waits parked until SYU's answer (F8).
// Migration, kill, faults and invalidate are slice 3: a message that needs
// them is refused with a note, never guessed.
//
// Time: step(now) is one cycle. A message in In landed at now ("t" in the
// spec); an instruction in Out leaves at the end of now (the end of U).
//===----------------------------------------------------------------------===//
#ifndef CCV_FET_CORE_H
#define CCV_FET_CORE_H

#include "fet_predecode.h"

#include <array>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <vector>

namespace ccv {
namespace fet {

constexpr unsigned kMaxLanes = 32;
constexpr unsigned kMaxCkpts = 8;

/// Sizes and knobs. Every size not yet a param is named as the param will be
/// (F15 (12)); fet_block.cpp fills the rest from sim/generated/ccv_params.h.
struct Cfg {
  unsigned slots = 4;            ///< tier-1 slots (CCV_TIER1_SLOTS)
  unsigned lanes = 32;           ///< CCV_WARP_LANES
  unsigned per_warp = 2;         ///< CCV_FETCH_PER_WARP: the binding group
  unsigned icache_sets = 32;     ///< CCV_FET_ICACHE_SETS (prov.)
  unsigned icache_ways = 4;      ///< CCV_FET_ICACHE_WAYS (prov.)
  unsigned line = 128;           ///< CCV_P_LINE_BYTES
  unsigned itlb_entries = 8;     ///< CCV_FET_ITLB_ENTRIES (prov.)
  unsigned chunk = 16;           ///< CCV_FET_CHUNK_BYTES (prov.)
  unsigned byteq = 48;           ///< CCV_FET_BYTEQ_BYTES (prov.)
  unsigned ckpts = 4;            ///< CCV_P_BR_CKPTS
  int decq_max = 7;              ///< CCV_P_DECQ_WARP_MAX
  unsigned held_ahead = 2;       ///< CCV_P_HELD_AHEAD
  unsigned fair_n = 48;          ///< CCV_FAIR_N
  unsigned epoch_bits = 3;       ///< CCV_P_W_FETCH_EPOCH
  unsigned page_shift = 16;      ///< CCV_L_PAGE_SHIFT
  unsigned fill_ids = 4;         ///< 2^CCV_P_W_REQ_FET_MLC
  unsigned warps = 32;           ///< warp contexts (epochs are per warp_id)
  /// The fairness count, ruled ccv-sim's (FET F15 (19), FI-15): the pick
  /// that would bring the counter to N is r's group, after N - 1 picks
  /// without r. false: N picks without r, kept only to show what the rule
  /// costs; never in a reported run.
  bool fair_ccv_sim = true;
  // Knobs (fet-impl.md section 4): model only, out of reported runs.
  bool perfect = false;          ///< CCV_FET_PERFECT: no I-cache or ITLB miss, no port loss
  unsigned banks = 1;            ///< CCV_FET_ICACHE_BANKS (1 or 2)
  /// FET F15 (13), FI-7 (2): D issues nothing past an unresolved guarded
  /// branch until its ckpt_free or redirect, so no wrong path reaches the
  /// skeleton's stubs. Off for the spec's timing.
  bool hold_at_branch = false;
  /// FET F15 (15), FI-9 (1): the narrower interim mode. While a live
  /// checkpoint of an unresolved guarded branch is older than D's head, D
  /// issues the head only if row_ok admits its row (TI's wrongPathRow, by
  /// the generated table); any other row holds until every such checkpoint
  /// frees or redirects. Set row_ok to select it; it reads the word and its
  /// length only, never the oracle. Never with hold_at_branch.
  std::function<bool(uint64_t word, unsigned len)> row_ok;
  std::string brk;               ///< a negative control's name, or empty
};

// ---- What lands on FET's receivers in a cycle ---------------------------
struct LaunchIn {
  unsigned warp = 0, tier1 = 0, asid = 0;
  uint64_t start_pc = 0, code_bounds = 0;
  uint32_t live = 0;
};
struct RedirectIn {
  unsigned warp = 0, tier1 = 0, ckpt = 0, epoch = 0;
  uint32_t taken = 0;
  uint64_t target = 0;
  bool epoch_only = false, rewind = false, rewind_held = false, held_long = false,
       own_pc = false, stay = false;
};
struct CreditIn { unsigned tier1 = 0, count = 0; bool released = false; };
struct FillIn { unsigned req_id = 0; std::vector<uint8_t> data; };
struct ReleaseIn { unsigned warp = 0; uint32_t lanes = 0; };   ///< ccv_syu_fet_rel
struct In {
  std::optional<LaunchIn> launch;
  std::optional<RedirectIn> redirect;
  std::optional<uint64_t> ckpt_free;     ///< free_mask: bit slot x ckpts + c
  std::vector<CreditIn> credits;
  std::optional<FillIn> fill;
  std::optional<uint64_t> itlb_refill;   ///< the walked entry: PPN in its low bits
  std::vector<ReleaseIn> releases;       ///< SYU's answers to parked waits (F8)
  /// Link credits of ccv_fet_dec_instr, per channel slot (tier1 x per_warp
  /// + i), as the sender holds them after this cycle's sends. Empty: all.
  std::vector<bool> link_free;
};

// ---- What leaves FET's senders in a cycle -------------------------------
struct InstrOut {
  unsigned chan = 0, warp = 0, tier1 = 0, epoch = 0, ckpt = 0, len_code = 0, slots = 1;
  uint64_t pc = 0, instr = 0;
  uint32_t group = 0;
  bool pred_taken = false, fault = false, final_exit = false, all_waiting = false;
  Kind kind = Kind::None;
  uint64_t d_cycle = 0;   ///< the cycle D issued it (trace only)
};
struct IfillOut { unsigned req_id = 0; uint64_t pa = 0; };
struct ItlbOut { uint64_t vpage = 0; unsigned asid = 0; };
struct Out {
  std::vector<InstrOut> instrs;
  std::optional<IfillOut> ifill;
  std::optional<ItlbOut> itlb;
  void clear() { instrs.clear(); ifill.reset(); itlb.reset(); }
};

/// F12's stall reasons, the first that holds, one per slot a cycle.
enum class Stall : uint8_t {
  Issued, Idle, KillMig, Redirect, Switch, Jump, NoGroup, HeldAhead, PortLost, IcRead,
  IcMiss, ItlbWalk, DecqCredits, LinkCredits, CkptFull, FaultStop, BranchHold, RowHold, kN
};
const char *stallName(Stall s);

class Core {
public:
  explicit Core(const Cfg &cfg);

  /// One cycle. `in` landed at now; `out` receives what leaves at its end.
  void step(uint64_t now, const In &in, Out &out);

  // ---- Checks and observation (never decisions) -------------------------
  /// An assertion or a refused message: the block fails the run on it.
  std::function<void(const std::string &)> on_fail;
  /// A coverage bin or counter.
  std::function<void(const char *, uint64_t)> on_bin;
  bool busy() const;
  int credits(unsigned slot) const { return slot_[slot].credits; }
  uint32_t ckptLive(unsigned slot) const;
  uint64_t stalls(Stall s) const { return stall_count_[unsigned(s)]; }
  unsigned epoch(unsigned warp) const { return epoch_[warp % cfg_.warps]; }
  /// The lane PCs and live lanes of the warp in a slot (for the wrapper's
  /// per-lane checks, and the tests).
  uint64_t lanePc(unsigned slot, unsigned lane) const { return slot_[slot].pc[lane]; }
  uint32_t liveMask(unsigned slot) const { return slot_[slot].live; }
  /// U holds an instruction for this channel slot, which leaves next
  /// cycle: the wrapper counts it against the link's credits (In::link_free).
  bool sendPending(unsigned chan) const {
    for (const InstrOut &i : slot_[chan / cfg_.per_warp].u)
      if (i.chan == chan) return true;
    return false;
  }

private:
  const Cfg cfg_;
  uint64_t now_ = 0;

  struct Ckpt {
    bool live = false;
    std::array<uint64_t, kMaxLanes> pc{};
    uint32_t live_mask = 0, stopped = 0, longw = 0, timed = 0;
    /// F4: kept apart from the rest, since a SYU release clears it in every
    /// live checkpoint at once.
    uint32_t waiting = 0;
    unsigned ptr = 0, cnt = 0;
    bool held = false;       ///< held-ahead (F4, AR 539 (4))
    unsigned ahead = 0;      ///< model-local: slots past the held wait, the branch's own included
    std::array<uint32_t, kMaxLanes> since{};   ///< the fairness assertion's counts (check only)
    uint32_t group = 0;      ///< the branch's group
    uint64_t br_pc = 0, br_next = 0;
    Kind kind = Kind::None;
    uint64_t taken_at = 0;
  };
  struct QByte { uint8_t b; uint64_t vis; };
  struct Chunk { uint64_t va = 0; uint64_t vis = 0; std::vector<uint8_t> data; };   ///< an I-cache chunk in A1 to A3
  enum class Miss : uint8_t { None, Port, Itlb, Fill };
  struct Slot {
    bool active = false;
    unsigned warp = 0;
    bool gen = false;                  ///< flips at every launch or restore
    // The warp's divergence state, per lane (F4).
    std::array<uint64_t, kMaxLanes> pc{};
    uint32_t live = 0, waiting = 0, stopped = 0;
    uint32_t longw = 0;                ///< a parked wait was 4 bytes (the rewind's length)
    uint32_t timed = 0;                ///< parked on a timed wait (F8)
    unsigned ptr = 0, cnt = 0;
    // The min-PC tree (F14 (5)): combinational over this cycle's flops and
    // registered at its end, so D and P read last cycle's.
    int tree_lane = -1;                ///< the lowest-PC eligible lane (lowest index on a tie)
    uint64_t tree_merge = UINT64_MAX;  ///< the merge PC: the lowest over eligible lanes outside the group
    bool pick_all = false;             ///< a launch: every lane at start_pc, no tree (F12)
    bool merge_wait = false;           ///< D ended at the merge PC: U widens the group (FI-6 (3))
    bool merge_bubble = false;         ///< the widening cycle: D issues nothing
    uint64_t merge_pc = 0;
    uint64_t stream_len = 0;           ///< instructions since the stream started
    /// The fairness bound (F13, check only): picks of the warp since each
    /// eligible lane's group last issued.
    std::array<uint32_t, kMaxLanes> since{};
    unsigned asid = 0;
    uint64_t code_bounds = 0;
    // The stream.
    bool stream = false;
    uint32_t group = 0;
    uint64_t dpc = 0;                  ///< the PC of the queue head (D's next)
    uint64_t a_next = 0;               ///< the next chunk A asks for
    uint64_t a_go = 0;                 ///< A runs from this cycle
    unsigned head_skip = 0;            ///< bytes of the first chunk before dpc
    std::deque<QByte> q;
    std::vector<Chunk> inflight;       ///< A1 to A3
    uint64_t pick_at = UINT64_MAX;     ///< P runs at this cycle
    Stall start_cause = Stall::Idle;   ///< why the stream (re)started
    // The line buffer.
    bool lb_valid = false;
    uint64_t lb_line = 0;              ///< VA of the line
    uint64_t lb_half_at[2] = {UINT64_MAX, UINT64_MAX};   ///< valid from
    std::vector<uint8_t> lb;
    // A line-buffer miss in progress.
    Miss miss = Miss::None;
    uint64_t miss_line = 0;            ///< VA line
    uint64_t miss_pa = 0;              ///< its PA line, once translated
    bool prio = false;                 ///< arbitration priority (2)
    // Issue state.
    int credits = 0;
    bool held = false;
    unsigned ahead = 0;
    int hold_ck = -1;                  ///< FI-7 (2): the branch D waits on
    std::array<Ckpt, kMaxCkpts> ck{};
    uint8_t younger[kMaxCkpts] = {};   ///< the age matrix, as row masks
    std::vector<InstrOut> u;           ///< D's issue, sent from U next cycle
    std::optional<RedirectIn> redirect;   ///< landed last cycle: applied now
    uint64_t redirect_at = 0;
    Stall last = Stall::Idle;
  };
  std::vector<Slot> slot_;
  std::vector<unsigned> epoch_;

  // The I-cache: tags (PA lines) and data, PLRU, and the one port.
  struct Way { bool valid = false; uint64_t pa_line = 0; std::vector<uint8_t> data; };
  std::vector<std::vector<Way>> ic_;
  std::vector<uint8_t> plru_;
  std::map<uint64_t, int> sram_busy_;   ///< cycle -> what holds it (bank 0)
  unsigned rr_ = 0;
  // The ITLB.
  struct Tlb { bool valid = false; unsigned asid = 0; uint64_t vpn = 0, ppn = 0; };
  std::vector<Tlb> itlb_;
  unsigned itlb_rr_ = 0;
  struct Walk { bool busy = false; unsigned slot = 0; bool gen = false; uint64_t vpn = 0; unsigned asid = 0; };
  Walk walk_;
  uint64_t walk_done_at_ = 0;          ///< a walk's entry is readable from
  std::optional<ItlbOut> itlb_out_next_;
  // Fills: one a slot; tracking holds the slot, its generation and the line.
  struct FillT { bool busy = false; unsigned slot = 0; bool gen = false; uint64_t pa_line = 0, va_line = 0; };
  std::vector<FillT> fill_;
  std::optional<IfillOut> ifill_out_next_;
  struct Land { std::vector<uint8_t> data; uint64_t pa_line = 0, at = 0; unsigned id = 0, set = 0, way = 0; };
  std::optional<Land> landed_;   ///< a fill in its receiver flop
  // Deferred to the end of the cycle (flops written at its end).
  std::vector<CreditIn> credit_in_;
  std::vector<bool> pending_link_;     ///< this cycle's link credits
  uint64_t free_in_ = 0;
  std::array<uint64_t, unsigned(Stall::kN)> stall_count_{};

  void fail(const char *fmt, ...) const;
  void bin(const char *n, uint64_t v = 1) const { if (on_bin) on_bin(n, v); }
  bool brk(const char *n) const { return cfg_.brk == n; }
  unsigned setOf(uint64_t pa_line) const;
  uint64_t lineOf(uint64_t va) const { return va / cfg_.line * cfg_.line; }

  void launch(const LaunchIn &l);
  void applyRedirect(unsigned s);
  bool pickGroup(Slot &x);
  void startAt(Slot &x, uint64_t pc, uint32_t group);
  uint32_t eligible(const Slot &x) const { return x.live & ~x.waiting & ~x.stopped; }
  unsigned laneR(const Slot &x) const;     ///< F1's lane r
  unsigned fairAt() const;                 ///< the count at which the next pick is r's
  bool fairNow(const Slot &x) const;       ///< the fairness counter is at its limit
  bool fairDue(const Slot &x) const;       ///< ... and r is outside the stream's group
  struct Tree { int lane = -1; uint64_t merge = UINT64_MAX; };
  Tree tree(const Slot &x) const;          ///< the tree over this cycle's flops
  void endStream(Slot &x);
  void countPick(Slot &x);                 ///< F1's counter and pointer, and F13's bound, for one issue
  void release(const ReleaseIn &r);
  bool branchLive(const Slot &x) const;   ///< a live unresolved guarded branch
  void decode(unsigned s, Out &out);
  void access(unsigned s, size_t occ);
  void arbitrate();
  void icRead(unsigned s);
  void fillLanded(const FillIn &f);
  void fillWrite();
  void pushChunk(Slot &x, uint64_t va, const uint8_t *src, uint64_t vis);
  void discardStream(Slot &x);
  bool tlbLookup(Slot &x, uint64_t va, uint64_t &pa);
  unsigned plruVictim(unsigned set) const;
  void plruTouch(unsigned set, unsigned way);
  int allocCkpt(Slot &x);
  void freeCkpt(Slot &x, unsigned c);
  bool sramFree(uint64_t c) const;
  Stall missStall(const Slot &x) const;
};

} // namespace fet
} // namespace ccv

#endif
