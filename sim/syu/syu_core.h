//===-- syu_core.h - the SYU model's core: S1's pipeline over S2's state ---===//
//
// The barrier and wait unit as the SYU tab (per-block specs, rev 96 and S5a of rev 97; pinned
// in docs/design-snapshots/syu-spec.md) has it, cycle by cycle, at SYU's
// decoded interface. The core holds every structure, timing and decision;
// sim/syu/syu_block.cpp packs and unpacks the channels. Nothing here reads
// the skeleton, so the unit tests (syu_test.cpp) drive it alone.
//
// State is S2's, by S2's names, so the RTL is a transcription:
//   - the arrived lanes in two ccv_common_rf_1r1w of 32 x 256 (A0: ids 0-7,
//     A1: ids 8-15), modelled by their ports: a read in cycle n returns the
//     row as it stood before cycle n's write (the old word on a same-cycle
//     read and write, AR 558 (H1));
//   - row-valid, covered, the context flops, the per-lane wait state,
//     pending, the barrier entries, the CTA slots and the check set, flops;
//   - the pipeline R, D, X, M, C, A and W, and the twake and mwake masks.
//
// Within a cycle the core evaluates A, then M, then C, then X, then D, then
// R. That order is the forwarding S1 and S4 name, made explicit where the
// RTL needs a path (SI/model.md in the handoff lists each):
//   - X takes its row from M's register, else W, else the array (S1);
//   - X zeroes a segment whose row-valid is clear now (the completion
//     bypass, S4);
//   - C's clear in a cycle wins over M's arrive in the same cycle (S4).
//
// Phase 2's model changes (SYU tab rev 107, S14 (P1) to (P3)):
//   - an op D takes goes through O1 and O2 and applies at the M cycle a
//     report taken with it reaches, after the cycle's other events;
//   - a completion applied at t sits in C1 at t+1 and moves its waiters
//     from C2 at t+2; a barrier lane records the entry's parity and moves
//     on the completion that flips it (no same-cycle exclusion);
//   - the check-set drain applies only in a cycle M completes nothing.
// S14 (P8, SYU tab rev 126): the drain is two steps. A head takes the
// find-first (slot, id) over the check set as it stands after the cycle's
// M; the next cycle the head's test is taken; the cycle after, the test
// applies, if its bit is still set and M completes nothing (P3).
//
// Negative controls are CCV_BREAK names the core reads through Knobs::brk.
//===----------------------------------------------------------------------===//
#ifndef CCV_SIM_SYU_CORE_H
#define CCV_SIM_SYU_CORE_H

#include "ccv_params.h"

#include <array>
#include <cstdio>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <vector>

