//===-- fet_core.h - FET's cycle model, at its ports -----------------------===//
//
// FET's cycle-accurate model (FET tab F1 to F15; docs/fet-impl.md). This core
// holds every structure, timing and decision; it sees only what lands on
// FET's receivers and says only what leaves its senders, a cycle at a time.
// fet_block.cpp unpacks the skeleton's channels into In and packs Out.
//
// Slice 1 (fet-impl.md section 5): the stream (P, A, D, U), the byte
// queue, the line buffer (a whole line, F16 (0)), the I-cache and its one
// port of 1RW banks at F16's timeline c0 to c5, the ITLB (F3), fills with the
// generation bit, the issue gate and the decode-queue counters (F14 (2)),
// checkpoints with the age matrix (F14 (7)), jumps (F15 (5): a checkpoint,
// pred_taken 1), redirects and epochs (F6, F14 (3)), launch.
// Slice 2: divergence. Per-lane PCs, the min-PC tree registered a cycle
// late (F14 (5)), sticky streams and switches (F1, F14 (4)), merges
// (FI-6 (3)), the fairness override and its bound assertion (F1, F13),
// checkpoints of the full F4 state, the redirect pick (F6, F14 (6)), ret
// stops (F5), diverged and timed waits parked until SYU's answer (F8).
// Slice 3: migration and teardown. The kill (F9, F14 (1), FI-6 (1)), the
// demotion with its rewind beats and ccv_fet_pca_mig (F4, steps 1 to 7),
// the restore (ccv_rau_fet_mig direction 1, then ccv_pca_fet_mig), the
// parked bit per warp, slot reuse under the generation bit, and the
// invalidate (F9). Faults (F7): an address out of the warp's image block,
// an instruction outside code_bounds, and a page without execute, each an
// F-FETCH that rides the slot and stops its group (F15 (6)).
//
// Time: step(now) is one cycle. A message in In landed at now ("t" in the
// spec); an instruction in Out leaves at the end of now (the end of U).
//===----------------------------------------------------------------------===//
#ifndef CCV_FET_CORE_H
#define CCV_FET_CORE_H

#include "fet_bp.h"
#include "fet_predecode.h"

#include <array>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>

