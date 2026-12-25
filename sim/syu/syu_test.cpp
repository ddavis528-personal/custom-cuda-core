//===-- syu_test.cpp - the SYU model's unit tests ---------------------------===//
//
// Directed stimulus at the core's decoded interface: S1's cycles, S3 to S9's
// rules and S12's assertions, each test against the SYU tab (rev 96; S5a, rev 97).
//
//   syu-test              every test; exit 1 on any failure
//   syu-test --controls   every negative control the core reads (CCV_BREAK),
//                         the suite under each: each must be caught by some
//                         test, or the control is unproven
//===----------------------------------------------------------------------===//
#include "syu_core.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <functional>
#include <map>
#include <string>
#include <vector>

using namespace ccv::syu;

namespace {

bool g_ends = false;   ///< --trace-ends: the rig models S16's sending ends (Rig::step)
bool g_bar = false;    ///< --trace-bar: syu_bar's trace (S18)
bool g_front = false;  ///< --trace-front: D takes at landing (P6, the flopped ends), syu_front's trace
bool g_top = false;    ///< --trace-top: ccv_syu's (S19): the ends and D at landing, both traces

struct Rig {
  std::map<std::string, uint64_t> bins;
  std::vector<std::string> fails;
  std::vector<std::string> all_fails;   ///< every assertion fired, kept when a test clears fails
  std::map<std::pair<unsigned, unsigned>, unsigned> done;   ///< (warp, id) completions
  Core core;
  uint64_t now = 0;
  struct Out { uint64_t at; Send s; };
  std::vector<Out> sent;
  Inputs in;
  explicit Rig(const std::string &brk)
      : core(Knobs{brk, 2, 1},
             Hooks{[this](const char *b) { ++bins[b]; },
                   [this](const std::string &f) { fails.push_back(f); all_fails.push_back(f); },
                   [this](unsigned w, unsigned id) { ++done[{w, id}]; }}) {
    clearIn();
  }
  void clearIn() {
    in = Inputs();
    in.can.fill(true);
    in.cru_credits = 4;
  }
  /// --trace-ends: the core models S16's ends; each channel's credit comes
  /// back kCreditRet cycles after its send. A test's can of 0 holds that
  /// channel's returns back (a busy receiver), so its end runs dry as in the
  /// hardware: no receiver stalls a send (syu_ans's no_stall), and avail stays
  /// 1. One credit lands a cycle at most.
  std::array<std::deque<uint64_t>, kChans> ret_;
  static constexpr uint64_t kCreditRet = 3;
  void step(unsigned n = 1) {
    for (unsigned i = 0; i != n; ++i) {
      if (g_ends) {
        in.ends = true;
        in.avail.fill(true);
        for (unsigned k = 0; k != kChans; ++k) {
          in.land[k] = in.can[k] && !ret_[k].empty() && ret_[k].front() <= now;
          if (in.land[k]) ret_[k].pop_front();
        }
      }
      for (const Send &s : core.cycle(now, in)) {
        sent.push_back({now, s});
        ret_[s.chan].push_back(now + kCreditRet);
      }
      const auto keep = in.can;
      const unsigned cc = in.cru_credits;
      clearIn();
      in.can = keep;
      in.cru_credits = cc;
      ++now;
    }
  }
  /// A report landing in R this cycle.
  void report(unsigned w, unsigned kind, unsigned id, uint32_t issue, uint32_t guard = ~0u,
              uint32_t aux = 0, bool held = false, unsigned slot = 0) {
    Report r;
    r.warp = w; r.slot = slot; r.id = id; r.kind = kind;
    r.issue = issue; r.guard = guard; r.aux = aux; r.held = held; r.arrived = now;
    core.pushReport(r);
  }
  void op(unsigned o, unsigned slot, unsigned w = 0, uint32_t mask = 0, unsigned base = 0,
          unsigned count = 16, unsigned last = 31) {
    AllocOp a;
    a.op = o; a.slot = slot; a.warp = w; a.warp_mask = mask; a.base = base;
    a.count = count; a.last_lanes = last; a.arrived = now;
    core.pushOp(a);
  }
  /// One CTA in slot 0: contexts 0..n-1, every lane live.
  void cta(unsigned n, unsigned slot = 0, unsigned first = 0, unsigned base = 0) {
    op(kAlloc, slot, first + n - 1, ((n == 32 ? 0u : (1u << n)) - 1) << first, base);
    step(3);   // D takes it next cycle; it applies at M two cycles on (S14 P1)
  }
  std::vector<Out> on(Chan c, unsigned w) const {
    std::vector<Out> r;
    for (const Out &o : sent)
      if (o.s.chan == c && o.s.warp == w) r.push_back(o);
    return r;
  }
  uint64_t bin(const char *b) const {
    auto it = bins.find(b);
    return it == bins.end() ? 0 : it->second;
  }
};

struct Result { bool ok = true; std::string why; };
#define EXPECT(cond)                                                       \
  do {                                                                     \
    if (!(cond) && res.ok) { res.ok = false; res.why = #cond; }            \
  } while (0)

using Test = std::function<void(Rig &, Result &)>;

// S1: the barrier's last arrive has its answer in the send flops at R + 5;
// a wait already met is answered at R + 4 (pending at M, A the next cycle).
void tBasic(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.step(3);
  EXPECT(t.on(kFetRel, 0).empty());
  const uint64_t r = t.now;
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(1, kWait, 0, ~0u); t.step();
  t.step(8);
  const auto a0 = t.on(kFetRel, 0), a1 = t.on(kFetRel, 1);
  // S14 (P2): the completion moves its waiters at C2, so warp 0's answer
  // is in the send flops at r + 7 (P10's R adds the cycle).
  EXPECT(a0.size() == 1 && a0[0].at == r + 7 && a0[0].s.value == ~0u);
  // Warp 1's wait is met at its M, r + 1 + 4 for it, and sent the next
  // cycle, a cycle before warp 0's.
  EXPECT(a1.size() == 1 && a1[0].at == r + 1 + 5);
  EXPECT((t.done[{1, 0}]) == 1);
  EXPECT(t.core.parity(0) == 1);
  EXPECT(t.bin("syu_wait_parked") == 1);
}

// S6: a held wait is answered once on ccv_syu_ooe_rel, {warp_id}.
void tHeld(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u, ~0u, 0, true); t.step();
  t.report(1, kArrive, 0, ~0u); t.step(10);
  EXPECT(t.on(kOoeRel, 0).size() == 1);
  EXPECT(t.on(kFetRel, 0).empty());
}

// O-99: a bar.wait whose lanes never arrived passes at once.
void tNeverArrived(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kWait, 3, ~0u); t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 1);
  EXPECT(t.bin("syu_wait_never_arrived") == 1);
}

// S14 (P5): a context wins A only in a cycle its slice is not clocked.
// Warp 1's met wait would be sent at R + 4 (tBasic); a twake for it lands
// in the wake mask that cycle, so it waits a cycle, and warp 0's answer
// (due at R + 5, the lower context) goes first.
void tP5(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.step(3);
  const uint64_t r = t.now;
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(1, kWait, 0, ~0u); t.step();
  t.step(2);
  // P10's R next cycle: the twake, through P14's stage 1, lands as C2
  // moves warp 0's waiters.
  t.in.twake = true; t.in.twake_id = 1; t.step();
  t.step(6);
  const auto a0 = t.on(kFetRel, 0), a1 = t.on(kFetRel, 1);
  EXPECT(a0.size() == 1 && a0[0].at == r + 7);
  EXPECT(a1.size() == 1 && a1[0].at == r + 8);
  EXPECT(t.bin("syu_p5_wait") >= 1);
}

// S14 (P5): the cru FIFO's pop waits out a cycle the kill acts in. Two
// CTAs' nanowaits queue while ccv_syu_cru_wait has no credit; the kill of
// the first CTA acts in the cycle the credit returns: its entry leaves, and
// the second's is popped a cycle later.
void tP5KillPop(Rig &t, Result &res) {
  t.cta(1, 0, 0);
  t.cta(1, 1, 1);
  t.in.can[kCruWait] = false;   // can holds across steps (Rig::step)
  t.report(0, kNanowait, 0, ~0u, ~0u, 5000, false, 0); t.step();
  t.report(1, kNanowait, 0, ~0u, ~0u, 5000, false, 1); t.step(9);
  EXPECT(t.core.cruQueued() == 2);
  t.in.kill = true; t.in.kill_mask = 0x1; t.in.kill_epoch = 1; t.step();
  const uint64_t k = t.now;   // the kill acts in this cycle, with the credit back
  t.in.can[kCruWait] = true;
  t.step(4);
  const auto a = t.on(kCruWait, 1);
  EXPECT(t.on(kCruWait, 0).empty());
  EXPECT(a.size() == 1 && a[0].at == k + 1 && a[0].s.value == 5000);
  EXPECT(t.bin("syu_p5_kill_pop") == 1);
}

// SI-14 (2), SYU tab rev 118: a kill's voided cru entries reach cfree and
// the FIFO-empty flop a cycle late. Two CTAs' nanowaits queue while the
// end has no credit; the kill of both voids both entries, and cfree rises
// by them a cycle after.
void tKillVoidLag(Rig &t, Result &res) {
  t.cta(1, 0, 0);
  t.cta(1, 1, 1);
  t.in.can[kCruWait] = false;
  t.report(0, kNanowait, 0, ~0u, ~0u, 5000, false, 0); t.step();
  t.report(1, kNanowait, 0, ~0u, ~0u, 5000, false, 1); t.step(9);
  EXPECT(t.core.cruQueued() == 2);
  const int f0 = t.core.cruFree();
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 1; t.step();
  t.in.kill = false;
  t.step();   // the kill acts: its entries leave, cfree still counts them
  EXPECT(t.core.cruQueued() == 0);
  EXPECT(t.core.cruFree() == f0);
  t.step();
  EXPECT(t.core.cruFree() == f0 + 2);
  EXPECT(t.bin("syu_kill_void_lag") == 1);
}

// FA-12 (2): guard-false lanes are answered at once, the rest park.
void tGuardFalse(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u, 0x0000FFFFu); t.step();
  t.report(0, kWait, 0, ~0u, 0x0000FFFFu); t.step(8);
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == 0xFFFF0000u);
  t.report(1, kArrive, 0, ~0u); t.step(8);
  // Lanes 16-31 never arrived but stay live: the barrier waits for them.
  EXPECT(t.on(kFetRel, 0).size() == 1);
  t.report(0, kArrive, 0, 0xFFFF0000u); t.step(8);
  const auto b = t.on(kFetRel, 0);
  EXPECT(b.size() == 2 && b[1].s.value == 0x0000FFFFu);
}

// A guard-false lane is answered at once even if it arrived in the phase.
void tGuardFalseArrived(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u, 0x0000FFFFu); t.step(8);
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == 0xFFFF0000u);
}

// S7 op 1: the CTA's last warp has last_lanes + 1 live lanes.
void tLastLanes(Rig &t, Result &res) {
  t.op(kAlloc, 0, 1, 0x3, 0, 16, 7); t.step(4);
  EXPECT(t.core.live(1) == 0xFFu && t.core.live(0) == ~0u);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.report(1, kArrive, 0, 0xFFu); t.step(10);
  EXPECT(t.on(kFetRel, 0).size() == 1);
}