namespace ccv {
namespace syu {

constexpr unsigned kCtx = ccv::kWarpContexts;        ///< 32 warp contexts (rows)
constexpr unsigned kLanes = ccv::kWarpLanes;         ///< 32 lanes a context
constexpr unsigned kIds = 1u << ccv::kWBarId;        ///< 16 barrier ids a CTA
constexpr unsigned kIdsPerArray = kIds / 2;          ///< A0: 0-7, A1: 8-15
constexpr unsigned kEntries = ccv::kBarrierEntries;  ///< 64 barrier entries
constexpr unsigned kSlots = ccv::prov::kMaxCta;      ///< 8 CTA slots
constexpr unsigned kOpQueue = ccv::kCreditDepth;     ///< the alloc receiver's entries (SA-20 (d))
constexpr unsigned kBarQueue = ccv::kCreditDepth;    ///< the bar receiver's entries
constexpr unsigned kKillAckBound = ccv::prov::kSyuKillAckBound;
constexpr uint32_t kMwaitBound = ccv::prelim::kMwaitBound;
constexpr unsigned kCountMax = 1023;                 ///< a count is 10 bits (S3 kind 7)

static_assert(kCtx == 32 && kLanes == 32, "masks are 32-bit words");
static_assert(kIds == 16, "two arrays of eight 32-bit segments (AR 375)");

/// bar_kind (S3; 6 and 7 are SA-4's, agreed, not yet in the schema).
enum Kind : unsigned {
  kArrive = 0, kWait = 1, kWaitPhase = 2, kExit = 3,
  kNanowait = 4, kMwait = 5, kArm = 6, kInit = 7,
};
/// syu_alloc_op (S7).
enum Op : unsigned { kFree = 0, kAlloc = 1, kDemote = 2, kRestore = 3 };
/// The per-lane wait's kind (S2: 2 bits).
enum WaitKind : uint8_t { kWNone = 0, kWBarrier = 1, kWPhase = 2, kWTimed = 3 };
/// The answer channels and CRU's (A's four send slots).
enum Chan : unsigned { kOoeRel = 0, kFetRel = 1, kRauReady = 2, kCruWait = 3, kChans = 4 };

/// A report on ccv_ooe_syu_bar, decoded. `aux` is phase_mask: the expected
/// phases (kind 2), wait_count (4), mwait_bound (5), init_count[9:0] (7).
struct Report {
  unsigned warp = 0, slot = 0, id = 0, kind = 0;
  uint32_t issue = 0, guard = 0, aux = 0;
  bool held = false;
  uint64_t arrived = 0;   ///< the cycle it landed in R
};
/// An op on ccv_rau_syu_alloc, decoded.
struct AllocOp {
  unsigned op = 0, slot = 0, base = 0, count = 0, warp = 0, last_lanes = 0;
  uint32_t warp_mask = 0;
  uint64_t arrived = 0;
};
/// One message A sends: the channel, the context, the lanes (fet_rel) or
/// the count (cru_wait).
struct Send {
  Chan chan;
  unsigned warp;
  uint32_t value;
};

/// What the core is given each cycle beyond its queues.
struct Inputs {
  bool twake = false, mwake = false;
  unsigned twake_id = 0, mwake_id = 0;
  /// The kill mask's cycle: kill_valid was high last cycle (the skeleton's
  /// onKill), so the mask and epoch are here now.
  bool kill = false;
  uint32_t kill_mask = 0;
  unsigned kill_epoch = 0;
  /// Whether each send slot may launch this cycle (a credit and no stall).
  std::array<bool, kChans> can{};
  /// ccv_syu_cru_wait's credits now, for D's reservation (S7: D stalls while
  /// the channel has none).
  unsigned cru_credits = 0;
  /// The sending ends as the RTL builds them (S16): each channel's credit
  /// into a REG_LATE ccv_common_cr_src, whose ok_q is
  /// the slices' can and whose count, less last cycle's send, is the cru
  /// credit count D reserves against. With ends set, can and cru_credits
  /// above are not read: can is the end's ok_q and avail, and land is the
  /// credit on the wire this cycle (Sender::creditLanding). The block sets
  /// it; the unit tests drive can directly unless a test sets it.
  bool ends = false;
  std::array<bool, kChans> land{}, avail{};
};

struct Knobs {
  std::string brk;           ///< CCV_BREAK: the negative control in force
  unsigned link_lat = 2;     ///< cycles an answer takes to land (S9's ack)
  unsigned answer_rate = 1;  ///< answers a cycle per channel (S6)
  /// Whether a CRU takes ccv_syu_cru_wait and drives cru_twake. Without
  /// one (the skeleton's CRU stub today; SI's row to TI), a nanowait or an
  /// armed mwait is answered at once, as an early return the ISA allows
  /// (S0, SA-27), and nothing is sent to CRU. Binned syu_timed_no_cru.
  bool cru = true;
  /// S14 (P5, SI-13): a context wins A only in a cycle its slice is not
  /// clocked: no lead, no wake bit, no deferred clear. CCV_SYU_P5=0 drops
  /// it, for the cycle comparison only.
  bool p5 = true;
  /// S17 (P7): D's check hold reads the check set as the cycle starts, with
  /// the look-ahead over fx and bar's M. CCV_SYU_P7=0 drops it, for the
  /// cycle comparison only.
  bool p7 = true;
  /// S14 (P8): the drain's head, test and apply, two cycles after the bit
  /// is set. CCV_SYU_P8=0 drains as before, for the cycle comparison only.
  bool p8 = true;
  /// SI-22 (P10): R between D and X. D reads the rows at t, R flops the
  /// data at t+1 with W's write forwarded in, and X runs at t+2. D holds
  /// while R holds, R while X holds, and X holds a cycle when M's
  /// count-rule phase writes X's warp's row. CCV_SYU_P10=0 runs without R,
  /// for the cycle comparison only.
  bool p10 = true;
  /// SI-21 (P9): a default arrive's newly arrived lanes are counted at M
  /// into a pending-count flop with their entry, and cnt adds it into the
  /// counter the next cycle; an init with n != 0 spends two cycles in M,
  /// the first testing counter + the pending count (if its entry's) >= n,
  /// the second applying n and any completion. CCV_SYU_P9=0 counts in
  /// place, for the cycle comparison only.
  bool p9 = true;
  /// SI-24 (P12): a check bit M sets enters the check set at once (D's
  /// P7 hold sees it), but becomes a drain candidate a cycle later, as an
  /// ordinary bit. CCV_SYU_P12=0 lets it win the drain's head at once, for
  /// the cycle comparison only.
  bool p12 = true;
  /// SI-26 (P13): a counted arrive that completes k >= 2 phases holds M a
  /// fixed p13_hold cycles whatever k is, and applies all k in the last:
  /// the parity flips k mod 2, the waiters move once, the counter is
  /// r = rem mod n and the row takes the lanes ranked above p - r. A
  /// report of one phase is unchanged. CCV_SYU_P13=0, or the control
  /// SYU_KPHASE_SERIAL (CCV_BREAK=syu-kphase-serial), steps a phase a cycle.
  bool p13 = true;
  unsigned p13_hold = 3;
  /// SI-28 (2) (P14): ccv_syu's detector takes cru_twake and dcu_mwake in
  /// two core_clk stages (S19), so a slice's wake bit sets a cycle later
  /// than in.twake/in.mwake did and a release goes at P+5, CCV_WAKE_LAT
  /// after the outbound wake can rise. CCV_SYU_P14=0 takes them at once,
  /// for the cycle comparison only.
  bool p14 = true;
  /// S17 (P6): bnd_rx of ccv_ooe_syu_bar's and ccv_rau_syu_alloc's
  /// receiving ends (params/links.json), 1 where the wrapper's boundary flop
  /// is R. D takes a message at arrived + 1 - bnd_rx: at landing behind a
  /// flopped end, a cycle after it otherwise, as the model always has.
  unsigned bnd_bar = 0, bnd_op = 0;
};

/// The hooks the block gives the core: the kernel's check bookkeeping and
/// bins, never a decision.
struct Hooks {
  std::function<void(const char *)> hit;                          ///< a coverage bin
  std::function<void(const std::string &)> fail;                  ///< an assertion
  std::function<void(unsigned warp, unsigned id)> completed;      ///< a completion of warp's CTA at id
};

/// S12's reported (not pass or fail) figures.
/// One cycle of the syu_ctx lock-step trace (S15's bench): what each slice's
/// inputs carry this cycle, from the model's own stage state as the cycle
/// starts (before the kill), and every context's state as the cycle ends.
/// Cycles in which nothing reaches a slice and no state changes are not
/// written. Layout is the bench's (test/syu/ctx_tb.cpp); kTraceVersion
/// changes with it.
struct TraceRec {
  uint64_t cycle;
  uint8_t x_v, x_ctx, x_kind, m_v, m_ctx, m_kind, m_id, m_held, m_parity, m_aux_nz, pad0[6];
  uint32_t m_issue, m_guard, m_met, m_expect;
  uint8_t o1_v, o1_op, o1_warp, o1_slot, o2_v, o2_op, o2_warp, o2_slot;
  uint32_t o1_mask, o2_mask;
  uint8_t c1_v, c1_slot, c2_v, c2_slot, c2_id, c2_parity, c2_first, c2_final;
  uint8_t kill, tw_v, tw_id, mw_v, mw_id, cancel_ok, kill_epoch, pad1;
  uint32_t kill_mask;
  uint8_t can[4];
  uint8_t snd_v[4], snd_warp[4];   ///< A's sends this cycle: ooe, fet, rau, and the cancel (not a FIFO pop)
  uint16_t flags[32];              ///< valid resident held armed wake_pending timer_live ready_pending
                                   ///< cancel_pending killed (bits 0-8), slot (bits 9-11)
  uint32_t pending[32];
  uint8_t lw[32][32];              ///< kind | id << 2 | expect << 6
  // Version 2: what syu_ans (S16) holds, for its lock-step bench.
  uint8_t ends;                    ///< bit 0: the run models the ends (Inputs::ends), else can is
                                   ///< driven; bit 1: a CRU (Knobs::cru)
  uint8_t land[4];                 ///< a credit on the wire this cycle, per channel
  uint8_t e_ok[4], e_cnt[4], e_sent[4];   ///< each end's ok_q, count_q, sent_q as the cycle starts
  uint8_t pop_v, pop_warp;         ///< a queued cru entry sent this cycle (not the cancel)
  uint8_t push_v, push0, push_warp;   ///< M's cru push: its count, and a 0 ahead of it
  uint8_t rsv_inc, rsv_dec_m, rsv_dec_k;   ///< D's reservation, M's release, the kill's of X
  uint8_t rsv, q_n, kill_ack, kill_pend, stage_hold, x_rsv, pad2[2];   ///< after the cycle; x_rsv:
                                   ///< X holds a report D reserved for, as the cycle starts
  uint32_t pop_val, push_val;
  uint32_t m_aux;                  ///< M's aux, as the cycle starts
  int32_t cru_free;                ///< ans's flop for D, after the cycle
  uint8_t q_warp[8];               ///< the cru FIFO after the cycle, oldest first
  uint32_t q_val[8];
};
constexpr uint32_t kTraceMagic = 0x53594354u;   ///< "SYCT"
constexpr uint32_t kTraceVersion = 2;

/// One cycle of syu_front's lock-step trace (S17's bench,
/// test/syu/front_tb.cpp), written every cycle: what lands at front's ports
/// and what its other sources hold as the cycle starts, then D's and the op
/// pipe's state as the cycle ends. A run for it takes each message at
/// landing (setBndRx(1, 1), the flopped ends), as front does.
struct FrontRec {
  uint64_t cycle;
  // As the cycle starts: the messages landing (more than one on a channel
  // in a cycle, multi, is no hardware's), the kill landing (P4), bar's
  // check set and M's look-ahead (P7), M busy as X moves (xhold), ans's
  // flop for D (cru_free_) and the slices' killed flops.
  uint8_t bl_v, bl_warp, bl_slot, bl_id, bl_kind, bl_held, multi, kill;
  uint8_t ol_v, ol_op, ol_slot, ol_warp, ol_base, ol_count, ol_last, kill_epoch;
  uint32_t bl_issue, bl_guard, bl_aux, ol_mask, kill_mask;
  uint8_t chk0, m0_v, m0_slot, xhold;
  int32_t cru_free0;
  uint32_t killed0;
  uint32_t fails;                  ///< the run's assertions so far, after the cycle
  // As the cycle ends: X (fx), D's reservation, O1 and O2, the bar queue's
  // size and head, the credits each queue frees, the kill, the slot table.
  uint8_t x_v, x_warp, x_slot, x_id, x_kind, x_held, x_ent, rsv_inc;
  uint32_t x_issue, x_guard, x_aux;
  uint8_t o1_v, o1_op, o1_slot, o1_warp, o2_v, o2_op, o2_slot, o2_warp;
  uint32_t o1_mask, o2_mask;
  uint8_t o2_base, o2_count, o2_last, bq_n, bq_head, oq_n, bar_rel, op_rel;
  // xa_v: X after the kill that acts next cycle (kq_), as cnt, row and
  // pipe read fx (the bar trace's fx_v, after the kill).
  uint8_t kill_pend, fhold, xa_v, pad[5];
  // P10's R (front's fr) as the cycle ends.
  uint8_t r_v, r_warp, r_slot, r_id, r_kind, r_held, r_ent, pad1;
  uint32_t r_issue, r_guard, r_aux;
  // P10's X hold, as the cycle runs: M holds a count-rule arrive phase
  // (cnt's mcwa), and its warp.
  uint8_t mcw_v, mcw_w, pad2[2];
  uint8_t s_valid[8], s_base[8], s_count[8];
  uint32_t s_ctx[8];               ///< the slot's valid contexts
};
constexpr uint32_t kFrontMagic = 0x53594654u;   ///< "SYFT"
constexpr uint32_t kFrontVersion = 3;

/// syu_bar's trace (S18), a record a cycle: what syu_bar_row reads as the
/// cycle starts (front's fx and op pipe, pipe's M register after the kill,
/// cnt's slot copy, drain head and test), and its state as the cycle ends.
/// M's write fields are the model's own decisions for the cycle (the
/// flops pipe and cnt will hold).
struct BarRec {
  uint64_t cycle;
  uint32_t fails;                  ///< the run's assertions so far, after the cycle
  // front.
  uint8_t fx_v, fx_warp, fx_slot, fx_id, fx_kind, o2_v, o2_op, o2_warp;
  uint8_t o2_last, o1_k, pad0[2];   ///< o1_k: O1 holds an op 0 [0] or op 1 [1]
  uint32_t o1_hit, o2_hit, fx_issue, fx_guard;
  // pipe's M register.
  uint8_t m_v, m_arr, m_ext, m_warp, m_slot, m_id, m_wr, m_snz;
  uint8_t m_own, m_dflt, m_clr, e_dtd;   ///< e_dtd: as the cycle ends, the test finds the CTA dead
  uint32_t m_lanes;
  uint16_t m_cov16;
  uint8_t m_nxf;   ///< M holds its counted arrive for the final phase next
  uint8_t m_rem;   ///< v5: a count-rule phase's remainder after it (the final's: its lanes left over)
  // cnt.
  uint8_t s_valid[8];
  uint32_t s_mask[8];
  uint8_t dh_v, dh_slot, dh_id, dh_n0, dt_ok;
  uint8_t m_nfl;   ///< P13: M's completion flips no parity (k even; cnt's mq0f)
  uint8_t pad3[2];
  // As the cycle ends: M's default completion, any M completion, the test.
  uint8_t e_dflt, e_mcomp, e_dtv, e_dtc;
  uint16_t rv[32], cov[32];
  uint32_t live[32];
  // syu_bar_cnt (v3). As the cycle starts: the kill's input (it acts next
  // cycle), X's aux, O2's op, M's kind and new lanes (default rule), the
  // others' cov_pre and rv for M's arrive (row's cpo, rvo), the slot copy's
  // base and count, the test, C1 and C2.
  uint8_t kin_v, m_kind, m_new, m_cpo, m_rvo, o2_slot, o2_base, o2_count;
  uint32_t kin_mask, o2_mask;
  uint16_t fx_aux, pad4;
  uint8_t s_base[8], s_count[8];
  uint8_t dt_v, dt_slot, dt_id, pad5;
  uint8_t c1_v, c1_slot, c1_id, c1_par, c1_first, c1_final;
  uint8_t c2_v, c2_slot, c2_id, c2_par, c2_first, c2_final;
  // As the cycle ends: xhold (M holds as X would move), the entries, the
  // check set.
  uint8_t e_xhold, pad6[3];
  uint16_t n[64], counter[64];
  uint8_t parity[64];
  uint16_t check[8];
  // v4, for syu_bar_cnt's leads: a report lands this cycle (front's vb is
  // the next cycle's), the bar queue's size as the cycle ends (front's
  // qne), and O1's slot, base and count as the cycle starts.
  uint8_t b_land, e_bqn, o1_slot, o1_base, o1_count;
  uint8_t b_warp;   ///< v10 (S19): the landing report's warp (SYU's port payload; D's read when front's queue is empty)
  uint8_t pad7[2];
  // v6 (P10): fr valid as the cycle starts (cnt's fx lead), and M holds a
  // count-rule arrive phase this cycle (cnt's mcwa; X holds behind it
  // when X's warp is M's).
  uint8_t r_v, m_cw, r_kind, pad8;   ///< r_kind (v8): fr's kind (cnt's counted-kind lead)
  // v7 (P9): the pending-count flop as the cycle starts (valid, entry,
  // count), and M holds an init's first cycle (it tests, applying next).
  uint8_t p_v, p_e, p_n, m_i1;
  // v9, for syu_bar_pipe: fr's warp and slot, front's queue flop (qne,
  // qhw: a report landed before this cycle, v10; D reads it, else the
  // landing report's b_warp), fx's aux and
  // held, M's view for the slices and ans (held, a wait's parity, aux,
  // issue, guard, met), and M's array write as the cycle ends (W next
  // cycle: valid, row, array, the row's 8 segments).
  uint8_t r_warp, r_slot, q_ne, q_hw;
  uint8_t fx_held, m_held, m_par, w_v;
  uint8_t w_row, w_arr, pad9[2];
  uint32_t fx_aux32, m_aux, m_issue, m_guard, m_met;
  uint32_t w_data[8];
};
constexpr uint32_t kBarMagic = 0x53594252u;   ///< "SYBR"
constexpr uint32_t kBarVersion = 10;

struct Stats {
  uint64_t reports = 0, ops = 0, completions = 0;
  uint64_t d_hold_counted = 0, d_hold_op = 0, d_hold_check = 0, d_hold_cru = 0;
  uint64_t d_hold_peak = 0;            ///< the longest one hold, any cause
  uint64_t pending_peak = 0;           ///< contexts with pending lanes, peak
  uint64_t pending_lanes_peak = 0;     ///< pending lanes over all contexts, peak
  uint64_t answer_lat_sum = 0, answer_lat_n = 0, answer_lat_max = 0;  ///< report to answer
  uint64_t tail_max = 0, tail_sum = 0, tail_n = 0;   ///< completion's report to its last answer
  uint64_t kill_ack_max = 0;
  uint64_t drain_yield = 0;            ///< cycles a check-set drain yielded C1 to M (S14 P3)
  uint64_t x_hold_mcw = 0;             ///< cycles X held behind M's count-rule write to its row (P10)
  uint64_t check_wait_peak = 0;        ///< the longest a check bit waited for its drain
  uint64_t d_hold_check_peak = 0;      ///< the longest one check hold (S5a (j))
  uint64_t op_wait_peak = 0;           ///< P11: the most takes an op waited at D behind reports
  uint64_t bar_wait_peak = 0;          ///< P13: a report's longest wait, first eligible to D's take (its credit's part SYU sets)
  std::array<uint64_t, kChans> sent{}, credit_stall{};
  std::array<uint64_t, kChans> p5_wait{};   ///< cycles P5 kept the lowest candidate from winning
  uint64_t p5_wait_max = 0;                 ///< the longest run of cycles P5 kept one context from winning
  uint64_t idle_cycles = 0, cycles = 0;
};

class Core {
public:
  Core(const Knobs &k, const Hooks &h);

