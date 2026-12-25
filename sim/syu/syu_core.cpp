//===-- syu_core.cpp - the SYU model's core ---------------------------------===//
//
// syu_core.h says what this is. Section numbers (S1 to S13) are the SYU
// tab's, rev 96, with S5a's rulings (rev 97).
//===----------------------------------------------------------------------===//
#include "syu_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstring>

namespace ccv {
namespace syu {

namespace {
unsigned pop(uint32_t x) { return unsigned(__builtin_popcount(x)); }
/// The lanes of `m` after its `k` lowest set lanes (S4's split, ascending).
uint32_t above(uint32_t m, unsigned k) {
  for (unsigned i = 0; i != k && m; ++i) m &= m - 1;
  return m;
}
} // namespace

Core::Core(const Knobs &k, const Hooks &h) : kn_(k), h_(h) {}

void Core::fail(const char *fmt, ...) {
  char buf[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(buf, sizeof buf, fmt, ap);
  va_end(ap);
  ++fails_;
  if (h_.fail) h_.fail(std::string("syu: ") + buf);
}

void Core::pushReport(const Report &r) {
  if (!barRoom()) fail("ccv_ooe_syu_bar landed past its %u credits", kBarQueue);
  barq_.push_back(r);
}
void Core::pushOp(const AllocOp &o) {
  if (!opRoom()) fail("ccv_rau_syu_alloc landed past its %u credits (the op queue, SA-20 (d))", kOpQueue);
  opq_.push_back(o);
}

uint32_t Core::seg(unsigned c, unsigned id) const {
  if (!(row_valid_[c] >> id & 1u)) return 0u;
  // The model's view includes the row M writes this cycle (it lands at the
  // cycle's end); no stage reads through this, only checks and views.
  if (wr_.valid && wr_.row == c && wr_.arr == id / kIdsPerArray) return wr_.data[id % kIdsPerArray];
  return arr_[id / kIdsPerArray][c][id % kIdsPerArray];
}
uint32_t Core::arrivedLanes(unsigned c, unsigned id) const { return seg(c, id); }

uint32_t Core::waitingLanes(unsigned c) const {
  uint32_t m = 0;
  for (unsigned l = 0; l != kLanes; ++l)
    if (lw_[c][l].kind != kWNone) m |= 1u << l;
  return m;
}

void Core::setCovered(unsigned c, unsigned id, uint32_t seg_now) {
  const bool cov = (seg_now | ~ctx_[c].live) == ~0u;
  covered_[c] = uint16_t((covered_[c] & ~(1u << id)) | (unsigned(cov) << id));
}

// ---------------------------------------------------------------- cycle --

std::vector<Send> Core::cycle(uint64_t now, const Inputs &in_raw) {
  now_ = now;
  // S16's ends: can is each end's ok_q (and the sender's own avail, which
  // an end's ok never exceeds), the cru count its count_q less last
  // cycle's send, as ans computes it.
  Inputs in = in_raw;
  if (in.ends) {
    for (unsigned k = 0; k != kChans; ++k) in.can[k] = ends_[k].ok && in.avail[k];
    const End &e = ends_[kCruWait];
    in.cru_credits = e.count - unsigned(e.sent);
  }
  bar_taken_ = op_taken_ = 0;
  d_rsv_last_ = d_rsv_now_;
  d_rsv_now_ = false;
  kvoid_last_ = kvoid_now_;
  kvoid_now_ = 0;
  held_ = false;
  ++st_.cycles;
  // S17 (P7): D's check hold reads bar's flops as the cycle starts, before
  // the kill voids fx or M and before M sets or the drain clears a bit.
  chk0_ = 0;
  for (unsigned s = 0; s != kSlots; ++s)
    if (check_[s]) chk0_ |= uint8_t(1u << s);
  const auto ahead = [&](const Stage &g) {
    Ahead a;
    a.v = g.valid && (g.r.kind == kExit || (g.r.kind == kInit && (g.r.aux & kCountMax) == 0));
    a.slot = g.r.slot % kSlots;
    return a;
  };
  fx0_ = ahead(x_);
  m0_ = ahead(m_);
  r0_ = ahead(r_);
  mcw_ = -1;
  wr_ = Wr();
  pend_ = pend_n_;
  pend_n_ = Pend();
  std::vector<Send> out;
  // S14 (P4): the kill acts the cycle after its mask lands in front's
  // boundary flop, from that flop; the ack is withdrawn as it acts (kill():
  // ans's ack is stage-3 state, which the valid's stage-1 lead cannot
  // reach, S16), and its epoch tells the old ack from the new.
  const KillQ kq = kq_;
  kq_ = KillQ{in.kill, in.kill_mask, in.kill_epoch};
  // P14 (re:SI-28 (2)): the twake and mwake the slices take this cycle are
  // stage 1's, last cycle's pulses (syu-p14-one-stage takes them at once).
  Inputs inw = in;
  if (kn_.p14 && !brk("syu-p14-one-stage")) {
    inw.twake = w1_.tw, inw.twake_id = w1_.tw_id, inw.mwake = w1_.mw, inw.mwake_id = w1_.mw_id;
    w1_ = Wake1{in.twake, in.twake_id, in.mwake, in.mwake_id};
    if (inw.twake || inw.mwake) hit("syu_p14_stage2");
  }
  if (trace_) traceStart(inw, kq);
  if (ftrace_) frontStart(in);
  // S14 (P5): the slices clocked this cycle are last cycle's leads and
  // winners and the wake bits as the cycle starts; then this cycle's leads.
  p5_busy_ = p5_lead_ | p5_won_ | twake_mask_ | mwake_mask_;
  p5_won_ = 0;
  p5Leads(in);
  // S16: kill_ack is ans's flop, from the state as the cycle starts.
  killCheck();
  // ans's FIFO-empty flop: the cancel reads it as the cycle starts; the
  // kill's purge reaches only the pop's choice this cycle (S16), and the
  // entries it voided count a cycle more (SI-14 (2)).
  q_pre_empty_ = cru_q_.empty() && !kvoid_last_;
  if (kvoid_last_ && cru_q_.empty()) hit("syu_kill_void_lag");
  kill_now_ = kq.v;
  if (kq.v) kill(kq.mask, kq.epoch);
  // A reads pending as the cycle starts; C's moves this cycle reach the
  // send flops next cycle (S1: an arrive's answers at R + 5).
  stageA(in, out);
  // The kill's release of a squashed X's reservation is ans's counter
  // update, after A has read it (S16).
  for (; rsv_kdec_; --rsv_kdec_)
    if (cru_reserved_) { --cru_reserved_; tr_.rsv_dec_k = 1; }
  if (btrace_) barStart();
  stageM();
  stageC();
  stageX();
  if (kn_.p10 && r_.valid && !x_.valid) { x_ = r_; r_ = Stage(); }
  wakes(inw);
  stageOp();
  stageD(in);
  // P9: cnt adds the pending-count flop into its entry's counter (a
  // completion of that entry this cycle dropped it).
  if (pend_.v) ent_[pend_.e].counter += pend_.n;
  // The array write lands at the cycle's end; W holds it for a cycle.
  w_ = W();
  if (wr_.valid) {
    arr_[wr_.arr][wr_.row] = wr_.data;
    w_ = {true, wr_.row, wr_.arr, wr_.data};
    // A report X holds while M is busy captures the write to its row, as
    // its read would have returned it (the hold's capture; SI/model.md).
    if (x_.valid && x_.r.warp == wr_.row) x_.rd[wr_.arr] = wr_.data;
    if (r_.valid && r_.r.warp == wr_.row) r_.rd[wr_.arr] = wr_.data;
  }
  if (in.ends) {
    std::array<bool, kChans> go{};
    for (const Send &s : out) go[s.chan] = true;
    for (unsigned k = 0; k != kChans; ++k) {
      End &e = ends_[k];
      // ccv_common_cr_nxt, LATE_COUNT: the count takes last cycle's send.
      const int nxt = int(e.count) + int(in.land[k]) - int(e.sent);
      if (nxt < 0 || nxt > int(kCreditDepth)) fail("syu: end %u's count %d out of range", k, nxt);
      const bool ok = nxt >= 2 || (nxt == 1 && !e.ok);
      e.count = unsigned(std::max(nxt, 0));
      e.ok = ok;
      e.sent = go[k];
    }
  }
  {
    // ans's flop for D (S16): next cycle's credits, less what is queued
    // and reserved now. Without the ends, the driven count stands for both.
    const int cred = in.ends ? int(ends_[kCruWait].count) - int(ends_[kCruWait].sent) : int(in.cru_credits);
    // The kill's voided entries still count this cycle (SI-14 (2)).
    cru_free_ = cred - int(cru_q_.size()) - int(cru_reserved_) - int(kvoid_now_);
  }
  if (trace_) traceEnd();
  if (ftrace_) frontEnd();
  if (btrace_) barEnd();
  // Reported figures.
  unsigned pc = 0, pl = 0;
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].pending) { ++pc; pl += pop(ctx_[c].pending); }
  st_.pending_peak = std::max<uint64_t>(st_.pending_peak, pc);
  st_.pending_lanes_peak = std::max<uint64_t>(st_.pending_lanes_peak, pl);
  if (!busy() && out.empty()) ++st_.idle_cycles;
  return out;
}

bool Core::busy() const {
  if (!barq_.empty() || !opq_.empty() || x_.valid || r_.valid || m_.valid || c1_.valid || c2_.valid ||
      o1_.valid || o2_.valid || !cru_q_.empty() || kq_.v)
    return true;
  if (twake_mask_ || mwake_mask_ || w1_.tw || w1_.mw) return true;
  for (unsigned s = 0; s != kSlots; ++s)
    if (check_[s]) return true;
  for (unsigned c = 0; c != kCtx; ++c) {
    const Ctx &x = ctx_[c];
    if (x.cancel_pending) return true;
    if (!x.valid) continue;
    if (!x.resident && (x.ready_pending || x.pending)) return true;
    if (x.resident && x.pending) return true;
  }
  return false;
}

bool Core::holdsCtx(uint32_t mask) const {
  return (x_.valid && (mask >> x_.r.warp & 1u)) || (r_.valid && (mask >> r_.r.warp & 1u)) || (m_.valid && (mask >> m_.r.warp & 1u));
}

// S14 (P5): the slices this cycle's leads clock next cycle (syu_ctx's
// ev): bar's X with a report that changes its context, front's O1 (op 1
// its warp mask, op 0 its slot's valid contexts with an op 1 to the slot
// in O2, ops 2 and 3 the warp), bar's C1 for the slot's contexts with a
// barrier or phase lane waiting, the kill's valid for every context
// valid now or made valid by O2's op 1, and a twake's or mwake's context
// (its stage 1: SI-37). All from the state as the cycle starts, as the
// slices' flops hold it.
void Core::p5Leads(const Inputs &in) {
  auto changesCtx = [](unsigned k) { return k == kWait || k == kWaitPhase || k == kNanowait || k == kMwait || k == kArm; };
  auto inSlot = [&](unsigned s) {
    uint32_t m = 0;
    for (unsigned c = 0; c != kCtx; ++c)
      if (ctx_[c].valid && ctx_[c].slot % kSlots == s % kSlots) m |= 1u << c;
    return m;
  };
  uint32_t l = 0;
  if (x_.valid && changesCtx(x_.r.kind)) l |= 1u << (x_.r.warp % kCtx);
  const uint32_t o2_alloc = o2_.valid && o2_.o.op == kAlloc ? o2_.o.warp_mask : 0u;
  if (o1_.valid) {
    const AllocOp &o = o1_.o;
    if (o.op == kAlloc) l |= o.warp_mask;
    else if (o.op == kFree) l |= inSlot(o.slot) | (o2_.valid && o2_.o.op == kAlloc && o2_.o.slot % kSlots == o.slot % kSlots ? o2_alloc : 0u);
    else l |= 1u << (o.warp % kCtx);
  }
  if (c1_.valid) {
    uint32_t m = inSlot(c1_.slot);
    for (unsigned c = 0; c != kCtx; ++c)
      if (m >> c & 1u) {
        bool bp = false;
        for (unsigned j = 0; j != kLanes; ++j) bp = bp || lw_[c][j].kind == kWBarrier || lw_[c][j].kind == kWPhase;
        if (!bp) m &= ~(1u << c);
      }
    l |= m;
  }
  if (in.kill) {
    uint32_t v = o2_alloc;
    for (unsigned c = 0; c != kCtx; ++c) v |= uint32_t(ctx_[c].valid) << c;
    l |= v;
  }
  // SI-37 (SA, re:SI-37): the twake's and mwake's stage 1, which the slices
  // take next cycle, clocks its context then: ev leads the wake bit into
  // the slice's gate (ccv_syu's twake_dec, mwake_dec).
  if (kn_.p14 && !brk("syu-p14-one-stage")) {
    if (in.twake) l |= 1u << (in.twake_id % kCtx);
    if (in.mwake) l |= 1u << (in.mwake_id % kCtx);
  }
  p5_lead_ = l;
}

// -------------------------------------------------------------------- A --

void Core::stageA(const Inputs &in, std::vector<Send> &out) {
  // S14 (P5): a slice clocked this cycle is no candidate; it waits a cycle.
  bool p5_seen[kChans] = {};
  // The longest run of cycles P5 kept one context from winning (SYU tab rev
  // 116: the bench bounds it at 64).
  for (unsigned c = 0; c != kCtx; ++c) {
    p5_run_[c] = (p5_held_ >> c & 1u) ? p5_run_[c] + 1 : 0;
    st_.p5_wait_max = std::max<uint64_t>(st_.p5_wait_max, p5_run_[c]);
  }
  p5_held_ = 0;
  auto quiet = [&](unsigned c, unsigned k) {
    if (!kn_.p5 || !(p5_busy_ >> c & 1u) || brk("syu-no-p5")) return false;
    if (!p5_seen[k]) { p5_seen[k] = true; ++st_.p5_wait[k]; hit("syu_p5_wait"); }
    p5_held_ |= 1u << c;
    return true;
  };
  auto barPhaseWaiting = [&](unsigned c) {
    for (unsigned l = 0; l != kLanes; ++l)
      if (lw_[c][l].kind == kWBarrier || lw_[c][l].kind == kWPhase) return true;
    return false;
  };
  auto answered = [&](unsigned c, uint32_t lanes, const char *chan) {
    if (ctx_[c].killed) fail("an answer on %s for context %u, which the kill took (a stale release)", chan, c);
    // S12: one answer per lane per wait, and none for a lane not waiting.
    const uint32_t stray = lanes & ~open_mask_[c];
    if (stray)
      fail("an answer on %s for context %u lanes %08x, which wait on nothing", chan, c, stray);
    uint64_t age = 0;
    for (unsigned l = 0; l != kLanes; ++l)
      if (lanes >> l & open_mask_[c] & 1u) age = std::max(age, now_ - open_wait_[c][l]);
    open_mask_[c] &= ~lanes;
    st_.answer_lat_sum += age;
    ++st_.answer_lat_n;
    st_.answer_lat_max = std::max(st_.answer_lat_max, age);
    if (tail_[c].open) {
      const uint64_t t = now_ - tail_[c].from;
      st_.tail_max = std::max(st_.tail_max, t);
      st_.tail_sum += t;
      ++st_.tail_n;
      tail_[c].open = false;
    }
    last_land_[c] = now_ + kn_.link_lat;
  };
  // ccv_syu_rau_ready: a context not resident whose ready is due (S6, S7).
  bool rau_want = false, ooe_want = false, fet_want = false;
  for (unsigned c = 0; c != kCtx; ++c) {
    Ctx &x = ctx_[c];
    if (!x.valid || x.resident) continue;
    const bool due = x.ready_pending || (x.pending && !barPhaseWaiting(c));
    if (!due) continue;
    if (quiet(c, kRauReady)) continue;
    rau_want = true;
    if (!in.can[kRauReady]) break;
    answered(c, x.pending, "ccv_syu_rau_ready");
    p5_won_ |= 1u << c;
    out.push_back({kRauReady, c, 0});
    tr_.snd_v[2] = 1, tr_.snd_warp[2] = uint8_t(c);
    x.pending = 0;
    x.ready_pending = false;
    hit("syu_ready_sent");
    ++st_.sent[kRauReady];
    break;
  }
  // ccv_syu_ooe_rel: a held wait, once none of its lanes waits (S6).
  for (unsigned c = 0; c != kCtx; ++c) {
    Ctx &x = ctx_[c];
    if (!x.valid || !x.resident || !x.held || !x.pending || barPhaseWaiting(c)) continue;
    if (quiet(c, kOoeRel)) continue;
    ooe_want = true;
    if (!in.can[kOoeRel]) break;
    answered(c, x.pending, "ccv_syu_ooe_rel");
    p5_won_ |= 1u << c;
    out.push_back({kOoeRel, c, 0});
    tr_.snd_v[0] = 1, tr_.snd_warp[0] = uint8_t(c);
    x.pending = 0;
    x.held = false;
    hit("syu_ooe_rel");
    ++st_.sent[kOoeRel];
    break;
  }
  // ccv_syu_fet_rel: the lanes FET parked (S6).
  for (unsigned c = 0; c != kCtx; ++c) {
    Ctx &x = ctx_[c];
    if (!x.valid || !x.resident || x.held || !x.pending) continue;
    if (quiet(c, kFetRel)) continue;
    fet_want = true;
    if (!in.can[kFetRel]) break;
    answered(c, x.pending, "ccv_syu_fet_rel");
    p5_won_ |= 1u << c;
    out.push_back({kFetRel, c, x.pending});
    tr_.snd_v[1] = 1, tr_.snd_warp[1] = uint8_t(c);
    x.pending = 0;
    hit("syu_fet_rel");
    ++st_.sent[kFetRel];
    break;
  }
  if (rau_want && !in.can[kRauReady]) { ++st_.credit_stall[kRauReady]; hit("syu_credit_stall_rau"); }
  if (ooe_want && !in.can[kOoeRel]) { ++st_.credit_stall[kOoeRel]; hit("syu_credit_stall_ooe"); }
  if (fet_want && !in.can[kFetRel]) { ++st_.credit_stall[kFetRel]; hit("syu_credit_stall_fet"); }
  // ccv_syu_cru_wait: queued counts and 0s in order, else a cancel-pending
  // context's 0 by find-first, never into a credit D has reserved (S8).
  // P5 (SI-13): the pop waits out a cycle the kill acts in, so ans's want
  // needs no term of the kill's mask (the kill voids its entries as it acts).
  const bool kill_wait = kn_.p5 && kill_now_ && !brk("syu-no-p5");
  bool cru_want = !cru_q_.empty();
  if (!cru_q_.empty() && kill_wait) {
    if (in.can[kCruWait]) { ++st_.p5_wait[kCruWait]; hit("syu_p5_kill_pop"); }
  } else if (!cru_q_.empty() && in.can[kCruWait]) {
    const Send s = cru_q_.front();
    cru_q_.pop_front();
    out.push_back(s);
    tr_.pop_v = 1, tr_.pop_warp = uint8_t(s.warp), tr_.pop_val = s.value;
    // A queued 0 always has its context's count right behind it (cruSend),
    // which made the timer live: the pop leaves timer-live alone (S15: no
    // slice event at the pop).
    if (s.value == 0) hit("syu_cru_cancel");
    else hit("syu_cru_wait_sent");
    ++st_.sent[kCruWait];
  } else if (q_pre_empty_ && cru_q_.empty() && in.can[kCruWait] && cancelRoom(in)) {
    for (unsigned c = 0; c != kCtx; ++c) {
      Ctx &x = ctx_[c];
      if (!x.cancel_pending) continue;
      if (quiet(c, kCruWait)) continue;
      if (brk("syu-no-op1-cancel")) { x.cancel_pending = false; break; }
      p5_won_ |= 1u << c;
      out.push_back({kCruWait, c, 0});
      tr_.snd_v[3] = 1, tr_.snd_warp[3] = uint8_t(c);
      x.cancel_pending = false;
      x.timer_live = false;
      hit("syu_cru_cancel");
      ++st_.sent[kCruWait];
      break;
    }
  } else {
    for (unsigned c = 0; c != kCtx && !cru_want; ++c) cru_want = ctx_[c].cancel_pending;
  }
  if (cru_want && !in.can[kCruWait]) ++st_.credit_stall[kCruWait];
}

// -------------------------------------------------------------------- M --

void Core::writeRow(const Stage &s) {
  wr_.valid = true;
  wr_.row = s.r.warp;
  wr_.arr = s.arr;
  wr_.data = s.row;
  wr_.data[s.r.id % kIdsPerArray] = s.seg_new;
}

void Core::stageM() {
  if (!m_.valid) return;
  Stage &s = m_;
  // P1: an op 0 applies at M after every report D took before it, so M
  // never holds a report of a freed context.
  if (!ctx_[s.r.warp].valid && !ctx_[s.r.warp].killed)
    fail("M holds a report (kind %u) of context %u, which an op 0 freed ahead of it", s.r.kind, s.r.warp);
  switch (s.r.kind) {
  case kArrive: mArrive(s); break;
  case kWait:
  case kWaitPhase: mWait(s); break;
  case kExit: mExit(s); break;
  case kNanowait:
  case kMwait: mTimed(s); break;
  case kArm:
    ctx_[s.r.warp].armed = true;   // wake-pending is left alone (MA, SA-26)
    hit("syu_arm");
    break;
  case kInit: mInit(s); break;
  default: break;
  }
  if (s.phases_done >= s.phases) s.valid = false;   // a counted report holds M a cycle a phase
}

void Core::mArrive(Stage &s) {
  const unsigned c = s.r.warp, id = s.r.id, sl = s.r.slot, e = entryOf(sl, id);
  const uint32_t lanes = s.r.issue & s.r.guard;
  Entry &en = ent_[e];
  if (s.phases_done == 0) {
    ever_arrived_[c][id] |= lanes;
    hit("syu_arrive");
  }
  // syu_bar_row's view of M's write (BarRec): the segment and whether it
  // covers the context's live lanes.
  br_.m_dflt = en.n == 0;
  br_.m_snz = s.seg_new != 0;
  br_.m_own = (s.seg_new | ~ctx_[c].live) == ~0u;
  if (en.n == 0) {
    br_.m_wr = 1;
    for (unsigned l = 0; l != kLanes; ++l)
      if (lanes >> l & 1u) dflt_k_[c][id][l] = done_[sl][id] + 1;
    // Default rule: OR in, recompute covered, and test the CTA (S4). The
    // counter counts the newly arrived lanes, so an init can test it
    // (S5a (h)); a second arrival in a phase changes nothing.
    if (kn_.p9) pend_n_ = {true, e, pop(lanes & ~s.seg_old)};
    else en.counter += pop(lanes & ~s.seg_old);
    writeRow(s);
    if (s.seg_new) row_valid_[c] |= uint16_t(1u << id);
    setCovered(c, id, s.seg_new);
    if (s.r.issue & ~s.r.guard) hit("syu_arrive_guard_false");
    if (defaultComplete(sl, id, c)) {
      br_.e_dflt = 1;
      complete(sl, id, c, true);
      wr_.data[id % kIdsPerArray] = 0;   // its lanes were the completing phase
      c_next_ = completion(sl, id, true, true, s.r.arrived, c, false);
      hit("syu_complete_default");
    } else if (brk("syu-inject-early-release")) {   // waiters released by an arrive: kthCheck must catch it
      Completion cm = completion(sl, id, true, true, s.r.arrived, c, false);
      cm.parity ^= 1u;   // as if complete() had flipped it
      moveWaiters(cm);
    }
    s.phases_done = s.phases = 1;
    return;
  }
  // Count rule (S4): X computed the split; M applies a phase a cycle.
  if (s.phases_done == 0)
    for (unsigned l = 0; l != kLanes; ++l)
      if (lanes >> l & 1u) dflt_k_[c][id][l] = 0;
  if (s.phases == 0) {   // no phase completes: counter += p
    br_.m_wr = 1;
    en.counter += pop(lanes);
    writeRow(s);
    if (s.seg_new) row_valid_[c] |= uint16_t(1u << id);
    setCovered(c, id, s.seg_new);
    s.phases = s.phases_done = 1;
    hit("syu_arrive_counted");
    return;
  }
  ++s.phases_done;
  // P13: a report of k >= 2 phases holds M, then applies all k at once.
  const bool k_at_once = s.kat;
  if (k_at_once && s.phases_done < s.phases) {
    hit("syu_p13_hold");
    return;
  }
  const bool first = k_at_once || s.phases_done == 1, final = s.phases_done == s.phases;
  br_.m_clr = 1;
  br_.m_wr = final;
  mcw_ = int(c);
  for (unsigned j = 0; j != (k_at_once ? s.k : 1u); ++j) complete(sl, id, c, true);
  en.counter = 0;
  if (k_at_once) hit("syu_p13_kphase");
  br_.m_nfl = k_at_once && s.k % 2 == 0;
  if (first && (s.phases > 1 || k_at_once)) hit("syu_report_multiphase");
  if (first && s.seg_old != 0 && s.seg_new != 0) hit("syu_report_split");
  if (final) {
    // Only the last, partial phase's lanes are written, after the clear.
    en.counter = pop(s.seg_new);
    if (brk("count-no-split")) en.counter = 0;
    writeRow(s);
    if (brk("count-no-split")) wr_.data[id % kIdsPerArray] = 0;
    else if (s.seg_new && !brk("C-clear-erases-overflow")) row_valid_[c] |= uint16_t(1u << id);
    setCovered(c, id, seg(c, id));
    if (s.seg_new) hit("syu_count_overflow");
  }
  c_next_ = completion(sl, id, first, final, s.r.arrived, c, false);
  hit("syu_complete_count");
}

void Core::recordWait(unsigned c, uint32_t lanes, WaitKind k, unsigned id, uint32_t expect_mask) {
  for (unsigned l = 0; l != kLanes; ++l) {
    if (!(lanes >> l & 1u)) continue;
    if (lw_[c][l].kind != kWNone)
      fail("context %u lane %u reports a wait while it already waits", c, l);
    lw_[c][l] = {uint8_t(k), uint8_t(id), uint8_t(expect_mask >> l & 1u)};
  }
}

void Core::openWait(unsigned c, uint32_t lanes) {
  const uint32_t again = lanes & open_mask_[c];
  if (again) fail("context %u lanes %08x wait again before their last wait was answered", c, again);
  for (unsigned l = 0; l != kLanes; ++l)
    if (lanes >> l & 1u) open_wait_[c][l] = s_arrived_;
  open_mask_[c] |= lanes;
}

void Core::toPending(unsigned c, uint32_t lanes) {
  if (!lanes) return;
  if (brk("syu-inject-stray-answer")) {   // a lane that waits on nothing: A's check must catch it
    const uint32_t f = ~open_mask_[c] & ~lanes;
    lanes |= f & (0u - f);
  }
  Ctx &x = ctx_[c];
  if (!x.pending) pend_since_[c] = now_;
  x.pending |= lanes;
  for (unsigned l = 0; l != kLanes; ++l)
    if (lanes >> l & 1u) lw_[c][l] = LaneWait();
  readyCheck(c);
}

void Core::readyCheck(unsigned c) {
  Ctx &x = ctx_[c];
  if (x.resident || !x.valid || !x.pending) return;
  for (unsigned l = 0; l != kLanes; ++l)
    if (lw_[c][l].kind == kWBarrier || lw_[c][l].kind == kWPhase) return;
  if (!x.ready_pending) hit("syu_ready_deferred");
  x.ready_pending = true;
}

void Core::mWait(Stage &s) {
  const unsigned c = s.r.warp, id = s.r.id;
  Ctx &x = ctx_[c];
  const uint32_t wl = brk("guard-false-waits") ? s.r.issue : s.r.issue & s.r.guard;
  s_arrived_ = s.r.arrived;
  openWait(c, s.r.issue);
  if (s.r.issue & ~wl) hit("syu_wait_guard_false");
  if (s.r.held) x.held = true;
  const uint32_t rest = wl & ~s.met;
  toPending(c, (s.r.issue & ~wl) | s.met);
  if (s.r.kind == kWait) {
    if (s.met & ~ever_arrived_[c][id]) hit("syu_wait_never_arrived");
    if (s.met) hit("syu_wait_met");
    if (s.met) kthCheck(c, s.met, s.r.slot, id, done_[s.r.slot][id]);
    if (rest) {
      // S14 (P2): a barrier lane records the entry's parity as M sees it;
      // the completion that flips it releases the lane.
      const unsigned par = ent_[entryOf(s.r.slot, id)].parity;
      recordWait(c, rest, kWBarrier, id, par ? ~0u : 0u);
      hit("syu_wait_parked");
    }
  } else {
    if (s.met) hit(ent_[entryOf(s.r.slot, id)].parity ? "syu_phase_met_1" : "syu_phase_met_0");
    if (rest) {
      recordWait(c, rest, kWPhase, id, s.r.aux);
      hit(ent_[entryOf(s.r.slot, id)].parity ? "syu_phase_parked_1" : "syu_phase_parked_0");
    }
  }
  s.phases = s.phases_done = 1;
}

void Core::mExit(Stage &s) {
  const unsigned c = s.r.warp, sl = s.r.slot;
  Ctx &x = ctx_[c];
  const uint32_t lanes = s.r.issue & s.r.guard;
  if (lanes & waitingLanes(c)) fail("context %u lanes %08x exit while they wait", c, lanes & waitingLanes(c));
  x.live = s.new_live;
  hit(x.live ? "syu_exit_partial" : "syu_exit_final");
  if (lanes) exited_[sl] = true;
  for (unsigned id = 0; id != kIds; ++id) {
    const unsigned a = id / kIdsPerArray;
    const uint32_t sg = (row_valid_[c] >> id & 1u) ? s.exit_rows[a][id % kIdsPerArray] : 0u;
    setCovered(c, id, sg);
    if (covered_[c] >> id & 1u) br_.m_cov16 |= uint16_t(1u << id);
  }
  // An id of the CTA under the default rule that some context arrived at
  // may now be complete (S5). The CTA's final exit, which leaves no live
  // lane, completes nothing (S5a (c); ccv-sim re-checks only while some
  // lane of the CTA is live).
  if (!ctaLive(sl) && !brk("syu-final-exit-checks")) {
    hit("syu_exit_final_cta");
  } else {
    uint16_t used = 0;
    const Slot &st = slot_[sl];
    for (unsigned v = 0; v != kCtx; ++v)
      if ((st.warp_mask >> v & 1u) && ctx_[v].valid && ctx_[v].slot == sl) used |= row_valid_[v];
    for (unsigned id = 0; id != slot_[sl].count && id != kIds; ++id)
      if (ent_[entryOf(sl, id)].n == 0 && (used >> id & 1u)) setCheck(sl, id);
  }
  s.phases = s.phases_done = 1;
}

void Core::cruSend(unsigned c, uint32_t count) {
  Ctx &x = ctx_[c];
  if (x.cancel_pending) {   // the context's 0 goes first (S3 kind 4)
    if (!brk("syu-no-op1-cancel")) { cru_q_.push_back({kCruWait, c, 0}); tr_.push0 = 1; }
    x.cancel_pending = false;
  }
  cru_q_.push_back({kCruWait, c, count});
  tr_.push_v = 1, tr_.push_warp = uint8_t(c), tr_.push_val = count;
  x.timer_live = true;
}

void Core::mTimed(Stage &s) {
  const unsigned c = s.r.warp;
  Ctx &x = ctx_[c];
  const uint32_t wl = s.r.issue & s.r.guard;
  // Only a report D reserved for releases one (a nanowait of 0 took none).
  if (cruNeeds(s.r) && cru_reserved_) { --cru_reserved_; tr_.rsv_dec_m = 1; }
  s_arrived_ = s.r.arrived;
  openWait(c, s.r.issue);
  toPending(c, s.r.issue & ~wl);   // guard-false lanes at once (FA-12 (2))
  s.phases = s.phases_done = 1;
  if (brk("syu-wait-never-wakes")) {   // the stub's control: its lanes stay parked
    recordWait(c, wl, kWTimed, s.r.kind == kMwait, 0);
    return;
  }
  const bool wp = x.wake_pending && !brk("wake-pending-ignored");
  if (!kn_.cru) {   // no CRU to time it: an early return (Knobs::cru)
    toPending(c, wl);
    x.wake_pending = false;
    if (s.r.kind == kMwait) x.armed = false;
    hit("syu_timed_no_cru");
    hit(s.r.kind == kNanowait ? "syu_timed_wake" : "syu_mon_wake");   // the stub's bins
    return;
  }
  if (s.r.kind == kNanowait) {
    if (s.r.aux == 0) { toPending(c, wl); hit("syu_nanowait_zero"); return; }
    if (wp) {
      toPending(c, wl);
      x.wake_pending = false;
      hit("syu_wake_pending_hit");
      return;
    }
    recordWait(c, wl, kWTimed, 0, 0);
    if (x.timer_live) hit("syu_timer_resent");
    cruSend(c, s.r.aux);
    hit("syu_nanowait_parked");
    return;
  }
  const bool armed = x.armed || brk("armed-ignored");
  if (wp || !armed) {
    toPending(c, wl);
    if (wp) hit("syu_wake_pending_hit");
    if (!x.armed) hit("syu_mwait_unarmed");
    x.wake_pending = false;
    x.armed = false;
    return;
  }
  recordWait(c, wl, kWTimed, 1, 0);
  cruSend(c, s.r.aux ? s.r.aux : kMwaitBound);
  hit("syu_mwait_parked");
}

void Core::mInit(Stage &s) {
  const unsigned sl = s.r.slot, id = s.r.id, e = entryOf(sl, id);
  Entry &en = ent_[e];
  const unsigned n = s.r.aux & kCountMax;
  // P9 (SI-21): an init with n != 0 spends two cycles in M. The first
  // tests counter + the pending count (if its entry's) >= n, from flops;
  // the second applies n and any completion. The control applies in one
  // cycle from the counter alone, and misses a count M made last cycle.
  if (kn_.p9 && n != 0 && !brk("syu-init-one-cycle") && s.phases_done == 0) {
    s.phases = 2;
    s.phases_done = 1;
    const unsigned pc = pend_.v && pend_.e == e ? pend_.n : 0;
    if (pc) hit("syu_init_m2_pend");
    s.meets = brk("init-at-arrivals-waits") ? en.counter + pc > n : en.counter + pc >= n;
    br_.m_i1 = 1;
    hit("syu_init_m2");
    return;
  }
  const bool two = s.phases == 2;
  s.phases = s.phases_done = two ? 2 : 1;
  // issue_mask and guard_mask are don't-care on kind 7 (the ccv_ooe_syu_bar
  // contract; OOE's sender, OI-424, sends them as it likes): an init always
  // applies. The control ignores one whose masks are empty, as the model did
  // before syu_initover ran on OOE's sender (SI-12).
  if (brk("syu-init-needs-lanes") && !(s.r.issue & s.r.guard)) return;
  en.n = n;
  hit("syu_init");
  if (en.n != 0) counted_[sl] |= uint16_t(1u << id);
  if (en.n == 0) {
    setCheck(sl, id);
    return;
  }
  // The second cycle applies the first's test; nothing reaches the counter
  // between them (M held the init, so no count was made).
  const bool now = brk("init-at-arrivals-waits") ? en.counter > en.n : en.counter >= en.n;
  if (two && now != s.meets)
    fail("CTA slot %u barrier %u: an init's test changed between its cycles (counter %u, n %u)", sl, id,
         en.counter, en.n);
  const bool meets = two ? s.meets : now;
  if (!meets) return;
  // O-102 (S5a (h)): an init at or below the arrivals made completes with
  // all of them and carries none.
  const Slot &st = slot_[sl];
  unsigned total = 0;
  for (unsigned v = 0; v != kCtx; ++v)
    if ((st.warp_mask >> v & 1u) && ctx_[v].valid && ctx_[v].slot == sl) total += pop(seg(v, id));
  if (total != en.counter)
    fail("CTA slot %u barrier %u: counter %u, but %u lanes have arrived", sl, id, en.counter, total);
  hit("syu_init_completes_all");
  br_.m_clr = 1;
  if (en.counter > en.n) hit("syu_init_over");
  complete(sl, id, s.r.warp, true);
  c_next_ = completion(sl, id, true, true, s.r.arrived, s.r.warp, false);
}

// ---------------------------------------------------------- completion --

bool Core::defaultComplete(unsigned sl, unsigned id, unsigned own) const {
  const Slot &st = slot_[sl];
  if (!st.valid) return false;
  bool all = true, any = false;
  for (unsigned v = 0; v != kCtx; ++v) {
    if (!(st.warp_mask >> v & 1u) || !ctx_[v].valid || ctx_[v].slot != sl) continue;
    // syu-inject-early-complete decides as bar-own-warp does, but keeps
    // complete()'s check, which must catch it.
    if ((brk("bar-own-warp") || brk("syu-inject-early-complete")) && v != own) continue;
    all = all && (covered_[v] >> id & 1u);
    any = any || (row_valid_[v] >> id & 1u);
  }
  return all && any;
}

bool Core::ctaLive(unsigned sl) const {
  const Slot &st = slot_[sl];
  for (unsigned v = 0; v != kCtx; ++v)
    if ((st.warp_mask >> v & 1u) && ctx_[v].valid && ctx_[v].slot == sl && ctx_[v].live) return true;
  return false;
}

void Core::complete(unsigned sl, unsigned id, unsigned warp, bool clear) {
  const Slot &st = slot_[sl];
  const unsigned e = entryOf(sl, id);
  // S12: completion iff every live lane arrived (default) -- checked from
  // the arrived lanes, apart from covered.
  if (ent_[e].n == 0)
    for (unsigned v = 0; v != kCtx; ++v) {
      if (!(st.warp_mask >> v & 1u) || !ctx_[v].valid || ctx_[v].slot != sl) continue;
      if (brk("bar-own-warp") && v != warp) continue;
      if ((seg(v, id) | ~ctx_[v].live) != ~0u)
        fail("CTA slot %u barrier %u completes with context %u lanes %08x live and not arrived",
             sl, id, v, ~seg(v, id) & ctx_[v].live);
    }
  if (clear)
    for (unsigned v = 0; v != kCtx; ++v) {
      if (!(st.warp_mask >> v & 1u) || ctx_[v].slot != sl) continue;
      row_valid_[v] &= uint16_t(~(1u << id));
      setCovered(v, id, 0);
    }
  if (clear) {
    ent_[e].counter = 0;
    // P9: a completion drops its entry's pending count, the one cnt adds
    // this cycle and the one M wrote this cycle (a default completion's own).
    if (pend_.v && pend_.e == e) pend_ = Pend();
    if (pend_n_.v && pend_n_.e == e) pend_n_ = Pend();
  }
  ent_[e].parity ^= 1u;
  ++done_[sl][id];
  ++st_.completions;
  if (h_.completed) h_.completed(warp, id);
}

void Core::moveWaiters(const Completion &cm) {
  const Slot &st = slot_[cm.slot];
  for (unsigned v = 0; v != kCtx; ++v) {
    if (!(st.warp_mask >> v & 1u) || !ctx_[v].valid || ctx_[v].slot != cm.slot) continue;
    // S14 (P2): a barrier lane moves at the first phase whose completion
    // flips the parity it recorded; a lane that waits in the next phase,
    // recorded after the flip, differs by parity (no same-cycle exclusion).
    uint32_t m = 0;
    for (unsigned l = 0; l != kLanes; ++l) {
      const LaneWait &w = lw_[v][l];
      if (w.id != cm.id) continue;
      if (w.kind == kWBarrier && cm.first && (brk("syu-bar-no-parity") || (w.expect ^ 1u) == cm.parity))
        m |= 1u << l;
      const unsigned want = brk("phase-parity-invert") ? (cm.parity ^ 1u) : cm.parity;
      if (w.kind == kWPhase && cm.final && w.expect == want) m |= 1u << l;
    }
    if (!m) continue;
    uint32_t bw = 0;
    for (unsigned l = 0; l != kLanes; ++l)
      if ((m >> l & 1u) && lw_[v][l].kind == kWBarrier) bw |= 1u << l;
    if (bw) kthCheck(v, bw, cm.slot, cm.id, cm.k);
    toPending(v, m);
    tail_[v] = {cm.from, true};
  }
}

/// S12 (2), CP-108 (4): a plain wait's lanes, released now, after a
/// default-rule arrive k, are released by completion k: met at once with
/// completion k the last, or parked and moved by completion k.
void Core::kthCheck(unsigned v, uint32_t lanes, unsigned sl, unsigned id, uint64_t done) {
  if ((counted_[sl] >> id & 1u) || exited_[sl] || ent_[entryOf(sl, id)].n != 0) return;
  for (unsigned l = 0; l != kLanes; ++l) {
    if (!(lanes >> l & 1u)) continue;
    const uint64_t k = dflt_k_[v][id][l];
    if (k && done != k)
      fail("context %u lane %u: a wait after arrive %llu at barrier %u is released by completion %llu",
           v, l, (unsigned long long)k, id, (unsigned long long)done);
    if (k) hit("syu_kth_checked");
  }
}

// -------------------------------------------------------------------- C --

void Core::stageC() {
  // S14 (P2): C2's completion moves its waiters now, two cycles after it
  // was applied; C1's moves to C2.
  const Completion cur = c2_;
  c2_ = c1_;
  if (cur.valid) moveWaiters(cur);
  if (kn_.p8) { drainP8(); c1_ = c_next_; c_next_ = Completion(); return; }
  // S14 (P3): the check-set drain applies only in a cycle M completes
  // nothing; C1 takes M's completion first, and the bit waits.
  bool any = false;
  for (unsigned s = 0; s != kSlots; ++s) any = any || check_[s];
  if (c_next_.valid && any) { ++st_.drain_yield; hit("syu_drain_yield"); }
  // syu-drain-no-yield drains as the model did before P3: C1 is one flop,
  // so the drain's completion takes M's place.
  if ((!c_next_.valid || brk("syu-drain-no-yield")) && any) {
    // S5: one check-set (slot, id) a cycle, by find-first.
    for (unsigned s = 0; s != kSlots; ++s) {
      if (!check_[s]) continue;
      const unsigned id = unsigned(__builtin_ctz(check_[s]));
      check_[s] &= uint16_t(~(1u << id));
      st_.check_wait_peak = std::max(st_.check_wait_peak, now_ - check_since_[s][id]);
      hit("syu_check_tested");
      if (slot_[s].valid && !ctaLive(s) && !brk("syu-final-exit-checks")) {
        hit("syu_check_cta_dead");   // the final exit came first: nothing completes (S5a (c))
      } else if (slot_[s].valid && ent_[entryOf(s, id)].n == 0) {
        unsigned w = 0;
        for (unsigned v = 0; v != kCtx; ++v)
          if (slot_[s].warp_mask >> v & 1u) { w = v; break; }
        if (defaultComplete(s, id, w)) {
          complete(s, id, w, true);
          c_next_ = completion(s, id, true, true, now_, w, true);
          hit("syu_complete_by_exit");
        }
      }
      break;
    }
  }
  c1_ = c_next_;
  c_next_ = Completion();
}

Core::DrainTest Core::drainTest(unsigned sl, unsigned id) const {
  DrainTest t;
  t.v = true;
  t.slot = sl;
  t.id = id;
  if (slot_[sl].valid && !ctaLive(sl) && !brk("syu-final-exit-checks")) {
    t.dead = true;   // the final exit came first: nothing completes (S5a (c))
  } else if (slot_[sl].valid && ent_[entryOf(sl, id)].n == 0) {
    for (unsigned v = 0; v != kCtx; ++v)
      if (slot_[sl].warp_mask >> v & 1u) { t.w = v; break; }
    t.comp = defaultComplete(sl, id, t.w);
  }
  return t;
}

// S14 (P8): apply last cycle's test, then test the head, then take a new
// head over the check set as it stands (after this cycle's M and apply),
// leaving out the bit under test. P3 holds at the apply: in a cycle M
// completes, the test and the head wait.
void Core::drainP8() {
  br_.e_mcomp = c_next_.valid;
  br_.dt_ok = dt_.v && (check_[dt_.slot] >> dt_.id & 1u);
  if (dt_.v && c_next_.valid) { ++st_.drain_yield; hit("syu_drain_yield"); }
  if (dt_.v && (!c_next_.valid || brk("syu-drain-no-yield"))) {
    const unsigned sl = dt_.slot, id = dt_.id;
    // An op 0 or op 1 since the head may have cleared the bit: the test is
    // dropped (syu-drain-stale applies it anyway, and must fail).
    if ((check_[sl] >> id & 1u) || brk("syu-drain-stale")) {
      check_[sl] &= uint16_t(~(1u << id));
      st_.check_wait_peak = std::max(st_.check_wait_peak, now_ - check_since_[sl][id]);
      hit("syu_check_tested");
      // The stale test is safe: nothing wrote the slot's row-valid, covered
      // or live since it was taken (D's check hold, and an op clears the bit).
      const DrainTest now = drainTest(sl, id);
      if (!now.same(dt_))
        fail("P8: the drain's test of slot %u id %u is stale at its apply (dead %d comp %d, now %d %d)",
             sl, id, dt_.dead, dt_.comp, now.dead, now.comp);
      if (dt_.dead) {
        hit("syu_check_cta_dead");
      } else if (dt_.comp) {
        complete(sl, id, dt_.w, true);
        c_next_ = completion(sl, id, true, true, now_, dt_.w, true);
        hit("syu_complete_by_exit");
      }
    } else {
      hit("syu_drain_cleared");
    }
    dt_.v = false;
  }
  if (!dt_.v && dh_.v) {
    dt_ = drainTest(dh_.slot, dh_.id);
    dh_.v = false;
  }
  // P12: a bit M set this cycle is a candidate from next cycle
  // (syu-p12-m-wins lets it win at once, and must diverge).
  const bool mwins = brk("syu-p12-m-wins");
  bool late = false;
  if (!dh_.v) {
    for (unsigned sl = 0; sl != kSlots; ++sl) {
      uint16_t b = check_[sl];
      if (dt_.v && dt_.slot == sl) b &= uint16_t(~(1u << dt_.id));
      if (!mwins) {
        late = late || (b & check_new_[sl]);
        b &= uint16_t(~check_new_[sl]);
      }
      if (!b) continue;
      dh_ = DrainHead{true, sl, unsigned(__builtin_ctz(b))};
      break;
    }
    if (!dh_.v && late) hit("syu_drain_p12_late");   // the head waits a cycle for M's bit
  }
  check_new_.fill(0);
}

Core::Completion Core::completion(unsigned sl, unsigned id, bool first, bool final, uint64_t from,
                                  unsigned warp, bool check) const {
  Completion cm;
  cm.valid = true;
  cm.slot = sl;
  cm.id = id;
  cm.parity = ent_[entryOf(sl, id)].parity;   // after complete()'s flip
  cm.first = first;
  cm.final = final;
  cm.from = from;
  cm.warp = warp;
  cm.check = check;
  cm.k = done_[sl][id];
  return cm;
}

void Core::setCheck(unsigned sl, unsigned id) {
  if (!(check_[sl] >> id & 1u)) {
    check_since_[sl][id] = now_;
    if (kn_.p12) check_new_[sl] |= uint16_t(1u << id);
  }
  check_[sl] |= uint16_t(1u << id);
}

// -------------------------------------------------------------------- X --

void Core::stageX() {
  // bar's xhold (front's bench): M busy as X would move. P10's hold, M's
  // count-rule arrive phase writing X's warp's row this cycle, front
  // finds from M's flag and warp (cnt's mcwa, pipe's warp).
  fr_.xhold = m_.valid;
  fr_.mcw_v = kn_.p10 && mcw_ >= 0;
  fr_.mcw_w = uint8_t(mcw_ >= 0 ? mcw_ : 0);
  if (x_.valid && m_.valid) {   // M holds a counted report: X, D and R hold too (S4)
    held_ = true;
    ++st_.d_hold_counted;
    hit("syu_d_hold_counted");
    st_.d_hold_peak = std::max(st_.d_hold_peak, ++hold_run_);
    return;
  }
  if (!x_.valid) return;
  if (kn_.p10 && mcw_ == int(x_.r.warp)) {   // P10: X holds behind M's write to its row
    held_ = true;
    ++st_.x_hold_mcw;
    hit("syu_x_hold_row_write");
    return;
  }
  Stage &s = x_;
  const unsigned c = s.r.warp, id = s.r.id;
  auto rowOf = [&](unsigned a) {
    Row d = s.rd[a];
    if (w_.valid && w_.row == c && w_.arr == a && !brk("no-W-forward")) {
      d = w_.data;
      s.fwd_w = true;
    }
    if (wr_.valid && wr_.row == c && wr_.arr == a) {
      d = wr_.data;
      s.fwd_m = true;
      s.fwd_w = false;
    }
    return d;
  };
  auto segOf = [&](const Row &d, unsigned i) {
    // The completion bypass (S4): a segment whose row-valid is clear now
    // reads as zero, though it was set when D read it.
    const bool rv_now = row_valid_[c] >> i & 1u, rv_d = s.rv_at_d >> i & 1u;
    if (rv_d && !rv_now) hit("syu_completion_bypass");
    const bool rv = brk("no-completion-bypass") ? (rv_now || rv_d) : rv_now;
    return rv ? d[i % kIdsPerArray] : 0u;
  };
  switch (s.r.kind) {
  case kArrive: {
    s.arr = id / kIdsPerArray;
    s.row = rowOf(s.arr);
    s.seg_old = segOf(s.row, id);
    const uint32_t lanes = s.r.issue & s.r.guard;
    const Entry &en = ent_[entryOf(s.r.slot, id)];
    s.seg_new = s.seg_old | lanes;
    s.phases = 0;
    s.k = 0;
    s.kat = false;
    if (en.n != 0) {
      const unsigned p = pop(lanes), need = en.n > en.counter ? en.n - en.counter : 0;
      if (p >= need && need) {
        // The need-th set lane, ascending, completes the phase; each n
        // after it another, and the rest open the next (S4).
        unsigned r = p - need, k = 1;
        while (r >= en.n) { r -= en.n; ++k; }
        s.phases = brk("count-no-split") ? 1 : k;
        s.k = s.phases;
        // P13: k >= 2 phases hold M a fixed p13_hold cycles.
        s.kat = s.k > 1 && kn_.p13 && !brk("syu-kphase-serial");
        if (s.kat) s.phases = kn_.p13_hold;
        s.seg_new = above(lanes, p - r);
      }
    }
    break;
  }
  case kWait:
  case kWaitPhase: {
    const uint32_t wl = brk("guard-false-waits") ? s.r.issue : s.r.issue & s.r.guard;
    if (s.r.kind == kWait) {
      s.arr = id / kIdsPerArray;
      s.row = rowOf(s.arr);
      s.met = wl & ~segOf(s.row, id);   // a clear bit: its phase completed, or never arrived (O-99)
      if (brk("syu-wait-unarrived-parks")) s.met &= ~(wl & ~ever_arrived_[c][id]);
    } else {
      const unsigned par = ent_[entryOf(s.r.slot, id)].parity;
      const uint32_t want = par ? ~0u : 0u;
      const uint32_t match = brk("phase-parity-invert") ? (s.r.aux ^ want) : ~(s.r.aux ^ want);
      s.met = wl & match;
    }
    break;
  }
  case kExit: {
    s.exit_rows[0] = rowOf(0);
    s.exit_rows[1] = rowOf(1);
    for (unsigned i = 0; i != kIds; ++i) {
      const uint32_t v = segOf(s.exit_rows[i / kIdsPerArray], i);
      s.exit_rows[i / kIdsPerArray][i % kIdsPerArray] = v;
    }
    const uint32_t lanes = s.r.issue & s.r.guard;
    s.new_live = brk("bar-no-exit") ? ctx_[c].live : ctx_[c].live & ~lanes;
    break;
  }
  default: break;
  }
  if (s.fwd_m) hit("syu_fwd_m");
  if (s.fwd_w) hit("syu_fwd_w");
  m_ = s;
  m_.phases_done = 0;
  x_ = Stage();
}

// ---------------------------------------------------------------- wakes --

void Core::wakes(const Inputs &in) {
  // D takes one context's wake a cycle from each mask, by find-first (S8).
  if (twake_mask_) {
    const unsigned c = unsigned(__builtin_ctz(twake_mask_));
    twake_mask_ &= ~(1u << c);
    Ctx &x = ctx_[c];
    if (x.valid && !x.killed) {
      uint32_t m = 0;
      if (x.resident)
        for (unsigned l = 0; l != kLanes; ++l)
          if (lw_[c][l].kind == kWTimed) m |= 1u << l;
      if (x.cancel_pending) hit("syu_stale_twake");
      x.timer_live = false;
      if (m) { toPending(c, m); hit("syu_twake_release"); }
      else { x.wake_pending = true; hit("syu_twake_pending"); }
    } else {
      hit("syu_twake_dropped");
    }
  }
  if (mwake_mask_) {
    const unsigned c = unsigned(__builtin_ctz(mwake_mask_));
    mwake_mask_ &= ~(1u << c);
    Ctx &x = ctx_[c];
    if (x.valid && !x.killed) {
      uint32_t m = 0;
      if (x.resident)
        for (unsigned l = 0; l != kLanes; ++l)
          if (lw_[c][l].kind == kWTimed && lw_[c][l].id == 1) m |= 1u << l;
      if (x.resident) x.armed = false;
      if (m) { toPending(c, m); hit("syu_mwake_release"); }
      else { x.wake_pending = true; hit("syu_mwake_pending"); }
      if (x.resident) {
        bool timed = false;
        for (unsigned l = 0; l != kLanes; ++l) timed = timed || lw_[c][l].kind == kWTimed;
        if (!timed && x.timer_live) { x.cancel_pending = true; hit("syu_cancel_at_mwake"); }
      }
    } else {
      hit("syu_mwake_dropped");
    }
  }
  // The pulses land in the ungated masks for D to take next cycle (S10).
  if (in.twake) twake_mask_ |= 1u << (in.twake_id % kCtx);
  if (in.mwake) mwake_mask_ |= 1u << (in.mwake_id % kCtx);
}

// -------------------------------------------------------------------- D --

// The cancel's credit (S8), as ans's flop decides it (S16): a credit past
// those reserved. ans's count lacks a reservation D made last cycle (front's
// take flop brings it a cycle later), so the flop asks for one more credit
// than its count: exact after a cycle D reserved, one short after any other.
bool Core::cancelRoom(const Inputs &in) const {
  const unsigned ans_rsv = cru_reserved_ - unsigned(d_rsv_last_);
  return in.cru_credits > ans_rsv + 1;
}

bool Core::cruNeeds(const Report &r) const {
  return kn_.cru && ((r.kind == kNanowait && r.aux != 0) || r.kind == kMwait);
}

void Core::applyOp(const AllocOp &o) {
  ++st_.ops;
  const unsigned w = o.warp % kCtx, sl = o.slot % kSlots;
  switch (o.op) {
  case kAlloc: {
    Slot &st = slot_[sl];
    if (st.valid) fail("op 1 allocates CTA slot %u, which is live (no op 0 freed it)", sl);
    st = {true, o.base % kEntries, o.count, o.warp_mask};
    check_[sl] = 0;
    counted_[sl] = 0;
    exited_[sl] = false;
    for (unsigned v = 0; v != kCtx; ++v) {
      if (!(o.warp_mask >> v & 1u)) continue;
      Ctx &x = ctx_[v];
      if (x.valid) fail("op 1 takes context %u, which CTA slot %u still holds", v, x.slot);
      const bool tl = x.timer_live;
      if (x.killed) hit("syu_op1_after_kill");
      x = Ctx();
      x.valid = x.resident = true;
      x.slot = sl;
      const unsigned last = o.last_lanes + 1;
      x.live = (v == w && last < kLanes && !brk("bar-full-last")) ? (1u << last) - 1 : ~0u;
      x.timer_live = tl;
      // The old deadline's 0 goes before the new CTA's first wait (S7).
      if (tl) { x.cancel_pending = true; hit("syu_cancel_at_op1"); }
      lw_[v] = {};
      row_valid_[v] = covered_[v] = 0;
      open_mask_[v] = 0;
      ever_arrived_[v] = {};
      dflt_k_[v] = {};
    }
    for (unsigned i = 0; i != o.count && i != kIds; ++i) {
      const unsigned e = (o.base + i) % kEntries;
      // P9: an op 1's entries were a freed CTA's, whose reports all left M
      // before its op 0 did (P1), so no pending count is of them.
      if ((pend_.v && pend_.e == e) || (pend_n_.v && pend_n_.e == e))
        fail("op 1 resets entry %u while a pending count is of it", e);
      ent_[e] = Entry();   // O-88
    }
    hit("syu_op_alloc");
    break;
  }
  case kFree: {
    Slot &st = slot_[sl];
    if (!st.valid) { hit("syu_op_free_idle"); break; }   // idempotent
    for (unsigned v = 0; v != kCtx; ++v) {
      Ctx &x = ctx_[v];
      if (!x.valid || x.slot != sl) continue;
      if (x.pending || x.ready_pending) fail("op 0 frees context %u with answers unsent", v);
      if (open_mask_[v] && !x.killed) fail("op 0 frees context %u with lanes %08x waiting", v, open_mask_[v]);
      // timer-live and cancel-pending stay: op 1's 0 clears the deadline (S7, S9).
      const bool tl = x.timer_live, cp = x.cancel_pending, k = x.killed;
      x = Ctx();
      x.timer_live = tl;
      x.cancel_pending = cp;
      x.killed = k;
      lw_[v] = {};
      row_valid_[v] = covered_[v] = 0;
      open_mask_[v] = 0;
    }
    st = Slot();
    check_[sl] = 0;
    hit("syu_op_free");
    break;
  }
  case kDemote: {
    Ctx &x = ctx_[w];
    if (x.killed) { hit("syu_op2_after_kill"); break; }   // a no-op until op 1 (S9)
    if (!x.valid) { hit("syu_op2_idle"); break; }
    x.resident = false;
    x.held = false;
    bool barphase = false, timed = false;
    uint32_t rewound = x.pending;
    for (unsigned l = 0; l != kLanes; ++l) {
      LaneWait &lw = lw_[w][l];
      if (lw.kind == kWTimed) { timed = true; lw = LaneWait(); rewound |= 1u << l; }   // FET rewinds them (FA-13 (3))
      else if (lw.kind != kWNone) barphase = true;
    }
    open_mask_[w] &= ~rewound;   // the rewind ends those waits; they re-run
    const bool had_pending = x.pending != 0;
    x.pending = 0;
    if (barphase) {
      hit("syu_ready_deferred_op2");
    } else if (timed && !had_pending && !brk("ready-for-timed-only")) {
      hit("syu_ready_none_timed");   // RAU restores on the lead or an mwake (SA-13)
    } else {
      x.ready_pending = true;
      hit("syu_ready_on_op2");
    }
    hit("syu_op_demote");
    break;
  }
  case kRestore: {
    Ctx &x = ctx_[w];
    if (x.killed) { hit("syu_op3_after_kill"); break; }
    if (!x.valid) { hit("syu_op3_idle"); break; }
    x.resident = true;
    x.held = false;
    x.pending = 0;
    x.ready_pending = false;
    lw_[w] = {};
    open_mask_[w] = 0;   // the restored lanes fetch their waits again (AR 470)
    hit("syu_op_restore");
    break;
  }
  default: break;
  }
}

void Core::dIssue(const Report &r) {
  ++st_.reports;
  const unsigned c = r.warp % kCtx;
  const Ctx &x = ctx_[c];
  // S14 (P1): an op 1 for the context in O1 or O2 ends its kill for D.
  if (x.killed && !op1InFlight(c)) { hit("syu_report_killed_dropped"); return; }
  if (!x.valid || !slot_[r.slot % kSlots].valid || x.slot != r.slot) {
    // S12: no report for a context between its op 0 and the next op 1 (AR 561).
    fail("a report (kind %u) for context %u in CTA slot %u, which is not live", r.kind, c, r.slot);
    hit("syu_report_dead_slot");
    return;
  }
  Report in = r;
  // S12's never-happens checks, each with a control that injects the case.
  if (in.kind == kArrive && brk("syu-inject-id-16")) in.id = kIds;
  if (in.kind == kArrive && brk("syu-inject-id-count") && slot_[in.slot].count < kIds)
    in.id = slot_[in.slot].count;
  if (in.id >= kIds) {
    fail("barrier id %u is 16 or more; DEC faults it (FA-28 (2))", in.id);
    return;
  }
  // S5a (i): an id at or past barrier_count faults F-BARRIER at dispatch
  // (O-59), so it never reaches SYU.
  if ((in.kind <= kWaitPhase || in.kind == kInit) && in.id >= slot_[in.slot].count) {
    fail("context %u names barrier %u; its CTA allocated %u (F-BARRIER at dispatch)", c, in.id,
         slot_[in.slot].count);
    return;
  }
  Stage s;
  s.valid = true;
  s.r = in;
  s.r.warp = c;
  s.rd[0] = arr_[0][c];   // the old word: M's write this cycle lands at its end
  s.rd[1] = arr_[1][c];
  s.rv_at_d = row_valid_[c];
  if (cruNeeds(r)) { ++cru_reserved_; tr_.rsv_inc = 1; d_rsv_now_ = true; }
  (kn_.p10 ? r_ : x_) = s;
}

// S5a (j): D holds every report of a CTA slot while that slot has a check
// bit set, so each check is tested against the reports before it, never a
// later one: a final exit (no live lane), or a same-id re-arrive, whose
// arrival the drain's clear would erase. Ops are not held. The report D
// issues reaches X after M applies the one now in M, so an exit or an init
// in M that may set a bit holds D too (the look-ahead of the same rule).
bool Core::checkHold(const Report &r) const {
  if (brk("syu-no-check-hold")) return false;
  if (brk("syu-check-hold-exits-only") && r.kind != kExit) return false;
  const unsigned sl = r.slot % kSlots;
  // S17 (P7): the check set as the cycle starts, so the drain's clear is
  // seen a cycle later, and the look-ahead over fx and bar's M (an exit or
  // n = 0 init in either may set a bit before this report reaches X).
  // syu-check-hold-no-lookahead drops the look-ahead.
  if (!kn_.p7) {   // CCV_SYU_P7=0: the rule before P7, for the cycle comparison only
    if (check_[sl]) return true;
    return m_.valid && m_.r.slot % kSlots == sl &&
           (m_.r.kind == kExit || (m_.r.kind == kInit && (m_.r.aux & kCountMax) == 0));
  }
  if (chk0_ >> sl & 1u) return true;
  if (brk("syu-check-hold-no-lookahead")) return false;
  return (fx0_.v && fx0_.slot == sl) || (m0_.v && m0_.slot == sl) || (r0_.v && r0_.slot == sl);
}

void Core::stageD(const Inputs &) {
  if (kn_.p10 ? r_.valid : x_.valid) return;   // X holds (counted in stageX): D holds, and the queues wait (S7)
  bool took_op = false, took_rpt = false, cru_block = false, check_block = false;
  for (;;) {
    // S17 (P6): a message is taken from arrived + 1 - bnd_rx, at landing
    // behind a flopped receiving end. syu-take-late is P6 off.
    const bool bo = !opq_.empty() && opq_.front().arrived + 1 <= now_ + bndOp();
    const bool bb = !barq_.empty() && barq_.front().arrived + 1 <= now_ + bndBar();
    if (!bo && !bb) break;
    // One ordered stream: arrival order, a report first at a tie (S7); an
    // op passed over at the last take goes first (P11), unless X holds.
    // syu-p11-no-age keeps the tie order for it; syu-p11-reports-first
    // takes every report ahead of an op.
    const bool op_first = bo && op_defer_ && !(kn_.p10 && held_) && !brk("syu-p11-no-age");
    const bool rpt_next = bb && (brk("syu-p11-reports-first") ||
                                 (!op_first && (!bo || barq_.front().arrived <= opq_.front().arrived)));
    if (rpt_next) {
      if (took_rpt) break;
      const Report &r = barq_.front();
      if (cruNeeds(r) && cru_free_ <= 0) { cru_block = true; break; }
      if (checkHold(r)) { check_block = true; break; }
      const Report rr = r;
      barq_.pop_front();
      ++bar_taken_;
      st_.bar_wait_peak = std::max(st_.bar_wait_peak, now_ + bndBar() - (rr.arrived + 1));
      took_rpt = true;
      // S14 (P1): no report of a context reaches D within 2 cycles after an
      // op 1 for it, so front's slot table needs no forward.
      const unsigned c = rr.warp % kCtx;
      if (op1_take_[c] && now_ + 1 - op1_take_[c] <= 2)
        fail("a report of context %u reaches D %llu cycles after an op 1 for it", c,
             (unsigned long long)(now_ + 1 - op1_take_[c]));
      dIssue(rr);
    } else {
      if (took_op) break;
      // P10: an op goes with X, not R. Taken behind a report, it would
      // reach M a cycle ahead of that report (P1: the op applies after it),
      // so it waits for the next take; and none is taken while X holds,
      // since O1 holds with it.
      if (kn_.p10 && ((took_rpt && !brk("syu-p10-op-with-report")) || held_)) break;
      const AllocOp o = opq_.front();
      opq_.pop_front();
      ++op_taken_;
      took_op = true;
      st_.op_wait_peak = std::max(st_.op_wait_peak, op_wait_);
      op_wait_ = 0;
      op_defer_ = false;
      if (o.op == kAlloc)
        for (unsigned v = 0; v != kCtx; ++v)
          if (o.warp_mask >> v & 1u) op1_take_[v] = now_ + 1;
      if (brk("syu-op-at-d")) applyOp(o);   // the model before P1: an op overtakes X and M
      else o1_ = {true, o};
      // S14 (P1): the op applies after the record of a report taken with
      // it, so a report behind an op waits for the next take.
      if (!took_rpt) break;
    }
  }
  // P11: an eligible op D passed over for a report waits a take, and goes
  // first at the next; it never waits more than 4.
  if (took_rpt && !opq_.empty() && opq_.front().arrived + 1 <= now_ + bndOp()) {
    op_defer_ = true;
    if (++op_wait_ > 4) fail("an op waited %llu takes at D behind reports (P11)", (unsigned long long)op_wait_);
  }
  const bool waiting = !barq_.empty() && barq_.front().arrived + 1 <= now_ + bndBar();
  if (waiting && !took_rpt) {
    if (cru_block) { ++st_.d_hold_cru; hit("syu_d_hold_cru"); }
    else if (check_block) { ++st_.d_hold_check; hit("syu_d_hold_check"); }
    else { ++st_.d_hold_op; hit("syu_d_hold_op"); }
    st_.d_hold_peak = std::max(st_.d_hold_peak, ++hold_run_);
    check_run_ = check_block ? check_run_ + 1 : 0;
    st_.d_hold_check_peak = std::max(st_.d_hold_check_peak, check_run_);
  } else if (!held_) {
    hold_run_ = 0;
  }
  if (!(waiting && !took_rpt)) check_run_ = 0;
}

// S14 (P1): O2's op applies at M, after the cycle's other events; O1
// moves to O2 as X moves to M, and holds while X holds.
void Core::stageOp() {
  if (o2_.valid) {
    applyOp(o2_.o);
    o2_ = OpStage();
  }
  if (!held_) {
    o2_ = o1_;
    o1_ = OpStage();
  }
}

bool Core::op1InFlight(unsigned c) const {
  for (const OpStage *o : {&o1_, &o2_})
    if (o->valid && o->o.op == kAlloc && (o->o.warp_mask >> c & 1u)) return true;
  return false;
}

// ----------------------------------------------------------------- kill --

void Core::kill(uint32_t mask, unsigned epoch) {
  // S9: whole CTAs only, ignoring contexts SYU holds nothing for.
  for (unsigned c = 0; c != kCtx; ++c) {
    if (!(mask >> c & 1u) || !ctx_[c].valid) continue;
    const Slot &st = slot_[ctx_[c].slot];
    const uint32_t cta = st.warp_mask & ~mask;
    for (unsigned v = 0; v != kCtx; ++v)
      if ((cta >> v & 1u) && ctx_[v].valid && ctx_[v].slot == ctx_[c].slot)
        fail("the kill takes context %u of CTA slot %u but not context %u", c, ctx_[c].slot, v);
  }
  bool waiters = false, timer = false;
  for (unsigned c = 0; c != kCtx; ++c) {
    if (!(mask >> c & 1u)) continue;
    Ctx &x = ctx_[c];
    if (!x.valid) continue;
    waiters = waiters || waitingLanes(c) || x.pending;
    timer = timer || x.timer_live;
    if (!brk("syu-kill-keeps-pending")) {
      lw_[c] = {};
      x.pending = 0;
      x.ready_pending = false;
      open_mask_[c] = 0;
    }
    x.armed = x.wake_pending = x.held = false;
    x.killed = true;   // timer-live stays, so op 1 sends the 0 (S7)
  }
  if (waiters) hit("syu_kill_with_waiters");
  if (timer) hit("syu_kill_timer_live");
  // Squash the killed contexts' reports, R to M, a held counted one too.
  if (x_.valid && (mask >> x_.r.warp & 1u)) {
    if (cruNeeds(x_.r)) ++rsv_kdec_;
    x_ = Stage();
  }
  if (r_.valid && (mask >> r_.r.warp & 1u)) {
    if (cruNeeds(r_.r)) ++rsv_kdec_;
    r_ = Stage();
  }
  if (m_.valid && (mask >> m_.r.warp & 1u)) {
    if (m_.phases > 1) hit("syu_kill_multiphase");
    if (cruNeeds(m_.r)) ++rsv_kdec_;   // its reservation, which mTimed would have released
    m_ = Stage();
  }
  for (auto it = barq_.begin(); it != barq_.end();)
    if (mask >> (it->warp % kCtx) & 1u) { it = barq_.erase(it); ++bar_taken_; }
    else ++it;
  for (auto it = cru_q_.begin(); it != cru_q_.end();)
    if (mask >> it->warp & 1u) { it = cru_q_.erase(it); if (!brk("syu-no-void-lag")) ++kvoid_now_; }
    else ++it;
  kill_pending_ = true;
  kill_acked_ = false;
  kill_mask_ = mask;
  kill_epoch_ = epoch;
  kill_at_ = now_ - 1;   // the mask's cycle: the bound counts from it (P4)
}

void Core::killCheck() {
  if (!kill_pending_) return;
  bool quiet = !holdsCtx(kill_mask_);
  for (unsigned c = 0; c != kCtx && quiet; ++c)
    if (kill_mask_ >> c & 1u) quiet = last_land_[c] <= now_ && !ctx_[c].pending && !ctx_[c].ready_pending;
  if (brk("syu-kill-ack-late")) quiet = quiet && now_ >= kill_at_ + kKillAckBound + 1;
  if (!quiet) return;
  kill_pending_ = false;
  kill_acked_ = true;
  const uint64_t lat = now_ - kill_at_ + 1;   // the ack is driven next cycle
  st_.kill_ack_max = std::max(st_.kill_ack_max, lat);
  hit("syu_kill_ack");
  if (lat > kKillAckBound)
    fail("kill_ack %llu cycles after the mask, past CCV_SYU_KILL_ACK_BOUND (%u)",
         (unsigned long long)lat, kKillAckBound);
}

// ---------------------------------------------------------------- trace --

void Core::setTrace(std::FILE *f) {
  trace_ = f;
  if (!f) return;
  const uint32_t hdr[3] = {kTraceMagic, kTraceVersion, uint32_t(sizeof(TraceRec))};
  std::fwrite(hdr, sizeof hdr, 1, f);
  tr_last_ = TraceRec();
}

void Core::traceStart(const Inputs &in, const KillQ &kq) {
  TraceRec &t = tr_;
  t = TraceRec();
  t.cycle = now_;
  auto changesCtx = [](unsigned k) { return k == kWait || k == kWaitPhase || k == kNanowait || k == kMwait || k == kArm; };
  if (x_.valid && changesCtx(x_.r.kind)) { t.x_v = 1; t.x_ctx = uint8_t(x_.r.warp); t.x_kind = uint8_t(x_.r.kind); }
  if (m_.valid && changesCtx(m_.r.kind)) {
    const Report &r = m_.r;
    t.m_v = 1; t.m_ctx = uint8_t(r.warp); t.m_kind = uint8_t(r.kind); t.m_id = uint8_t(r.id);
    t.m_held = r.held; t.m_aux_nz = r.aux != 0;
    t.m_parity = (r.kind == kWait) ? uint8_t(ent_[entryOf(r.slot % kSlots, r.id)].parity) : 0;
    t.m_issue = r.issue; t.m_guard = r.guard; t.m_met = m_.met;
    t.m_expect = r.kind == kWaitPhase ? r.aux : 0;
  }
  auto op = [](const OpStage &o, uint8_t &v, uint8_t &k, uint8_t &w, uint8_t &sl, uint32_t &m) {
    if (!o.valid) return;
    v = 1; k = uint8_t(o.o.op); w = uint8_t(o.o.warp % kCtx); sl = uint8_t(o.o.slot % kSlots); m = o.o.warp_mask;
  };
  op(o1_, t.o1_v, t.o1_op, t.o1_warp, t.o1_slot, t.o1_mask);
  op(o2_, t.o2_v, t.o2_op, t.o2_warp, t.o2_slot, t.o2_mask);
  if (c1_.valid) { t.c1_v = 1; t.c1_slot = uint8_t(c1_.slot); }
  if (c2_.valid) {
    t.c2_v = 1; t.c2_slot = uint8_t(c2_.slot); t.c2_id = uint8_t(c2_.id); t.c2_parity = uint8_t(c2_.parity);
    t.c2_first = c2_.first; t.c2_final = c2_.final;
  }
  if (kq.v) { t.kill = 1; t.kill_mask = kq.mask; }   // as the slice reads it (P4)
  if (in.twake) { t.tw_v = 1; t.tw_id = uint8_t(in.twake_id % kCtx); }
  if (in.mwake) { t.mw_v = 1; t.mw_id = uint8_t(in.mwake_id % kCtx); }
  for (unsigned i = 0; i != kChans; ++i) {
    t.can[i] = in.can[i];
    t.land[i] = in.land[i];
    t.e_ok[i] = ends_[i].ok, t.e_cnt[i] = uint8_t(ends_[i].count), t.e_sent[i] = ends_[i].sent;
  }
  t.ends = uint8_t(in.ends | kn_.cru << 1);
  t.x_rsv = x_.valid && cruNeeds(x_.r);
  if (m_.valid) t.m_aux = m_.r.aux;
  // As the cycle starts, before the kill: ans's cxok (q_pre_empty_).
  t.cancel_ok = cru_q_.empty() && !kvoid_last_ && in.can[kCruWait] && cancelRoom(in);
  t.kill_epoch = uint8_t(kq.epoch);
}

void Core::traceEnd() {
  TraceRec &t = tr_;
  for (unsigned c = 0; c != kCtx; ++c) {
    const Ctx &x = ctx_[c];
    t.flags[c] = uint16_t(x.valid | x.resident << 1 | x.held << 2 | x.armed << 3 | x.wake_pending << 4 |
                          x.timer_live << 5 | x.ready_pending << 6 | x.cancel_pending << 7 | x.killed << 8 |
                          (x.slot & 7u) << 9);
    t.pending[c] = x.pending;
    for (unsigned l = 0; l != kLanes; ++l)
      t.lw[c][l] = uint8_t(lw_[c][l].kind | lw_[c][l].id << 2 | lw_[c][l].expect << 6);
  }
  t.rsv = uint8_t(cru_reserved_);
  t.cru_free = cru_free_;
  t.q_n = uint8_t(cru_q_.size());
  if (cru_q_.size() > 8) fail("syu: the cru FIFO holds %zu, past the trace's 8", cru_q_.size());
  for (size_t i = 0; i != cru_q_.size() && i != 8; ++i)
    t.q_warp[i] = uint8_t(cru_q_[i].warp), t.q_val[i] = cru_q_[i].value;
  t.kill_ack = kill_acked_;
  t.kill_pend = kill_pending_;
  t.stage_hold = kill_pending_ && holdsCtx(kill_mask_);
  const bool in_any = t.x_v || t.m_v || t.o1_v || t.o2_v || t.c1_v || t.c2_v || t.kill || t.tw_v || t.mw_v ||
                      t.snd_v[0] || t.snd_v[1] || t.snd_v[2] || t.snd_v[3] || twake_mask_ || mwake_mask_ ||
                      t.pop_v || t.push_v || t.rsv_inc || t.rsv_dec_m || t.rsv_dec_k || t.kill_pend ||
                      t.land[0] || t.land[1] || t.land[2] || t.land[3];
  const bool changed = std::memcmp(t.flags, tr_last_.flags, sizeof t.flags) ||
                       std::memcmp(t.pending, tr_last_.pending, sizeof t.pending) ||
                       std::memcmp(t.lw, tr_last_.lw, sizeof t.lw) ||
                       std::memcmp(t.e_ok, tr_last_.e_ok, sizeof t.e_ok) ||
                       std::memcmp(t.e_cnt, tr_last_.e_cnt, sizeof t.e_cnt) ||
                       std::memcmp(t.e_sent, tr_last_.e_sent, sizeof t.e_sent) ||
                       t.rsv != tr_last_.rsv || t.q_n != tr_last_.q_n || t.kill_ack != tr_last_.kill_ack;
  if (!in_any && !changed) return;
  std::fwrite(&t, sizeof t, 1, trace_);
  tr_last_ = t;
}

// syu_front's trace (S17): the inputs as the cycle starts, before the kill.
void Core::setFrontTrace(std::FILE *f) {
  ftrace_ = f;
  if (!f) return;
  const uint32_t hdr[3] = {kFrontMagic, kFrontVersion, uint32_t(sizeof(FrontRec))};
  std::fwrite(hdr, sizeof hdr, 1, f);
}

void Core::frontStart(const Inputs &in) {
  FrontRec &t = fr_;
  t = FrontRec();
  t.cycle = now_;
  for (const Report &r : barq_) {
    if (r.arrived != now_) continue;
    if (t.bl_v) { t.multi = 1; continue; }
    t.bl_v = 1; t.bl_warp = uint8_t(r.warp); t.bl_slot = uint8_t(r.slot); t.bl_id = uint8_t(r.id);
    t.bl_kind = uint8_t(r.kind); t.bl_held = r.held;
    t.bl_issue = r.issue; t.bl_guard = r.guard; t.bl_aux = r.aux;
  }
  for (const AllocOp &o : opq_) {
    if (o.arrived != now_) continue;
    if (t.ol_v) { t.multi = 1; continue; }
    t.ol_v = 1; t.ol_op = uint8_t(o.op); t.ol_slot = uint8_t(o.slot); t.ol_warp = uint8_t(o.warp);
    t.ol_base = uint8_t(o.base); t.ol_count = uint8_t(o.count); t.ol_last = uint8_t(o.last_lanes);
    t.ol_mask = o.warp_mask;
  }
  if (in.kill) { t.kill = 1; t.kill_mask = in.kill_mask; t.kill_epoch = uint8_t(in.kill_epoch); }
  t.chk0 = chk0_;
  t.m0_v = m0_.v; t.m0_slot = uint8_t(m0_.slot);
  t.cru_free0 = cru_free_;
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].killed) t.killed0 |= 1u << c;
  fr_bar0_ = bar_taken_;
  fr_op0_ = op_taken_;
}