// S9: a kill drops answers not yet sent: no stale release, and the ack.
void tKillPending(Rig &t, Result &res) {
  t.cta(2);
  t.in.can[kFetRel] = false;
  t.report(0, kWait, 0, ~0u); t.step(8);
  EXPECT(t.core.pending(0) == ~0u);
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 2; t.step();
  t.in.can[kFetRel] = true; t.step(9);
  EXPECT(t.on(kFetRel, 0).empty());
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 2);
}

// S14 (P4): the kill acts from front's mask flop, the cycle after the mask
// lands: an answer may still leave in the mask's own cycle, and the ack
// stays within the bound counted from the mask.
void tKillTiming(Rig &t, Result &res) {
  t.cta(2);
  t.in.can[kFetRel] = false;
  t.report(0, kWait, 0, ~0u); t.report(1, kWait, 0, ~0u); t.step(8);
  EXPECT(t.core.pending(0) == ~0u && t.core.pending(1) == ~0u);
  const uint64_t k = t.now;
  t.in.can[kFetRel] = true;
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 3; t.step();
  EXPECT(!t.core.killAcked());
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].at == k);
  uint64_t ack = 0;
  for (unsigned i = 0; i != 12 && !ack; ++i) {
    t.step();
    if (t.core.killAcked()) ack = t.now - k;
  }
  EXPECT(t.on(kFetRel, 1).empty());
  EXPECT(ack && ack <= kKillAckBound && t.core.killAckEpoch() == 3);
}

// The kill lands while a report is at X or R (S14 P4): it voids them as
// it acts, and fx's valid as cnt, row and pipe read it (front's fxa, the
// bar trace's fx_v) is the one after the kill. d places the kill among two
// arrives a cycle apart and a third behind M.
void tKillAtX(Rig &t, Result &res, unsigned d) {
  t.cta(4);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(2, kArrive, 1, ~0u); t.step(d);
  t.in.kill = true; t.in.kill_mask = 0xf; t.in.kill_epoch = 1; t.step();
  t.step(10);
  EXPECT(t.core.killAcked());
  for (unsigned c = 0; c != 4; ++c) EXPECT(t.core.pending(c) == 0);
}

// S8, R1 (SYU tab rev 112): a slot freed and allocated again to other
// contexts. Op 0 frees by slot, and front's slot table (the bench's) must
// hold only the new CTA's contexts when the slot is freed again.
void tSlotReuse(Rig &t, Result &res) {
  for (unsigned first = 0; first != 4; first += 2) {
    t.cta(2, 0, first);
    for (unsigned w = first; w != first + 2; ++w) { t.report(w, kArrive, 0, ~0u); t.step(); }
    for (unsigned w = first; w != first + 2; ++w) { t.report(w, kWait, 0, ~0u); t.step(); }
    t.step(8);
    for (unsigned w = first; w != first + 2; ++w) EXPECT(t.on(kFetRel, w).size() == 1);
    t.op(kFree, 0); t.step(4);
    for (unsigned w = 0; w != 4; ++w) EXPECT(!t.core.resident(w));
  }
}

// S5: a partial exit's coverage completes the phase through the check set.
void tPartExit(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, 0xFFFF0000u); t.step();
  t.report(0, kWait, 0, 0xFFFF0000u); t.step();
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(1, kWait, 0, ~0u); t.step(6);
  EXPECT(t.on(kFetRel, 0).empty() && t.on(kFetRel, 1).empty());
  t.report(0, kExit, 0, 0x0000FFFFu); t.step(12);   // P12: the drain a cycle later
  EXPECT(t.on(kFetRel, 0).size() == 1 && t.on(kFetRel, 1).size() == 1);
  EXPECT(t.bin("syu_complete_by_exit") == 1 && t.bin("syu_exit_partial") == 1);
  EXPECT((t.done[{0, 0}]) == 1);
}

// The final exit of the only waiting warp's peer releases it; an id nobody
// arrived at does not complete (no arrival in the phase).
void tFinalExit(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.report(1, kExit, 0, ~0u); t.step(24);
  EXPECT(t.on(kFetRel, 0).size() == 1);
  EXPECT(t.core.completionsAt(0, 0) == 1);
  for (unsigned id = 1; id != kIds; ++id) EXPECT(t.core.completionsAt(0, id) == 0);
}

// S5a (c): the CTA's final exit leaves no live lane and completes nothing,
// even at an id with arrivals; an exit checks only ids some context used.
void tCtaFinalExit(Rig &t, Result &res) {
  t.op(kAlloc, 0, 1, 0x3u, 0, 4); t.step(4);   // barrier_count 4

  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kExit, 0, ~0u); t.step(12);      // warp 1 is live and not arrived
  EXPECT(t.core.completionsAt(0, 0) == 0);
  EXPECT(t.bin("syu_check_tested") == 1);      // id 0 only: no other id was used
  t.report(1, kExit, 0, ~0u); t.step(12);      // the CTA's final exit
  EXPECT(t.core.completionsAt(0, 0) == 0);
  EXPECT(t.bin("syu_exit_final_cta") == 1);
  EXPECT(t.done.empty());
}

// S5a (c), (j): an exit that makes six ids complete marks six check bits,
// drained one a cycle; the CTA's final exit right behind it waits at D, so
// all six complete, as at ccv-sim's re-check while a lane was live.
void tCheckDrain(Rig &t, Result &res) {
  t.cta(2);
  for (unsigned id = 0; id != 6; ++id) { t.report(0, kArrive, id, ~0u); t.step(); }
  t.step(4);
  t.report(1, kExit, 0, ~0u); t.step();
  t.report(0, kExit, 0, ~0u); t.step(20);
  for (unsigned id = 0; id != 6; ++id) EXPECT(t.core.completionsAt(0, id) == 1);
  EXPECT(t.core.stats().d_hold_check >= 1);
  EXPECT(t.bin("syu_check_cta_dead") == 0);
}

// P13 (SA re:SI-26): every count-rule report that completes, exhaustively:
// n 1..31, and rem = p - need 0..31 (need 1, so p = 1 + rem). Each case on
// a fresh slot: an init, n - 1 lanes from warp 0, then 1 + rem from warp 1.
// Checked against the stepped reference, one phase at a time: the phases
// completed, the parity and the counter left. cnt's bench replays the
// trace, so cnt's divide sees every case.
void tP13Sweep(Rig &t, Result &res) {
  for (unsigned n = 1; n != 32; ++n)
    for (unsigned rem = 0; rem != 32; ++rem) {
      const unsigned p = 1 + rem;
      if (p > 32) continue;
      t.cta(2);
      const uint64_t before = t.core.completionsAt(0, 0);
      t.report(0, kInit, 0, ~0u, ~0u, n); t.step();
      if (n > 1) { t.report(0, kArrive, 0, (1u << (n - 1)) - 1); t.step(); }
      t.report(1, kArrive, 0, p == 32 ? ~0u : (1u << p) - 1); t.step(12);
      unsigned need = 1, left = p, k = 0;   // the stepped reference
      while (left >= need) { left -= need; need = n; ++k; }
      const uint64_t done = t.core.completionsAt(0, 0) - before;
      if (done != k || t.core.parity(0) != (k & 1u) || t.core.counter(0) != left) {
        if (res.ok) {
          res.ok = false;
          res.why = "n " + std::to_string(n) + " rem " + std::to_string(rem) + ": " + std::to_string(done) +
                    " phases, parity " + std::to_string(t.core.parity(0)) + ", counter " +
                    std::to_string(t.core.counter(0)) + "; stepped " + std::to_string(k) + ", " +
                    std::to_string(k & 1u) + ", " + std::to_string(left);
        }
        return;
      }
      t.op(kFree, 0); t.step(4);
    }
  EXPECT(t.bin("syu_p13_kphase") >= 400);
  EXPECT(t.fails.empty());
}

// P13 (SA re:SI-26): ccv_ooe_syu_bar's send-to-credit, the part SYU sets: a
// report's wait from its first eligible cycle to D's take (bar_wait_peak),
// at the receiver's depth. put() sends one a cycle whenever the queue has
// room, sooner than OOE's credit allows, so the waits are upper bounds.
template <class... A> static void put(Rig &t, A... a) {
  while (!t.core.barRoom()) t.step();
  t.report(a...);
  t.step();
}

// SA re:SI-30 (i): ccv_ooe_syu_bar is in the held class (SA-32), and SYU's
// own part of a report's hold is bounded by two model CHECKs. The counted
// path, every hold but the check set's and the cru's: the credits ahead
// each hold M h + 1 cycles (P13), plus P11's deferred ops (an op waits at
// most 4 takes).
constexpr unsigned kCountedHoldW = ccv::kCreditDepth * (3u /* p13_hold */ + 1u) + 4u;   // 20
// The check-set path, with no cru-tested report ahead: every entry's check
// bit set (kEntries), then each report ahead of it an exit adding its
// slot's kIds bits, the drain clearing one a cycle; each of those reports
// holding M h + 1; and the drain's own latency, head, test, apply (P12, L = 3).
constexpr unsigned kDrainL = 3u;
constexpr unsigned kCheckHoldW = kEntries + (ccv::kCreditDepth - 1u) * kIds +
                                 (ccv::kCreditDepth - 1u) * (3u + 1u) + kDrainL;   // 127
static_assert(kCountedHoldW == 20u && kCheckHoldW == 127u, "SI-30's constants");

// Every hold but the check hold: counted arrives at n = 1 (P13's hold, and
// P10's row-write hold, the same warp back to back), an init with n != 0
// (P9's second M cycle), and ops passed over (P11's deferral).
void tCreditCounted(Rig &t, Result &res) {
  t.cta(1);
  put(t, 0u, unsigned(kInit), 1u, ~0u, ~0u, 1u);
  for (unsigned i = 0; i != 12; ++i) {
    if (i < 7 && t.core.opRoom()) t.op(kAlloc, 1 + i, 8 + i, 1u << (8 + i), 16 + 6 * i, 6);
    put(t, 0u, unsigned(kArrive), 1u, ~0u);
    if (i % 4 == 3) put(t, 0u, unsigned(kInit), 2u + i, ~0u, ~0u, 3u);
  }
  t.step(80);
  if (getenv("SYU_TEST_PROBE"))
    fprintf(stderr, "credit-counted-bound: bar_wait_peak %llu d_hold_peak %llu op_wait_peak %llu\n",
            (unsigned long long)t.core.stats().bar_wait_peak,
            (unsigned long long)t.core.stats().d_hold_peak, (unsigned long long)t.core.stats().op_wait_peak);
  EXPECT(t.core.completionsAt(0, 1) == 12 * 32);
  // The four M holds ahead of a take (in M, X, R and the next queued), each
  // h + 1 (P13's hold, then P10's), and a P11 deferral at each of 4 takes.
  EXPECT(t.core.stats().bar_wait_peak <= kCountedHoldW);   // SA re:SI-30: a model CHECK
  EXPECT(t.fails.empty());
}

