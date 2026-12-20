//===-- pca_core.h - the PCA's cycle-accurate model -----------*- C++ -*-===//
//
// The PCA block as the PCA tab of the per-block specs times it
// (docs/design-snapshots/pca-spec.md; the live doc wins), with WA's rulings
// on PI-2 (WA tab rev 73) where the tab is behind them: banked parked rows,
// the restore's read pipe, skid and credit loop, the demotion's receive
// buffer and the divergence state's capture (R10: its credit returns at
// the RF write or the drop, never while it waits), the kill with its dead
// mask and counted ack, SECDED as a per-slice flip set, and the clock enable. It is NOT an RTL
// clone: rows are values, and only the state the port timing needs is kept
// (docs/pca-impl.md).
//
// The core knows nothing of the skeleton: pca_block.cpp decodes the channels
// into the structs below and packs the core's outputs back, so the unit
// tests (pca_test.cpp) drive it directly.
//
// THE CYCLE. cycle(t) is called once per cycle. Its inputs are what sits in
// PCA's receivers in t (a message is there from its payload cycle) and the
// credits PCA's senders hold. Its outputs are the messages PCA sends in t,
// the tab's "valid goes on" cycle (Stub::send): valid on the wire in t+1,
// the payload in t+2. A restore read is decided in s, the SRAM's ce in s:
// the macro puts the word on rdata at s+2 (ccv_common_sram_1rw, two cycles
// on), straight into a flop per instance (rdata launches at 23.7 NGD), the
// syndrome runs at s+3 (flopped) and the fix at s+4, and row k goes out at
// s+4 if a credit is free for it (option A, s+4 with skid 2: WA re:PI-16,
// revs 149-150). The divergence state goes out at s+2: the RF is read at
// s+1, its read enable a flop of the row-0 read, and the send decided there
// sees kill_valid (FET (a), WA re:PI-16 (3)).
//
// The read decision reads only flops (R3, R4b; WA re:PI-16): the credits
// held at the cycle's start, and kill_valid a cycle late, so a read may go
// in kill_valid's own cycle (the mask drops it the next) and none goes in
// the cycle after. A demotion row that has waited kWriteGuard cycles makes a
// read of its bank yield (R9).
//
// THE CREDIT LOOP on ccv_pca_rcu_mig. The tab's loop is 8 cycles, a skid row
// spending a credit in the cycle it lands (COMB; WA re PI-2 A1). The
// skeleton runs it so since pca_rcu_mig@pca's credit_form entry (WA re:PI-15,
// TI-781: the Sender's COMB form and creditLanding); the block sets
// Config::comb from that entry, REG_LATE's 9-cycle loop without it, and
// every figure the model reports names the mode it ran at.
//===----------------------------------------------------------------------===//
#ifndef CCV_PCA_CORE_H
#define CCV_PCA_CORE_H