  /// The receivers' queues: the block pushes every message the cycle it
  /// lands, and pops the ones consumed() names (their credits return then).
  bool barRoom() const { return barq_.size() < kBarQueue; }
  bool opRoom() const { return opq_.size() < kOpQueue; }
  void pushReport(const Report &r);
  void pushOp(const AllocOp &o);

  /// One cycle. Returns the messages A launches this cycle.
  std::vector<Send> cycle(uint64_t now, const Inputs &in);
  /// What this cycle took from each queue (the credits to release).
  /// S17 (P6): the receiving ends' bnd_rx, as the host reads them from the
  /// link table (Knobs::bnd_bar, bnd_op); a test sets them here.
  void setBndRx(unsigned bar, unsigned op) { kn_.bnd_bar = bar; kn_.bnd_op = op; }
  unsigned barTaken() const { return bar_taken_; }
  unsigned opTaken() const { return op_taken_; }

  /// kill_ack: the epoch it answers, once quiesced (S9).
  bool killAcked() const { return kill_acked_; }
  unsigned killAckEpoch() const { return kill_epoch_; }

  /// Nothing in flight and nothing to send: the block's busy().
  bool busy() const;
  /// The checks at kernel end (S12): waits never answered.
  void finish();

  const Stats &stats() const { return st_; }
  /// Writes the syu_ctx lock-step trace to f (TraceRec), from now on.
  void setTrace(std::FILE *f);
  /// syu_front's trace (FrontRec), every cycle; null stops it.
  void setFrontTrace(std::FILE *f);
  /// syu_bar's trace (BarRec), every cycle; null stops it.
  void setBarTrace(std::FILE *f);
  /// S2's flop count and the area in RF-bit units (AR 565): reported at M0.
  static unsigned flopCount();
  static unsigned areaRfBits();