void Core::frontEnd() {
  FrontRec &t = fr_;
  t.fails = fails_;
  if (x_.valid) {
    const Report &r = x_.r;
    t.x_v = 1; t.x_warp = uint8_t(r.warp); t.x_slot = uint8_t(r.slot); t.x_id = uint8_t(r.id);
    t.x_kind = uint8_t(r.kind); t.x_held = r.held; t.x_ent = uint8_t(entryOf(r.slot % kSlots, r.id));
    t.x_issue = r.issue; t.x_guard = r.guard; t.x_aux = r.aux;
  }
  if (r_.valid) {   // P10's R (front's fr)
    const Report &r = r_.r;
    t.r_v = 1; t.r_warp = uint8_t(r.warp); t.r_slot = uint8_t(r.slot); t.r_id = uint8_t(r.id);
    t.r_kind = uint8_t(r.kind); t.r_held = r.held; t.r_ent = uint8_t(entryOf(r.slot % kSlots, r.id));
    t.r_issue = r.issue; t.r_guard = r.guard; t.r_aux = r.aux;
  }
  t.rsv_inc = d_rsv_now_;
  auto op = [](const OpStage &o, uint8_t &v, uint8_t &k, uint8_t &w, uint8_t &sl, uint32_t &m) {
    if (!o.valid) return;
    v = 1; k = uint8_t(o.o.op); w = uint8_t(o.o.warp % kCtx); sl = uint8_t(o.o.slot % kSlots); m = o.o.warp_mask;
  };
  op(o1_, t.o1_v, t.o1_op, t.o1_warp, t.o1_slot, t.o1_mask);
  op(o2_, t.o2_v, t.o2_op, t.o2_warp, t.o2_slot, t.o2_mask);
  if (o2_.valid) { t.o2_base = uint8_t(o2_.o.base); t.o2_count = uint8_t(o2_.o.count); t.o2_last = uint8_t(o2_.o.last_lanes); }
  t.bq_n = uint8_t(barq_.size());
  if (!barq_.empty()) t.bq_head = uint8_t(barq_.front().warp);
  t.oq_n = uint8_t(opq_.size());
  t.bar_rel = uint8_t(bar_taken_ - fr_bar0_);
  t.op_rel = uint8_t(op_taken_ - fr_op0_);
  t.kill_pend = kill_pending_;
  t.fhold = (x_.valid && (kill_mask_ >> x_.r.warp & 1u)) || (r_.valid && (kill_mask_ >> r_.r.warp & 1u));
  t.xa_v = x_.valid && !(kq_.v && (kq_.mask >> x_.r.warp & 1u));
  for (unsigned s = 0; s != kSlots; ++s) {
    t.s_valid[s] = slot_[s].valid; t.s_base[s] = uint8_t(slot_[s].base); t.s_count[s] = uint8_t(slot_[s].count);
  }
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].valid) t.s_ctx[ctx_[c].slot % kSlots] |= 1u << c;
  std::fwrite(&t, sizeof t, 1, ftrace_);
}