#include "ccv_params.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <deque>
#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace ccv {
namespace pca {

constexpr unsigned kLanes = ccv::kWarpLanes;
constexpr unsigned kWarps = ccv::kWarpContexts;
constexpr unsigned kRows = ccv::kMigrationCycles;    ///< 16 GPR rows + the predicate row
constexpr unsigned kLastRow = kRows - 1;
constexpr unsigned kPlaces = ccv::kPcaPlaces;
constexpr unsigned kDepth = ccv::kCreditDepth;       ///< credit depth of every PCA channel
constexpr unsigned kQueue = ccv::kPcaRestoreQueue;   ///< restore queue (Structures; WA re:PI-19)
constexpr unsigned kSkid = 2;                        ///< restore skid (Structures)
/// From a row's read (ce) to its valid: rdata at s+2 into its flop, the
/// syndrome at s+3, the fix at s+4 (option A; WA re:PI-16, revs 149-150).
constexpr unsigned kRowLat = 4;
/// From a restore's row-0 read to its divergence state's send (FET (a)).
constexpr unsigned kFetLat = 2;
constexpr unsigned kSlices = 8;                      ///< SECDED slices a row, 128 data bits each
constexpr unsigned kSliceBits = kLanes * 32 / kSlices;
/// CCV_RAU_MIG_MAX (RA-28, TI-784): the bound RAU keeps, which PCA refuses
/// past, counted from a command's landing to its done's send (WA re PI-2 B7).
constexpr unsigned kMigMax = ccv::kRauMigMax;
/// The most cycles a writable demotion row waits for a bank (WA re PI-2 D2):
/// written by its writable cycle + 6.
constexpr unsigned kWriteWaitMax = 6;
/// R9 (WA re:PI-16 (3)): once the receive buffer's head has waited this many
/// cycles, a read of its bank yields, which holds the wait to kWriteWaitMax.
constexpr unsigned kWriteGuard = 5;
/// The demotion row stream's contract (PCA tab rev 90, RA 202 (2)): with a
/// credit in hand, RCU sends a demotion's next row within K cycles of the last.
constexpr unsigned kRowGapK = 4;
constexpr unsigned kKillAckBound = ccv::prov::kPcaKillAckBound;   // provisional: PCA's model decides it
constexpr unsigned kRestoreBound = ccv::prov::kPcaRestoreBound;   // provisional: WA's (re:TI-703, TI-777)
/// ccv_common_err: a cycle's corrected events reach CE_COUNT two cycles
/// after the event (PIPELINE), and ce_alert rises a cycle after the count
/// (alert_q) (WA re PI-2 F2, F5).
constexpr unsigned kCeCountLag = 2, kAlertLag = 1;
/// An alert-only ccv_pca_cru_err message waits until the level has
/// differed from the last sent for this many cycles, its own included: the
/// wake, a flop on that difference, then leads the valid by
/// CCV_WAKE_LAT (the wake contract; a ue done's message carries the level
/// without waiting).
constexpr unsigned kAlertHold = ccv::kWakeLat + 1;
static_assert(kRows * kPlaces <= 2 * 264, "the places fit the two banks' 264 rows");
static_assert(kQueue + 1 >= kMigMax, "the queue and the landing register hold every command RAU may send");

using Row = std::array<uint32_t, kLanes>;
/// The divergence state: ccv_fet_pca_mig's payload as the block packs it,
/// warp_id included (PCA stores the rest; the block rewrites warp_id).
using Div = std::array<uint64_t, 17>;

/// The row's linear index, bank and bank address (Structures, Row arrays).
inline unsigned rowIndex(unsigned place, unsigned row) { return place * 16 + place + row; }
inline unsigned bankOf(unsigned place, unsigned row) { return rowIndex(place, row) & 1u; }

struct Cmd { unsigned warp = 0, dir = 0, place = 0; };
/// ue: on ccv_pca_rcu_mig only, the row went out as read with a ue (F3); no
/// wire carries it: the block marks Kernel::Parked::ue_rows from it (RI-87).
struct RowMsg { unsigned warp = 0, row = 0; Row data{}; bool ue = false; };
struct RowLand { unsigned warp = 0, row = 0; };
/// FA-8 (TI-917): a beat of the divergence state, on ccv_fet_pca_mig and
/// ccv_pca_fet_mig alike. beat: its index, 0 to Config::beats - 1, in fixed
/// order, checked and never used to steer; bits: the state's bits that beat
/// carries, at their place in the whole (divSlice). With one beat, the whole.
struct DivMsg { unsigned warp = 0; Div bits{}; unsigned beat = 0; };
/// The divergence state's bits (CCV_W_FET_MIG_STATE), beat b holding bits
/// 212b + 211 to 212b (CCV_W_MIG_BEAT; the last beat padded zero).
constexpr unsigned kDivBits = ccv::prov::kWFetMigState, kBeatBits = ccv::kWMigBeat;
static_assert(kDivBits <= 64 * std::tuple_size<Div>::value, "Div holds the state");
inline Div divSlice(const Div &d, unsigned b, unsigned beats) {
  if (beats <= 1) return d;
  Div o{};
  for (unsigned i = b * kBeatBits; i < std::min((b + 1) * kBeatBits, kDivBits); ++i)
    o[i / 64] |= d[i / 64] & (uint64_t(1) << (i % 64));
  return o;
}
struct Kill { uint32_t mask = 0; unsigned epoch = 0; };

struct In {
  bool kill_valid = false;          ///< kill_valid is on PCA's input this cycle
  std::optional<Kill> kill;         ///< the mask's cycle (kill_valid's + 1)
  std::optional<Cmd> cmd;           ///< the head of ccv_rau_pca_mig's receiver
  std::optional<RowMsg> row;        ///< the head of ccv_rcu_pca_mig's receiver
  std::optional<DivMsg> div;        ///< the head of ccv_fet_pca_mig's receiver
  uint32_t row_warps = 0;           ///< warps with a row behind the head of that receiver
  uint32_t div_warps = 0;           ///< and behind ccv_fet_pca_mig's head
  unsigned rcu_cred = kDepth;       ///< ccv_pca_rcu_mig credits in hand, usable now
  bool rcu_cred_landing = false;    ///< a credit lands this cycle (counts only under COMB)
  uint32_t cmd_warps = 0;           ///< warps with a command behind ccv_rau_pca_mig's head
  /// A row landed in ccv_rcu_pca_mig's receiver this cycle (for the row
  /// stream's check, and under Config::rx the slot's dead bit at landing).
  std::optional<RowLand> row_land;
  /// The head of ccv_rcu_pca_mig's receiver landed this cycle (its payload
  /// cycle). Under Config::rx it is not yet writable.
  bool row_new = false;
  bool fet_can = true, done_can = true, err_can = true;
};

struct Done { unsigned warp = 0, dir = 0; bool ue = false; };
struct Err { bool ue = false, ce_alert = false; unsigned warp = 0; };

struct Out {
  bool take_cmd = false, take_row = false, take_div = false;
  bool drop_row = false;            ///< the row taken is a killed warp's, dropped
  std::optional<RowMsg> row;        ///< on ccv_pca_rcu_mig
  std::optional<DivMsg> div;        ///< on ccv_pca_fet_mig
  std::optional<Done> done;         ///< on ccv_pca_rau_mig_done
  std::optional<Err> err;           ///< on ccv_pca_cru_err
};

struct Config {
  bool comb = false;                ///< a landing credit is spendable in its cycle (COMB)
  std::string brk;                  ///< CCV_BREAK: pca-early-done, pca-ecc-off, pca-kill-early-ack
  /// R5 (WA re:PI-16 (3)): a restore's row 0 is not read in its command's
  /// landing cycle, as in the RTL. On since RI's idle-R control catches it
  /// (RI-105, PI-21); CCV_PCA_R5=0 turns it off, which RI's lockstep runs as
  /// its 'model' variant beside 'model_r5'.
  bool r5 = true;
  /// R1's receive stage (PI's proposal to WA): the RTL encodes a row into its
  /// receive slot at the landing edge, so its earliest SRAM write is the
  /// cycle after the payload's, and its credit goes a cycle later than the
  /// spec's payload + 1. On, a row is writable (or dropped, or waits) from
  /// the cycle after it lands. On by default since WA re:PI-23 (1);
  /// CCV_PCA_RX=0 turns it off.
  bool rx = true;
  /// R11 (PI's proposal to WA, PI-25): the RTL's row-16 write decision is
  /// made in its own cycle and drives the SRAM, so the done's valid, which
  /// reads only flops (WI-65), sees it a cycle later: a demotion whose
  /// row 16 is written at t has its done's valid at t + 2, not t + 1. One
  /// closed by its divergence state (div_in, a flop) stays at + 1. Off by
  /// default until WA rules; CCV_PCA_R11=1 turns it on.
  bool r11 = false;
  /// CCV_PCA_ECC_INJECT=<nth park>:<row>:<bit>[:<bit2>] (pca-impl.md; TI-704):
  /// park counts the demotion commands PCA takes, from 0; the flips land in
  /// the stored row at its write.
  long inject_park = -1;
  unsigned inject_row = 0, inject_bit = 0, inject_bit2 = 0;
  bool inject_two = false;
  unsigned ce_threshold = 0;        ///< CCV_PCA_CE_THRESHOLD, 0 off (ERR_CTRL's reset)
  /// A CSR write of ERR_CTRL's threshold: from cycle thr_write_at (0 none)
  /// the threshold is thr_write, so ce_alert can change with PCA idle.
  uint64_t thr_write_at = 0;
  unsigned thr_write = 0;
  unsigned ack_lat = 1;             ///< cycles from quiet to kill_ack high on the wire
  /// The read-ahead: read row k when c + read_ahead > p + q, with a skid of
  /// read_ahead rows. WA keeps 2 with the row at s+4 (option A; re:PI-16
  /// (3), Q13): the first burst's rows 6 and 7 then go two cycles late (loop
  /// 10 at COMB for k = 2, 3, a one-time fill), and the done is no later than
  /// at 4, the row's read-to-valid.
  unsigned read_ahead = kSkid;
  /// ccv_rcu_pca_mig's credit loop: from a row's send to its credit's reuse
  /// at RCU when PCA takes the row as it lands. It sets when RCU holds a
  /// credit, in the row stream's check (kRowGapK). The RTL's is 4 + 2N, the
  /// REG form at a no-flop end with N repeater stages (params/links.json;
  /// N = 0); the skeleton's is its REG_LATE loop, 9. A larger value only
  /// loosens the check.
  unsigned row_loop = 4;
  /// CCV_PCA_RESTORE_BOUND (WA re:TI-703, PCA tab rev 93): a restore's first
  /// valid on ccv_pca_rcu_mig to its last credit in PCA's count, in cycles;
  /// 0 off. 16 x max(K, loop/F) + max(loop, F x K) at K = 4 (OA 590), F = 4:
  /// 80 at both loops (8 COMB, 9 REG_LATE).
  unsigned restore_bound = 0;
  /// FA-8 (TI-917): the beats a divergence state takes on ccv_fet_pca_mig
  /// and ccv_pca_fet_mig, a credit each (CCV_FET_MIG_BEATS). 1: the state
  /// whole, as before FA-8 (the bench's legacy mode).
  unsigned beats = ccv::prov::kFetMigBeats;
};

/// The lock-step events (WA rev 81, re PI-6 L2, L4; TI writes them into
/// schema/events.json). Each is stamped in the cycle whose edge writes the
/// change. Fields (a, b, c):
///   READ (warp, row, place) at the read's ce; WRITE (warp, row, place) at the
///   write's ce; SKID (warp, row, 0 push at s+4 / 1 pop at its send);
///   ECC (warp, row, slice << 1 | ue) at s+4; IDLE (1 idle / 0 awake) at the
///   cycle that changes the enable, compared one-sided; KILL_DROP (warp,
///   code, row or place); DIV (warp, 1 waited in its slot / 0 direct) at the RF write.
enum class Ev : uint8_t { Read, Write, Skid, KillDrop, Ecc, Idle, Div };
const char *evName(Ev e);
struct Event { uint64_t t; Ev ev; unsigned a = 0, b = 0, c = 0; };
/// KillDrop's b: what was dropped, one event per item. 3 is also a dead
/// warp's direction-1 command dropped at its landing (c = place). 6 is
/// model-only, never compared (WA rev 81, L4, L5).
enum : unsigned { kDropMap = 0, kDropQueued = 1, kDropPipe = 2, kDropRow = 3, kDropDiv = 4, kDropDone = 5,
                  kDropPlace = 6 };

struct Hooks {
  virtual ~Hooks() = default;
  virtual void fail(const std::string &msg) = 0;
  virtual void event(const Event &) {}
  virtual void hit(const char * /*bin*/) {}
};

class Core {
public:
  Core(const Config &cfg, Hooks &h) : cfg_(cfg), h_(h) {}