// The check hold (S5a (j)) at its widest: four CTAs fill the 64 entries,
// each with 16 ids under the default rule that one warp arrived at, so an
// exit of another warp sets 16 check bits. Slot 3's exits drain last in
// find-first, and each of its next reports waits for its slot's drain.
void tCreditCheck(Rig &t, Result &res) {
  for (unsigned s = 0; s != 4; ++s) t.cta(4, s, 4 * s, 16 * s);
  for (unsigned s = 0; s != 4; ++s)
    for (unsigned id = 0; id != 16; ++id) put(t, 4 * s, unsigned(kArrive), id, 0x1u, ~0u, 0u, false, s);
  t.step(8);
  for (unsigned s = 0; s != 4; ++s) put(t, 4 * s + 1, unsigned(kExit), 0u, ~0u, ~0u, 0u, false, s);
  put(t, 14u, unsigned(kExit), 0u, ~0u, ~0u, 0u, false, 3u);
  put(t, 15u, unsigned(kExit), 0u, ~0u, ~0u, 0u, false, 3u);
  put(t, 12u, unsigned(kArrive), 0u, 0x2u, ~0u, 0u, false, 3u);
  t.step(400);
  if (getenv("SYU_TEST_PROBE"))
    fprintf(stderr, "credit-check-bound: bar_wait_peak %llu d_hold_check_peak %llu check_wait_peak %llu\n",
            (unsigned long long)t.core.stats().bar_wait_peak,
            (unsigned long long)t.core.stats().d_hold_check_peak,
            (unsigned long long)t.core.stats().check_wait_peak);
  for (unsigned s = 0; s != 4; ++s) EXPECT(t.core.completionsAt(s, 0) == 0);
  // The check set's 64 bits (one an entry) ahead in find-first, then two of
  // its slot's exits' 16 each: the wait is the drain's, far past
  // CCV_P_TIMEOUT_N (SI-30).
  EXPECT(t.core.stats().bar_wait_peak >= 64 + 2 * 16);
  EXPECT(t.core.stats().bar_wait_peak <= kCheckHoldW);   // SA re:SI-30: a model CHECK
  EXPECT(t.fails.empty());
}

// SI-24 (P12): an exit's check bit, the only one in the check set, is a
// drain candidate a cycle after M sets it: the head at t + 1, the test at
// t + 2, the apply at t + 3. syu-p12-m-wins lets it win at t, and the
// completion lands a cycle early.
#define DRAIN_LATE_K 8u   // the completion's step under P12 (7 if M's bit won at once)
void tDrainLate(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(1, kExit, 0, ~0u);
  unsigned k = 0;
  for (; k != 20 && t.core.completionsAt(0, 0) == 0; ++k) t.step();
  if (getenv("SYU_TEST_PROBE")) fprintf(stderr, "drain-late: complete after %u steps\n", k);
  EXPECT(k == DRAIN_LATE_K);
  EXPECT(t.bin("syu_drain_p12_late") == 1);
  EXPECT(t.core.completionsAt(0, 0) == 1);
}

// S17 (P6): behind a flopped receiving end (bnd_rx 1, the wrapper's
// boundary flop as R), D takes each message in its landing cycle.
void tTakeAtLanding(Rig &t, Result &res) {
  t.core.setBndRx(1, 1);
  t.op(kAlloc, 0, 1, 0x3u, 0, 4); t.step();
  EXPECT(t.core.opTaken() == 1);
  t.step(2);                                   // O1, O2: it applies at M
  t.report(0, kArrive, 0, ~0u); t.step();
  EXPECT(t.core.barTaken() == 1);
  t.report(1, kArrive, 0, ~0u); t.step();
  EXPECT(t.core.barTaken() == 1);
  t.report(0, kWait, 0, ~0u); t.step(8);
  EXPECT(t.core.completionsAt(0, 0) == 1);
  EXPECT(t.on(kFetRel, 0).size() == 1);
}

// S5a (j): a same-id re-arrive inside the drain is the next phase's: D
// holds it (every report of the slot, not only exits) until the drain ends.
void tCheckDrainRearrive(Rig &t, Result &res) {
  t.cta(2);
  for (unsigned id = 0; id != 6; ++id) { t.report(0, kArrive, id, ~0u); t.step(); }
  t.step(4);
  t.report(1, kExit, 0, ~0u); t.step();
  t.report(0, kArrive, 5, ~0u); t.step(20);   // warp 1 is gone: this completes id 5 again
  for (unsigned id = 0; id != 5; ++id) EXPECT(t.core.completionsAt(0, id) == 1);
  EXPECT(t.core.completionsAt(0, 5) == 2);
  EXPECT(t.core.stats().d_hold_check >= 1);
}

// O-102 (S5a (h)): under the default rule the counter counts newly arrived
// lanes; an init at or below the arrivals made completes with all of them
// and carries none.
void tInitAll(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 3, ~0u); t.step();
  t.report(0, kArrive, 3, 0xFFFFu); t.step();  // a second arrival changes nothing
  t.report(0, kWait, 3, ~0u); t.step(8);
  EXPECT(t.core.counter(3) == 32);
  EXPECT(t.on(kFetRel, 0).empty());
  t.report(1, kInit, 3, ~0u, ~0u, 24); t.step(10);
  EXPECT(t.core.completionsAt(0, 3) == 1);
  EXPECT(t.core.counter(3) == 0);
  EXPECT(t.core.arrivedLanes(0, 3) == 0);
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == ~0u);
  EXPECT(t.bin("syu_init_completes_all") == 1 && t.bin("syu_init_over") == 1);
  t.report(1, kArrive, 3, 0x00FFFFFFu); t.step(10);   // 24: the next phase
  EXPECT(t.core.completionsAt(0, 3) == 2);
}

// P9 (SI-21): the last default arrive reaches M the cycle before the
// init, so its lanes are still in the pending-count flop as the init's
// first cycle tests; the test adds them and the init completes with all.
// The control applies in one cycle from the counter alone and misses them.
void tInitM2Pend(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 6, ~0u); t.step();
  t.report(1, kInit, 6, ~0u, ~0u, 32); t.step(10);
  EXPECT(t.bin("syu_init_m2_pend") == 1);
  EXPECT(t.core.completionsAt(0, 6) == 1);
  EXPECT(t.core.counter(6) == 0);
  EXPECT(t.fails.empty());
}

// O-102: arrivals over several reports, an init exactly at them.
void tInitAllMulti(Rig &t, Result &res) {
  t.cta(3);
  t.report(0, kArrive, 5, 0xFFFFu); t.step();
  t.report(1, kArrive, 5, 0xFFFFu); t.step();
  t.report(2, kArrive, 5, 0x3u); t.step(6);
  t.report(1, kWait, 5, 0xFFFFu); t.step(6);
  t.report(2, kInit, 5, ~0u, ~0u, 34); t.step(9);
  EXPECT(t.core.completionsAt(0, 5) == 1);
  EXPECT(t.core.counter(5) == 0);
  for (unsigned v = 0; v != 3; ++v) EXPECT(t.core.arrivedLanes(v, 5) == 0);
  const auto a = t.on(kFetRel, 1);
  EXPECT(a.size() == 1 && a[0].s.value == 0xFFFFu);
  EXPECT(t.bin("syu_init_over") == 0);
}

// S5a: an init with n = 0 puts its id back under the default rule and sets
// its check bit; the drain's test finds the CTA not yet covered, and the
// next arrive completes by the default rule.
void tInitZero(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kInit, 4, ~0u, ~0u, 48); t.step(6);   // the count rule, n 48
  t.report(0, kArrive, 4, ~0u); t.step();
  t.report(0, kWait, 4, ~0u); t.step(6);
  EXPECT(t.core.counter(4) == 32);
  EXPECT(t.core.completionsAt(0, 4) == 0);
  t.report(1, kInit, 4, ~0u, ~0u, 0); t.step(8);    // n 0: the check bit, warp 1 not covered
  EXPECT(t.core.completionsAt(0, 4) == 0);
  EXPECT(t.on(kFetRel, 0).empty());
  t.report(1, kArrive, 4, ~0u); t.step(8);          // the default rule: every context covered
  EXPECT(t.core.completionsAt(0, 4) == 1);
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == ~0u);
}

// syu_initover (CP's compiler 7596190, O-74 with O-102), its two warps'
// barrier reports in a legal order: barriers_end #0 0, #1 0, #2 3, #3 1,
// #4 1, and every lane of warp 1 released by the first init.
void tInitOver(Rig &t, Result &res) {
  t.op(kAlloc, 0, 1, 0x3u, 0, 5); t.step(4);   // barrier_count 5
  t.report(1, kArrive, 2, ~0u); t.step(3);     // 32 arrivals under count 0
  t.report(0, kArrive, 3, ~0u); t.step();
  t.report(0, kWait, 3, ~0u); t.step();
  t.report(1, kArrive, 3, ~0u); t.step();      // #3 completes: warp 0 goes on
  t.report(1, kWait, 2, ~0u); t.step(8);       // parked: warp 0 never arrives in phase 0
  EXPECT(t.core.waitingLanes(1) == ~0u);
  t.report(0, kInit, 2, 0u, 0u, 24); t.step(9);     // 32 meet 24: phase 0, all 32 (masks don't-care: 0, as OOE sends)
  const auto r1 = t.on(kFetRel, 1);
  EXPECT(r1.size() == 1 && r1[0].s.value == ~0u);
  t.report(0, kArrive, 4, ~0u); t.step();
  t.report(0, kWait, 4, ~0u); t.step();
  t.report(1, kArrive, 4, ~0u); t.step();
  t.report(1, kExit, 0, ~0u); t.step(8);
  t.report(0, kArrive, 2, ~0u); t.step(5);     // count 24: phase 1 with 0-23, 24-31 carry
  EXPECT(t.core.counter(2) == 8);
  t.report(0, kInit, 2, 0x5u, 0xau, 4); t.step(4);  // 8 meet 4: phase 2, all 8 (issue & guard empty)
  t.report(0, kExit, 0, ~0u); t.step(12);
  const unsigned want[5] = {0, 0, 3, 1, 1};
  for (unsigned id = 0; id != 5; ++id) EXPECT(t.core.completionsAt(0, id) == want[id]);
  EXPECT(t.core.counter(2) == 0);
  EXPECT(t.fails.empty());
}

// S4: count rule at n = 1 with 32 lanes in one report: 32 phases, all in
// P13's fixed hold (SI-26; one a cycle before, AR 564's worst case, which
// syu-kphase-serial restores and this test must catch).
void tCount1(Rig &t, Result &res) {
  t.cta(4);
  t.report(0, kInit, 1, ~0u, ~0u, 1); t.step();
  t.report(0, kArrive, 1, ~0u); t.step();
  t.report(1, kWait, 1, ~0u); t.step();   // never arrived: passes
  t.report(1, kArrive, 1, 0x1u); t.step(60);
  EXPECT(t.core.completionsAt(0, 1) == 33);
  EXPECT(t.core.parity(1) == 1);
  EXPECT(t.core.counter(1) == 0);
  EXPECT(t.bin("syu_report_multiphase") == 1);
  EXPECT(t.bin("syu_p13_kphase") == 1);
  EXPECT(t.core.stats().d_hold_peak < 8);
}

// P10: M's count-rule phase writes its warp's row while the warp's next
// report is in X: X holds a cycle, then reads the write (from W).
void tRowWriteHold(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kInit, 2, ~0u, ~0u, 10); t.step();
  t.report(0, kArrive, 2, ~0u); t.step();      // three phases, 30 and 31 carry
  t.report(0, kArrive, 3, 0x1u); t.step(12);   // in X behind it: holds for the final write
  EXPECT(t.bin("syu_x_hold_row_write") >= 1);
  EXPECT(t.core.stats().x_hold_mcw >= 1);
  EXPECT(t.core.completionsAt(0, 2) == 3);
  EXPECT(t.core.counter(2) == 2);
  EXPECT(t.core.arrivedLanes(0, 2) == 0xC0000000u);
  EXPECT(t.core.arrivedLanes(0, 3) == 0x1u);
  EXPECT(t.fails.empty());
}