  // --- read-only views, for the unit tests and the block's checks -------
  uint32_t pending(unsigned c) const { return ctx_[c].pending; }
  size_t cruQueued() const { return cru_q_.size(); }
  int cruFree() const { return cru_free_; }
  uint32_t live(unsigned c) const { return ctx_[c].live; }
  bool resident(unsigned c) const { return ctx_[c].resident; }
  bool timerLive(unsigned c) const { return ctx_[c].timer_live; }
  bool wakePending(unsigned c) const { return ctx_[c].wake_pending; }
  bool armed(unsigned c) const { return ctx_[c].armed; }
  unsigned parity(unsigned e) const { return ent_[e].parity; }
  unsigned counter(unsigned e) const { return ent_[e].counter; }
  uint32_t arrivedLanes(unsigned c, unsigned id) const;   ///< row-valid masked
  uint32_t waitingLanes(unsigned c) const;
  uint64_t completionsAt(unsigned slot, unsigned id) const { return done_[slot][id]; }

private:
  // ------------------------------------------------------------------ S2
  /// The context flops (S2: 43 bits a context).
  struct Ctx {
    bool valid = false, resident = false, held = false, armed = false,
         wake_pending = false, timer_live = false, ready_pending = false,
         cancel_pending = false;
    unsigned slot = 0;
    uint32_t live = 0;
    uint32_t pending = 0;   ///< S2's pending answers
    // Not S2 state: the model's own bookkeeping, never a decision.
    bool killed = false;    ///< killed, not yet reused by an op 1 (S9's bins)
  };
  /// The per-lane wait (S2: 7 bits a lane).
  struct LaneWait {
    uint8_t kind = kWNone;
    uint8_t id = 0;         ///< the barrier id, or 0 timed / 1 monitor
    uint8_t expect = 0;     ///< wait.phase's expected parity
  };
  struct Entry { unsigned n = 0, counter = 0, parity = 0; };
  struct Slot { bool valid = false; unsigned base = 0, count = 0; uint32_t warp_mask = 0; };
  using Row = std::array<uint32_t, kIdsPerArray>;   ///< one array row: 8 segments