namespace ccv {
namespace fet {

constexpr unsigned kMaxLanes = 32;
constexpr unsigned kMaxCkpts = 8;

/// The latencies F13 (2) states at FET's ports, in cycles (F16 (3) moved
/// the I-cache figures by 2; FI-24). A cause that lands at t: its first
/// instruction leaves at t+n (Out carries it from step(t+n)). A jump and a
/// switch count D to D. None crosses a link, so none holds a hop or is a
/// param (FI-24 (2)). fet_test's microtests and the live checks
/// (Core::latCheck, every run in both hosts) read these.
namespace lat {
constexpr unsigned kRedirectLb = 4;    ///< F6, F12: a redirect, line-buffer hit
constexpr unsigned kRedirectIc = 8;    ///< F16 (3): a redirect, I-cache hit
constexpr unsigned kLaunchIc = 8;      ///< F12, F16 (3): a launch, I-cache hit
constexpr unsigned kRestoreIc = 9;     ///< F13, F16 (3): ccv_pca_fet_mig, I-cache hit
constexpr unsigned kJumpBubble = 1;    ///< F1, F14 (4): D at d, the target's at d+2
constexpr unsigned kSwitchEmpty = 2;   ///< F14 (4): a min-PC switch, D at d, the new group's at d+3
constexpr unsigned kLbMissExtra = 4;   ///< F2, F16 (3): a line-buffer miss that hits the I-cache
}  // namespace lat

/// Sizes and knobs. Every size not yet a param is named as the param will be
/// (F15 (12)); fet_block.cpp fills the rest from sim/generated/ccv_params.h.
struct Cfg {
  unsigned slots = 4;            ///< tier-1 slots (CCV_TIER1_SLOTS)
  unsigned lanes = 32;           ///< CCV_WARP_LANES
  unsigned per_warp = 2;         ///< CCV_FETCH_PER_WARP: the binding group
  unsigned icache_sets = 128;    ///< CCV_FET_ICACHE_SETS (prov.; 64 KiB, F16 (13))
  unsigned icache_ways = 4;      ///< CCV_FET_ICACHE_WAYS (prov.)
  unsigned line = 128;           ///< CCV_P_LINE_BYTES
  unsigned itlb_entries = 8;     ///< CCV_FET_ITLB_ENTRIES (prov.)
  unsigned chunk = 16;           ///< CCV_FET_CHUNK_BYTES (prov.)
  unsigned byteq = 48;           ///< CCV_FET_BYTEQ_BYTES (prov.)
  unsigned ckpts = 4;            ///< CCV_P_BR_CKPTS
  unsigned ck_use = 0;           ///< CCV_FET_CKPTS: checkpoints a slot allocates, at most ckpts (0: ckpts); prices FA's 24/32 (6/8 a slot) under a wider CCV_P_BR_CKPTS
  int decq_max = 7;              ///< CCV_P_DECQ_WARP_MAX
  unsigned held_ahead = 2;       ///< CCV_P_HELD_AHEAD
  unsigned fair_n = 48;          ///< CCV_FAIR_N
  unsigned epoch_bits = 3;       ///< CCV_P_W_FETCH_EPOCH
  unsigned page_shift = 16;      ///< CCV_L_PAGE_SHIFT
  unsigned vpn_bits = 32;        ///< CCV_ADDR_BITS - CCV_L_PAGE_SHIFT: each of code_bounds' two VPNs (F7, FA-31 (2))
  unsigned pc_window = 32;       ///< CCV_W_PC_WINDOW: every PC of a warp shares the bits above
  unsigned fill_ids = 4;         ///< 2^CCV_P_W_REQ_FET_MLC
  /// CCV_MACRO_SRAM_MIN_BYTES: a bank holds sets x ways chunks, at least
  /// this; below it a line takes two accesses (F16 (11) (7):
  /// CCV_FET_ICACHE_LINE_ACCESSES, derived here until TI lands it).
  unsigned sram_min = 4096;
  /// I-cache accesses a line (CCV_FET_ICACHE_LINE_ACCESSES); 0 derives it
  /// from the sets, ways and chunk against sram_min (the tests, the sets knob).
  unsigned line_accesses = 0;
  unsigned warps = 32;           ///< warp contexts (epochs are per warp_id)
  /// The fairness count, ruled ccv-sim's (FET F15 (19), FI-15): the pick
  /// that would bring the counter to N is r's group, after N - 1 picks
  /// without r. false: N picks without r, kept only to show what the rule
  /// costs; never in a reported run.
  bool fair_ccv_sim = true;
  /// CCV_FET_KILL_ACK_BOUND (prov., FA-23 (1): OOE's notice bound +
  /// lat(ccv_ooe_fet_redirect) + 1): kill_valid to the ack. fet_block.cpp
  /// and fet_test set it from the param.
  unsigned kill_ack_bound = 8;
  /// WI's watch on direction 0's credit wait (F8, AR 484 (2)): waits over
  /// this many cycles are binned. The assertion, CCV_FET_MIG_WAIT_BOUND,
  /// waits for CCV_OOE_DRAIN_BOUND (FA-10).
  unsigned mig_wait_watch = 64;
  /// CCV_FET_MIG_WAIT_BOUND (TI-991, FA-10 (4)): the most cycles direction
  /// 0's credit wait may last; past it the run fails (0: no check).
  unsigned mig_wait_bound = 0;
  // Knobs (fet-impl.md section 4): model only, out of reported runs.
  /// CCV_FET_PERFECT (F17 (2)): no I-cache or ITLB miss, no port loss. A
  /// line-buffer miss reads its line from here (the kernel's code image by
  /// VA, as CCV_MLC_WARM loads it) at an uncontended hit's timeline, c0 at
  /// once and the chunk at c4; false (outside the image) takes the built path.
  std::function<bool(uint64_t va_line, std::vector<uint8_t> &line)> perfect_line;
  /// F17 (8)'s warm region, for the counters only (the block answers from
  /// the oracle, a check, never a decision): whether the branch holding
  /// tier-1 slot s's checkpoint c is in its warp's warm region; empty, every
  /// resolution is warm (a kernel with no WARM_PC).
  std::function<bool(unsigned s, unsigned c)> ck_warm;
  /// Whether a warp is past its boundary in program order, for the cycle
  /// bins' twins (ckpt_full, ckpt_full_jump; FI's reading, FI rev 72).
  std::function<bool(unsigned warp)> warp_warm;
  /// CCV_FET_PRED_BTFN (F17 (4), FA-37): a backward guarded branch predicted
  /// taken; off, every guarded branch not taken (F5, A-42). The block sets
  /// it from the param (CCV_FET_PRED overrides); the unit tests choose it.
  bool pred_btfn = false;
  /// CCV_FET_PRED=f18 (FET F18, FA-41): B ahead of A through a per-slot
  /// FTQ, the BTB, TAGE with the local half and the chooser, and the RAS
  /// (fet_bp.h). Off, F17 (4)'s rules (pred_btfn) stand.
  bool f18 = false;
  unsigned bp_loop = 3;          ///< CCV_FET_BP_LOOP: B1 to the slot's next B1 (F18 (2); 3, or 2 to price it)
  bool bp_small = false;         ///< CCV_FET_BP_RUNG=12k: F18 (3)'s 12 KB rung (AR 618), for Daniel's choice
  unsigned ftq = 4;              ///< CCV_FET_FTQ_ENTRIES (F18 (3))
  unsigned bp_pipes = 2;         ///< CCV_FET_BP_PIPES (F18 (2))
  unsigned l0 = 16;              ///< F18 (2)'s L0 entries a slot (16; 0 off, for BP_LOOP's own test)
  unsigned l0_rec = 4;           ///< CCV_FET_L0_REC: branches an L0 entry's history record holds (4; 2 to price it, rev 233)
  unsigned upd_q = 8;            ///< CCV_FET_BP_UPDQ: the update queue a bank (F18 (6))
  unsigned ras = 8;              ///< CCV_FET_RAS_ENTRIES (F18 (3))
  unsigned banks = 1;            ///< CCV_FET_ICACHE_BANKS (1 or 2)
  // CCV_FET_ICACHE_SETS in the environment is the sets knob: 32, 64, 128
  // or 256 against the param (F16 (13) (4); fet_block.cpp). At 32 sets a
  // line takes two accesses (F16 (11)'s path, F16 (13) (3)).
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
/// The kill sideband: kill_valid landed last cycle, its mask and epoch now
/// (the schema's one-cycle lead), so D issues nothing now and the killed
/// warps' streams empty next cycle (F14 (1)).
struct KillIn { uint32_t mask = 0; unsigned epoch = 0; };
/// ccv_rau_fet_mig: direction 0 (restore = false) a demotion's command,
/// direction 1 a restore's, naming the slot before PCA's PCs land.
/// ccv_rau_fet_mig. asid and code_bounds are valid on direction 1 only, in
/// the launch's form (FA-31 (1), F15 (22) (a)).
struct MigCmdIn { unsigned warp = 0, tier1 = 0; bool restore = false; unsigned asid = 0; uint64_t code_bounds = 0; };
/// A warp's divergence state, as ccv_fet_pca_mig and ccv_pca_fet_mig carry
/// it: full PCs here (the wrapper splits them into the window and the shared
/// upper bits), the live lanes and the fairness pointer and counter.
struct MigState {
  unsigned warp = 0;
  std::array<uint64_t, kMaxLanes> pc{};
  uint32_t live = 0;
  unsigned ptr = 0, cnt = 0;
};
struct In {
  std::optional<LaunchIn> launch;
  std::optional<RedirectIn> redirect;
  std::optional<uint64_t> ckpt_free;     ///< free_mask: bit slot x ckpts + c
  std::vector<CreditIn> credits;
  std::optional<FillIn> fill;
  std::optional<uint64_t> itlb_refill;   ///< the walked entry: PPN in its low bits
  std::vector<ReleaseIn> releases;       ///< SYU's answers to parked waits (F8)
  std::optional<KillIn> kill;            ///< the mask's cycle (kill_valid's + 1)
  std::optional<MigCmdIn> mig_cmd;       ///< ccv_rau_fet_mig
  std::optional<MigState> mig;           ///< ccv_pca_fet_mig: a restore's PCs
  bool inval = false;                    ///< ccv_cru_fet_inval
  bool pca_free = true;                  ///< ccv_fet_pca_mig has a link credit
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
  std::optional<MigState> pca_mig;   ///< ccv_fet_pca_mig: a demotion's state
  bool kill_ack = false;             ///< the ack level, from its flop (RA-23)
  bool inval_done = false;           ///< ccv_fet_cru_inval_done, from a flop
  void clear() { instrs.clear(); ifill.reset(); itlb.reset(); pca_mig.reset(); kill_ack = inval_done = false; }
};

/// F12's stall reasons, the first that holds, one per slot a cycle.
enum class Stall : uint8_t {
  Issued, Idle, KillMig, Redirect, Switch, Jump, NoGroup, HeldAhead, PortLost, IcRead,
  IcMiss, ItlbWalk, DecqCredits, LinkCredits, CkptFull, FaultStop, BranchHold, RowHold,
  BpLate, FtqWait, kN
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
  /// The kill ack's flop: set once the killed streams are clear and every
  /// killed warp's notice is in (F14 (1)), held until the next kill.
  bool killAcked() const { return ack_; }
  /// Every direction-0 command taken has its ccv_fet_pca_mig sent, or a
  /// kill cancelled it (the wrapper's end-of-run check, AR 490).
  bool migsOwed() const;
  /// F13's conservation at the end of a run that finished (FI-25, the
  /// skeleton's end-of-run hook): every slot's credits home, no checkpoint
  /// live, nothing queued for U, no migration owed or queued, no fill, walk,
  /// kill or invalidate outstanding. Bin end_conserved when it holds.
  void endCheck(bool finished);
  int credits(unsigned slot) const { return slot_[slot].credits; }
  uint32_t ckptLive(unsigned slot) const;
  uint64_t stalls(Stall s) const { return stall_count_[unsigned(s)]; }
  /// The same, counted only while the slot's warp is warm (F17 (8)).
  uint64_t stallsWarm(Stall s) const { return stall_warm_[unsigned(s)]; }
  unsigned epoch(unsigned warp) const { return epoch_[warp % cfg_.warps]; }
  /// The lane PCs and live lanes of the warp in a slot (for the wrapper's
  /// per-lane checks, and the tests).
  uint64_t lanePc(unsigned slot, unsigned lane) const { return slot_[slot].pc[lane]; }
  uint32_t liveMask(unsigned slot) const { return slot_[slot].live; }
  /// F18: a slot's local-history entry (the tests' check of its repair).
  uint16_t localHist(unsigned slot, uint64_t pc, unsigned c) const { return dir_.lhAt(slot, dir_.lhIdx(pc, c)); }
  /// The PC FET holds for the lowest of `lanes` of the warp (an own_pc
  /// beat's wait, for the wrapper's check side), or 0.
  uint64_t ownPc(unsigned warp, uint32_t lanes) const {
    const int s = slotOf(warp);
    return s < 0 || !lanes ? 0 : slot_[unsigned(s)].pc[unsigned(__builtin_ctz(lanes))];
  }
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
  bool pen_warm_ = false;   ///< the last redirect's warmth, for its penalty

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
    /// Model-local, for F17 (7)'s counters only: the branch's offset is
    /// negative. The RTL carries no such bit.
    bool bwd = false;
    bool tgt_pred = false;   ///< F17 (7) model-only: a predicted ret target (none before F18)
    // F18 (3)'s checkpoint additions, and what training reads (F18 (6)).
    bool listed = false;     ///< the BTB listed it: B predicted it and its histories shifted
    bool pred = false;       ///< the predicted direction (a branch)
    unsigned bc = 0;         ///< its BTB control slot (c in (13))
    bool btfn = false;       ///< its BTFN direction (agree form): target below its PC
    bp::Hist h;              ///< the slot's histories as of its prediction, before its own shift
    uint16_t lh = 0;         ///< the local history it read
    unsigned lh_idx = 0;     ///< and that entry's index
    unsigned ras_ptr = 0, ras_n = 0;
    uint64_t ras_top = 0;    ///< the RAS after the control's own push or pop
    uint64_t ptgt = 0;       ///< model-only: a ret's target as the RAS (or BTB) gave it
    bool ptgt_btb = false;   ///< model-only: ptgt is the BTB's held target (an empty RAS)
    bp::Look lk;             ///< B's lookup: its provider table and four predictions (FI-28 (10))
  };
  /// A byte of the queue. va is the model's, for the assertion that D's PC
  /// is the head's address; the RTL holds none.
  struct QByte { uint8_t b; uint64_t vis; uint64_t va = 0; };
  /// F18: a control a block lists, as B predicted it, with the state a
  /// checkpoint takes from it.
  struct BCtl {
    uint64_t pc = 0, target = 0;
    bp::Btb::K kind = bp::Btb::K::None;
    unsigned c = 0, len = 0;
    bool taken = false, btfn = false;
    bp::Hist h;                         ///< before its own shift
    uint16_t lh = 0;
    unsigned lh_idx = 0;
    unsigned ras_ptr = 0, ras_n = 0;    ///< after its own push or pop
    uint64_t ras_top = 0;
    bp::Look lk;                        ///< a branch's lookup, for training
    bool from_btb = false;              ///< a ret predicted from the BTB's held target
  };
  struct L0Alt;
  /// F18 (2): a fetch block. vis: the first cycle A and D see it (B3 wrote
  /// the FTQ the cycle before).
  struct Block {
    uint64_t start = 0, end = 0, next = 0, vis = 0;
    bool taken = false;
    std::vector<BCtl> ctl;
    bp::Hist h0;                        ///< the histories at its start
    unsigned ras_ptr = 0, ras_n = 0;
    uint64_t ras_top = 0;
    // F18 (14), FI-29: a block L0 gave at B0. Until full_vis (its paired
    // lookup's B3) D sees only ctl0, the end control L0 named; from then,
    // ctl. differ: B3's block (alt) is not L0's (end, next PC, kind), and
    // B3 overrides at full_vis, or L0's stands if D has issued its end.
    bool l0 = false, differ = false;
    uint64_t full_vis = 0;
    std::vector<BCtl> ctl0;
    std::shared_ptr<L0Alt> alt;
    bool l0_write = false;              ///< a block whose start missed L0: written to L0 at vis
    uint64_t lhpos = 0;                 ///< the slot's local-history log at its start (an override's undo)
    bool rec_stale = false;             ///< an L0 hit whose record lists other branches than B3's block (alt: B3's state)
  };
  /// A local-history write B made at a lookup (the model's undo record).
  struct LhW { unsigned idx = 0; uint16_t was = 0, now = 0; };
  /// B3's block where it is not L0's, with the slot's state after it.
  struct L0Alt {
    uint64_t end = 0, next = 0;
    bool taken = false;
    std::vector<BCtl> ctl;
    bp::Hist h;
    unsigned ras_ptr = 0, ras_n = 0;
    uint64_t ras_top = 0;
    std::vector<LhW> lhw;
  };
  /// FI-29 (6), rev 233: an L0 entry's history record, a guarded branch
  /// its block lists, with its direction (not taken, but the end taken).
  struct RecB { uint64_t pc = 0; unsigned lh_idx = 0; bool taken = false; };
  /// F18 (2), (14): an L0 entry, a slot's next-block predictor.
  struct L0E {
    bool v = false;
    uint64_t start = 0, end = 0, next = 0, cpc = 0;   ///< cpc: the taken control's PC
    bp::Btb::K kind = bp::Btb::K::None;
    unsigned len = 0;
    uint64_t lru = 0;
    std::array<RecB, 4> rec{};
    unsigned nrec = 0;
  };
  /// The forced walk's end: L0's taken control (FI-29 (2)).
  struct Force { uint64_t cpc = 0, end = 0, next = 0; bp::Btb::K kind = bp::Btb::K::None; unsigned len = 0; };
  /// Read: granted at c0, the line due at c4 (F16 (0)). Fault: A stops,
  /// D issues the F-FETCH (F7).
  enum class Miss : uint8_t { None, Port, Read, Itlb, Fill, Fault };
  /// F13 (2)'s live checks: the cause a slot's next first instruction is
  /// timed from (lat::), whether anything held it on the way (a lost port,
  /// a miss, a credit, a hold: then it is binned, not checked), and the
  /// path its first chunk took (1 the line buffer, 2 the I-cache).
  enum class LatK : uint8_t { None, Redirect, Launch, Restore, Jump, Switch };
  /// pen_*: a redirect's penalty (FI-26 (8), FA rev 212 (8)): from its
  /// arrival at FET to the corrected path's first issue at D, split into
  /// F6's fixed stages, the cycles D waited on B (bp_late) and the rest.
  struct LatW {
    LatK k = LatK::None; bool held = false; uint8_t path = 0; uint64_t t0 = 0;
    bool pen_warm = false; uint32_t pen_bp = 0;
  };
  /// fet_ic's data lead to a slot (F16 (3)): at c4 the slot loads its line
  /// buffer, and its queue if it has room.
  struct Lead { bool on = false; uint64_t at = 0, lb_at = 0, va = 0; std::vector<uint8_t> data; };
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
    uint64_t code_bounds = 0;          ///< first VPN [31:0], last VPN [63:32] (F7, FA-31 (2))
    uint64_t win = 0;                  ///< PC >> pc_window: the warp's image block (F7)
    // F7: where the stream's bytes end in a fault. fault_now: D issues the
    // F-FETCH at fault_at itself (an address out of the image block);
    // otherwise the bytes at fault_at are on a page without execute, and D
    // faults the instruction that needs them, at its own PC.
    uint64_t fault_at = 0, fault_vis = 0;
    bool fault_now = false, fault_nx = false;
    // Migration and teardown (slice 3).
    bool demoting = false;             ///< the demotion's notice landed: no stream (F4 step 1)
    uint32_t beat_mask = 0;            ///< lanes this demotion's beats named (one beat a lane)
    bool mig0 = false;                 ///< direction 0 landed: send once credits are full
    uint64_t mig0_at = 0;
    bool killed = false;               ///< the kill's t+2 clear: no stream until its notice
    bool kill_noticed = false;         ///< the slot's last warp had its kill notice: OOE sends nothing more
    bool restoring = false;            ///< direction 1 named the slot: PCA's PCs to come
    /// Occupants the slot has taken: the model's count, not a flop, for
    /// the assertion fet_gen_wrap (F15 (22) (b)).
    uint64_t occ = 0;
    // The stream.
    bool stream = false;
    uint32_t group = 0;
    uint64_t dpc = 0;                  ///< the PC of the queue head (D's next)
    uint64_t a_next = 0;               ///< the next chunk A asks for
    uint64_t a_go = 0;                 ///< A runs from this cycle
    unsigned head_skip = 0;            ///< bytes of the first chunk before dpc
    std::deque<QByte> q;
    uint64_t pick_at = UINT64_MAX;     ///< P runs at this cycle
    Stall start_cause = Stall::Idle;   ///< why the stream (re)started
    // The line buffer: a whole line (F16 (0); F15 (8)'s halves withdrawn).
    bool lb_valid = false;
    uint64_t lb_line = 0;              ///< VA of the line
    uint64_t lb_at = UINT64_MAX;       ///< A reads it from this cycle
    std::vector<uint8_t> lb;
    /// The slot's wait on fet_ic: bumped whenever it drops a request in
    /// flight (a jump, a redirect, a new stream, a kill, an invalidate), so
    /// a c1 result or a data lead for the old one loads nothing (FI-20 (6)).
    uint64_t tok = 0;
    Lead lead;
    // A line-buffer miss in progress.
    Miss miss = Miss::None;
    uint64_t miss_line = 0;            ///< VA line
    uint64_t miss_pa = 0;              ///< its PA line, once translated
    bool prio = false;                 ///< arbitration priority (2)
    /// F16 (12): a miss found while the slot's own fill was out waits here
    /// and asks again at the first c0 after that fill lands.
    bool retry_own = false;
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
    LatW lw;                           ///< F13 (2)'s live check (model only, not a flop)
    // F18: B, the FTQ and the slot's predictor state. bq holds the blocks
    // in stream order: those D has not passed, then those A has not read,
    // then those in B's pipe. a_i is A's block; the FTQ is bq from a_i on.
    std::deque<Block> bq;
    unsigned a_i = 0;
    bool a_free = true;                ///< A reads on from the stream PC until the first block lands (F18 (2))
    uint64_t b_pc = 0;                 ///< B's next lookup
    uint64_t b_at = 0;                 ///< B's next B1 no sooner (the loop; A's first cycle)
    bp::Hist h;                        ///< global and path history (speculative, at B3)
    std::array<uint64_t, 8> ras{};
    unsigned ras_ptr = 0, ras_n = 0;   ///< top index, entries held
    bool bp_tb = false;                ///< a predicted-taken control issued: the next cycle may be a taken bubble
    bool bp_tb_landed = false;         ///< ... and its next block had landed then
    bool bp_late_false = false;        ///< a block landed listing a taken control D had already passed
    std::array<L0E, 16> l0{};          ///< F18 (2): L0, 16 entries, fully associative, LRU
    uint64_t l0_clock = 0;
    bool l0p = false;                  ///< an L0 hit's paired lookup enters B1 this cycle
    unsigned l0p_bank = 0;
    std::deque<Block> l0_done;         ///< L0 blocks D passed before their B3
    /// B's local-history writes since the oldest block an override can
    /// undo (model only: the RTL restores from its own record).
    std::deque<LhW> lhlog;
    uint64_t lhlog_base = 0;
  };
  std::vector<Slot> slot_;
  std::vector<unsigned> epoch_;
  // Per warp_id (F4): the parked bit.
  std::vector<uint8_t> parked_;
  // The kill (F14 (1), FI-6 (1)).
  uint32_t kill_held_ = 0;             ///< every killed warp, until its relaunch
  /// Per warp_id, 1 + the slot a quiet kill left unnoticed when a launch
  /// cleared its held bit; 0 otherwise (F15 (22) (f)'s assertion).
  std::array<uint8_t, 32> kill_late_{};
  std::optional<KillIn> kill_flop_;    ///< the mask, flopped: cleared at t+2
  uint64_t kill_t_ = 0;                ///< kill_valid's cycle, for the bound
  bool kill_pending_ = false;          ///< not yet acked
  bool kill_cleared_ = false;          ///< the t+2 clear done
  bool kill_dblock_ = false;           ///< kill_valid's flop: D issues in no slot this cycle
  uint32_t kill_wait_ = 0;             ///< killed warps whose notice the ack waits on
  bool ack_ = false;
  uint64_t ack_at_ = UINT64_MAX;       ///< the ack's flop sets at this cycle
  // ccv_fet_pca_mig: each built at c leaves from its flop at c+1 or later.
  struct MigOut { MigState m; uint64_t at = 0; };
  std::deque<MigOut> pca_q_;
  unsigned migs_owed_ = 0;             ///< direction-0 commands taken, less sent or cancelled
  /// Per warp: a direction-0 command taken whose ccv_fet_pca_mig has not
  /// left yet (F13: one ccv_fet_pca_mig per direction-0 command).
  uint32_t mig_owed_w_ = 0;
  bool leaked_ = false;                ///< brk credit-leak: the one credit dropped
  // The invalidate (F9).
  bool inval_wait_ = false;            ///< answered once no poisoned fill or walk is out
  bool inval_done_next_ = false;