// S4: n = 10, 32 lanes: three phases, and lanes 30 and 31 open the fourth.
void tCount10(Rig &t, Result &res) {
  t.cta(4);
  t.report(0, kInit, 2, ~0u, ~0u, 10); t.step();
  t.report(0, kArrive, 2, ~0u); t.step(12);
  EXPECT(t.core.completionsAt(0, 2) == 3);
  EXPECT(t.core.counter(2) == 2);
  EXPECT(t.core.arrivedLanes(0, 2) == 0xC0000000u);
  EXPECT(t.core.parity(2) == 1);
  // A wait by lanes 0-29 passes; lanes 30-31 wait for the fourth phase.
  t.report(0, kWait, 2, ~0u); t.step(8);
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == 0x3FFFFFFFu);
  t.report(1, kArrive, 2, 0xFFu); t.step(8);
  const auto b = t.on(kFetRel, 0);
  EXPECT(b.size() == 2 && b[1].s.value == 0xC0000000u);
  EXPECT(t.core.completionsAt(0, 2) == 4);
}

// S1: same-row reports at distances 1, 2 and 3 take their row from M, W
// and the array; every lane counts.
void tForwards(Rig &t, Result &res) {
  for (unsigned d = 1; d <= 6; ++d) {
    Rig r("");
    r.cta(2);
    r.report(0, kArrive, 0, 0x0000000Fu); r.step(d);
    r.report(0, kArrive, 0, 0x000000F0u); r.step(8);
    if (r.core.arrivedLanes(0, 0) != 0xFFu) { res.ok = false; res.why = "forward at distance " + std::to_string(d); }
  }
  // The same, in the rig under test (its control in force).
  t.cta(2);
  t.report(0, kArrive, 0, 0x0000000Fu); t.step();
  t.report(0, kArrive, 0, 0x000000F0u); t.step();
  t.report(0, kArrive, 0, 0x00000F00u); t.step();
  t.report(0, kArrive, 0, 0x0000F000u); t.step(2);
  t.report(0, kArrive, 0, 0x000F0000u); t.step(3);
  t.report(0, kArrive, 0, 0x00F00000u); t.step(4);
  // At 4 and 5 the read misses the write as it lands (P10: the macro
  // returns the old word), and R takes it from W2 or W.
  t.report(0, kArrive, 0, 0x0F000000u); t.step(5);
  t.report(0, kArrive, 0, 0x30000000u); t.step(8);
  EXPECT(t.core.arrivedLanes(0, 0) == 0x3FFFFFFFu);
  EXPECT(t.bin("syu_fwd_m") >= 1 && t.bin("syu_fwd_w") >= 1);
}

// S4: the completion bypass: a report read before the completion cleared
// its row writes back only its own lanes.
void tBypass(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(1, kArrive, 0, ~0u); t.step();   // completes at M, R + 3
  t.step(2);
  t.report(0, kArrive, 0, 0xFu); t.step(8);   // D before the clear lands? no: after; next phase
  EXPECT(t.core.arrivedLanes(0, 0) == 0xFu);
  // The tight case: D reads the row the cycle before M's completion clears it.
  t.report(1, kArrive, 1, ~0u); t.step();
  t.report(0, kArrive, 1, ~0u); t.step(2);  // completes id 1 at its M
  t.report(1, kArrive, 1, 0x3u); t.step(8); // read at D while row 1 holds phase-1 lanes
  EXPECT(t.core.arrivedLanes(1, 1) == 0x3u);
  EXPECT(t.core.completionsAt(0, 1) == 1);
  EXPECT(t.bin("syu_completion_bypass") >= 1);
}

// S3 kind 2: wait.phase compares with the parity, as a level.
void tPhase(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kWaitPhase, 4, ~0u, ~0u, 0u); t.step(8);     // parity 0, expects 0: met
  EXPECT(t.on(kFetRel, 0).size() == 1);
  t.report(0, kWaitPhase, 4, ~0u, ~0u, ~0u); t.step(8);    // expects 1: parks
  EXPECT(t.on(kFetRel, 0).size() == 1);
  t.report(0, kArrive, 4, ~0u); t.step();
  t.report(1, kArrive, 4, ~0u); t.step(10);
  EXPECT(t.on(kFetRel, 0).size() == 2);
  EXPECT(t.bin("syu_phase_parked_0") == 1 && t.bin("syu_phase_met_0") == 1);
  // Parity 1 now: a wait expecting 1 is met, one expecting 0 parks.
  t.report(0, kWaitPhase, 4, ~0u, ~0u, ~0u); t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 3);
  t.report(0, kWaitPhase, 4, ~0u, ~0u, 0u); t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 3);
  t.report(0, kArrive, 4, ~0u); t.step();
  t.report(1, kArrive, 4, ~0u); t.step(10);
  EXPECT(t.on(kFetRel, 0).size() == 4);
  EXPECT(t.bin("syu_phase_parked_1") == 1 && t.bin("syu_phase_met_1") == 1);
}

// S3 kind 4, S8: a nanowait sends its count, a twake releases it; a twake
// before the wait sets wake-pending, and the wait passes at once.
void tNanowait(Rig &t, Result &res) {
  t.cta(1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step(6);
  const auto c = t.on(kCruWait, 0);
  EXPECT(c.size() == 1 && c[0].s.value == 100);
  EXPECT(t.core.timerLive(0));
  EXPECT(t.on(kFetRel, 0).empty());
  t.in.twake = true; t.in.twake_id = 0; t.step(4);
  EXPECT(t.on(kFetRel, 0).size() == 1);
  EXPECT(!t.core.timerLive(0));
  t.in.twake = true; t.in.twake_id = 0; t.step(3);
  EXPECT(t.core.wakePending(0));
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step(6);
  EXPECT(t.on(kFetRel, 0).size() == 2);
  EXPECT(t.on(kCruWait, 0).size() == 1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 0); t.step(6);   // rs = 0: at once
  EXPECT(t.on(kFetRel, 0).size() == 3);
  // Every lane guard-false: the lanes pass at once, and the count still
  // goes to CRU (D reserved its credit), which makes the timer live.
  t.report(0, kNanowait, 0, ~0u, 0u, 100); t.step(6);
  EXPECT(t.on(kFetRel, 0).size() == 4);
  EXPECT(t.on(kCruWait, 0).size() == 2 && t.core.timerLive(0));
}

// P14 (re:SI-28 (2)): a twake or mwake at the port in cycle P releases at
// P + 5 at SYU's ports, CCV_WAKE_LAT after the outbound wake rises at P + 1:
// the model's send for it goes a cycle later than the one-stage capture's
// (syu-p14-one-stage must fail here).
// The model's in.twake at t is the port's at t - 1, and a send at t is the
// port's valid at t + 1 (top_tb.cpp): a send at P + 3 is P + 5 at the ports.
constexpr uint64_t kP14Rel = 3;
void tP14(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step();
  t.report(1, kArm, 0, ~0u); t.step();
  t.report(1, kMwait, 0, ~0u, ~0u, 0); t.step(8);
  EXPECT(t.core.timerLive(0) && t.core.armed(1) && t.on(kFetRel, 0).empty() && t.on(kFetRel, 1).empty());
  const uint64_t p = t.now;
  t.in.twake = true; t.in.twake_id = 0; t.step();
  t.in.mwake = true; t.in.mwake_id = 1; t.step(8);
  const auto f0 = t.on(kFetRel, 0), f1 = t.on(kFetRel, 1);
  EXPECT(f0.size() == 1 && f0[0].at == p + kP14Rel);
  EXPECT(f1.size() == 1 && f1[0].at == p + 1 + kP14Rel);
  EXPECT(t.bin("syu_p14_stage2") == 2);
}

// SI-37: a twake and an mwake each land on a context with no wait while
// SYU is otherwise quiet, every credit home: the slice's wake bit alone
// holds SYU awake for its cycle (ans's qsc_wake_bit; TOP_QSC_NOWAKEBIT's
// case), now that ev leads the bit into the slice's gate.
void tWakeAlone(Rig &t, Result &res) {
  t.cta(1); t.step(12);
  t.in.twake = true; t.in.twake_id = 0; t.step(12);
  EXPECT(t.core.wakePending(0));
  EXPECT(t.on(kFetRel, 0).empty() && t.on(kCruWait, 0).empty());
  t.in.mwake = true; t.in.mwake_id = 0; t.step(12);
  EXPECT(t.on(kFetRel, 0).empty() && t.on(kCruWait, 0).empty());
}

// S3 kinds 5 and 6, S8: mwait with nothing armed passes; armed, it sends
// the bound and an mwake releases it, then cancels the timer with a 0.
void tMwait(Rig &t, Result &res) {
  t.cta(1);
  t.report(0, kMwait, 0, ~0u); t.step(6);
  EXPECT(t.on(kFetRel, 0).size() == 1 && t.bin("syu_mwait_unarmed") == 1);
  t.report(0, kArm, 0, ~0u); t.step();
  t.report(0, kMwait, 0, ~0u, ~0u, 0); t.step(6);
  EXPECT(t.on(kFetRel, 0).size() == 1);
  const auto c = t.on(kCruWait, 0);
  EXPECT(c.size() == 1 && c[0].s.value == kMwaitBound);
  t.in.mwake = true; t.in.mwake_id = 0; t.step(5);
  EXPECT(t.on(kFetRel, 0).size() == 2);
  const auto c2 = t.on(kCruWait, 0);
  EXPECT(c2.size() == 2 && c2[1].s.value == 0);
  EXPECT(!t.core.armed(0) && !t.core.timerLive(0));
  // An mwake before the arm's mwait (SA-26): wake-pending, the mwait passes.
  t.report(0, kArm, 0, ~0u); t.step();
  t.in.mwake = true; t.in.mwake_id = 0; t.step(5);
  t.report(0, kMwait, 0, ~0u, ~0u, 50); t.step(6);
  EXPECT(t.on(kFetRel, 0).size() == 3);
}

// S7 op 2: a demote with a barrier waiter readies the warp when the last
// barrier lane is met; with no waiter at once; timed-only never.
void tDemote(Rig &t, Result &res) {
  t.cta(3);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(6);
  t.op(kDemote, 0, 0); t.step(3);
  EXPECT(t.on(kRauReady, 0).empty());
  t.op(kDemote, 0, 1); t.step(5);
  EXPECT(t.on(kRauReady, 1).size() == 1);       // nothing waits: at once
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(2, kArrive, 0, ~0u); t.step(8);
  EXPECT(t.on(kRauReady, 0).size() == 1 && t.on(kFetRel, 0).empty());
  // Timed only: no ready (SA-13).
  t.report(2, kNanowait, 0, ~0u, ~0u, 1000); t.step(6);
  t.op(kDemote, 0, 2); t.step(6);
  EXPECT(t.on(kRauReady, 2).empty());
  t.op(kRestore, 0, 2); t.step(4);
  EXPECT(t.core.resident(2) && t.core.pending(2) == 0);
}

// S9: a kill with waiters and a live timer; ack within the bound; op 1's 0
// clears the deadline before the new CTA's first wait.
void tKill(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.report(1, kNanowait, 0, ~0u, ~0u, 5000); t.step(6);
  EXPECT(t.core.timerLive(1));
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 1;
  const uint64_t k = t.now;
  uint64_t ack = 0;
  for (unsigned i = 0; i != 12 && !ack; ++i) {
    t.step();
    if (t.core.killAcked()) ack = t.now - k;
  }
  EXPECT(ack && ack <= kKillAckBound);
  EXPECT(t.core.killAckEpoch() == 1);
  t.step(4);
  EXPECT(t.on(kFetRel, 0).empty());
  EXPECT(t.core.timerLive(1));
  t.op(kDemote, 0, 0); t.step(4);          // after the kill: a no-op
  EXPECT(t.bin("syu_op2_after_kill") == 1);
  t.op(kFree, 0); t.step(4);
  t.op(kAlloc, 0, 1, 0x3); t.step(4);
  t.report(1, kNanowait, 0, ~0u, ~0u, 77); t.step(8);
  const auto c = t.on(kCruWait, 1);
  EXPECT(c.size() == 3 && c[1].s.value == 0 && c[2].s.value == 77);
  EXPECT(t.bin("syu_kill_with_waiters") == 1 && t.bin("syu_kill_timer_live") == 1);
}

// S8, S12: a twake the old deadline sends after op 1 re-allocates the
// context is stale: it sets wake-pending, and the 0 still goes first.
void tStaleTwake(Rig &t, Result &res) {
  t.cta(1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 5000); t.step(6);
  t.in.kill = true; t.in.kill_mask = 0x1; t.in.kill_epoch = 1; t.step(12);
  t.op(kRestore, 0, 0); t.step(4);         // after the kill: a no-op
  t.op(kFree, 0); t.step(4);
  t.in.can[kCruWait] = false;              // the 0 for the old deadline waits
  t.op(kAlloc, 0, 0, 0x1); t.step(4);
  t.in.twake = true; t.in.twake_id = 0; t.step(3);
  EXPECT(t.bin("syu_stale_twake") == 1);
  EXPECT(t.core.wakePending(0));
  t.in.can[kCruWait] = true; t.step(2);
  EXPECT(t.bin("syu_cru_cancel") == 1);
  EXPECT(t.bin("syu_op3_after_kill") == 1);
}

// S4: a count report that completes a phase on a row that already holds
// arrivals, with lanes left over: a split report.
void tSplit(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kInit, 6, ~0u, ~0u, 20); t.step();
  t.report(0, kArrive, 6, 0xFFFFu); t.step(4);           // 16
  t.report(0, kArrive, 6, 0xFFFF0000u); t.step(6);       // 4 complete, 12 open the next
  EXPECT(t.core.completionsAt(0, 6) == 1);
  EXPECT(t.core.counter(6) == 12);
  EXPECT(t.core.arrivedLanes(0, 6) == 0xFFF00000u);
  EXPECT(t.bin("syu_report_split") == 1);
}

