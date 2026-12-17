//===-- fet_core.cpp - FET's cycle model, slices 1 and 2 ------------------===//
//
// One step is one cycle, in this order, each stage reading the flops of the
// cycle before (deferred writes land at the end of the step):
//   U      sends what D issued last cycle (ccv_fet_dec_instr leaves from U's
//          flops at its end), and the ifill and walk requests flopped last
//          cycle.
//   merge  U widens a group whose D stopped at the merge PC last cycle.
//   tree   the min-PC tree over this cycle's flops, registered at its end
//          (F14 (5)): P and D read last cycle's.
//   fill   a fill in its receiver flop: half 0 and the tags at t+1 (the
//          requesting slots load their line buffer and queue then), half 1
//          at t+2 (F2, F14 (8)).
//   land   what landed now: launch (P at t+1), redirect (applied at t+1),
//          fill (victim chosen now), walk (entry written at t+1).
//   t+1    each redirect that landed last cycle: queue, A and D emptied, the
//          checkpoint read, new lane PCs, the pick (F6); A runs at t+2.
//   P      a stream starts where one is due.
//   D      up to two instructions from the queue head, through the gate.
//   A      a chunk from the line buffer, or a line-buffer miss to A1.
//   A1     one grant of the I-cache port: tags and ITLB.
//   end    the epoch, credit, checkpoint-free and release flops take what
//          landed; the tree registers.
//===----------------------------------------------------------------------===//
#include "fet_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>