  void cycle(uint64_t t, const In &in_port, Out &out);

  /// Quiet for the pending kill: every row sent for a killed warp has its
  /// credit home, and none of theirs is left in a receiver. False with no
  /// kill pending is never asked. A kill in the entry flops (killd_, the
  /// port's mask a cycle before the design takes it) is pending: the stub
  /// asks in the port's mask cycle, and quiet there acked every kill at
  /// once (TI-857 (e)).
  bool killQuiet() const { return !kill_pending_ && !killd_; }
  /// Anything in flight or held: the stub's busy(), the clock enable's terms.
  bool busy() const;
  /// The clock enable as the tab's Clock gating list defines it, last cycle.
  bool enabled() const { return en_; }

  struct Stats {
    uint64_t saves = 0, restores = 0, ce = 0, ue = 0;   ///< PCA's four counters
    uint64_t bank_stall = 0, restore_bank_turn = 0;
    uint64_t rows_written = 0, rows_sent = 0, dead_rows = 0, idle_cycles = 0;
    unsigned max_write_wait = 0, max_kill_ack = 0;
    uint64_t max_div_wait = 0;      ///< R10: longest a divergence state waited in its slot for its command
    /// The demotion row stream's longest gap: cycles with a credit at RCU and no row (kRowGapK).
    unsigned max_row_gap = 0;
    /// A demotion's row-16 write to its done's cycle (WA re:PI-25 (c), R11).
    unsigned max_r16_done = 0;
    /// Per restore: command landing to done send; first valid to last credit in count.
    std::vector<unsigned> cmd_to_done, valid_to_credit;
  };
  const Stats &stats() const { return st_; }
  /// Q8's copy, for pca_div's bench: the warps with an open direction-0
  /// migration whose state is neither written nor in flight to the map
  /// (pca_div's valid), the dead mask, and a warp's place.
  uint32_t divOpen() const;
  uint32_t deadMask() const { return dead_; }
  /// ce_alert's level this cycle: ccv_common_err's alert_q, an input of pca_eng.
  bool ceAlert() const { return alert_; }
  unsigned mapPlace(unsigned w) const { return map_[w].place; }
  /// What a place holds now, for the tests: its owner (-1 none) and rows.
  int placeOwner(unsigned p) const { return places_[p].owner; }
  /// The bit flips injected into a place's stored row (pca_eng's trace).
  const std::vector<unsigned> &placeFlips(unsigned p, unsigned row) const { return places_[p].flips[row]; }

private:
  struct Place {
    int owner = -1;                 ///< the shadow: RAU's allocation as PCA sees it
    bool complete = false;          ///< a whole demotion is stored
    std::array<Row, kRows> rows{};  ///< as stored: flips applied
    std::array<std::vector<unsigned>, kRows> flips;   ///< injected bit flips, by row
    Div div{};
  };
  struct Ctx {                      ///< the context map (Structures)
    bool valid = false;
    unsigned dir = 0, place = 0, rows = 0;
    bool div = false;
    uint64_t t_cmd = 0;
    bool inject = false;            ///< this park is CCV_PCA_ECC_INJECT's
    uint64_t t_row16 = ~uint64_t(0); ///< row 16's write cycle (R11)
  };
  struct Restore {
    unsigned warp = 0, place = 0, next = 0;   ///< next row to read
    unsigned sent = 0;
    uint64_t last_seq = 0, t_cmd = 0, t_first = 0;
    bool ue = false, credited = false;
  };
  struct PipeRow {                  ///< a row read, on its way to the skid or the wire
    unsigned warp = 0, row = 0, place = 0;
    uint64_t s = 0;
    Row data{};
    bool ue = false;
    bool dead = false;              ///< its warp killed: popped at its send turn, never sent
  };