  // The I-cache: tags (PA lines) and data, PLRU, and the one port.
  struct Way { bool valid = false; uint64_t pa_line = 0; std::vector<uint8_t> data; };
  std::vector<std::vector<Way>> ic_;
  std::vector<uint8_t> plru_;
  /// The banks' ce, by cycle: what holds it (1 a read, 2 a fill's write).
  /// ccv_common_sram_1rw takes ce at most every other cycle.
  std::map<uint64_t, int> ce_;
  unsigned rr_ = 0;
  /// c0's stage: a granted read, acted on at c1 (F16 (3)).
  struct Rd { unsigned slot = 0, asid = 0; uint64_t tok = 0, c0 = 0, va = 0, pa = 0, occ = 0; bool gen = false, tlb = false, exec = false; };
  std::vector<Rd> c0_;
  uint64_t landed_now_pa_ = UINT64_MAX;   ///< the line of a fill that landed this cycle
  // The ITLB.
  struct Tlb { bool valid = false; unsigned asid = 0; uint64_t vpn = 0, ppn = 0; bool exec = false; };
  std::vector<Tlb> itlb_;
  unsigned itlb_rr_ = 0;
  struct Walk { bool busy = false; unsigned slot = 0; bool gen = false; uint64_t vpn = 0; unsigned asid = 0; bool poison = false; uint64_t occ = 0; };
  Walk walk_;
  uint64_t walk_done_at_ = 0;          ///< a walk's entry is readable from
  std::optional<ItlbOut> itlb_out_next_;
  // Fills: one a slot; tracking holds the slot, its generation and the line.
  struct FillT { bool busy = false; unsigned slot = 0; bool gen = false; uint64_t pa_line = 0, va_line = 0; bool poison = false; uint64_t occ = 0; };
  std::vector<FillT> fill_;
  std::optional<IfillOut> ifill_out_next_;
  /// The fill flop: its writes' ce cycles (two halves at 32 sets, F16 (11) (5)), done in order.
  struct Land { std::vector<uint8_t> data; uint64_t pa_line = 0, at = 0; std::vector<uint64_t> writes; unsigned done = 0, id = 0, set = 0, way = 0; };
  std::optional<Land> landed_;   ///< a fill in fet_ic's fill flop, until its write
  // Deferred to the end of the cycle (flops written at its end).
  std::vector<CreditIn> credit_in_;
  std::vector<bool> pending_link_;     ///< this cycle's link credits
  uint64_t free_in_ = 0;
  std::array<uint64_t, unsigned(Stall::kN)> stall_count_{};
  std::array<uint64_t, unsigned(Stall::kN)> stall_warm_{};
  // F18's shared arrays, and their write queues a bank (F18 (6), (13) ports).
  bp::Dir dir_;
  bp::Btb btb_;
  struct Upd { uint64_t pc = 0; unsigned c = 0; bool btfn = false, taken = false; bp::Hist h; uint16_t lh = 0; bp::Look lk; };
  std::array<std::deque<Upd>, 2> updq_;
  std::vector<bp::Dir::Plan> upd_write_;   ///< read last cycle, written now
  struct BtbW { int what = 0; uint64_t pc = 0, target = 0; bp::Btb::K kind = bp::Btb::K::None; unsigned c = 0, len = 0; };
  std::array<std::deque<BtbW>, 2> btbq_;
  unsigned b_rr_ = 0;