// --------------------------------------------------------------- finish --

void Core::finish() {
  for (unsigned c = 0; c != kCtx; ++c)
    if (open_mask_[c] && ctx_[c].valid)
      fail("context %u lanes %08x still wait at the end", c, open_mask_[c]);
}

// ----------------------------------------------------------------- area --

unsigned Core::flopCount() {
  const unsigned row_valid = kCtx * kIds, covered = kCtx * kIds;
  const unsigned context = kCtx * 43;             // S2: valid, slot 3, 6 flags, live 32
  const unsigned lane_wait = kCtx * kLanes * 7;
  const unsigned pending = kCtx * kLanes;
  const unsigned entries = kEntries * 21;
  const unsigned slots = kSlots * 44;
  const unsigned check = kSlots * kIds;
  const unsigned pipe = 1020;                     // S2's provisional pipeline and send flops
  // P10's R: both arrays' read data (2 x 256), rv[w] and live[w] (16 + 32)
  // and the four forward compares (pipe's, provisional until pipe carries
  // them), and front's fr as built (308 flops with its copies).
  const unsigned r_stage = 2 * 256 + 16 + 32 + 4 + 308;
  return row_valid + covered + context + lane_wait + pending + entries + slots + check + pipe + r_stage;
}

unsigned Core::areaRfBits() {
  // A flop is CCV_MACRO_AREA_FLOP_PCT (300) of an RF bit (AR 565); the two
  // arrays are 32 x 256 bits each.
  return flopCount() * 3 + 2 * kCtx * 256;
}