  std::array<Ctx, kCtx> ctx_{};
  std::array<std::array<LaneWait, kLanes>, kCtx> lw_{};
  std::array<uint16_t, kCtx> row_valid_{}, covered_{};   ///< a bit per id
  std::array<Entry, kEntries> ent_{};
  std::array<Slot, kSlots> slot_{};
  std::array<uint16_t, kSlots> check_{};                  ///< S5's check set
  std::array<std::array<Row, kCtx>, 2> arr_{};             ///< A0, A1
  uint32_t twake_mask_ = 0, mwake_mask_ = 0;               ///< S10, ungated

  // ------------------------------------------------------------ pipeline
  /// A report in flight, D to M, with what X computed.
  struct Stage {
    bool valid = false;
    Report r;
    // D: the array rows read (the old word), A0 and A1.
    std::array<Row, 2> rd{};
    uint16_t rv_at_d = 0;          ///< row-valid as D read it (no-completion-bypass)
    // X's results.
    Row row{};                     ///< the row M writes (its array: r.id / 8)
    unsigned arr = 0;
    uint32_t seg_old = 0;          ///< the segment before this report
    uint32_t seg_new = 0;          ///< what M writes at the id
    unsigned phases = 0;           ///< phases a counted arrive completes (S4)
    unsigned phases_done = 0;
    unsigned k = 0;                ///< phases the arrive completes
    bool kat = false;              ///< P13: all k at once, after a hold of phases cycles
    uint32_t met = 0;              ///< a wait's lanes met at once
    uint32_t new_live = 0;
    std::array<Row, 2> exit_rows{};
    bool fwd_m = false, fwd_w = false;
    bool meets = false;            ///< P9: an init's first cycle's test, flopped for its second
  };
  Stage r_, x_, m_;   ///< the report in R (P10), doing X, and doing M, this cycle
  int mcw_ = -1;      ///< P10: the warp whose row M's count-rule phase writes this cycle
  /// P9 (SI-21): the pending-count flop, a default arrive's newly arrived
  /// lanes and their entry; pend_ as the cycle starts, pend_n_ what M
  /// writes into it this cycle.
  struct Pend { bool v = false; unsigned e = 0, n = 0; };
  Pend pend_, pend_n_;
  /// C's input: a completion M applied last cycle.
  struct Completion {
    bool valid = false;
    unsigned slot = 0, id = 0, parity = 0;
    bool first = true, final = true;   ///< bar.wait at the first, wait.phase at the final (S4)
    uint64_t from = 0;                 ///< the completing report's R cycle (the release tail)
    unsigned warp = 0;
    bool check = false;                ///< C's own, from the check set
    uint64_t k = 0;                    ///< the completion's number at its (slot, id)
  };
  /// S14 (P2): M's completion (or the drain's) is applied at t, sits in C1
  /// at t+1 and in C2 at t+2, where it moves its waiters.
  Completion c1_, c2_, c_next_;
  /// S14 (P1): D's op take sits in O1, then O2, and applies at the M cycle
  /// a report taken with it reaches, after the cycle's other events.
  struct OpStage { bool valid = false; AllocOp o; };
  OpStage o1_, o2_;
  std::array<uint64_t, kCtx> op1_take_{};   ///< D's last op 1 take for a context, + 1 (0: none)
  std::array<std::array<uint64_t, kIds>, kSlots> check_since_{};   ///< when a check bit was set
  std::array<uint16_t, kSlots> check_new_{};   ///< P12: the check bits M set this cycle (not yet drain candidates)
  /// S14 (P8): the drain's head (syu_bar_cnt's flop) and its test (row's
  /// flop): dead, the CTA's last warp gone (S5a (c)); comp, the default
  /// rule completes, with w the slot's first context.
  struct DrainHead { bool v = false; unsigned slot = 0, id = 0; };
  struct DrainTest {
    bool v = false, dead = false, comp = false;
    unsigned slot = 0, id = 0, w = 0;
    bool same(const DrainTest &o) const { return dead == o.dead && comp == o.comp && w == o.w; }
  };
  DrainHead dh_;
  DrainTest dt_;
  uint64_t s_arrived_ = 0;   ///< the report M is applying: its R cycle
  /// W, the write-done register (AR 558 (H1)): the row M wrote last cycle.
  struct W { bool valid = false; unsigned row = 0, arr = 0; Row data{}; } w_, w_next_;
  /// The array write M issues this cycle, committed at the cycle's end.
  struct Wr { bool valid = false; unsigned row = 0, arr = 0; Row data{}; } wr_;