  void takeKill(uint64_t t, const Kill &k);
  void credits(uint64_t t, const In &in);
  void takeCmd(uint64_t t, const In &in, Out &out);
  void sendRows(uint64_t t, unsigned &avail, Out &out);
  void sendRow(uint64_t t, const PipeRow &r, unsigned &avail, Out &out);
  void readRow(uint64_t t, const In &in, unsigned avail, bool used[2]);
  void writeRow(uint64_t t, const In &in, Out &out, bool used[2]);
  void takeDiv(uint64_t t, const In &in, Out &out);
  void rowStream(uint64_t t, const In &in);
  void alerts(uint64_t t);
  void dones(uint64_t t, const In &in, Out &out);
  void errs(uint64_t t, const In &in, Out &out);
  void closeDemotion(uint64_t t, unsigned w);
  Row check(uint64_t t, unsigned warp, unsigned place, unsigned row, bool &ue);
  void ev(uint64_t t, Ev e, unsigned a = 0, unsigned b = 0, unsigned c = 0) { h_.event({t, e, a, b, c}); }
  void fail(uint64_t t, const std::string &m);
  bool brk(const char *c) const { return cfg_.brk == c; }
  unsigned outstanding() const;     ///< migrations from command landing to done send

  Config cfg_;
  Hooks &h_;
  Stats st_;