// ------------------------------------------------------------ bar trace --

void Core::setBarTrace(std::FILE *f) {
  btrace_ = f;
  if (!f) return;
  const uint32_t hdr[3] = {kBarMagic, kBarVersion, uint32_t(sizeof(BarRec))};
  std::fwrite(hdr, sizeof hdr, 1, f);
}

// As the cycle starts, after the kill (which voids fx and M) and before M.
void Core::barStart() {
  BarRec &t = br_;
  t = BarRec();
  t.cycle = now_;
  t.r_v = r_.valid;
  t.r_kind = r_.valid ? uint8_t(r_.r.kind) : 0;
  if (r_.valid) { t.r_warp = uint8_t(r_.r.warp); t.r_slot = uint8_t(r_.r.slot % kSlots); }
  // front's queue flop as the cycle starts: a report landed before this
  // cycle (v10, S19; at bnd_rx 1, D takes the one landing from the port).
  if (!barq_.empty() && barq_.front().arrived + 1 <= now_) {
    t.q_ne = 1; t.q_hw = uint8_t(barq_.front().warp);
  }
  t.p_v = pend_.v; t.p_e = uint8_t(pend_.e); t.p_n = uint8_t(pend_.n);
  if (x_.valid) {
    t.fx_v = 1; t.fx_warp = uint8_t(x_.r.warp); t.fx_slot = uint8_t(x_.r.slot % kSlots);
    t.fx_id = uint8_t(x_.r.id % kIds); t.fx_kind = uint8_t(x_.r.kind);
    t.fx_issue = x_.r.issue; t.fx_guard = x_.r.guard; t.fx_aux = uint16_t(x_.r.aux & 0xffffu);
    t.fx_aux32 = x_.r.aux; t.fx_held = x_.r.held;
  }
  t.kin_v = kq_.v; t.kin_mask = kq_.v ? kq_.mask : 0u;
  // front's decode (R1): op 1 its mask, op 0 its slot's contexts (and, for
  // O1, an op 1 to the slot in O2), ops 2 and 3 the warp.
  auto ctxs = [&](unsigned sl) {
    uint32_t m = 0;
    for (unsigned v = 0; v != kCtx; ++v)
      if (ctx_[v].valid && ctx_[v].slot == sl) m |= 1u << v;
    return m;
  };
  auto hitOf = [&](const OpStage &o) -> uint32_t {
    if (!o.valid) return 0;
    switch (o.o.op) {
    case kAlloc: return o.o.warp_mask;
    case kFree: return ctxs(o.o.slot % kSlots);
    default: return 1u << (o.o.warp % kCtx);
    }
  };
  t.o1_hit = hitOf(o1_);
  if (o1_.valid && (o1_.o.op == kFree || o1_.o.op == kAlloc)) t.o1_k = uint8_t(o1_.o.op == kFree ? 1 : 2);
  if (o1_.valid) {
    t.o1_slot = uint8_t(o1_.o.slot % kSlots); t.o1_base = uint8_t(o1_.o.base % kEntries);
    t.o1_count = uint8_t(o1_.o.count);
  }
  for (const Report &r : barq_)
    if (r.arrived == now_) { t.b_land = 1; t.b_warp = uint8_t(r.warp); }
  if (o1_.valid && o1_.o.op == kFree && o2_.valid && o2_.o.op == kAlloc && o2_.o.slot % kSlots == o1_.o.slot % kSlots)
    t.o1_hit |= o2_.o.warp_mask;
  if (o2_.valid) {
    t.o2_v = 1; t.o2_op = uint8_t(o2_.o.op); t.o2_warp = uint8_t(o2_.o.warp % kCtx);
    t.o2_last = uint8_t(o2_.o.last_lanes); t.o2_hit = hitOf(o2_);
    t.o2_slot = uint8_t(o2_.o.slot % kSlots); t.o2_base = uint8_t(o2_.o.base % kEntries);
    t.o2_count = uint8_t(o2_.o.count); t.o2_mask = o2_.o.warp_mask;
  }
  if (m_.valid) {
    t.m_v = 1; t.m_arr = m_.r.kind == kArrive; t.m_ext = m_.r.kind == kExit;
    t.m_warp = uint8_t(m_.r.warp); t.m_slot = uint8_t(m_.r.slot % kSlots); t.m_id = uint8_t(m_.r.id % kIds);
    if (m_.r.kind == kExit) t.m_lanes = m_.r.issue & m_.r.guard;
    // The final phase may be next: exact while M holds, and at M's first
    // cycle any arrive of two phases or more (cnt flops it from X's p and
    // need alone, S18's split; a lead, so wide is safe).
    t.m_nxf = m_.r.kind == kArrive && m_.phases > 1 &&
              (m_.phases_done == 0 || m_.phases == m_.phases_done + 2);
    t.m_kind = uint8_t(m_.r.kind);
    t.m_held = m_.r.held; t.m_aux = m_.r.aux; t.m_issue = m_.r.issue; t.m_guard = m_.r.guard;
    t.m_met = m_.met;
    t.m_par = m_.r.kind == kWait ? uint8_t(ent_[entryOf(m_.r.slot % kSlots, m_.r.id)].parity) : 0;
    if (m_.r.kind == kArrive) {
      t.m_new = uint8_t(pop(m_.r.issue & m_.r.guard & ~m_.seg_old));
      const unsigned sl = m_.r.slot % kSlots, id = m_.r.id % kIds;
      bool cpo = true, rvo = false;
      for (unsigned v = 0; v != kCtx; ++v) {
        if (v == m_.r.warp || !(slot_[sl].warp_mask >> v & 1u) || !ctx_[v].valid || ctx_[v].slot != sl) continue;
        cpo = cpo && (covered_[v] >> id & 1u);
        rvo = rvo || (row_valid_[v] >> id & 1u);
      }
      t.m_cpo = cpo; t.m_rvo = rvo;
      // cnt's remainder after this cycle's phase (S18's split): the
      // final's lanes left over, plus n for each phase after this one.
      const unsigned n = ent_[entryOf(sl, id)].n;
      // P13: a k-phase report holds its whole remainder, (k - 1) n + r,
      // until its final cycle, which holds r (cnt divides it meanwhile).
      if (n && m_.phases && m_.kat)
        t.m_rem = uint8_t(pop(m_.seg_new) + (m_.phases_done + 1 < m_.phases ? (m_.k - 1) * n : 0));
      else if (n && m_.phases)
        t.m_rem = uint8_t(pop(m_.seg_new) + (m_.phases - m_.phases_done - 1) * n);
    }
  }
  for (unsigned sl = 0; sl != kSlots; ++sl) {
    t.s_valid[sl] = slot_[sl].valid;
    t.s_mask[sl] = slot_[sl].valid ? slot_[sl].warp_mask : 0u;
    t.s_base[sl] = uint8_t(slot_[sl].base);
    t.s_count[sl] = uint8_t(slot_[sl].count);
  }
  if (dt_.v) { t.dt_v = 1; t.dt_slot = uint8_t(dt_.slot); t.dt_id = uint8_t(dt_.id); }
  auto crec = [](const Completion &c, uint8_t &v, uint8_t &sl, uint8_t &id, uint8_t &par, uint8_t &fi, uint8_t &fn) {
    if (!c.valid) return;
    v = 1; sl = uint8_t(c.slot); id = uint8_t(c.id); par = uint8_t(c.parity); fi = c.first; fn = c.final;
  };
  crec(c1_, t.c1_v, t.c1_slot, t.c1_id, t.c1_par, t.c1_first, t.c1_final);
  crec(c2_, t.c2_v, t.c2_slot, t.c2_id, t.c2_par, t.c2_first, t.c2_final);
  if (dh_.v) {
    t.dh_v = 1; t.dh_slot = uint8_t(dh_.slot); t.dh_id = uint8_t(dh_.id);
    t.dh_n0 = ent_[entryOf(dh_.slot, dh_.id)].n == 0;
  }
}