  std::deque<Report> barq_;
  std::deque<AllocOp> opq_;
  unsigned bar_taken_ = 0, op_taken_ = 0;
  /// P11 (SI-23): an op D passed over for a report goes first at the next
  /// take; op_wait_ counts the takes the front op has waited.
  bool op_defer_ = false;
  uint64_t op_wait_ = 0;
  std::deque<Send> cru_q_;          ///< A's cru slot: counts and 0s, in order
  unsigned cru_reserved_ = 0;       ///< cru messages D has promised a credit
  /// S16: what D reads, ans's flop: the cru credits less the queued
  /// entries and the reservations, as the last cycle ended (front's own
  /// take of that cycle included). D takes a report that may push only
  /// while it is above 0.
  int cru_free_ = int(kCreditDepth);
  unsigned rsv_kdec_ = 0;           ///< reserving reports the kill squashed (X, M): released after A
  /// S14 (P5): the slices clocked this cycle (ctx_en), the leads for the
  /// next (ev), and this cycle's winners (the won-deferred flops next).
  uint32_t p5_busy_ = 0, p5_lead_ = 0, p5_won_ = 0, p5_held_ = 0;
  std::array<uint32_t, kCtx> p5_run_{};
  bool kill_now_ = false;   ///< the kill acts this cycle (P5's pop wait)
  void p5Leads(const Inputs &in);
  bool q_pre_empty_ = true;         ///< the cru FIFO was empty as the cycle started, before the kill
  /// D reserved this cycle (d_rsv_now_) and last cycle (d_rsv_last_): ans's
  /// counter takes D's reservation from front's take flop a cycle later, so
  /// the cancel's flop (cxok, S16) cannot see last cycle's and allows for
  /// one: it needs a credit past ans's count and one more.
  bool d_rsv_now_ = false, d_rsv_last_ = false;
  /// The kill's voided cru entries this cycle and last (SI-14 (2), SYU tab
  /// rev 118): cfree and cxok still count them for a cycle, so neither
  /// takes a term of the kill's mask the cycle it acts.
  unsigned kvoid_now_ = 0, kvoid_last_ = 0;
  uint64_t hold_run_ = 0;           ///< cycles the current D hold has lasted
  uint64_t check_run_ = 0;          ///< cycles the current check hold has lasted
  bool held_ = false;               ///< X held this cycle behind a counted report
  /// S17 (P7): what D's check hold reads, as the cycle starts: each slot's
  /// any-check flop (bar's chk_any), and fx's and bar's M report as
  /// (valid, slot, exit or n = 0 init), the look-ahead.
  uint8_t chk0_ = 0;
  struct Ahead { bool v = false; unsigned slot = 0; };
  Ahead fx0_, m0_, r0_;