  void fail(const char *fmt, ...) const;
  void bin(const char *n, uint64_t v = 1) const { if (on_bin) on_bin(n, v); }
  /// A bin and, when warm, its F17 (8) _warm twin.
  void binW(const char *n, bool warm) const {
    bin(n);
    if (warm) bin((std::string(n) + "_warm").c_str());
  }
  void binWv(const char *n, bool warm, uint64_t v) const {
    bin(n, v);
    if (warm) bin((std::string(n) + "_warm").c_str(), v);
  }
  bool brk(const char *n) const { return cfg_.brk == n; }
  unsigned setOf(uint64_t pa_line) const;
  uint64_t lineOf(uint64_t va) const { return va / cfg_.line * cfg_.line; }

  void launch(const LaunchIn &l);
  // Slice 3.
  int slotOf(unsigned warp, bool killed = false) const;   ///< the active slot holding the warp, killed or not as asked, or -1
  void notice(const RedirectIn &r);    ///< an epoch notice: a kill's or a demotion's
  void beat(const RedirectIn &r);      ///< a demotion's rewind beat (F4 step 2)
  void migCmd(const MigCmdIn &m);
  void restore(const MigState &m);
  void demote(unsigned s);             ///< F4 steps 3 to 6, once direction 0 and full credits
  void killClear();                    ///< t+2 of a kill
  void killAck();                      ///< the ack's conditions, each cycle
  void conserved(const Slot &x, unsigned warp, const char *what);   ///< F13's credit conservation at slot reuse
  void invalidate();
  void resetSlot(Slot &x);             ///< a new occupant: the generation flips
  void genWrap(unsigned slot, uint64_t occ, const char *what);   ///< F15 (22) (b)
  bool inBounds(const Slot &x, uint64_t va, unsigned bytes) const;
  bool outWin(const Slot &x, uint64_t va) const;   ///< F7's code_bounds check
  void faultAt(Slot &x, uint64_t va, bool now, bool nx, uint64_t vis);   ///< F7: A stops there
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
  void c1();                           ///< the tag compare and the result for c0's read
  void c4(const std::vector<size_t> &occ);   ///< the data leads land in their slots
  void fillLanded(const FillIn &f, const std::vector<size_t> &occ);
  void fillWrite();
  void pushChunk(Slot &x, uint64_t va, const uint8_t *src, uint64_t vis);
  void dropWait(Slot &x);                 ///< the slot drops its request in flight (FI-20 (6))
  bool ownFill(unsigned s) const;         ///< a fill the slot asked for is out (F16 (12))
  unsigned accesses() const;           ///< SRAM accesses a line: 1, or 2 below the macro minimum
  bool ceFree(uint64_t c) const;       ///< ce may fall at c: none at c - 1, c or c + 1
  void ceBook(uint64_t c, int what);
  void discardStream(Slot &x);
  bool tlbLookup(Slot &x, uint64_t va, uint64_t &pa, bool &exec);
  unsigned plruVictim(unsigned set) const;
  void plruTouch(unsigned set, unsigned way);
  int allocCkpt(Slot &x);
  /// F17 (7)'s counters at a checkpoint's resolution (a free, or a redirect
  /// to it): branch_resolved or jump_resolved by the checkpoint's kind.
  void resolvedBin(const Ckpt &c, bool warm);
  bool ckWarm(unsigned s, unsigned c) const;
  void freeCkpt(Slot &x, unsigned c);
  Stall missStall(const Slot &x) const;
  void latArm(Slot &x, LatK k, uint64_t t0);
  void latHold(Slot &x) { if (x.lw.k != LatK::None) x.lw.held = true; }
  void latCheck(Slot &x, unsigned len, bool fault);
  // F18.
  bool aPush(Slot &x, const uint8_t *line_data, uint64_t vis);   ///< A's chunk at a_next, by the FTQ's rules
  bool aMay(Slot &x);                  ///< A may read a chunk now (F18 (2): an empty FTQ waits)
  void aSync(Slot &x);                 ///< A against the blocks landed: past a block, to its next PC
  void aGo(Slot &x, uint64_t pc);      ///< A to pc with no lost cycle, the line wait as a jump keeps it
  void bpRestart(Slot &x, uint64_t pc);   ///< the FTQ flushes; B's first lookup at A's first cycle
  void bStage();                       ///< B1 for up to bp_pipes slots, the update and BTB writes
  Block bLook(Slot &x, unsigned s, const Force *f = nullptr);   ///< one lookup at B1 (B3's result, written at vis - 1)
  void l0Check(Slot &x);               ///< B3 of L0 blocks due now: confirm, override or stand; L0 writes
  void l0Write(Slot &x, uint64_t start, uint64_t end, uint64_t next, bool taken, const std::vector<BCtl> &ctl);
  void bLh(Slot &x, unsigned s, unsigned idx, uint16_t v);   ///< B's local-history write, logged
  uint64_t lhMark(const Slot &x) const { return x.lhlog_base + x.lhlog.size(); }
  void lhUndo(Slot &x, unsigned s, uint64_t mark);
  void lhTrim(Slot &x);
  int l0Find(const Slot &x, uint64_t start) const;
  void bqFlush(Slot &x);               ///< the FTQ, B's pipe and L0's lookups in flight
  const std::vector<BCtl> &vctl(const Block &b) const { return b.l0 && now_ < b.full_vis ? b.ctl0 : b.ctl; }
  void rasPush(Slot &x, uint64_t v);
  bool rasPop(Slot &x, uint64_t &v);
  void rasSnap(const Slot &x, unsigned &ptr, unsigned &n, uint64_t &top) const;
  void rasRestore(Slot &x, unsigned ptr, unsigned n, uint64_t top);
  void bpTrain(const Ckpt &c, bool taken, bool warm);   ///< F18 (6): into the bank's update queue
  void aRestart(Slot &x, uint64_t pc);   ///< D's redirect of A to pc, at the jump's timing (F14 (9))
  bool warmOf(const Slot &x) const { return !cfg_.warp_warm || cfg_.warp_warm(x.warp); }
  void bpBtbWrite(const BtbW &w);
  void bpPopFront(Slot &x);            ///< D has passed the front block
};

} // namespace fet
} // namespace ccv

#endif