void Core::barEnd() {
  BarRec &t = br_;
  t.fails = fails_;
  t.e_dtv = dt_.v;
  t.e_dtc = dt_.v && dt_.comp && !dt_.dead;
  t.e_dtd = dt_.v && dt_.dead;
  for (unsigned c = 0; c != kCtx; ++c) {
    t.rv[c] = row_valid_[c];
    t.cov[c] = covered_[c];
    t.live[c] = ctx_[c].live;
  }
  t.e_xhold = fr_.xhold;
  t.m_cw = fr_.mcw_v;
  for (unsigned e = 0; e != kEntries; ++e) {
    t.n[e] = uint16_t(ent_[e].n); t.counter[e] = uint16_t(ent_[e].counter); t.parity[e] = uint8_t(ent_[e].parity);
  }
  for (unsigned sl = 0; sl != kSlots; ++sl) t.check[sl] = check_[sl];
  t.e_bqn = uint8_t(barq_.size());
  if (wr_.valid) {
    t.w_v = 1; t.w_row = uint8_t(wr_.row); t.w_arr = uint8_t(wr_.arr);
    for (unsigned i = 0; i != kIdsPerArray; ++i) t.w_data[i] = wr_.data[i];
  }
  std::fwrite(&t, sizeof t, 1, btrace_);
}

} // namespace syu
} // namespace ccv