  // Kill (S9).
  bool kill_pending_ = false, kill_acked_ = false;
  unsigned kill_epoch_ = 0;
  uint32_t kill_mask_ = 0;
  uint64_t kill_at_ = 0, kill_quiet_at_ = 0;
  std::array<uint64_t, kCtx> last_land_{};   ///< when the last answer for a context lands
  /// S16's sending ends (Inputs::ends): a REG_LATE ccv_common_cr_src each,
  /// its credit_in the wire's credit (a flop at the receiving end).
  struct End { unsigned count = kCreditDepth; bool ok = true, sent = false; };
  std::array<End, kChans> ends_{};

  // ------------------------------------------------------------- checks
  /// S12's shadow, never a decision: each lane's open wait (the report's
  /// cycle), and whether the lane ever arrived at an id (the O-99 bin).
  std::array<std::array<uint64_t, kLanes>, kCtx> open_wait_{};
  std::array<uint32_t, kCtx> open_mask_{};
  std::array<std::array<uint32_t, kIds>, kCtx> ever_arrived_{};
  std::array<uint64_t, kCtx> pend_since_{};   ///< when a context's oldest pending lane entered
  std::array<std::array<uint64_t, kIds>, kSlots> done_{};
  /// S12 (2), CP-108 (4): under the default rule, with no count and no exit
  /// in the CTA, a lane's plain wait after its k-th arrive is released by
  /// completion k. dflt_k_ is the completion (done_ + 1) a lane's last
  /// default-rule arrive at an id belongs to, 0 if none (a parked lane
  /// issues no arrive, so it holds until the release). A count or an exit takes
  /// the (slot, id) or the slot out of the check until the next op 1.
  std::array<std::array<std::array<uint64_t, kLanes>, kIds>, kCtx> dflt_k_{};
  std::array<uint16_t, kSlots> counted_{};
  std::array<bool, kSlots> exited_{};
  struct Tail { uint64_t from = 0; bool open = false; };
  std::array<Tail, kCtx> tail_{};