namespace ccv {
namespace fet {

const char *stallName(Stall s) {
  static const char *const n[] = {"issued", "idle", "kill_mig", "redirect", "switch", "jump",
                                  "no_group", "held_ahead", "port_lost", "ic_read", "ic_miss",
                                  "itlb_walk", "decq_credits", "link_credits", "ckpt_full",
                                  "fault_stop", "branch_hold", "row_hold"};
  return n[unsigned(s)];
}

Core::Core(const Cfg &cfg) : cfg_(cfg) {
  slot_.resize(cfg_.slots);
  for (Slot &x : slot_) x.lb.assign(cfg_.line, 0);
  epoch_.assign(cfg_.warps, 0);
  ic_.assign(cfg_.icache_sets, std::vector<Way>(cfg_.icache_ways));
  plru_.assign(cfg_.icache_sets, 0);
  itlb_.resize(cfg_.itlb_entries);
  fill_.resize(cfg_.fill_ids);
}

void Core::fail(const char *fmt, ...) const {
  char buf[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(buf, sizeof buf, fmt, ap);
  va_end(ap);
  if (on_fail) on_fail(buf);
}

uint32_t Core::ckptLive(unsigned s) const {
  uint32_t m = 0;
  for (unsigned c = 0; c != cfg_.ckpts; ++c)
    if (slot_[s].ck[c].live) m |= 1u << c;
  return m;
}

bool Core::busy() const {
  for (const Slot &x : slot_)
    if (!x.u.empty() || (x.active && x.live && !x.q.empty())) return true;
  for (const FillT &f : fill_)
    if (f.busy) return true;
  return walk_.busy || landed_.has_value() || ifill_out_next_ || itlb_out_next_;
}

unsigned Core::setOf(uint64_t pa_line) const {
  return unsigned(pa_line / cfg_.line % cfg_.icache_sets);
}

// ---- The cycle --------------------------------------------------------------

void Core::step(uint64_t now, const In &in, Out &out) {
  now_ = now;
  out.clear();

  // U: what D issued last cycle leaves now; so do the flopped requests.
  for (Slot &x : slot_) {
    for (InstrOut &i : x.u) out.instrs.push_back(i);
    x.u.clear();
  }
  if (ifill_out_next_) { out.ifill = ifill_out_next_; ifill_out_next_.reset(); }
  if (itlb_out_next_) { out.itlb = itlb_out_next_; itlb_out_next_.reset(); }

  fillWrite();

  // U at d+1 of a merge (FI-6 (3)): the group widens to the eligible lanes
  // at the merge PC; D issues its instruction at d+2.
  for (Slot &x : slot_) {
    if (!x.active || !x.merge_wait) continue;
    x.merge_wait = false;
    if (!x.stream) continue;
    const uint32_t el = eligible(x);
    uint32_t add = 0;
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if ((el >> l & 1u) && !(x.group >> l & 1u) && x.pc[l] == x.merge_pc) add |= 1u << l;
    if (!add) { bin("merge_none"); continue; }   // the lanes left meanwhile: no bubble
    x.group |= add;
    x.merge_bubble = true;
    if (brk("merge-free")) {   // the control: D issues the merge PC now, the register ignored
      x.merge_bubble = false;
      x.tree_merge = UINT64_MAX;
    }
    bin("merge");
    bin("merge_lanes", unsigned(__builtin_popcount(add)));
  }
  // brk release-early: a release seen by this cycle's tree, a cycle early.
  if (brk("release-early"))
    for (const ReleaseIn &r : in.releases) release(r);
  // The tree over this cycle's flops, registered at the end of the cycle.
  std::vector<Tree> trees(cfg_.slots);
  for (unsigned s = 0; s != cfg_.slots; ++s) trees[s] = tree(slot_[s]);

  // What landed now (F13's same-cycle order: redirect before launch).
  if (in.redirect) {
    const RedirectIn &r = *in.redirect;
    if (r.epoch_only || r.rewind)
      fail("fet: an epoch notice or rewind beat for warp %u: demotion and kill are slice 3", r.warp);
    else if (r.tier1 >= cfg_.slots || !slot_[r.tier1].active || slot_[r.tier1].warp != r.warp)
      fail("fet: a redirect for warp %u on tier-1 slot %u, which does not hold it", r.warp, r.tier1);
    else {
      Slot &x = slot_[r.tier1];
      if (x.redirect) fail("fet: two redirects for slot %u in consecutive cycles", r.tier1);
      x.redirect = r;
      x.redirect_at = now;
      // brk epoch-early: the epoch flop written as the redirect lands, so D
      // at t would stamp the new epoch on an instruction of the old path.
      if (brk("epoch-early")) epoch_[r.warp % cfg_.warps] = r.epoch;
    }
  }
  if (in.launch) launch(*in.launch);
  if (in.fill) fillLanded(*in.fill);
  if (in.itlb_refill) {
    if (!walk_.busy) {
      fail("fet: an ITLB refill with no walk outstanding");
    } else {
      // Written at t+1, so an A1 reads it from t+2 (F14 (8)); round-robin.
      Tlb &e = itlb_[itlb_rr_];
      itlb_rr_ = (itlb_rr_ + 1) % cfg_.itlb_entries;
      e.valid = true;
      e.asid = walk_.asid;
      e.vpn = walk_.vpn;
      e.ppn = *in.itlb_refill;
      walk_.busy = false;
      walk_done_at_ = now + 2;
      for (Slot &x : slot_)
        if (x.miss == Miss::Itlb) x.prio = true;   // priority (2), with a redirect's first
    }
  }
  // A decode-queue credit return that lands at t is counted by D at t
  // (F15 (14) (b), FET tab rev 118); a ckpt_free waits for the end of t.
  credit_in_ = in.credits;
  for (const CreditIn &c : credit_in_) {
    if (c.tier1 >= cfg_.slots) { fail("fet: a credit return for tier-1 slot %u", c.tier1); continue; }
    Slot &x = slot_[c.tier1];
    if (!x.active) continue;   // the slot's warp left; its credits go with it
    x.credits += int(c.count);
    if (x.credits > cfg_.decq_max)
      fail("fet: tier-1 slot %u's credits return to %d, over its share %d", c.tier1, x.credits,
           cfg_.decq_max);
    if (c.released) {
      // The held wait released: held-ahead clears, in the live checkpoints
      // too (F15 (21) (d)), so no redirect restores a hold already let go.
      x.held = false;
      for (unsigned k = 0; k != cfg_.ckpts; ++k) x.ck[k].held = false;
    }
  }
  pending_link_ = in.link_free;
  free_in_ = in.ckpt_free.value_or(0);

  // t+1 of a redirect that landed last cycle.
  for (unsigned s = 0; s != cfg_.slots; ++s)
    if (slot_[s].redirect && slot_[s].redirect_at + 1 == now) applyRedirect(s);

  // P: a stream due to start, or a slot with none that may pick again.
  for (Slot &x : slot_) {
    if (!x.active || x.stream) continue;
    if (x.pick_at <= now && pickGroup(x)) {
      x.pick_at = UINT64_MAX;
      x.a_go = now + 1;
    }
  }

  // D, then A from the occupancy registered at the start of the cycle.
  std::vector<size_t> occ(cfg_.slots);
  for (unsigned s = 0; s != cfg_.slots; ++s) occ[s] = slot_[s].q.size();
  for (unsigned s = 0; s != cfg_.slots; ++s) decode(s, out);
  for (unsigned s = 0; s != cfg_.slots; ++s) access(s, occ[s]);
  arbitrate();

  // A3: I-cache chunks enter the queue, visible to D next cycle.
  for (Slot &x : slot_)
    while (!x.inflight.empty() && x.inflight.front().vis == now + 1) {
      const Chunk c = x.inflight.front();
      x.inflight.erase(x.inflight.begin());
      pushChunk(x, c.va, c.data.data(), now + 1);
    }

  // End of the cycle: the flops take what landed at t.
  if (in.redirect && !(in.redirect->epoch_only || in.redirect->rewind))
    epoch_[in.redirect->warp % cfg_.warps] = in.redirect->epoch;
  for (unsigned b = 0; b != cfg_.slots * cfg_.ckpts && free_in_; ++b) {
    if (!(free_in_ >> b & 1u)) continue;
    Slot &x = slot_[b / cfg_.ckpts];
    const unsigned c = b % cfg_.ckpts;
    if (!x.ck[c].live) {   // V-46: a free for a checkpoint not live, no exception
      fail("fet: a free for tier-1 slot %u checkpoint %u, which is not live", b / cfg_.ckpts, c);
      continue;
    }
    bin("br_resolve_cycles", now - x.ck[c].taken_at);
    freeCkpt(x, c);
    bin("ckpt_free");
  }
  // SYU's releases, flopped at the end of t: the tree reads them at t+1 and
  // P can pick their lanes at t+2 (F14 (5)).
  if (!brk("release-early"))
    for (const ReleaseIn &r : in.releases) release(r);
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    slot_[s].tree_lane = trees[s].lane;
    slot_[s].tree_merge = trees[s].merge;
  }
}

Core::Tree Core::tree(const Slot &x) const {
  Tree t;
  if (!x.active) return t;
  const uint32_t el = eligible(x);
  uint64_t lo = UINT64_MAX;
  for (unsigned l = 0; l != cfg_.lanes; ++l) {
    if (!(el >> l & 1u)) continue;
    if (x.pc[l] < lo) { lo = x.pc[l]; t.lane = int(l); }
    if (x.stream && !(x.group >> l & 1u)) t.merge = std::min(t.merge, x.pc[l]);
  }
  return t;
}

void Core::release(const ReleaseIn &r) {
  int s = -1;
  for (unsigned k = 0; k != cfg_.slots; ++k)
    if (slot_[k].active && slot_[k].warp == r.warp) s = int(k);
  if (s < 0) {
    fail("fet: a SYU release for warp %u, which holds no tier-1 slot: migration is slice 3", r.warp);
    return;
  }
  Slot &x = slot_[unsigned(s)];
  // A release for lanes not waiting is dropped (F8).
  if (r.lanes & ~x.waiting) bin("release_stray");
  const uint32_t m = r.lanes & x.waiting;
  if (!m) return;
  x.waiting &= ~m;
  x.timed &= ~m;
  // Every live checkpoint too, so no later redirect parks them again.
  if (!brk("release-ckpt-skip"))
    for (unsigned c = 0; c != cfg_.ckpts; ++c)
      if (x.ck[c].live) { x.ck[c].waiting &= ~m; x.ck[c].timed &= ~m; }
  bin("release");
}

// ---- Launch and redirect ------------------------------------------------------

void Core::launch(const LaunchIn &l) {
  if (l.tier1 >= cfg_.slots) { fail("fet: a launch into tier-1 slot %u", l.tier1); return; }
  Slot &x = slot_[l.tier1];
  // CCV_LAT_FET_SLOT_SLACK: the old warp's last free and credit landed first.
  if (x.active && ckptLive(l.tier1))
    fail("fet: warp %u launches into slot %u with checkpoints %x of warp %u still live", l.warp,
         l.tier1, ckptLive(l.tier1), x.warp);
  const bool gen = !x.gen;
  std::vector<uint8_t> lb = std::move(x.lb);
  x = Slot();
  x.lb = std::move(lb);
  x.gen = gen;
  x.active = true;
  x.warp = l.warp;
  x.asid = l.asid;
  x.code_bounds = l.code_bounds;
  x.live = l.live;
  for (unsigned i = 0; i != cfg_.lanes; ++i) x.pc[i] = l.start_pc;
  x.credits = cfg_.decq_max;   // F8: reset at launch
  // Every lane is at start_pc, so P needs no tree: it runs at t+1 (F12).
  x.pick_at = now_ + 1;
  x.pick_all = true;
  x.start_cause = Stall::Redirect;   // counted with the redirect's bubble
  bin("launch");
}

void Core::applyRedirect(unsigned s) {
  Slot &x = slot_[s];
  const RedirectIn r = *x.redirect;
  x.redirect.reset();
  if (r.ckpt >= cfg_.ckpts || !x.ck[r.ckpt].live) {
    fail("fet: warp %u's redirect names checkpoint %u, which is not live", r.warp, r.ckpt);
    return;
  }
  const Ckpt &c = x.ck[r.ckpt];
  if (r.taken & ~c.group)
    fail("fet: warp %u's redirect takes lanes %08x outside its branch's group %08x", r.warp,
         r.taken, c.group);
  // The checkpoint restores the full F4 state as of the branch: lane PCs,
  // live, waiting (as releases since have cleared it), timed, long,
  // stopped, the fairness state, held-ahead (TI-27). The branch's group
  // splits by taken; every other lane keeps its checkpointed PC.
  x.pc = c.pc;
  x.live = c.live_mask;
  x.waiting = c.waiting;
  x.timed = c.timed;
  x.longw = c.longw;
  x.stopped = c.stopped;
  x.ptr = c.ptr;
  x.cnt = c.cnt;
  x.since = c.since;
  x.held = c.held;
  x.ahead = c.ahead;
  const uint64_t fall = r.stay ? c.br_pc : c.br_next;
  for (unsigned l = 0; l != cfg_.lanes; ++l)
    if (c.group >> l & 1u) x.pc[l] = r.taken >> l & 1u ? r.target : fall;
  bin("br_resolve_cycles", now_ - c.taken_at);
  bin(c.kind == Kind::Ret ? "redirect_ret" : c.kind == Kind::Jump ? "redirect_jump" : "redirect_branch");
  // A redirect to c frees c and every checkpoint younger (F14 (7)), written
  // at the end of t+1, which this cycle's D cannot see: it issues nothing.
  const uint8_t y = x.younger[r.ckpt];
  const uint32_t bgroup = c.group;
  freeCkpt(x, r.ckpt);
  for (unsigned k = 0; k != cfg_.ckpts; ++k)
    if (y >> k & 1u) freeCkpt(x, k);
  // The queue, A and D empty; what U sends now left anyway (F6).
  if (x.stream) bin("stream_len", x.stream_len);
  discardStream(x);
  x.merge_wait = x.merge_bubble = false;
  x.pick_all = false;
  x.hold_ck = -1;
  x.miss = Miss::None;
  x.prio = true;   // the redirected slot's first request: priority (2)
  x.start_cause = Stall::Redirect;
  // The redirect pick at t+1, without the tree (F6): the lower of the target
  // and the fall-through (or the stay PC), of the sides that have lanes;
  // the fairness override at its limit beats it (F14 (6)). P is now, A at
  // t+2.
  const uint32_t el = eligible(x);
  const bool has_t = (bgroup & r.taken & el) != 0, has_f = (bgroup & ~r.taken & el) != 0;
  bool picked = false;
  if (fairNow(x)) {
    picked = pickGroup(x);   // P's own rule, the override first
  } else if (has_t || has_f) {
    uint64_t pc = has_t && has_f ? std::min(r.target, fall) : has_t ? r.target : fall;
    if (brk("redirect-target") && has_t) pc = r.target;
    uint32_t g = 0;
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if ((el >> l & 1u) && x.pc[l] == pc) g |= 1u << l;
    startAt(x, pc, g);
    picked = true;
  }
  if (!picked) {
    x.pick_at = now_ + 1;   // nothing to pick now: P re-evaluates from the tree
  } else {
    x.a_go = brk("redirect-early") ? now_ : now_ + 1;
  }
}

unsigned Core::laneR(const Slot &x) const {
  const uint32_t el = eligible(x);
  unsigned r = x.ptr % cfg_.lanes;
  for (unsigned k = 0; k != cfg_.lanes && !(el >> r & 1u); ++k) r = (r + 1) % cfg_.lanes;
  return r;
}

unsigned Core::fairAt() const {
  if (!cfg_.fair_n || brk("fair-off")) return UINT32_MAX;
  // ccv-sim's count (F15 (19)): the pick that would bring the counter to N
  // is r's, after N - 1 picks without r.
  return cfg_.fair_ccv_sim ? cfg_.fair_n - 1 : cfg_.fair_n;
}

bool Core::fairNow(const Slot &x) const {
  return eligible(x) && x.cnt >= fairAt();
}

bool Core::fairDue(const Slot &x) const {
  return fairNow(x) && !(x.group >> laneR(x) & 1u);
}

void Core::startAt(Slot &x, uint64_t pc, uint32_t g) {
  if (!g) fail("fet: warp %u's pick at %llx names no lane", x.warp, (unsigned long long)pc);
  x.stream = true;
  x.group = g;
  x.dpc = pc;
  x.a_next = pc / cfg_.chunk * cfg_.chunk;
  x.head_skip = unsigned(pc % cfg_.chunk);
  x.q.clear();
  x.inflight.clear();
  x.miss = Miss::None;
  x.stream_len = 0;
  x.merge_wait = x.merge_bubble = false;
  bin("stream");
}

/// P (F1, F14 (5)): lane r's group once the fairness counter is at its
/// limit; else the group of the lane the registered tree names. A launch
/// needs no tree: every lane is at start_pc (F12). A tree lane no longer
/// eligible (a ret's stop or a park since it registered) is stale: P waits
/// a cycle for the tree to catch up (F15 (21) (b)). No eligible lane: P
/// re-evaluates every cycle.
bool Core::pickGroup(Slot &x) {
  const uint32_t el = eligible(x);
  if (!el) return false;
  uint64_t pc = UINT64_MAX;
  uint32_t from = el;
  if (fairNow(x)) {
    pc = x.pc[laneR(x)];
    bin("fair_pick");
  } else if (x.pick_all) {
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if (el >> l & 1u) pc = std::min(pc, x.pc[l]);
  } else {
    const int t = x.tree_lane;
    if (t < 0) return false;
    if (!(el >> t & 1u)) {
      bin("p_stale");
      if (!brk("stale-pick")) return false;
      from = x.live;   // the control: the stale lane's group, eligible or not
    }
    pc = x.pc[unsigned(t)];
  }
  uint32_t g = 0;
  for (unsigned l = 0; l != cfg_.lanes; ++l)
    if ((from >> l & 1u) && x.pc[l] == pc) g |= 1u << l;
  x.pick_all = false;
  startAt(x, pc, g);
  return true;
}

void Core::endStream(Slot &x) {
  bin("stream_len", x.stream_len);
  discardStream(x);
}

void Core::discardStream(Slot &x) {
  x.stream = false;
  x.q.clear();
  x.inflight.clear();
  x.pick_at = UINT64_MAX;
}

// ---- D: length, predecode and the issue gate --------------------------------

int Core::allocCkpt(Slot &x) {
  for (unsigned c = 0; c != cfg_.ckpts; ++c)
    if (!x.ck[c].live) return int(c);
  return brk("ckpt-over") ? int(cfg_.ckpts - 1) : -1;
}

void Core::freeCkpt(Slot &x, unsigned c) {
  x.ck[c].live = false;
  x.younger[c] = 0;
  for (unsigned k = 0; k != cfg_.ckpts; ++k) x.younger[k] &= uint8_t(~(1u << c));
  if (x.hold_ck == int(c)) x.hold_ck = -1;
}

bool Core::branchLive(const Slot &x) const {
  for (unsigned k = 0; k != cfg_.ckpts; ++k)
    if (x.ck[k].live && x.ck[k].kind == Kind::Branch) return true;
  return false;
}

/// F1's pick bookkeeping for one issued instruction (a pick): lane r is
/// the first eligible lane at or after the pointer; a pick holding r
/// restarts the counter and moves the pointer past r, any other counts one.
/// F13's bound, checked here: every eligible lane's group issues within
/// lanes x N of the warp's picks.
void Core::countPick(Slot &x) {
  const uint32_t el = eligible(x);
  if (!el) return;
  const unsigned r = laneR(x);
  if (x.group >> r & 1u) {
    x.cnt = 0;
    x.ptr = (r + 1) % cfg_.lanes;
  } else if (x.cnt < cfg_.fair_n) {
    ++x.cnt;   // saturates at N (CCV_W_FAIR_CNT)
  }
  const uint32_t bound = cfg_.lanes * cfg_.fair_n;
  for (unsigned l = 0; l != cfg_.lanes; ++l) {
    if (!(el >> l & 1u) || (x.group >> l & 1u)) { x.since[l] = 0; continue; }
    if (++x.since[l] == bound + 1 && cfg_.fair_n)
      fail("fet: warp %u's lane %u has gone %u picks without its group issuing (bound %u = lanes x N)",
           x.warp, l, bound + 1, bound);
  }
}

void Core::decode(unsigned s, Out &) {
  Slot &x = slot_[s];
  Stall why = Stall::Idle;
  unsigned issued = 0;
  auto done = [&] {
    if (!x.active) return;
    const Stall st = issued ? Stall::Issued : why;
    x.last = st;
    ++stall_count_[unsigned(st)];
  };
  if (!x.active) return;
  if (!x.stream) {
    why = x.live ? Stall::NoGroup : Stall::Idle;
    return done();
  }
  if (x.merge_bubble) {   // U widens the group this cycle (FI-6 (3))
    x.merge_bubble = false;
    bin("merge_bubble");
    why = Stall::Switch;
    return done();
  }
  if (x.hold_ck >= 0) {
    bin("hold_branch_cycles");
    why = Stall::BranchHold;
    return done();
  }
  // The min-PC trigger (F1, F14 (4)), from the registered tree: its lane is
  // outside the group. D at d still issues; P runs at d+1. It acts only in
  // a cycle this stream's D issues (F15 (21) (e)), so every stream P starts
  // issues before the tree can take the warp back.
  const bool sw = x.tree_lane >= 0 && !(x.group >> unsigned(x.tree_lane) & 1u) && !brk("switch-off");
  bool ended = false;   // the stream stopped in the loop (ret, exit, a park)
  for (unsigned i = 0; i != cfg_.per_warp; ++i) {
    // The fairness override at its limit, r outside the group: D stops.
    if (fairDue(x)) { why = Stall::Switch; break; }
    // The instruction at the head must be in the queue, every byte visible.
    auto vis = [&](size_t n) {
      if (x.q.size() < n) return false;
      for (size_t k = 0; k != n; ++k)
        if (x.q[k].vis > now_) return false;
      return true;
    };
    if (!vis(2)) { why = x.start_cause != Stall::Idle ? x.start_cause : missStall(x); break; }
    const unsigned len = lengthOf(uint16_t(x.q[0].b | x.q[1].b << 8));
    if (!vis(len)) { why = x.start_cause != Stall::Idle ? x.start_cause : missStall(x); break; }
    // A merge (FI-6 (3)): D ends issue before the instruction at the
    // registered merge PC; U widens the group at d+1.
    if (x.dpc == x.tree_merge) {
      x.merge_wait = true;
      x.merge_pc = x.dpc;
      why = Stall::Switch;
      break;
    }
    uint64_t w = 0;
    for (unsigned k = 0; k != len; ++k) w |= uint64_t(x.q[k].b) << (8 * k);
    const Pre p = predecode(w, cfg_.brk.c_str());
    // F15 (15)'s interim mode: past a live unresolved guarded branch, only
    // the rows the stubs carry issue; any other holds. brk wp-row-skip: no
    // hold (the assertion below must catch it).
    const bool row_held = cfg_.row_ok && branchLive(x) && !cfg_.row_ok(w, len);
    if (row_held && !brk("wp-row-skip")) { bin("wp_row_hold"); why = Stall::RowHold; break; }
    // The issue gate (F1), every term registered.
    // (1) Credits cover the slots (TI-46 (b)); an oversize instruction
    // borrows only from full credits; a held warp goes at most r past its
    // wait and never borrows.
    const int n = int(p.slots);
    const bool full = x.credits >= cfg_.decq_max;
    bool ok = x.held ? x.ahead + unsigned(n) <= cfg_.held_ahead && n <= x.credits
                     : n <= cfg_.decq_max ? n <= x.credits : full;
    if (brk("credit-over")) ok = true;
    if (!ok) { why = x.held ? Stall::HeldAhead : Stall::DecqCredits; break; }
    // (2) A link credit for this slot of the binding group.
    const unsigned chan = s * cfg_.per_warp + i;
    if (pending_link_.size() > chan && !pending_link_[chan]) { why = Stall::LinkCredits; break; }
    // (3) A free checkpoint, if this is a branch, jump or ret.
    const bool takes = p.kind == Kind::Branch || p.kind == Kind::Jump || p.kind == Kind::Ret;
    int c = -1;
    if (takes && (c = allocCkpt(x)) < 0) { why = Stall::CkptFull; bin("ckpt_full"); break; }
    // F15 (13)'s assertion: in the interim mode nothing issues past an
    // unresolved guarded branch of the stream.
    if (cfg_.hold_at_branch)
      for (unsigned k = 0; k != cfg_.ckpts; ++k)
        if (x.ck[k].live && x.ck[k].kind == Kind::Branch) {
          fail("fet: warp %u issues %llx past its unresolved branch at %llx (interim hold mode)", x.warp,
               (unsigned long long)x.dpc, (unsigned long long)x.ck[k].br_pc);
          break;
        }
    // F15 (15)'s assertion: no refused row past a live unresolved guarded
    // branch.
    if (row_held)
      fail("fet: warp %u issues %llx, a row the wrong path may not hold, past an unresolved branch "
           "(interim row mode)", x.warp, (unsigned long long)x.dpc);
    // F13: a group issues only lanes live, not waiting, not stopped.
    if (!x.group || (x.group & ~eligible(x)))
      fail("fet: warp %u issues %llx for lanes %08x, of which %08x are not eligible (live %08x, waiting "
           "%08x, stopped %08x)", x.warp, (unsigned long long)x.dpc, x.group, x.group & ~eligible(x),
           x.live, x.waiting, x.stopped);
    // Issue.
    InstrOut o;
    o.chan = chan;
    o.warp = x.warp;
    o.tier1 = s;
    o.pc = x.dpc;
    o.instr = w;
    o.len_code = p.lenCode();
    o.slots = p.slots;
    o.kind = p.kind;
    o.group = x.group;
    o.epoch = epoch_[x.warp % cfg_.warps];   // the flop: a redirect at now lands at its end
    o.d_cycle = now_;
    const uint64_t next = x.dpc + p.bytes;
    uint64_t target = next;
    countPick(x);
    Ckpt *k = nullptr;
    if (takes) {
      k = &x.ck[unsigned(c)];
      *k = Ckpt();
      k->live = true;
      k->pc = x.pc;
      k->live_mask = x.live;
      k->waiting = x.waiting;
      k->timed = x.timed;
      k->longw = x.longw;
      k->stopped = x.stopped;
      k->ptr = x.ptr;
      k->cnt = x.cnt;
      k->since = x.since;
      k->group = x.group;
      k->br_pc = x.dpc;
      k->br_next = next;
      k->kind = p.kind;
      k->taken_at = now_;
      for (unsigned j = 0; j != cfg_.ckpts; ++j)
        if (x.ck[j].live && j != unsigned(c)) x.younger[j] |= uint8_t(1u << c);
      x.younger[c] = 0;
      o.ckpt = unsigned(c);
      bin("ckpt_take");
    }
    bool park = false;
    switch (p.kind) {
    case Kind::Jump:
      // Predicted taken at D (F5), with its checkpoint and pred_taken 1
      // (F15 (5), FET tab rev 113). Target in the lane-PC width: a carry
      // out of the window is F-FETCH, which is slice 3's (F7).
      target = next + uint64_t(2 * p.off);
      o.pred_taken = true;
      bin("jump");
      break;
    case Kind::Branch: bin("branch"); break;
    case Kind::Ret:
      // F5: out of the pick until its redirect; other groups go on.
      if (!brk("ret-nostop")) x.stopped |= x.group;
      bin("ret");
      break;
    case Kind::Exit: {
      x.live &= ~x.group;
      o.final_exit = x.live == 0;
      o.all_waiting = x.live != 0 && (x.live & ~x.waiting) == 0;
      bin(o.final_exit ? "exit_final" : "exit");
      break;
    }
    case Kind::BarWait: {
      const bool conv = x.group == x.live && x.waiting == 0;
      if (conv) {
        // Converged: marked, not parked; OOE holds rename behind it, and
        // FET fetches at most r slots on (TI-46 (b), PF-44).
        o.all_waiting = true;
        x.held = true;
        x.ahead = 0;
        bin("bar_wait");
        break;
      }
      // Diverged: the group parks until SYU's release (F8), its PCs past
      // the wait, the long bit kept for a rewind.
      park = true;
      bin("park_bar");
      break;
    }
    case Kind::TimedWait:
      // Always parked, with the timed bit (F8).
      park = true;
      x.timed |= x.group;
      bin("park_timed");
      break;
    case Kind::Chwidth:
      o.all_waiting = x.group == x.live && x.waiting == 0;   // O-81's convergence
      bin(o.all_waiting ? "chw_converged" : "chw_diverged");
      break;
    case Kind::None: break;
    }
    if (park) {
      x.waiting |= x.group;
      x.longw = (x.longw & ~x.group) | (len == 4 ? x.group : 0u);
      // A park that leaves every live lane waiting is idle (F15 (21) (a)),
      // but all_waiting on a wait means the converged hold, which only
      // ccv_syu_ooe_rel lifts: unmarked until FA-30 gives the idle park its
      // encoding, and counted. brk idle-mark: marked anyway.
      if ((x.live & ~x.waiting) == 0) {
        bin("fet_idle_park_unmarked");
        if (brk("idle-mark")) o.all_waiting = true;
      }
    }
    // Credits are deducted at D, into the flop (F14 (2)).
    x.credits -= n;
    if (x.credits < 0) bin("credit_borrow");
    if (x.held && p.kind != Kind::BarWait) x.ahead += unsigned(n);
    // Held-ahead as of the branch, its own slots counted (F15 (21) (c)).
    if (k) { k->held = x.held; k->ahead = x.ahead; }
    // The group's lanes move with the stream (U writes them).
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if (x.group >> l & 1u) x.pc[l] = target;
    x.q.erase(x.q.begin(), x.q.begin() + len);
    x.dpc = target;
    x.u.push_back(o);
    ++issued;
    ++x.stream_len;
    x.start_cause = Stall::Idle;
    if (p.kind == Kind::Jump) {
      // Nothing after a jump issues in its cycle; the bytes after it and A's
      // chunks in flight are discarded, and A starts at the target's chunk
      // next cycle with a head offset of target[3:0] (F14 (9)).
      x.q.clear();
      x.inflight.clear();
      x.miss = x.miss == Miss::Fill ? Miss::Fill : Miss::None;
      x.a_next = target / cfg_.chunk * cfg_.chunk;
      x.head_skip = unsigned(target % cfg_.chunk);
      x.a_go = brk("jump-free") ? now_ : now_ + 1;
      x.start_cause = Stall::Jump;
      break;
    }
    if (p.kind == Kind::Ret || p.kind == Kind::Exit || park) {
      // The group stops: P re-evaluates from next cycle, from the tree.
      endStream(x);
      x.pick_at = now_ + 1;
      x.start_cause = Stall::Switch;
      ended = true;
      break;
    }
    // F15 (13)'s interim mode: hold past a guarded branch until its free or
    // redirect (a jump never holds). brk hold-skip: no hold.
    if (p.kind == Kind::Branch && cfg_.hold_at_branch && !brk("hold-skip")) { x.hold_ck = c; break; }
    if (p.kind != Kind::None) break;   // the second only after a none
  }
  if (issued == 2) bin("pair");
  // The start PC after this cycle's issue at the merge PC: D ends here, so
  // U widens at d+1 and D issues it at d+2 (FI-6 (3)'s one bubble).
  if (!ended && !x.merge_wait && issued && x.stream && x.dpc == x.tree_merge) {
    x.merge_wait = true;
    x.merge_pc = x.dpc;
  }
  if (!ended && !x.merge_wait) {
    if (fairDue(x)) {
      // The override's switch: P overlaps this, the old stream's last D,
      // and picks r's group; A at d+1, D at d+2 (F14 (4)).
      endStream(x);
      bin("fair_switch");
      x.start_cause = Stall::Switch;
      if (brk("fair-late") || !pickGroup(x)) {
        x.pick_at = now_ + 1;
      } else {
        x.a_go = now_ + 1;
      }
    } else if (sw && issued) {
      endStream(x);
      bin("switch");
      x.start_cause = Stall::Switch;
      if (brk("switch-early") && pickGroup(x)) x.a_go = now_ + 1;
      else x.pick_at = now_ + 1;
    }
  }
  done();
}

Stall Core::missStall(const Slot &x) const {
  switch (x.miss) {
  case Miss::Fill: return Stall::IcMiss;
  case Miss::Itlb: return Stall::ItlbWalk;
  case Miss::Port: return Stall::PortLost;
  case Miss::None: break;
  }
  return Stall::IcRead;
}

// ---- A: the line buffer, or a miss to A1 ------------------------------------

void Core::pushChunk(Slot &x, uint64_t va, const uint8_t *src, uint64_t vis) {
  const unsigned skip = x.head_skip;
  x.head_skip = 0;
  for (unsigned k = skip; k != cfg_.chunk; ++k) x.q.push_back({src[k], vis});
  (void)va;
}

void Core::access(unsigned s, size_t occ) {
  Slot &x = slot_[s];
  if (!x.active || !x.stream || now_ < x.a_go || x.miss != Miss::None) return;
  // F14 (9): registered occupancy plus a chunk for each in A1 to A3.
  if (occ + cfg_.chunk * x.inflight.size() > cfg_.byteq - cfg_.chunk) return;
  const uint64_t va = x.a_next, line = lineOf(va);
  const unsigned h = unsigned(va % cfg_.line >= cfg_.line / 2);
  if (x.lb_valid && x.lb_line == line) {
    const uint64_t at = x.lb_half_at[h];
    if (at <= now_ || (brk("half-early") && at != UINT64_MAX)) {
      pushChunk(x, va, &x.lb[va % cfg_.line], now_ + 1);
      x.a_next += cfg_.chunk;
      bin("lb_hit");
      return;
    }
    if (at != UINT64_MAX) {   // the half is loading: wait, no second request
      bin("lb_half_wait");
      return;
    }
  }
  x.miss = Miss::Port;
  x.miss_line = line;
  bin("lb_miss");
}

// ---- A1: the I-cache port -----------------------------------------------------

bool Core::sramFree(uint64_t c) const {
  return !sram_busy_.count(c);
}

void Core::arbitrate() {
  // Retire the SRAM's past.
  while (!sram_busy_.empty() && sram_busy_.begin()->first < now_) sram_busy_.erase(sram_busy_.begin());
  std::vector<unsigned> want;
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    const Slot &x = slot_[s];
    if (!x.active || !x.stream) continue;
    if (x.miss == Miss::Port) {
      // A slot whose own fill is still out waits for it (one a slot).
      bool own = false;
      for (const FillT &f : fill_) own = own || (f.busy && f.slot == s);
      if (!own) want.push_back(s);
    } else if (x.miss == Miss::Itlb && !walk_.busy && now_ >= walk_done_at_) {
      want.push_back(s);
    }
  }
  if (want.empty()) return;
  // A1 never grants a read whose A2 would meet a fill's write (F14 (8)).
  if (!sramFree(now_ + 1)) {
    bin("port_lost_fill", want.size());
    return;
  }
  // (2) a redirected slot's first request or a walk's retry, then (3)
  // round-robin, the pointer moving past the one granted.
  int g = -1;
  for (unsigned s : want)
    if (slot_[s].prio) { g = int(s); break; }
  if (g < 0)
    for (unsigned k = 0; k != cfg_.slots && g < 0; ++k) {
      const unsigned s = (rr_ + k) % cfg_.slots;
      if (std::find(want.begin(), want.end(), s) != want.end()) g = int(s);
    }
  if (g < 0) return;
  for (unsigned s : want)
    if (int(s) != g) bin("port_lost");
  if (!slot_[unsigned(g)].prio) rr_ = (unsigned(g) + 1) % cfg_.slots;
  icRead(unsigned(g));
}

bool Core::tlbLookup(Slot &x, uint64_t va, uint64_t &pa) {
  const uint64_t vpn = va >> cfg_.page_shift;
  for (const Tlb &e : itlb_)
    if (e.valid && e.asid == x.asid && e.vpn == vpn) {
      pa = e.ppn << cfg_.page_shift | (va & ((uint64_t(1) << cfg_.page_shift) - 1));
      return true;
    }
  return false;
}

void Core::icRead(unsigned s) {
  Slot &x = slot_[s];
  x.prio = false;
  const uint64_t va = x.a_next, line = lineOf(va);
  uint64_t pa = 0;
  if (!tlbLookup(x, va, pa)) {
    // An ITLB miss drops the A1 request; one walk is outstanding (F3).
    bin("itlb_miss");
    x.miss = Miss::Itlb;
    if (!walk_.busy) {
      walk_ = {true, s, x.gen, va >> cfg_.page_shift, x.asid};
      itlb_out_next_ = ItlbOut{va >> cfg_.page_shift, x.asid};
    }
    return;
  }
  const uint64_t pa_line = pa / cfg_.line * cfg_.line;
  const unsigned set = setOf(pa_line);
  for (unsigned w = 0; w != cfg_.icache_ways; ++w) {
    Way &way = ic_[set][w];
    if (!way.valid || way.pa_line != pa_line) continue;
    // A hit: A2 reads the chunk's half, A3 puts the chunk in the queue and
    // the half in the line buffer, and reads the other half for A4 (F2).
    plruTouch(set, w);
    bin("ic_hit");
    sram_busy_[now_ + 1] = 1;
    const bool other_lost = !sramFree(now_ + 2);
    sram_busy_[now_ + 2] = 1;
    Chunk c;
    c.va = va;
    c.vis = brk("lb-miss-free") ? now_ + 1 : now_ + 3;
    c.data.assign(way.data.begin() + long(va % cfg_.line), way.data.begin() + long(va % cfg_.line + cfg_.chunk));
    x.inflight.push_back(c);
    x.lb_valid = true;
    x.lb_line = line;
    x.lb = way.data;
    const unsigned h = unsigned(va % cfg_.line >= cfg_.line / 2);
    x.lb_half_at[h] = now_ + 3;
    x.lb_half_at[!h] = other_lost ? UINT64_MAX : now_ + 4;
    if (other_lost) bin("lb_half_lost");
    x.a_next += cfg_.chunk;
    x.miss = Miss::None;
    return;
  }
  // A miss: wait on a fill already out for the line, else send one from
  // A2's flop (F14 (8)). One fill outstanding a slot.
  bin("ic_miss");
  x.miss = Miss::Fill;
  x.miss_line = line;
  x.miss_pa = pa_line;
  for (const FillT &f : fill_)
    if (f.busy && f.pa_line == pa_line && !brk("fill-dup")) { bin("fill_shared"); return; }
  for (unsigned id = 0; id != cfg_.fill_ids; ++id)
    if (!fill_[id].busy) {
      fill_[id] = {true, s, x.gen, pa_line, line};
      ifill_out_next_ = IfillOut{id, pa_line};
      return;
    }
  fail("fet: no fill id free for slot %u (one a slot, %u ids)", s, cfg_.fill_ids);
}

// ---- Fills ------------------------------------------------------------------------

unsigned Core::plruVictim(unsigned set) const {
  // Tree pseudo-LRU over 4 ways, 3 bits: bit 0 picks the half, bits 1-2 a way in it.
  const uint8_t b = plru_[set];
  if (cfg_.icache_ways != 4) return 0;
  const unsigned half = b & 1u;
  const unsigned in = half ? (b >> 2 & 1u) : (b >> 1 & 1u);
  return half * 2 + in;
}

void Core::plruTouch(unsigned set, unsigned way) {
  if (cfg_.icache_ways != 4) return;
  uint8_t &b = plru_[set];
  // Point every bit on the path away from the way just used.
  const unsigned half = way / 2, in = way % 2;
  b = uint8_t((b & ~1u) | (half ? 0u : 1u));
  if (half) b = uint8_t((b & ~4u) | (in ? 0u : 4u));
  else b = uint8_t((b & ~2u) | (in ? 0u : 2u));
}

void Core::fillLanded(const FillIn &f) {
  if (f.req_id >= cfg_.fill_ids || !fill_[f.req_id].busy) {
    fail("fet: a fill for req_id %u, which is not outstanding", f.req_id);
    return;
  }
  if (f.data.size() != cfg_.line) fail("fet: a fill of %zu bytes", f.data.size());
  if (landed_) fail("fet: a fill lands while the last still writes");
  Land l;
  l.data = f.data;
  l.id = f.req_id;
  l.at = now_;
  l.pa_line = fill_[f.req_id].pa_line;
  // The victim is chosen when the fill lands: an invalid way, else PLRU.
  l.set = setOf(l.pa_line);
  l.way = plruVictim(l.set);
  for (unsigned w = 0; w != cfg_.icache_ways; ++w)
    if (!ic_[l.set][w].valid) { l.way = w; break; }
  landed_ = l;
  // The fill's two writes take the SRAM at t+1 and t+2 (priority (1)).
  sram_busy_[now_ + 1] = 2;
  sram_busy_[now_ + 2] = 2;
}

void Core::fillWrite() {
  if (!landed_) return;
  Land &l = *landed_;
  if (now_ == l.at + 1) {
    // Half 0 and the tags; the requesting slots load from the receiver flop.
    Way &w = ic_[l.set][l.way];
    w.valid = true;
    w.pa_line = l.pa_line;
    w.data = l.data;
    plruTouch(l.set, l.way);
    const FillT t = fill_[l.id];
    for (unsigned s = 0; s != cfg_.slots; ++s) {
      Slot &x = slot_[s];
      if (!x.active) continue;
      // The fill's own slot was relaunched or restored since it asked: its
      // generation bit differs. The line installs, but never loads the
      // slot, which waits on its own fill and asks again, and hits (F2).
      const bool stale = s == t.slot && x.gen != t.gen;
      if (stale) {
        bin("fill_stale_gen");
        if (!brk("stale-gen-load") || x.miss == Miss::None) continue;
        if (x.miss != Miss::Fill) x.miss_line = lineOf(x.a_next);
      } else if (x.miss != Miss::Fill || x.miss_pa != l.pa_line) {
        continue;
      }
      // Assertion (F13): a stale-generation fill never loads a slot.
      if (stale) fail("fet: a stale-generation fill loads slot %u (warp %u)", s, x.warp);
      x.lb_valid = true;
      x.lb_line = x.miss_line;
      x.lb = l.data;
      x.lb_half_at[0] = x.lb_half_at[1] = now_ + 1;
      pushChunk(x, x.a_next, &l.data[x.a_next % cfg_.line], now_ + 1);
      x.a_next += cfg_.chunk;
      x.miss = Miss::None;
      bin("fill_load");
    }
    fill_[l.id].busy = false;
  } else if (now_ >= l.at + 2) {
    landed_.reset();   // half 1 written: the receiver flop is free
  }
}

} // namespace fet
} // namespace ccv