// S6: each answer channel stalls on its credit, and resumes.
void tCreditAll(Rig &t, Result &res) {
  t.cta(2);
  t.in.can[kOoeRel] = false; t.in.can[kRauReady] = false;
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u, ~0u, 0, true); t.step();   // held
  t.op(kDemote, 0, 1); t.step(2);
  t.report(1, kArrive, 0, ~0u); t.step(10);              // completes: both answers due
  EXPECT(t.on(kOoeRel, 0).empty() && t.on(kRauReady, 1).empty());
  t.in.can[kOoeRel] = true; t.in.can[kRauReady] = true; t.step(4);
  EXPECT(t.on(kOoeRel, 0).size() == 1 && t.on(kRauReady, 1).size() == 1);
  EXPECT(t.bin("syu_credit_stall_ooe") > 0 && t.bin("syu_credit_stall_rau") > 0);
}

// S7: D takes one op a cycle; a report behind two ops waits a cycle (op
// hold). A timed wait with no ccv_syu_cru_wait credit waits too (cru hold).
void tDHolds(Rig &t, Result &res) {
  t.cta(2);
  t.op(kDemote, 0, 1); t.op(kRestore, 0, 1); t.op(kDemote, 0, 1); t.step();
  t.report(0, kArrive, 0, ~0u); t.step(6);
  EXPECT(t.bin("syu_d_hold_op") >= 1);
  t.in.cru_credits = 0;
  t.report(0, kNanowait, 0, ~0u, ~0u, 50); t.step(4);
  EXPECT(t.on(kCruWait, 0).empty());
  EXPECT(t.bin("syu_d_hold_cru") >= 1);
  t.in.cru_credits = 4; t.step(6);
  EXPECT(t.on(kCruWait, 0).size() == 1);
}

// S12's never-happens checks a test can inject at SYU's ports, each in its
// own rig: the check must fire, by its message.
bool firedIn(const Rig &r, const char *phrase) {
  for (const std::string &f : r.all_fails)
    if (f.find(phrase) != std::string::npos) return true;
  return false;
}
void tInjected(Rig &t, Result &res) {
  // Credits: a fifth report, and a fifth op, landing in one cycle.
  t.cta(2);
  for (unsigned i = 0; i != kBarQueue + 1; ++i) t.report(0, kArrive, 1, 1u << i);
  for (unsigned i = 0; i != kOpQueue + 1; ++i) t.op(kDemote, 0, 1);
  t.step(20);
  EXPECT(firedIn(t, "ccv_ooe_syu_bar landed past"));
  EXPECT(firedIn(t, "ccv_rau_syu_alloc landed past"));
  t.fails.clear();
}
void tInjectedExit(Rig &t, Result &res) {   // an exit of lanes that wait
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(4);
  t.report(0, kExit, 0, 0xFu); t.step(5);
  EXPECT(firedIn(t, "exit while they wait"));
  t.fails.clear();
}
void tInjectedAlloc(Rig &t, Result &res) {   // op 1 over a live slot, and over a held context
  t.cta(2);
  t.op(kAlloc, 0, 3, 0xCu); t.step(4);
  EXPECT(firedIn(t, "no op 0 freed it"));
  t.op(kAlloc, 1, 1, 0x2u); t.step(4);
  EXPECT(firedIn(t, "still holds"));
  t.fails.clear();
}
void tInjectedFree(Rig &t, Result &res) {   // op 0 with lanes waiting, and with answers unsent
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(4);
  t.op(kFree, 0); t.step(4);
  EXPECT(firedIn(t, "with lanes"));
  Rig u("");
  u.cta(1);
  u.in.can[kFetRel] = false;
  u.report(0, kWait, 0, ~0u); u.step(6);   // never arrived: met, its answer held by the credit
  u.op(kFree, 0); u.step(4);
  EXPECT(firedIn(u, "with answers unsent"));
  t.all_fails.insert(t.all_fails.end(), u.all_fails.begin(), u.all_fails.end());
  t.fails.clear();
}
void tInjectedKill(Rig &t, Result &res) {   // a kill of part of a CTA
  t.cta(2);
  t.step(2);
  t.in.kill = true; t.in.kill_mask = 0x1; t.in.kill_epoch = 1; t.step(12);
  EXPECT(firedIn(t, "but not context"));
  t.fails.clear();
}

// AR 561 (3): a report for a context between its op 0 and the next op 1
// is never-happens (the late-report control injects one).
void tLateReport(Rig &t, Result &res) {
  t.cta(2);
  t.op(kFree, 0); t.step(4);
  t.report(0, kArrive, 0, ~0u); t.step(4);
  EXPECT(t.fails.size() == 1);
  t.fails.clear();
}

// S7: one ordered stream; a report and an op landing together, the report
// first; an op behind a counted report waits in the op queue.
void tOrder(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kInit, 0, ~0u, ~0u, 1); t.step();
  t.report(0, kArrive, 0, 0xFFu); t.step();      // 8 phases at M, D held
  t.op(kDemote, 0, 1); t.step();
  t.report(1, kWait, 0, ~0u); t.step(20);
  // The demote applied before warp 1's wait: the answer is a ready.
  EXPECT(t.on(kRauReady, 1).size() >= 1);
  EXPECT(t.on(kFetRel, 1).empty());
  EXPECT(t.core.stats().d_hold_counted >= 2);   // P13: a fixed hold for the 8 phases
  EXPECT(t.core.completionsAt(0, 0) == 8);
}

// P10 with P1: an op landing behind a report goes in the next take, so it
// reaches M after that report (R is the report's stage alone). The CTA's
// last arrive and its op 0 land together; the arrive reaches M before
// the free applies.
void tOpBehindReport(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(1, kArrive, 0, ~0u); t.op(kFree, 0); t.step(12);
  EXPECT(t.fails.empty());
}

// P11 (SI-23): an op landing with two reports (a tie: a report goes
// first), with a report landing every cycle from two cycles on, is passed
// over at the first take and goes first at the next, ahead of the second
// report it tied with. syu-p11-no-age keeps the tie order (the op goes
// third); under syu-p11-reports-first the reports keep winning, and the op
// waits past the 4-take bound.
void tOpOldest(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.report(1, kArrive, 0, ~0u);
  t.op(kAlloc, 1, 3, 0xCu, 16);
  unsigned bars = 0, before = 99;   // reports taken, and how many before the op
  for (unsigned k = 0; k != 16; ++k) {
    if (k >= 2 && k < 9) t.report(k & 1, kArrive, k / 2, ~0u);   // ids 1..4
    t.step();
    if (t.core.opTaken() && before == 99) before = bars;
    bars += t.core.barTaken();
  }
  EXPECT(before == 1);
  EXPECT(t.core.stats().op_wait_peak == 1);
  EXPECT(bars == 9);
  EXPECT(t.fails.empty());
}

// S6: answers wait for a credit, and none is lost.
void tCredit(Rig &t, Result &res) {
  t.cta(2);
  t.in.can[kFetRel] = false;
  t.report(0, kWait, 0, ~0u); t.step();
  t.in.can[kFetRel] = false; t.report(1, kWait, 0, ~0u); t.step(8);
  t.in.can[kFetRel] = false;
  EXPECT(t.on(kFetRel, 0).empty());
  t.in.can[kFetRel] = true; t.step(4);
  EXPECT(t.on(kFetRel, 0).size() == 1 && t.on(kFetRel, 1).size() == 1);
  EXPECT(t.core.stats().credit_stall[kFetRel] > 0);
}

// S12: one answer per lane per wait across the suite's end.
void tFinish(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(6);
  t.core.finish();
  EXPECT(t.fails.size() == 1);   // the wait never answered is named
  t.fails.clear();
}

// S2: the area figure, in one unit.
void tArea(Rig &, Result &res) {
  EXPECT(Core::flopCount() > 14000 && Core::flopCount() < 15000);
  EXPECT(Core::areaRfBits() == Core::flopCount() * 3 + 16384);
}

// S14 (P2): a lane that re-waits within 2 cycles of a completion, in the
// next phase, records the flipped parity: the completion's move, at C2,
// releases only the lanes that waited in its phase.
void tReWait(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, 0x0000FFFFu); t.step(6);           // lanes 0-15 park, parity 0
  t.report(1, kArrive, 0, ~0u); t.step();                   // completes at its M, t
  t.report(0, kArrive, 0, 0xFFFF0000u); t.step();           // lanes 16-31: phase 1, at t + 1
  t.report(0, kWait, 0, 0xFFFF0000u); t.step(10);           // recorded at t + 2, the move's cycle
  const auto a = t.on(kFetRel, 0);
  EXPECT(a.size() == 1 && a[0].s.value == 0x0000FFFFu);
  EXPECT(t.core.waitingLanes(0) == 0xFFFF0000u);
  EXPECT(t.core.completionsAt(0, 0) == 1);
  t.report(0, kArrive, 0, 0x0000FFFFu); t.step();
  t.report(1, kArrive, 0, ~0u); t.step(10);                 // phase 1 completes
  const auto b = t.on(kFetRel, 0);
  EXPECT(b.size() == 2 && b[1].s.value == 0xFFFF0000u);
  EXPECT(t.core.waitingLanes(0) == 0);
}