  std::array<Place, kPlaces> places_{};
  std::array<Ctx, kWarps> map_{};
  uint32_t dead_ = 0;               ///< the dead mask (Kill)
  /// Control pca-kill-keeps-late: killed warps whose late row was kept, which
  /// holds the kill's ack back as a filed context would.
  uint32_t kept_late_ = 0;
  bool quiet_q_ = false;
  bool dead_pop_ = false;    ///< a killed row left the skid this cycle (B1 counts it)     ///< the union was quiet last cycle: the kill clears now (the ack)
  long parks_ = 0;                  ///< demotion commands taken, for the inject

  // Demotion.
  /// R10: the head of ccv_fet_pca_mig's slots has waited for its command
  /// since div_head_since_ (Ev::Div's b: 1 written after a wait).
  bool div_head_wait_ = false;
  uint64_t div_head_since_ = 0;
  uint64_t head_writable_since_ = 0;
  bool head_waiting_ = false;
  unsigned head_bank_ = 0;          ///< the waiting head's bank (R9's own flops)
  /// R7 (WA re:PI-16 (3)): a divergence state written to the RF reaches
  /// pca_eng's div_in flop two cycles later; the demotion closes on it.
  uint32_t div_in_ = 0;
  std::deque<std::pair<unsigned, uint64_t>> div_late_;
  uint32_t seen_row_ = 0;           ///< a row of the warp's migration has landed
  /// The per-warp pending done (Output arbitration): decided in t, sent from t+1.
  struct Pend { bool v = false; unsigned dir = 0; bool ue = false; uint64_t t = 0; };
  std::array<Pend, kWarps> pend_{};