  std::FILE *trace_ = nullptr;
  TraceRec tr_{}, tr_last_{};
  struct KillQ { bool v = false; uint32_t mask = 0; unsigned epoch = 0; };
  KillQ kq_;   ///< front's kill-mask flop: the kill acts from it a cycle on (S14 P4)
  /// P14: ccv_syu's stage-1 sideband flops (cru_twake, dcu_mwake raw);
  /// stage 2, the slices' tw_hit/mw_hit, takes them a cycle on.
  struct Wake1 { bool tw = false; unsigned tw_id = 0; bool mw = false; unsigned mw_id = 0; };
  Wake1 w1_;
  void traceStart(const Inputs &in, const KillQ &kq);
  void traceEnd();
  std::FILE *ftrace_ = nullptr;
  FrontRec fr_{};
  unsigned fails_ = 0, fr_bar0_ = 0, fr_op0_ = 0;
  void frontStart(const Inputs &in);
  void frontEnd();
  std::FILE *btrace_ = nullptr;
  BarRec br_{};
  void barStart();
  void barEnd();
  Knobs kn_;
  Hooks h_;
  Stats st_{};
  uint64_t now_ = 0;

  // -------------------------------------------------------------- stages
  void stageA(const Inputs &in, std::vector<Send> &out);
  void stageM();
  void stageC();
  void stageX();
  void stageD(const Inputs &in);
  void stageOp();
  bool op1InFlight(unsigned c) const;
  void setCheck(unsigned sl, unsigned id);
  void wakes(const Inputs &in);
  void kill(uint32_t mask, unsigned epoch);
  void killCheck();

  void applyOp(const AllocOp &o);
  void dIssue(const Report &r);
  bool cruNeeds(const Report &r) const;
  bool cancelRoom(const Inputs &in) const;

  // M's pieces.
  void mArrive(Stage &s);
  void mWait(Stage &s);
  void mExit(Stage &s);
  void mTimed(Stage &s);
  void mInit(Stage &s);
  void writeRow(const Stage &s);

  // Completion (S4).
  bool defaultComplete(unsigned slot, unsigned id, unsigned own) const;
  bool ctaLive(unsigned slot) const;
  DrainTest drainTest(unsigned slot, unsigned id) const;
  void drainP8();
  bool checkHold(const Report &r) const;   ///< S5a (j)   ///< some lane of the CTA is live (S5a (c))
  void complete(unsigned slot, unsigned id, unsigned warp, bool clear);
  void moveWaiters(const Completion &c);
  void kthCheck(unsigned v, uint32_t lanes, unsigned slot, unsigned id, uint64_t k);
  Completion completion(unsigned sl, unsigned id, bool first, bool final, uint64_t from, unsigned warp,
                        bool check) const;

  // Helpers.
  unsigned entryOf(unsigned slot, unsigned id) const { return (slot_[slot].base + id) % kEntries; }
  uint32_t seg(unsigned c, unsigned id) const;
  void setCovered(unsigned c, unsigned id, uint32_t seg_now);
  void toPending(unsigned c, uint32_t lanes);
  void readyCheck(unsigned c);
  void recordWait(unsigned c, uint32_t lanes, WaitKind k, unsigned id, uint32_t expect_mask);
  void openWait(unsigned c, uint32_t lanes);
  void cruSend(unsigned c, uint32_t count);
  /// A control by S12's name, or by the skeleton stub's name for the same
  /// rule, so one CCV_BREAK means one thing in either block.
  unsigned bndBar() const { return brk("syu-take-late") ? 0 : kn_.bnd_bar; }
  unsigned bndOp() const { return brk("syu-take-late") ? 0 : kn_.bnd_op; }
  bool brk(const char *n) const {
    return kn_.brk == n || (kn_.brk == "syu-wait-ignores-guard" && std::string(n) == "guard-false-waits");
  }
  void hit(const char *b) { if (h_.hit) h_.hit(b); }
  void fail(const char *fmt, ...) __attribute__((format(printf, 2, 3)));
  bool holdsCtx(uint32_t mask) const;
};

} // namespace syu
} // namespace ccv

#endif