// S14 (P1): an op behind a report applies at that report's M, after its
// record: a demote behind a wait finds the wait parked and defers the
// ready to the completion (it does not overtake the wait in X and M).
void tOpBehind(Rig &t, Result &res) {
  t.cta(2);
  t.report(1, kArrive, 0, ~0u); t.step();
  t.report(1, kWait, 0, ~0u); t.step();
  t.op(kDemote, 0, 1); t.step(8);
  EXPECT(t.on(kRauReady, 1).empty());
  EXPECT(!t.core.resident(1) && t.core.waitingLanes(1) == ~0u);
  t.report(0, kArrive, 0, ~0u); t.step(10);
  EXPECT(t.on(kRauReady, 1).size() == 1 && t.on(kFetRel, 1).empty());
}

// S14 (P3): the check-set drain yields C1 to M's completion; the drain's
// bits wait, and every completion moves its waiters.
void tDrainYield(Rig &t, Result &res) {
  t.cta(2);                       // CTA A: slot 0, contexts 0 and 1
  t.cta(2, 1, 2, 16);             // CTA B: slot 1, contexts 2 and 3
  for (unsigned id = 0; id != 3; ++id) { t.report(0, kArrive, id, ~0u); t.step(); }
  t.report(2, kArrive, 0, ~0u, ~0u, 0, false, 1); t.step();
  t.report(2, kWait, 0, ~0u, ~0u, 0, false, 1); t.step();
  t.report(1, kExit, 0, ~0u); t.step(3);                        // sets A's bits 0-2 at its M, t
  t.report(3, kArrive, 0, ~0u, ~0u, 0, false, 1); t.step(12);   // B completes at t + 3, the
                                                                // drain's first apply (P8, P12)
  for (unsigned id = 0; id != 3; ++id) EXPECT(t.core.completionsAt(0, id) == 1);
  EXPECT(t.core.completionsAt(1, 0) == 1);
  EXPECT(t.on(kFetRel, 2).size() == 1);
  EXPECT(t.core.stats().drain_yield >= 1);
  EXPECT(t.core.stats().check_wait_peak >= 2);
}

// S14 (P8): the drain tests its head a cycle ahead and applies the next.
// A partial exit sets slot 0's bit for id 0 at its M (t); the head takes it
// at t + 1 (P12), the test at t + 2, and an op 0 applying at t + 2 (after
// C) clears the bit, so the apply at t + 3 drops the test. syu-drain-stale applies it
// anyway, on a freed slot: the stale-test check fires.
void tDrainStale(Rig &t, Result &res) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(1, kExit, 0, ~0u); t.step(3);   // P10's R: the exit's M a cycle later; P12: the head too
  t.op(kFree, 0); t.step(8);
  EXPECT(t.bin("syu_drain_cleared") == 1);
  EXPECT(t.core.completionsAt(0, 0) == 0);
}

// S14 (P1): a report reaching D within 2 cycles after an op 1 for its
// context is never-happens (front's slot table has no forward).
void tInjectedOp1(Rig &t, Result &res) {
  t.op(kAlloc, 0, 1, 0x3u); t.step(2);
  t.report(0, kArrive, 0, ~0u); t.step(6);
  EXPECT(firedIn(t, "cycles after an op 1"));
  t.fails.clear();
}

// The far end of the find-first: a CTA in slot 2 on contexts 24..31, so
// the syu_ctx bench's slice C = 31 sees traffic (barrier rounds, a held
// wait, a timed wait and its twake, a demotion and restore, the free).
void tHighCtx(Rig &t, Result &res) {
  t.cta(8, 2, 24);
  const unsigned rounds = 8;
  for (unsigned r = 0; r != rounds; ++r) {
    for (unsigned w = 24; w != 32; ++w) {
      t.report(w, kArrive, 0, ~0u, ~0u, 0, false, 2); t.step();
      t.report(w, kWait, 0, ~0u, ~0u, 0, w == 31 && (r & 1), 2); t.step();
    }
    t.step(16);   // the releases leave one a cycle (S10's find-first)
  }
  for (unsigned w = 24; w != 31; ++w) EXPECT(t.on(kFetRel, w).size() == rounds);
  EXPECT(t.on(kFetRel, 31).size() == rounds / 2 && t.on(kOoeRel, 31).size() == rounds / 2);
  t.report(31, kNanowait, 0, ~0u, ~0u, 50, false, 2); t.step(6);
  EXPECT(t.on(kCruWait, 31).size() == 1 && t.core.timerLive(31));
  t.in.twake = true; t.in.twake_id = 31; t.step(4);
  EXPECT(t.on(kFetRel, 31).size() == rounds / 2 + 1 && !t.core.timerLive(31));
  t.report(30, kArrive, 0, ~0u, ~0u, 0, false, 2); t.step();
  t.report(30, kWait, 0, ~0u, ~0u, 0, false, 2); t.step(6);
  t.op(kDemote, 2, 30); t.step(4);
  EXPECT(t.on(kRauReady, 30).empty());
  for (unsigned w = 24; w != 30; ++w) { t.report(w, kArrive, 0, ~0u, ~0u, 0, false, 2); t.step(); }
  t.report(31, kArrive, 0, ~0u, ~0u, 0, false, 2); t.step(8);
  EXPECT(t.on(kRauReady, 30).size() == 1);
  t.op(kRestore, 2, 30); t.step(4);
  EXPECT(t.core.resident(30) && t.core.pending(30) == 0);
  t.op(kFree, 2); t.step(4);
  EXPECT(t.fails.empty());
}

const std::vector<std::pair<const char *, Test>> kTests = {
    {"basic", tBasic}, {"held", tHeld}, {"never-arrived", tNeverArrived},
    {"guard-false", tGuardFalse}, {"guard-false-arrived", tGuardFalseArrived},
    {"last-lanes", tLastLanes}, {"kill-pending", tKillPending}, {"kill-timing", tKillTiming},
    {"kill-at-x-0", [](Rig &t, Result &r) { tKillAtX(t, r, 0); }},
    {"kill-at-x-1", [](Rig &t, Result &r) { tKillAtX(t, r, 1); }},
    {"kill-at-x-2", [](Rig &t, Result &r) { tKillAtX(t, r, 2); }}, {"slot-reuse", tSlotReuse}, {"part-exit", tPartExit}, {"final-exit", tFinalExit},
    {"cta-final-exit", tCtaFinalExit}, {"check-drain", tCheckDrain}, {"drain-late", tDrainLate},
    {"take-at-landing", tTakeAtLanding}, {"check-drain-rearrive", tCheckDrainRearrive}, {"init-all", tInitAll}, {"init-all-multi", tInitAllMulti},
    {"init-m2-pend", tInitM2Pend},
    {"initover", tInitOver}, {"init-zero", tInitZero},
    {"stale-twake", tStaleTwake}, {"split", tSplit}, {"credit-all", tCreditAll}, {"d-holds", tDHolds},
    {"injected", tInjected}, {"injected-exit", tInjectedExit}, {"injected-alloc", tInjectedAlloc},
    {"injected-free", tInjectedFree}, {"injected-kill", tInjectedKill},
    {"count-1", tCount1}, {"count-10", tCount10}, {"forwards", tForwards},
    {"bypass", tBypass}, {"phase", tPhase}, {"nanowait", tNanowait}, {"mwait", tMwait},
    {"demote", tDemote}, {"kill", tKill}, {"late-report", tLateReport}, {"order", tOrder}, {"p14", tP14}, {"wake-alone", tWakeAlone}, {"credit-counted-bound", tCreditCounted}, {"p13-sweep", tP13Sweep}, {"credit-check-bound", tCreditCheck}, {"op-behind-report", tOpBehindReport}, {"op-oldest", tOpOldest},
    {"credit", tCredit}, {"finish", tFinish}, {"area", tArea},
    {"re-wait", tReWait}, {"op-behind", tOpBehind}, {"drain-yield", tDrainYield},
    {"drain-stale", tDrainStale}, {"row-write-hold", tRowWriteHold},
    {"injected-op1", tInjectedOp1}, {"high-contexts", tHighCtx}, {"p5", tP5}, {"p5-kill-pop", tP5KillPop}, {"kill-void-lag", tKillVoidLag},
};

// --trace-ends only: syu_ans's bench's corners (S16), which need the ends'
// own credit (a test's can of 0 holds a channel's returns back, Rig::step).
// A tight ccv_syu_cru_wait: two counts leave one credit, so the mwake's 0
// waits on room (a short cancel); the next timed wait queues the 0 and its
// count together (two entries), and the 0 waits on the end (a credit stall)
// until the returns resume (a 0 popped, then the count).
void tEndsCruTight(Rig &t, Result &res) {
  t.cta(4);
  t.in.can[kCruWait] = false;
  t.report(0, kArm, 0, ~0u); t.step();
  t.report(0, kMwait, 0, ~0u, ~0u, 0); t.step(6);       // the bound: 3 credits
  t.report(1, kNanowait, 0, ~0u, ~0u, 100); t.step(6);  // 2
  t.report(2, kNanowait, 0, ~0u, ~0u, 100); t.step(6);  // 1
  t.in.mwake = true; t.in.mwake_id = 0; t.step(6);      // the 0 has no room
  EXPECT(t.on(kCruWait, 0).size() == 1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step(10);  // the 0 and the count
  t.in.can[kCruWait] = true; t.step(12);
  const auto c = t.on(kCruWait, 0);
  EXPECT(c.size() == 3 && c[1].s.value == 0 && c[2].s.value == 100);
}

// SI-29 (2): the cfree loop at the top. The end's 4 ccv_syu_cru_wait
// credits, its returns held: four counted nanowaits back to back each
// reserve one (front's cru test subtracts its own last take, frsv, as
// ans's cfree takes it a cycle late), and four more right behind them,
// each one cycle on, hold at D with no room, until the returns resume.
// ccv_syu's bench must fail it with either term dropped (FRONT_NOFRSV,
// ANS_NOFRSV): the fifth take goes a cycle early.
void tEndsCruRoom(Rig &t, Result &res) {
  t.cta(8);
  t.in.can[kCruWait] = false;
  unsigned nb = 0;
  const auto ncru = [&t] { unsigned n = 0; for (const auto &o : t.sent) n += o.s.chan == kCruWait; return n; };
  for (unsigned w = 0; w != 8; ++w) { t.report(w, kNanowait, 0, ~0u, ~0u, 100); t.step(); nb += t.core.barTaken(); }
  for (unsigned i = 0; i != 8; ++i) { t.step(); nb += t.core.barTaken(); }
  EXPECT(nb == 4 && ncru() == 4 && t.bin("syu_d_hold_cru") >= 4);
  t.in.can[kCruWait] = true;
  for (unsigned i = 0; i != 40; ++i) { t.step(); nb += t.core.barTaken(); }
  EXPECT(nb == 8 && ncru() == 8);
}

// SI-35 (SA, re:SI-35): the cfcr loop's control. As ends-cru-room, but the
// returns come back one at a time with gaps, so each landed credit is the
// only room D has: front's cru test counts it the cycle it lands (cfcr) and
// cfree from the next. Counting it again the cycle after (FRONT_CFCRHOLD,
// the cfcr loop's control) lets a take go with no credit for it, a cycle
// before the model's: ccv_syu's bench fails it on the compare.
constexpr unsigned N_DRIP = 8;
void tEndsCruDrip(Rig &t, Result &res) {
  t.cta(N_DRIP);
  t.in.can[kCruWait] = false;
  unsigned nb = 0;
  const auto ncru = [&t] { unsigned n = 0; for (const auto &o : t.sent) n += o.s.chan == kCruWait; return n; };
  for (unsigned w = 0; w != N_DRIP; ++w) { t.report(w, kNanowait, 0, ~0u, ~0u, 100); t.step(); nb += t.core.barTaken(); }
  for (unsigned i = 0; i != 8; ++i) { t.step(); nb += t.core.barTaken(); }
  EXPECT(nb == 4 && ncru() == 4);
  for (unsigned i = 0; i != 4 * N_DRIP; ++i) {
    t.in.can[kCruWait] = true; t.step(); nb += t.core.barTaken();
    t.in.can[kCruWait] = false;
    for (unsigned j = 0; j != 3; ++j) { t.step(); nb += t.core.barTaken(); }
  }
  t.in.can[kCruWait] = true;
  for (unsigned i = 0; i != 40; ++i) { t.step(); nb += t.core.barTaken(); }
  EXPECT(nb == N_DRIP && ncru() == N_DRIP);
}

// The same queue killed: the warp's entries are void, and its reservation
// at X or M goes back (at each offset of the kill from the reports).
void tEndsKillAt(Rig &t, Result &res, unsigned off) {
  t.cta(4);
  t.in.can[kCruWait] = false;
  t.report(0, kArm, 0, ~0u); t.step();
  t.report(0, kMwait, 0, ~0u, ~0u, 0); t.step(6);
  t.report(1, kNanowait, 0, ~0u, ~0u, 100); t.step(6);
  t.report(2, kNanowait, 0, ~0u, ~0u, 100); t.step(6);
  t.in.mwake = true; t.in.mwake_id = 0; t.step(6);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step();
  t.report(3, kArrive, 0, ~0u); t.step();
  t.report(3, kWait, 0, ~0u); t.step(off);
  t.in.kill = true; t.in.kill_mask = 0xF; t.in.kill_epoch = 1; t.step();
  t.in.can[kCruWait] = true; t.step(16);
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 1);
}