  // Restore.
  std::deque<unsigned> queue_;
  std::optional<Restore> reader_;
  std::deque<Restore> after_;       ///< read every row (or stopped); rows or credits out
  std::deque<PipeRow> pipe_, skid_;
  std::optional<DivMsg> fet_out_;   ///< the divergence state, whole, beat 0 not yet sent
  uint64_t fet_due_ = 0;
  /// FA-8: the state whose beat 0 went, and its beats still to go, one a
  /// cycle a credit allows, a kill or not (pca_eng's fp and fbh). Row 0's
  /// read and the next beat 0 wait for them (rok).
  DivMsg fet_rest_;
  unsigned fet_left_ = 0, fet_next_ = 0;
  std::array<unsigned, kWarps> div_beat_{};   ///< ccv_fet_pca_mig: each warp's beat landing next
  /// Control early-restore-done (the stub's, kept for the model): the restore's
  /// PCs and done first, its rows from this cycle on.
  uint64_t early_hold_ = 0;
  /// Control pca-interleave (WA's, test-plan A2): a restore's row 16 held
  /// back until the next restore's row 0 has gone, so two restores' rows
  /// interleave on ccv_pca_rcu_mig.
  std::optional<PipeRow> held_last_;
  bool held_go_ = false;
  std::array<int64_t, 2> busy_{{-2, -2}};   ///< the cycle each bank was last accessed
  int sending_warp_ = -1;           ///< the restore whose rows are on the wire (contract 5)
  unsigned sending_row_ = 0;
  bool sending_open_ = false;       ///< it has rows still to send
  bool ue_stop_ = false;            ///< after a ue's s+4, until the next kill_valid
  uint64_t ue_known_ = 0;

  // Credits on ccv_pca_rcu_mig: sends not yet home, oldest first.
  struct Sent { uint64_t seq; unsigned warp; };
  std::deque<Sent> out_;
  uint64_t seq_ = 0, home_ = 0;     ///< sends, and credits home, since reset

  // Kill.
  bool kill_pending_ = false;
  uint32_t kill_union_ = 0;
  unsigned kill_epoch_ = 0;         ///< the newest kill's epoch
  unsigned acked_epoch_ = 0;        ///< the last epoch acked (0 at reset)
  uint64_t kill_target_ = 0, kill_valid_t_ = 0;
  bool kv_prev_ = false;
  bool kvd_ = false;                ///< the port's kill_valid last cycle (the entry flop)
  std::optional<Kill> killd_;       ///< the port's mask and epoch last cycle (the entry flops)
  bool kv_q_ = false;               ///< kill_valid last cycle: the read decision's own flop (R4b)
  bool kv_q2_ = false, kv_q3_ = false;   ///< kill_valid two and three cycles ago (the kill's bubbles)
  /// The kill's bubble: K+1 to K+n (kill_valid at K).
  bool killBubble(unsigned n) const { return kv_q_ || (n >= 2 && kv_q2_) || (n >= 3 && kv_q3_); }
  std::optional<Restore> kv_late_;  ///< control pca-read-after-kv's late read

  // The row stream's check (RA 202 (2)): what PCA saw land and took, from
  // which it counts RCU's credits; not design state.
  std::deque<bool> rx_dead_;         ///< Config::rx: each received row's warp dead as it landed
  std::deque<uint64_t> row_takes_;  ///< cycles PCA took a row, until row_loop past
  uint64_t row_aged_ = 0, row_landed_ = 0;
  bool stream_open_ = false;        ///< a demotion's row landed and its next is due
  RowLand stream_next_{};
  unsigned stream_gap_ = 0;         ///< cycles since, with a credit at RCU

  // Errors.
  std::deque<std::pair<uint64_t, unsigned>> ce_pipe_;   ///< (cycle it counts, slices)
  uint64_t ce_count_ = 0;
  bool alert_ = false, alert_cand_ = false, alert_sent_ = false;
  unsigned alert_run_ = 0;          ///< cycles the level has differed from the last sent

  bool en_ = false;
  bool started_ = false;
};

} // namespace pca
} // namespace ccv

#endif