// A kill about a release to a killed warp (each offset): no answer to a
// masked context leaves after the kill acts (syu_ans's no_masked_send).
void tEndsKillRel(Rig &t, Result &res, unsigned off) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step();
  t.report(1, kArrive, 0, ~0u); t.step(off);
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 2; t.step(16);
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 2);
}

// Six releases at once with fet_rel's returns held: four go on the end's
// credits, two wait on it (a credit stall), and go as the returns resume.
void tEndsFetDry(Rig &t, Result &res) {
  t.cta(6);
  t.in.can[kFetRel] = false;
  for (unsigned w = 0; w != 6; ++w) { t.report(w, kArrive, 0, ~0u); t.step(); }
  for (unsigned w = 0; w != 6; ++w) { t.report(w, kWait, 0, ~0u); t.step(); }
  t.step(10);
  unsigned n = 0;
  for (unsigned w = 0; w != 6; ++w) n += unsigned(t.on(kFetRel, w).size());
  EXPECT(n == 4);
  t.in.can[kFetRel] = true; t.step(12);
  n = 0;
  for (unsigned w = 0; w != 6; ++w) n += unsigned(t.on(kFetRel, w).size());
  EXPECT(n == 6);
}

// Two kills, one after the other's ack: the ack falls as the second acts,
// and rises with its epoch.
void tEndsKillTwice(Rig &t, Result &res) {
  t.cta(2);
  t.cta(2, 1, 2);
  t.report(2, kArrive, 0, ~0u, ~0u, 0, false, 1); t.step();
  t.report(2, kWait, 0, ~0u, ~0u, 0, false, 1); t.step(4);
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 1; t.step(10);
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 1);
  t.in.kill = true; t.in.kill_mask = 0xC; t.in.kill_epoch = 2; t.step();
  EXPECT(t.core.killAcked());   // the old ack stands a cycle: the kill acts next
  t.step();
  EXPECT(!t.core.killAcked());
  t.step(10);
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 2);
}

// --trace-front only: syu_front's bench's corners (S17), which need the
// queues: a nanowait with a count finds no cru_wait credit and waits at D,
// so the reports and ops behind it queue (ops never pass an older report).
// An arrive, an op 0 to an idle slot, an arrive and an op landing together
// (the report the older), then the credits return: the nanowait goes, then
// each arrive with the op behind it in one take.
void tFrontQueue(Rig &t, Result &res) {
  t.cta(4);
  unsigned nb = 0, no = 0;   // the takes (barTaken and opTaken count a cycle's)
  const auto st = [&](unsigned n) {
    for (unsigned i = 0; i != n; ++i) { t.step(); nb += t.core.barTaken(); no += t.core.opTaken(); }
  };
  t.in.cru_credits = 0; st(1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); st(1);
  t.report(1, kArrive, 0, ~0u); st(1);
  t.op(kFree, 5); st(1);
  t.report(2, kArrive, 0, ~0u); t.op(kFree, 6); st(2);
  EXPECT(no == 0 && nb == 0);
  t.in.cru_credits = 4; st(8);
  EXPECT(no == 2 && nb == 3);
}
// The kill voids the queued reports of its contexts together (the credits
// leave one a cycle), and a report of a killed context after it is taken
// and dropped.
void tFrontKillQueue(Rig &t, Result &res) {
  t.cta(4);
  unsigned nb = 0;
  const auto st = [&](unsigned n) {
    for (unsigned i = 0; i != n; ++i) { t.step(); nb += t.core.barTaken(); }
  };
  t.in.cru_credits = 0; st(1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); st(1);
  t.report(1, kArrive, 0, ~0u); st(1);
  t.report(2, kArrive, 0, ~0u); st(1);
  EXPECT(nb == 0);
  t.in.kill = true; t.in.kill_mask = 0xf; t.in.kill_epoch = 1; st(6);
  EXPECT(nb == 3);
  t.in.cru_credits = 4;
  t.report(3, kArrive, 0, ~0u); st(4);
  EXPECT(nb == 4 && t.bin("syu_report_killed_dropped") == 1);
  EXPECT(t.core.killAcked());
}
// One cru_wait credit and two counted nanowaits a cycle apart: the first
// reserves it, so the second waits at D though ans's cfree, a cycle behind
// the reservation, still shows the credit (front's cru test subtracts frsv).
void tFrontCruBackToBack(Rig &t, Result &res) {
  t.cta(4);
  unsigned nb = 0;
  t.in.cru_credits = 1; t.step();
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step(); nb += t.core.barTaken();
  t.report(1, kNanowait, 0, ~0u, ~0u, 100); t.step(); nb += t.core.barTaken();
  t.step(); nb += t.core.barTaken();
  EXPECT(nb == 1 && t.bin("syu_d_hold_cru") >= 1);
  t.in.cru_credits = 4; t.step(10);
}
const std::vector<std::pair<std::string, Test>> kFrontTests{{"front-queue", tFrontQueue},
                                                            {"front-kill-queue", tFrontKillQueue},
                                                            {"front-cru-back-to-back", tFrontCruBackToBack}};

// S19: what lands on a sleeping SYU. Each test idles g cycles after the
// cycle's last work before the wake, so that, swept over g, the twake, the
// mwake, the kill and the bar report land at every phase of the gate's close (ccv_syu's
// bench, test/syu/top_tb.cpp, runs them with the gate closing whenever it
// can, and bins each wake by the cycles since quiesced rose).
void tTopTwake(Rig &t, Result &res, unsigned g) {
  t.cta(1);
  t.report(0, kNanowait, 0, ~0u, ~0u, 100); t.step(6);
  EXPECT(t.on(kCruWait, 0).size() == 1 && t.on(kFetRel, 0).empty());
  t.step(g);
  t.in.twake = true; t.in.twake_id = 0; t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 1);
}
void tTopMwake(Rig &t, Result &res, unsigned g) {
  t.cta(1);
  t.report(0, kArm, 0, ~0u); t.step();
  t.report(0, kMwait, 0, ~0u, ~0u, 0); t.step(6);
  EXPECT(t.on(kCruWait, 0).size() == 1 && t.on(kFetRel, 0).empty());
  t.step(g);
  t.in.mwake = true; t.in.mwake_id = 0; t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 1);
}
void tTopBar(Rig &t, Result &res, unsigned g) {
  t.cta(1);
  t.step(4 + g);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(8);
  EXPECT(t.on(kFetRel, 0).size() == 1);
}
void tTopKill(Rig &t, Result &res, unsigned g) {
  t.cta(2);
  t.report(0, kArrive, 0, ~0u); t.step();
  t.report(0, kWait, 0, ~0u); t.step(6);   // parked: warp 1 has not arrived
  EXPECT(t.on(kFetRel, 0).empty());
  t.step(g);
  t.in.kill = true; t.in.kill_mask = 0x3; t.in.kill_epoch = 1; t.step(16);
  EXPECT(t.core.killAcked() && t.core.killAckEpoch() == 1);
}
const std::vector<std::pair<std::string, Test>> kTopTests = [] {
  std::vector<std::pair<std::string, Test>> v;
  for (unsigned g = 0; g != 12; ++g) {
    v.push_back({"top-twake-" + std::to_string(g), [g](Rig &t, Result &r) { tTopTwake(t, r, g); }});
    v.push_back({"top-mwake-" + std::to_string(g), [g](Rig &t, Result &r) { tTopMwake(t, r, g); }});
    v.push_back({"top-bar-" + std::to_string(g), [g](Rig &t, Result &r) { tTopBar(t, r, g); }});
    v.push_back({"top-kill-" + std::to_string(g), [g](Rig &t, Result &r) { tTopKill(t, r, g); }});
  }
  return v;
}();

const std::vector<std::pair<std::string, Test>> kEndsTests = [] {
  std::vector<std::pair<std::string, Test>> v{{"ends-cru-tight", tEndsCruTight}, {"ends-fet-dry", tEndsFetDry},
                                              {"ends-cru-room", tEndsCruRoom}, {"ends-cru-drip", tEndsCruDrip},
                                              {"ends-kill-twice", tEndsKillTwice}};
  for (unsigned o = 0; o != 8; ++o) {
    v.push_back({"ends-kill-" + std::to_string(o), [o](Rig &t, Result &r) { tEndsKillAt(t, r, o); }});
    v.push_back({"ends-kill-rel-" + std::to_string(o), [o](Rig &t, Result &r) { tEndsKillRel(t, r, o); }});
  }
  return v;
}();

/// Every CCV_BREAK the core reads.
const char *const kControls[] = {
    "bar-own-warp", "bar-no-exit", "bar-full-last", "count-no-split", "phase-parity-invert",
    "syu-wait-ignores-guard", "syu-wait-never-wakes",   // the stub's names (main.cpp)
    "syu-inject-early-complete", "syu-inject-stray-answer",
    "wake-pending-ignored", "armed-ignored", "guard-false-waits", "ready-for-timed-only",
    "no-completion-bypass", "no-W-forward", "C-clear-erases-overflow",
    "syu-wait-unarrived-parks", "syu-kill-keeps-pending", "syu-no-op1-cancel",
    "syu-kill-ack-late", "syu-final-exit-checks", "init-at-arrivals-waits",
    "syu-inject-id-16", "syu-inject-id-count", "syu-no-check-hold",
    "syu-check-hold-exits-only", "syu-inject-early-release",
    "syu-bar-no-parity", "syu-op-at-d", "syu-drain-no-yield",   // S14 (P1 to P3)
    "syu-no-p5",                                                  // S14 (P5)
    "syu-no-void-lag",                                            // SI-14 (2)
    "syu-take-late", "syu-check-hold-no-lookahead",               // S17 (P6, P7)
    "syu-drain-stale",                                            // S14 (P8)
    "syu-init-needs-lanes",                                       // kind 7's masks (SI-12)
    "syu-p10-op-with-report",                                     // P10 with P1: an op behind a report
    "syu-init-one-cycle",                                         // P9: init_m2
    "syu-p12-m-wins",                                             // P12: M's bit a candidate at once
    "syu-kphase-serial",                                          // P13: one phase a cycle (SYU_KPHASE_SERIAL)
    "syu-p11-reports-first",                                      // P11: reports always before an op
    "syu-p11-no-age",                                             // P11: a passed-over op keeps the tie order
    "syu-p14-one-stage",                                          // P14: the sideband in one stage
};

/// Runs the suite; returns the failures.
/// What a whole run reached: every bin, and every assertion that fired.
struct Census {
  std::map<std::string, uint64_t> bins;
  std::vector<std::string> fired;
};

std::string g_trace_dir;   ///< --trace <dir>: each test's syu_ctx lock-step trace

unsigned runAll(const std::string &brk, bool verbose, Census *cs = nullptr) {
  unsigned bad = 0;
  std::vector<std::pair<std::string, Test>> all(kTests.begin(), kTests.end());
  if (g_ends) all.insert(all.end(), kEndsTests.begin(), kEndsTests.end());
  if (g_front) all.insert(all.end(), kFrontTests.begin(), kFrontTests.end());
  if (g_top || g_trace_dir.empty()) all.insert(all.end(), kTopTests.begin(), kTopTests.end());
  for (const auto &tc : all) {
    Rig r(brk);
    std::FILE *tf = nullptr, *tf2 = nullptr, *tf3 = nullptr;
    if (!g_trace_dir.empty() && g_top) {
      // ccv_syu's bench (S19): the syu_ctx trace (the ends, the slices, the
      // sends) and the front trace (the landings, the kill, the credits
      // released) of one run, each message taken at landing.
      tf = std::fopen((g_trace_dir + "/" + tc.first + ".syct").c_str(), "wb");
      tf2 = std::fopen((g_trace_dir + "/" + tc.first + ".syft").c_str(), "wb");
      r.core.setBndRx(1, 1);
      if (tf) r.core.setTrace(tf);
      if (tf2) r.core.setFrontTrace(tf2);
      tf3 = std::fopen((g_trace_dir + "/" + tc.first + ".sybr").c_str(), "wb");
      if (tf3) r.core.setBarTrace(tf3);
    } else if (!g_trace_dir.empty()) {
      tf = std::fopen((g_trace_dir + "/" + tc.first + (g_front ? ".syft" : g_bar ? ".sybr" : ".syct")).c_str(), "wb");
      if (tf && g_bar) {
        r.core.setBarTrace(tf);
      } else if (tf && g_front) {
        r.core.setBndRx(1, 1);
        r.core.setFrontTrace(tf);
      } else if (tf) {
        r.core.setTrace(tf);
      }
    }
    Result res;
    tc.second(r, res);
    if (cs) {
      for (const auto &b : r.bins) cs->bins[b.first] += b.second;
      cs->fired.insert(cs->fired.end(), r.all_fails.begin(), r.all_fails.end());
    }
    if (tf) { r.core.setTrace(nullptr); r.core.setFrontTrace(nullptr); r.core.setBarTrace(nullptr); std::fclose(tf); }
    if (tf2) { r.core.setFrontTrace(nullptr); std::fclose(tf2); }
    if (tf3) { r.core.setBarTrace(nullptr); std::fclose(tf3); }
    if (res.ok && !r.fails.empty()) { res.ok = false; res.why = r.fails.front(); }
    if (!res.ok) {
      ++bad;
      if (verbose) std::printf("FAIL %s: %s\n", tc.first.c_str(), res.why.c_str());
    }
  }
  return bad;
}

} // namespace

/// S12's bins (and S5a's), each to be reached by the suite with no control.
const char *const kBins[] = {
    "syu_arrive", "syu_arrive_guard_false", "syu_wait_met", "syu_wait_parked", "syu_wait_guard_false",
    "syu_phase_met_0", "syu_phase_met_1", "syu_phase_parked_0", "syu_phase_parked_1",
    "syu_wait_never_arrived", "syu_complete_default", "syu_complete_count", "syu_complete_by_exit",
    "syu_report_split", "syu_report_multiphase", "syu_count_overflow",
    "syu_ooe_rel", "syu_fet_rel", "syu_ready_sent",
    "syu_credit_stall_ooe", "syu_credit_stall_fet", "syu_credit_stall_rau",
    "syu_cru_wait_sent", "syu_cru_cancel", "syu_twake_release", "syu_mwake_release",
    "syu_wake_pending_hit", "syu_mwait_unarmed", "syu_cancel_at_mwake", "syu_cancel_at_op1",
    "syu_stale_twake", "syu_p5_wait", "syu_p5_kill_pop", "syu_kill_void_lag", "syu_ready_on_op2", "syu_ready_deferred", "syu_ready_none_timed",
    "syu_kill_ack", "syu_kill_with_waiters", "syu_kill_timer_live",
    "syu_op1_after_kill", "syu_op2_after_kill", "syu_op3_after_kill", "syu_op_restore",
    "syu_completion_bypass", "syu_fwd_m", "syu_fwd_w",
    "syu_d_hold_counted", "syu_d_hold_op", "syu_d_hold_cru", "syu_d_hold_check",
    "syu_init_completes_all", "syu_init_over", "syu_exit_partial", "syu_exit_final_cta",
    "syu_report_dead_slot", "syu_drain_yield", "syu_drain_cleared",
    "syu_x_hold_row_write",                                       // P10
    "syu_p13_hold", "syu_p13_kphase",                             // P13
    "syu_init_m2", "syu_init_m2_pend",                            // P9
    "syu_drain_p12_late",                                         // P12
};

/// Every never-happens check the core asserts (S12, S13 (2)), by a phrase of
/// its message: each must fire under a test's own injection or a control.
const char *const kChecks[] = {
    "ccv_ooe_syu_bar landed past", "ccv_rau_syu_alloc landed past", "a stale release",
    "which wait on nothing", "while it already waits", "wait again before their last wait",
    "exit while they wait", "lanes have arrived", "live and not arrived",
    "no op 0 freed it", "still holds", "with answers unsent", "with lanes",
    "which is not live", "is 16 or more", "F-BARRIER at dispatch", "but not context",
    "past CCV_SYU_KILL_ACK_BOUND", "still wait at the end",
    "is released by completion", "cycles after an op 1", "is stale at its apply",
    "takes at D behind reports",
};

/// --census: S13 (1) and (2) at the unit level.
int census() {
  Census clean;
  runAll("", false, &clean);
  unsigned missing = 0;
  for (const char *b : kBins)
    if (!clean.bins.count(b)) { std::printf("bin %s: NOT REACHED\n", b); ++missing; }
  std::map<std::string, std::string> by;   // check -> what injected it
  auto note = [&](const Census &cs, const std::string &who) {
    for (const char *c : kChecks)
      for (const std::string &f : cs.fired)
        if (f.find(c) != std::string::npos && !by.count(c)) by[c] = who;
  };
  note(clean, "a test's own injection");
  for (const char *c : kControls) {
    Census cs;
    runAll(c, false, &cs);
    note(cs, std::string("control ") + c);
  }
  unsigned uninjected = 0;
  for (const char *c : kChecks) {
    if (by.count(c)) std::printf("check \"%s\": %s\n", c, by[c].c_str());
    else { std::printf("check \"%s\": NOT INJECTED\n", c); ++uninjected; }
  }
  const size_t nb = sizeof kBins / sizeof *kBins, nc = sizeof kChecks / sizeof *kChecks;
  std::printf("syu-test --census: %zu of %zu bins reached, %zu of %zu checks injected\n", nb - missing, nb,
              nc - uninjected, nc);
  return missing || uninjected ? 1 : 0;
}

int main(int argc, char **argv) {
  if (argc > 2 && !std::strcmp(argv[1], "--trace")) {   // every test, each writing its trace
    g_trace_dir = argv[2];
    const unsigned bad = runAll("", true);
    std::printf("syu-test --trace: %zu traces in %s\n", kTests.size(), argv[2]);
    return bad ? 1 : 0;
  }
  if (argc > 2 && !std::strcmp(argv[1], "--trace-ends")) {
    // syu_ans's bench's stimulus: every test with the ends modelled. A test's
    // own verdict assumes a driven can, so it is reported, not required.
    g_ends = true;
    g_trace_dir = argv[2];
    const unsigned bad = runAll("", true);
    std::printf("syu-test --trace-ends: %zu traces in %s (%u tests differ under the ends)\n",
                kTests.size() + kEndsTests.size(), argv[2], bad);
    return 0;
  }
  if (argc > 2 && !std::strcmp(argv[1], "--trace-front")) {
    // syu_front's bench's stimulus (S17): every test, each message taken at
    // landing (the flopped ends). A test's own verdict assumes the model's
    // default timing, so it is reported, not required.
    g_front = true;
    g_trace_dir = argv[2];
    const unsigned bad = runAll("", true);
    std::printf("syu-test --trace-front: %zu traces in %s (%u tests differ at landing)\n", kTests.size() + kFrontTests.size(), argv[2],
                bad);
    return 0;
  }
  if (argc > 2 && !std::strcmp(argv[1], "--trace-top")) {
    // ccv_syu's bench's stimulus (S19): every test with the ends modelled
    // and each message taken at landing, as the block's ports see it. A
    // test's own verdict assumes the model's default timing, so it is
    // reported, not required.
    g_ends = g_front = g_top = true;
    g_trace_dir = argv[2];
    const unsigned bad = runAll("", true);
    std::printf("syu-test --trace-top: %zu trace pairs in %s (%u tests differ)\n",
                kTests.size() + kEndsTests.size() + kFrontTests.size() + kTopTests.size(), argv[2], bad);
    return 0;
  }
  if (argc > 2 && !std::strcmp(argv[1], "--trace-bar")) {
    // syu_bar's bench's stimulus (S18): every test at the model's own timing.
    g_bar = true;
    g_trace_dir = argv[2];
    const unsigned bad = runAll("", true);
    std::printf("syu-test --trace-bar: %zu traces in %s\n", kTests.size(), argv[2]);
    return bad ? 1 : 0;
  }
  if (argc > 1 && !std::strcmp(argv[1], "--census")) return census();
  if (argc > 1 && !std::strcmp(argv[1], "--controls")) {
    unsigned unproven = 0;
    for (const char *c : kControls) {
      const unsigned caught = runAll(c, false);
      std::printf("control %-26s %s (%u tests fail)\n", c, caught ? "caught" : "NOT CAUGHT", caught);
      if (!caught) ++unproven;
    }
    if (unproven) { std::printf("syu-test --controls: %u controls not caught\n", unproven); return 1; }
    std::printf("syu-test --controls: all %zu caught\n", sizeof kControls / sizeof *kControls);
    return 0;
  }
  const unsigned bad = runAll("", true);
  if (bad) { std::printf("syu-test: %u of %zu failed\n", bad, kTests.size() + kTopTests.size()); return 1; }
  std::printf("syu-test: PASS %zu tests\n", kTests.size() + kTopTests.size());
  return 0;
}
