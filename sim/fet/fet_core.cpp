//===-- fet_core.cpp - FET's cycle model, slices 1 to 3 -------------------===//
//
// One step is one cycle, in this order, each stage reading the flops of the
// cycle before (deferred writes land at the end of the step):
//   U      sends what D issued last cycle (ccv_fet_dec_instr leaves from U's
//          flops at its end), and the ifill and walk requests flopped last
//          cycle.
//   merge  U widens a group whose D stopped at the merge PC last cycle.
//   tree   the min-PC tree over this cycle's flops, registered at its end
//          (F14 (5)): P and D read last cycle's.
//   kill   t+2 of a kill: the killed warps' streams empty, their slots'
//          generations flip, their parked bits clear (F14 (1)).
//   fill   a fill in fet_ic's fill flop writes the banks, the tags and the
//          valid bit at its booked ce: t+1, or later if the SRAM's
//          every-other-cycle rule moves it (F16 (3), FI-20 (1)).
//   land   what landed now: a kill's mask (D issues nothing now), a rewind
//          beat (applied now), redirect (applied at t+1), launch (P at
//          t+1), ccv_rau_fet_mig, ccv_pca_fet_mig (P at t+2), fill (the
//          waiting slots load their line buffer and queue at the end of t,
//          so D at t+1; victim chosen now), walk (entry written at t+1),
//          invalidate.
//   c1     fet_ic's c1 for the read granted last cycle: the tag compare,
//          the hit's data lead (due at c4), a miss's fill or the walk, which
//          leave from c1's flop at c2 (F16 (3), FI-20 (3)).
//   t+1    each redirect that landed last cycle: queue, A and D emptied, the
//          checkpoint read, new lane PCs, the pick (F6); A runs at t+2.
//   notice an epoch notice: a kill's (its checkpoints clear) or a
//          demotion's (the stream stops before D: F13's order).
//   P      a stream starts where one is due.
//   D      up to two instructions from the queue head, through the gate.
//   A      a chunk from the line buffer, or a line-buffer miss: the request
//          (F16 (0)'s early next-line request: queue room does not hold it).
//   c0     fet_ic grants one request where the banks may take ce at c1,
//          and looks up the ITLB (F16 (3)).
//   demote F4 steps 3 to 6 for a slot whose direction 0 is in and whose
//          credits are full: ccv_fet_pca_mig is built, sent from its flop.
//   c4     each data lead due now: the slot's line buffer takes the line,
//          its queue the chunk if it has room; D at c5.
//   end    the epoch, credit, checkpoint-free and release flops take what
//          landed; the kill ack's and inval_done's flops; the tree registers.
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
                                  "fault_stop", "branch_hold", "row_hold", "bp_late", "ftq_wait"};
  return n[unsigned(s)];
}

Core::Core(const Cfg &cfg) : cfg_(cfg), dir_(cfg.slots, cfg.bp_small) {
  slot_.resize(cfg_.slots);
  for (Slot &x : slot_) x.lb.assign(cfg_.line, 0);
  epoch_.assign(cfg_.warps, 0);
  ic_.assign(cfg_.icache_sets, std::vector<Way>(cfg_.icache_ways));
  plru_.assign(cfg_.icache_sets, 0);
  itlb_.resize(cfg_.itlb_entries);
  fill_.resize(cfg_.fill_ids);
  parked_.assign(cfg_.warps, 0);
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
  return walk_.busy || landed_.has_value() || ifill_out_next_ || itlb_out_next_ || !pca_q_.empty() ||
         kill_pending_ || inval_wait_ || inval_done_next_;
}

bool Core::migsOwed() const { return migs_owed_ != 0; }

void Core::endCheck(bool finished) {
  if (!finished || brk("end-skip")) return;
  unsigned bad = 0;
  auto no = [&](const char *what, unsigned s, unsigned v) {
    ++bad;
    const std::string at = s == ~0u ? std::string("the block") : "slot " + std::to_string(s);
    fail("fet: at the end of the run, %s has %s %u (conservation, F13)", at.c_str(), what, v);
  };
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    const Slot &x = slot_[s];
    // A killed slot's credits are set full by its notice (F14 (1)); a quiet
    // kill that never got one is the kill checks' to name.
    if (x.active && !x.killed && x.credits != int(cfg_.decq_max)) no("credits home, not decq_max:", s, unsigned(x.credits));
    if (x.active && !x.killed && ckptLive(s)) no("checkpoints still live, as a mask:", s, ckptLive(s));
    if (!x.u.empty()) no("instructions still in U:", s, unsigned(x.u.size()));
  }
  if (migs_owed_) no("direction-0 commands still owed a ccv_fet_pca_mig:", ~0u, migs_owed_);
  if (!pca_q_.empty()) no("ccv_fet_pca_mig messages still queued:", ~0u, unsigned(pca_q_.size()));
  unsigned fills = 0;
  for (const FillT &f : fill_) fills += f.busy;
  if (fills || landed_) no("fills still out or landing:", ~0u, fills + unsigned(landed_.has_value()));
  if (walk_.busy) no("ITLB walks still out:", ~0u, 1);
  if (kill_pending_) no("a kill still unacked:", ~0u, 1);
  if (inval_wait_ || inval_done_next_) no("an invalidate still unanswered:", ~0u, 1);
  if (!bad) bin("end_conserved");
}

int Core::slotOf(unsigned warp, bool killed) const {
  // A quietly killed slot stays active, unnoticed, after its warp_id is
  // relaunched into another slot: name which one is meant.
  for (unsigned k = 0; k != cfg_.slots; ++k)
    if (slot_[k].active && slot_[k].warp == warp && slot_[k].killed == killed) return int(k);
  return -1;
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
  if (now >= ack_at_) { ack_ = true; ack_at_ = UINT64_MAX; }
  out.kill_ack = ack_;
  if (inval_done_next_) { out.inval_done = true; inval_done_next_ = false; bin("inval_done"); }
  if (!pca_q_.empty() && pca_q_.front().at <= now && in.pca_free) {
    out.pca_mig = pca_q_.front().m;
    // F13: one ccv_fet_pca_mig per direction-0 command.
    const unsigned mw = out.pca_mig->warp % 32;
    if (!(mig_owed_w_ >> mw & 1u))
      fail("fet: a second ccv_fet_pca_mig for warp %u's direction 0 (F13)", out.pca_mig->warp);
    mig_owed_w_ &= ~(1u << mw);
    pca_q_.pop_front();
    --migs_owed_;
    bin("pca_mig");
  }

  // F13's same-cycle pairings (M0 item 4): what lands now, for the bins
  // after D. The fill's slot and a restore's are read before they apply.
  const int fill_slot = in.fill && in.fill->req_id < fill_.size() && fill_[in.fill->req_id].busy
                            ? int(fill_[in.fill->req_id].slot) : -1;
  int restore_slot = -1;
  if (in.mig)
    for (unsigned k = 0; k != cfg_.slots; ++k)
      if (slot_[k].restoring && slot_[k].warp == in.mig->warp) restore_slot = int(k);

  // The kill: t+2 clears on the mask's flop (F13: a kill first of all).
  if (kill_flop_) { killClear(); kill_flop_.reset(); }
  kill_dblock_ = false;
  if (in.kill) {
    // The mask's cycle, t+1: on kill_valid's flop D issues in no slot. A
    // kill before the last one's ack ORs into it and restarts the bound;
    // the ack carries the newest epoch (FI-6 (1)), which the sideband's
    // owner stamps.
    kill_dblock_ = true;
    kill_t_ = now - 1;
    kill_pending_ = true;
    kill_cleared_ = false;
    ack_ = false;
    ack_at_ = UINT64_MAX;
    kill_flop_ = *in.kill;
    bin("kill");
  }

  fillWrite();
  // The queues' registered occupancy, for the fill's and c4's room.
  std::vector<size_t> occ0(cfg_.slots);
  for (unsigned s = 0; s != cfg_.slots; ++s) occ0[s] = slot_[s].q.size();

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
  std::optional<RedirectIn> notice_now;
  if (in.redirect) {
    const RedirectIn &r = *in.redirect;
    if (r.epoch_only && r.rewind)
      beat(r);
    else if (r.epoch_only)
      notice_now = r;   // after the t+1 redirects: OOE sent it after them
    else if (r.tier1 >= cfg_.slots || !slot_[r.tier1].active || slot_[r.tier1].warp != r.warp) {
      // brk redirect-after-kill: one after the kill's notice dropped silently.
      if (!((kill_held_ >> (r.warp % 32) & 1u) && brk("redirect-after-kill")))
        fail("fet: a redirect for warp %u on tier-1 slot %u, which does not hold it%s", r.warp, r.tier1,
             kill_held_ >> (r.warp % 32) & 1u ? " (after its kill's notice)" : "");
    } else if (slot_[r.tier1].killed) {
      bin("redirect_dropped_kill");   // the kill bumps the epoch (F13)
    } else if (slot_[r.tier1].demoting) {
      fail("fet: a redirect for warp %u after its demotion's epoch notice (F13)", r.warp);
    } else {
      Slot &x = slot_[r.tier1];
      if (x.redirect) fail("fet: two redirects for slot %u in consecutive cycles", r.tier1);
      x.redirect = r;
      x.redirect_at = now;
      // brk epoch-early: the epoch flop written as the redirect lands, so D
      // at t would stamp the new epoch on an instruction of the old path.
      if (brk("epoch-early")) epoch_[r.warp % cfg_.warps] = r.epoch;
    }
  }
  if (in.inval) invalidate();
  if (in.launch) launch(*in.launch);
  if (in.mig_cmd) migCmd(*in.mig_cmd);
  if (in.mig) restore(*in.mig);
  landed_now_pa_ = UINT64_MAX;
  // brk kill-eats-fill: a fill in a kill's cycle lost (F13 orders it after the kill).
  if (in.fill && !(in.kill && brk("kill-eats-fill"))) fillLanded(*in.fill, occ0);
  if (in.itlb_refill) {
    if (!walk_.busy) {
      fail("fet: an ITLB refill with no walk outstanding");
    } else if (walk_.poison) {
      walk_.busy = false;   // asked before an invalidate: dropped on landing (F9)
      bin("walk_poisoned");
    } else {
      genWrap(walk_.slot, walk_.occ, "walk");
      // Written at t+1, so an A1 reads it from t+2 (F14 (8)); round-robin.
      Tlb &e = itlb_[itlb_rr_];
      itlb_rr_ = (itlb_rr_ + 1) % cfg_.itlb_entries;
      e.valid = true;
      e.asid = walk_.asid;
      e.vpn = walk_.vpn;
      // itlb_refill: ppn [31:0], execute [32] (FA-31 (2), F3).
      e.ppn = *in.itlb_refill & 0xffffffffull;
      e.exec = *in.itlb_refill >> 32 & 1u;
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
    if (!x.active) {
      // A demoted warp left with its credits full, and a kill's notice set
      // them full: OOE returns nothing for the warp after either (F13,
      // OA 694). brk credit-after-kill: one after the kill's notice taken
      // silently.
      if (x.kill_noticed && brk("credit-after-kill")) continue;
      fail("fet: a credit return for tier-1 slot %u, which holds no warp%s", c.tier1,
           x.kill_noticed ? " (after its warp's kill notice)" : "");
      continue;
    }
    x.credits += int(c.count);
    if (brk("credit-leak") && !leaked_ && c.count) { --x.credits; leaked_ = true; }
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

  // fet_ic's c1 for the read granted last cycle (after the fill's landing,
  // so a lookup that meets its line's fill now retries).
  c1();

  // t+1 of a redirect that landed last cycle.
  for (unsigned s = 0; s != cfg_.slots; ++s)
    if (slot_[s].redirect && slot_[s].redirect_at + 1 == now) applyRedirect(s);

  // An epoch notice: a kill's, or a demotion's, whose stream stops before
  // D (F13's order: demotion before issue).
  // brk kill-eats-notice: a notice in a kill's cycle lost (F13 orders it after the kill).
  if (notice_now && !(in.kill && brk("kill-eats-notice"))) notice(*notice_now);

  // P: a stream due to start, or a slot with none that may pick again.
  for (Slot &x : slot_) {
    if (!x.active || x.stream || x.demoting || x.killed) continue;
    if (x.pick_at <= now && pickGroup(x)) {
      x.pick_at = UINT64_MAX;
      x.a_go = now + 1;
    } else if (x.pick_at <= now) {
      latHold(x);   // P found no group: the first instruction waits on the tree
    }
  }

  // D, then A from the occupancy registered at the start of the cycle.
  std::vector<size_t> occ(cfg_.slots);
  for (unsigned s = 0; s != cfg_.slots; ++s) occ[s] = slot_[s].q.size();
  // F18: blocks that landed this cycle, against what A has read.
  for (Slot &x : slot_) aSync(x);
  for (unsigned s = 0; s != cfg_.slots; ++s) decode(s, out);
  {
    // F13's priority list, kill, demotion, redirect, launch or restore,
    // fill return, issue: every two that share this cycle are binned
    // pair_<a>_<b>, and a fill landing for the slot a launch or a restore
    // takes now is pair_fill_relaunch (the generation bit decides it).
    bool issued = false;
    for (const Slot &x : slot_) issued = issued || !x.u.empty();
    const RedirectIn *r = in.redirect ? &*in.redirect : nullptr;
    const bool ev[] = {
        bool(in.kill),
        r && r->epoch_only && !r->rewind,
        r && !r->epoch_only,
        bool(in.launch) || (in.mig_cmd && in.mig_cmd->restore) || bool(in.mig),
        fill_slot >= 0,
        issued,
    };
    // The names stay static: a bin's name may be kept by pointer.
    static const char *const kPair[6][6] = {
        {"", "pair_kill_notice", "pair_kill_redirect", "pair_kill_relaunch", "pair_kill_fill", "pair_kill_issue"},
        {"", "", "pair_notice_redirect", "pair_notice_relaunch", "pair_notice_fill", "pair_notice_issue"},
        {"", "", "", "pair_redirect_relaunch", "pair_redirect_fill", "pair_redirect_issue"},
        {"", "", "", "", "pair_relaunch_fill", "pair_relaunch_issue"},
        {"", "", "", "", "", "pair_fill_issue"},
        {"", "", "", "", "", ""},
    };
    for (unsigned i = 0; i != 6; ++i)
      for (unsigned j = i + 1; j != 6; ++j)
        if (ev[i] && ev[j]) bin(kPair[i][j]);
    if (fill_slot >= 0 && ((in.launch && int(in.launch->tier1) == fill_slot) ||
                           (in.mig_cmd && in.mig_cmd->restore && int(in.mig_cmd->tier1) == fill_slot) ||
                           restore_slot == fill_slot))
      bin("pair_fill_relaunch");
  }
  for (unsigned s = 0; s != cfg_.slots; ++s) access(s, occ[s]);
  arbitrate();
  bStage();

  // F4 steps 3 to 6: direction 0 is in and the warp's credits are full
  // (sent less returned zero: OOE walked every uop FET sent it).
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    Slot &x = slot_[s];
    if (!x.active || !x.demoting || !x.mig0) continue;
    if (x.credits >= cfg_.decq_max || brk("mig-before-credits")) { demote(s); continue; }
    bin("mig_credit_wait");
    if (now - x.mig0_at == cfg_.mig_wait_watch) bin("mig_wait_long");
    const uint64_t bound = brk("mig-bound-zero") ? 0 : cfg_.mig_wait_bound;
    if ((bound || brk("mig-bound-zero")) && now - x.mig0_at > bound)
      fail("fet: warp %u has waited %llu cycles since direction 0 for OOE's drain (CCV_FET_MIG_WAIT_BOUND %llu)", x.warp,
           (unsigned long long)(now - x.mig0_at), (unsigned long long)bound);
  }

  // c4: the data leads due now land in their slots, visible to D next cycle.
  c4(occ0);

  // End of the cycle: the flops take what landed at t. A redirect or a
  // notice writes the warp's epoch (F14 (3)); a beat's is don't-care.
  if (in.redirect && !in.redirect->rewind)
    epoch_[in.redirect->warp % cfg_.warps] = in.redirect->epoch;
  for (unsigned b = 0; b != cfg_.slots * cfg_.ckpts && free_in_; ++b) {
    if (!(free_in_ >> b & 1u)) continue;
    Slot &x = slot_[b / cfg_.ckpts];
    const unsigned c = b % cfg_.ckpts;
    if (x.active && x.demoting && !brk("free-after-notice")) {   // F13, OA 689
      fail("fet: a free for tier-1 slot %u checkpoint %u after warp %u's demotion notice", b / cfg_.ckpts, c,
           x.warp);
      continue;
    }
    if (!x.ck[c].live) {   // V-46: a free for a checkpoint not live, no exception
      fail("fet: a free for tier-1 slot %u checkpoint %u, which is not live", b / cfg_.ckpts, c);
      continue;
    }
    bin("br_resolve_cycles", now - x.ck[c].taken_at);
    resolvedBin(x.ck[c], ckWarm(b / cfg_.ckpts, c));
    // F18 (6): resolved as predicted, it trains on its prediction.
    if (cfg_.f18 && x.ck[c].kind == Kind::Branch && x.ck[c].listed)
      bpTrain(x.ck[c], x.ck[c].pred, ckWarm(b / cfg_.ckpts, c));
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
  killAck();
  // inval_done from its flop, once no fill or walk asked before the clear
  // can install (F9).
  if (inval_wait_) {
    bool out_there = walk_.busy && walk_.poison;
    for (const FillT &f : fill_) out_there = out_there || (f.busy && f.poison);
    if (!out_there || brk("inval-early")) { inval_done_next_ = true; inval_wait_ = false; }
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
    // The warp left (demoted past step 3, or killed): dropped (F15, re SA-8).
    bin("rel_after_demotion");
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

/// F13's credit conservation: a warp's counters are full whenever it is idle
/// with nothing in flight. A slot is reused only then (CCV_LAT_FET_SLOT_SLACK:
/// the old warp's last free and credit landed first), so a warp that exited
/// in it must have every credit back. A demotion sends only at full (F4),
/// and a kill's notice sets it full; neither is checked here. brk
/// credit-leak drops one credit of the first return, which this catches.
void Core::conserved(const Slot &x, unsigned warp, const char *what) {
  if (!x.active || x.killed || x.live || x.demoting) return;
  if (x.credits != int(cfg_.decq_max))
    fail("fet: warp %u %s into slot %u, whose warp %u left with credits %d of %d (conservation, F13)", warp,
         what, unsigned(&x - slot_.data()), x.warp, x.credits, cfg_.decq_max);
  else
    bin("credits_conserved");
}


void Core::launch(const LaunchIn &l) {
  if (l.tier1 >= cfg_.slots) { fail("fet: a launch into tier-1 slot %u", l.tier1); return; }
  Slot &x = slot_[l.tier1];
  // CCV_LAT_FET_SLOT_SLACK: the old warp's last free and credit landed first.
  if (x.active && ckptLive(l.tier1))
    fail("fet: warp %u launches into slot %u with checkpoints %x of warp %u still live", l.warp,
         l.tier1, ckptLive(l.tier1), x.warp);
  if ((x.active && !x.killed && (x.demoting || x.live)) || x.restoring)
    fail("fet: warp %u launches into slot %u, which still holds warp %u", l.warp, l.tier1, x.warp);
  conserved(x, l.warp, "launches");
  // F15 (22) (f): a quiet kill's notice may still be due. Name its slot, so
  // a notice that lands for it after this launch fails.
  if (kill_held_ >> (l.warp % 32) & 1u)
    for (unsigned k = 0; k != cfg_.slots; ++k)
      if (slot_[k].active && slot_[k].killed && slot_[k].warp == l.warp) kill_late_[l.warp % 32] = uint8_t(k + 1);
  resetSlot(x);
  x.active = true;
  x.warp = l.warp;
  x.asid = l.asid;
  x.code_bounds = l.code_bounds;
  x.win = cfg_.pc_window < 64 ? l.start_pc >> cfg_.pc_window : 0;   // F7: PC[47:W] from start_pc
  kill_held_ &= ~(1u << (l.warp % 32));   // relaunched: OOE may speak of it again
  parked_[l.warp % cfg_.warps] = 0;
  x.live = l.live;
  for (unsigned i = 0; i != cfg_.lanes; ++i) x.pc[i] = l.start_pc;
  x.credits = cfg_.decq_max;   // F8: reset at launch
  // Every lane is at start_pc, so P needs no tree: it runs at t+1 (F12).
  x.pick_at = now_ + 1;
  x.pick_all = true;
  x.start_cause = Stall::Redirect;   // counted with the redirect's bubble
  latArm(x, LatK::Launch, now_);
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
  // F17 (7): a branch redirect is a mispredict, split by the offset's sign
  // (the model's bit beside the checkpoint) and counted divergent when its
  // taken_mask is neither empty nor the whole group the checkpoint saved.
  const bool warm = ckWarm(s, r.ckpt);
  pen_warm_ = warm;
  resolvedBin(c, warm);
  if (c.kind == Kind::Branch) {
    binW(c.bwd != brk("bin-sign-swap") ? "mispredict_bwd" : "mispredict_fwd", warm);
    if ((r.taken != 0 && r.taken != c.group) || brk("div-any")) binW("mispredict_div", warm);
  }
  // F18 (6): the slot's histories become c's, shifted by the outcome of the
  // side the redirect picks, the RAS comes from c, and the local-history
  // entry c read is repaired. A guarded branch that did not split trains
  // (a split trains nothing); a ret's redirect writes its last target.
  if (cfg_.f18) {
    const uint32_t el0 = eligible(x);
    const bool ht = (c.group & r.taken & el0) != 0, hf = (c.group & ~r.taken & el0) != 0;
    const bool out = ht && (!hf || r.target < fall);
    x.h = c.h;
    if (c.kind == Kind::Branch && c.listed) {
      bp::Dir::shift(x.h, c.br_pc, out);
      if (!brk("repair-off")) dir_.writeLh(s, c.lh_idx, uint16_t(c.lh << 1 | (out ? 1u : 0u)));
    }
    rasRestore(x, c.ras_ptr, c.ras_n, c.ras_top);
    if (c.kind == Kind::Branch && c.listed && (r.taken == 0 || r.taken == c.group || brk("train-split")))
      bpTrain(c, r.taken != 0, warm);
    if (c.kind == Kind::Ret) {
      btbq_[unsigned(c.br_pc >> 5) & 1u].push_back({2, c.br_pc, r.target + (brk("ret-btb-plant") ? 2 : 0),
                                                     bp::Btb::K::Ret, 0, 0});
      // Until OOE's ptgt compare lands, F5's stop stands (F18 (14)):
      // ret_ras_ok counts a pop equal to the resolved target; ret_btb_ok,
      // model-only, the BTB's held target when it is.
      if (c.ptgt == r.target) binW(c.ptgt_btb ? "ret_btb_ok" : "ret_ras_ok", warm);
    }
  }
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
  latArm(x, LatK::Redirect, x.redirect_at);
  x.lw.pen_warm = pen_warm_;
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
    latHold(x);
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
  dropWait(x);
  x.fault_at = x.fault_vis = 0;
  x.fault_now = x.fault_nx = false;
  x.stream_len = 0;
  x.merge_wait = x.merge_bubble = false;
  bpRestart(x, pc);   // F18 (2): B's first lookup at A's first cycle
  // F7: a start out of the image block (a redirect's target: the compare of
  // its bits above the lane PC) is F-FETCH at that address.
  if (outWin(x, pc)) faultAt(x, pc, true, false, now_);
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
  ++x.tok;   // a read in flight loads nothing now
  x.lead.on = false;
  x.pick_at = UINT64_MAX;
  x.fault_at = x.fault_vis = 0;   // a stream's pending fault goes with it
  x.fault_now = x.fault_nx = false;
  bqFlush(x);   // F18: the FTQ and B's pipe flush with the stream
  x.a_i = 0;
  x.a_free = true;
  x.bp_tb = x.bp_late_false = false;
}

// ---- D: length, predecode and the issue gate --------------------------------

void Core::resolvedBin(const Ckpt &c, bool warm) {
  const bool swap = brk("bin-kind-swap");
  if (c.kind == (swap ? Kind::Jump : Kind::Branch)) binW("branch_resolved", warm);
  else if (c.kind == (swap ? Kind::Branch : Kind::Jump)) binW("jump_resolved", warm);
  // F17 (7), FET rev 152 (AR 604 (1)): a ret's checkpoint (the ISA has no
  // other register jump) is ind_resolved, and mispredict_ind when FET did
  // not predict its target or predicted it wrong. Until F18's return stack
  // FET predicts none, so every ret counts (tgt_pred stays false).
  // brk ind-as-jump: a ret counted as a jump; ind-pred-hit: as predicted.
  else if (c.kind == Kind::Ret) {
    binW(brk("ind-as-jump") ? "jump_resolved" : "ind_resolved", warm);
    if (!(c.tgt_pred || brk("ind-pred-hit"))) binW("mispredict_ind", warm);
  }
}

bool Core::ckWarm(unsigned s, unsigned c) const {
  const bool w = !cfg_.ck_warm || cfg_.ck_warm(s, c);
  return brk("warm-flip") ? !w : w;
}

int Core::allocCkpt(Slot &x) {
  const unsigned n = cfg_.ck_use ? std::min(cfg_.ck_use, cfg_.ckpts) : cfg_.ckpts;
  for (unsigned c = 0; c != n; ++c)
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
    if (warmOf(x)) ++stall_warm_[unsigned(st)];
    if (x.lw.k == LatK::Redirect && st == Stall::BpLate) ++x.lw.pen_bp;
  };
  if (!x.active) return;
  // A kill's t+1 (kill_valid's flop: no slot issues), a demotion's slot
  // until it leaves, a killed slot until its notice (F12's kill_mig).
  // brk kill-issue: D issues at t+1 anyway.
  if ((kill_dblock_ && !brk("kill-issue")) || x.demoting || x.killed) {
    why = Stall::KillMig;
    latHold(x);
    return done();
  }
  if (!x.stream) {
    why = x.live ? Stall::NoGroup : Stall::Idle;
    return done();
  }
  if (x.merge_bubble) {   // U widens the group this cycle (FI-6 (3))
    x.merge_bubble = false;
    bin("merge_bubble");
    why = Stall::Switch;
    latHold(x);
    return done();
  }
  if (x.hold_ck >= 0) {
    bin("hold_branch_cycles");
    why = Stall::BranchHold;
    latHold(x);
    return done();
  }
  // F18: a block that landed naming a taken control D had already passed
  // (aSync): the bytes D took were right, so the stream goes on at D's PC
  // with the FTQ and queue flushed, as a false hit (F18 (4), btb_false).
  if (cfg_.f18 && x.bp_late_false) {
    x.bp_late_false = false;
    binW("btb_false", warmOf(x));
    if (!x.bq.empty()) { x.h = x.bq.front().h0; rasRestore(x, x.bq.front().ras_ptr, x.bq.front().ras_n, x.bq.front().ras_top); }
    aRestart(x, x.dpc);
    why = Stall::Jump;
    latHold(x);
    return done();
  }
  // F18 (7): the cycle after a predicted-taken control. Its target's bytes
  // not visible is taken_bubble if its block had landed, else l0_miss (L0
  // waits on FI-28 (1): every block B's loop delays counts here).
  const bool tb = x.bp_tb, tb_landed = x.bp_tb_landed;
  x.bp_tb = false;
  // The min-PC trigger (F1, F14 (4)), from the registered tree: its lane is
  // outside the group. D at d still issues; P runs at d+1. It acts only in
  // a cycle this stream's D issues (F15 (21) (e)), so every stream P starts
  // issues before the tree can take the warp back.
  const bool sw = x.tree_lane >= 0 && !(x.group >> unsigned(x.tree_lane) & 1u) && !brk("switch-off");
  bool ended = false;   // the stream stopped in the loop (ret, exit, a park, a fault)
  // F7: an F-FETCH rides the slot as one slot (D12's fault uop): fetch_fault
  // set, the VA on pc as it is (F15 (1)), VA[47:32] in instr[15:0]. Its
  // group's lanes stop at the faulting address (F15 (6): stopped is in the
  // checkpoints, so a redirect to an older one undoes a wrong-path fault),
  // and the stream ends: the group fetches nothing after its fault.
  auto issueFault = [&](unsigned i, uint64_t va, const char *kind) {
    const bool ok = x.held ? x.ahead + 1 <= cfg_.held_ahead && x.credits >= 1 : x.credits >= 1;
    if (!ok) { why = x.held ? Stall::HeldAhead : Stall::DecqCredits; latHold(x); return; }
    const unsigned chan = s * cfg_.per_warp + i;
    if (pending_link_.size() > chan && !pending_link_[chan]) { why = Stall::LinkCredits; latHold(x); return; }
    latCheck(x, 0, true);
    InstrOut o;
    o.chan = chan;
    o.warp = x.warp;
    o.tier1 = s;
    o.pc = va;
    o.instr = va >> 32 & 0xffffu;
    o.slots = 1;
    o.kind = Kind::None;
    o.group = x.group;
    o.fault = true;
    o.epoch = epoch_[x.warp % cfg_.warps];
    o.d_cycle = now_;
    countPick(x);
    x.credits -= 1;
    if (x.held) x.ahead += 1;
    if (!brk("fault-nostop")) x.stopped |= x.group;
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if (x.group >> l & 1u) x.pc[l] = va;
    x.u.push_back(o);
    ++issued;
    ++x.stream_len;
    bin("f_fetch");
    bin(kind);
    endStream(x);
    x.pick_at = now_ + 1;
    x.start_cause = Stall::Switch;
    ended = true;
  };
  for (unsigned i = 0; i != cfg_.per_warp; ++i) {
    // The fairness override at its limit, r outside the group: D stops.
    if (fairDue(x)) { why = Stall::Switch; latHold(x); break; }
    // F7: an address out of the image block, reached (a jump's or the fall
    // through's carry out of the lane-PC add, or a redirect's target).
    if (x.fault_now && x.dpc == x.fault_at) { issueFault(i, x.dpc, "f_fetch_window"); break; }
    // The instruction at the head must be in the queue, every byte visible.
    auto vis = [&](size_t n) {
      if (x.q.size() < n) return false;
      for (size_t k = 0; k != n; ++k)
        if (x.q[k].vis > now_) return false;
      return true;
    };
    // F7: the bytes D needs end where A stopped on a fault (a page without
    // execute, or the image block's end): the instruction that needs them
    // faults at its own PC.
    auto faultReached = [&] {
      return x.fault_at && !x.fault_now && !x.lead.on && now_ >= x.fault_vis &&
             x.dpc + x.q.size() >= x.fault_at && vis(x.q.size());
    };
    if (tb && i == 0 && !vis(2)) binW(tb_landed ? "taken_bubble" : "l0_miss", warmOf(x));
    if (cfg_.f18 && !x.q.empty() && x.q[0].va != x.dpc)
      fail("fet: warp %u's queue head is %llx, D's PC %llx (F18)", x.warp, (unsigned long long)x.q[0].va,
           (unsigned long long)x.dpc);
    if (!vis(2)) {
      if (faultReached()) { issueFault(i, x.dpc, x.fault_nx ? "f_fetch_noexec" : "f_fetch_window"); break; }
      why = x.start_cause != Stall::Idle ? x.start_cause : missStall(x);
      if (cfg_.f18 && why == Stall::Idle && x.miss == Miss::None && !x.a_free &&
          !(x.a_i < x.bq.size() && x.bq[x.a_i].vis <= now_))
        why = Stall::FtqWait;
      if (x.miss != Miss::None && x.miss != Miss::Read) latHold(x);
      break;
    }
    const unsigned len = lengthOf(uint16_t(x.q[0].b | x.q[1].b << 8));
    if (!vis(len)) {
      if (faultReached()) { issueFault(i, x.dpc, x.fault_nx ? "f_fetch_noexec" : "f_fetch_window"); break; }
      why = x.start_cause != Stall::Idle ? x.start_cause : missStall(x);
      if (x.miss != Miss::None && x.miss != Miss::Read) latHold(x);
      break;
    }
    // A merge (FI-6 (3)): D ends issue before the instruction at the
    // registered merge PC; U widens the group at d+1.
    if (x.dpc == x.tree_merge) {
      x.merge_wait = true;
      x.merge_pc = x.dpc;
      why = Stall::Switch;
      latHold(x);
      break;
    }
    uint64_t w = 0;
    for (unsigned k = 0; k != len; ++k) w |= uint64_t(x.q[k].b) << (8 * k);
    const Pre p = predecode(w, cfg_.brk.c_str());
    // F7: the instruction's start and end page within code_bounds, a
    // straddle included; out of them is F-FETCH at its PC. brk bounds-skip.
    if (!inBounds(x, x.dpc, p.bytes) && !brk("bounds-skip")) {
      issueFault(i, x.dpc, "f_fetch_bounds");
      break;
    }
    // F18: D's block. Blocks D has run past (fall-through) leave first.
    using BK = bp::Btb::K;
    const BK bk = p.kind == Kind::Branch ? BK::Branch
                : p.kind == Kind::Ret    ? BK::Ret
                : p.kind == Kind::Jump   ? (p.call ? BK::Call : BK::Jump)
                                         : BK::None;
    const BCtl *lc = nullptr;   // the control as its block lists it
    const BCtl *lf = nullptr;   // a listed control that is not here (a false hit)
    const Block *fb = nullptr;
    if (cfg_.f18) {
      while (x.a_i > 0 && !x.bq.empty() && x.bq[0].vis <= now_ && !x.bq[0].taken && x.dpc >= x.bq[0].end)
        bpPopFront(x);
      if (!x.bq.empty() && x.bq[0].vis <= now_ && x.bq[0].start <= x.dpc && x.dpc < x.bq[0].end) fb = &x.bq[0];
      // Issue gate term (5): a control waits until its block lands, so none
      // issues unpredicted (F18 (2), (9)). brk bp-late-skip: it issues.
      if (bk != BK::None && !fb && !brk("bp-late-skip")) {
        binW("bp_late", warmOf(x));
        why = Stall::BpLate;
        latHold(x);
        break;
      }
      if (fb)
        for (const BCtl &k : vctl(*fb)) {
          if (k.pc == x.dpc && k.kind == bk && !brk("btb-match-off")) lc = &k;
          else if (k.pc >= x.dpc && k.pc < x.dpc + p.bytes && !lf) lf = &k;
        }
      // F18 (14): in an L0 block before its B3, D takes only the end
      // control L0 named; any other control waits for B3 (bp_late).
      if (bk != BK::None && fb && !lc && fb->l0 && now_ < fb->full_vis && !brk("bp-late-skip")) {
        binW("bp_late", warmOf(x));
        why = Stall::BpLate;
        latHold(x);
        break;
      }
    }
    // F15 (15)'s interim mode: past a live unresolved guarded branch, only
    // the rows the stubs carry issue; any other holds. brk wp-row-skip: no
    // hold (the assertion below must catch it).
    const bool row_held = cfg_.row_ok && branchLive(x) && !cfg_.row_ok(w, len);
    if (row_held && !brk("wp-row-skip")) { bin("wp_row_hold"); why = Stall::RowHold; latHold(x); break; }
    // The issue gate (F1), every term registered.
    // (1) Credits cover the slots (TI-46 (b)); an oversize instruction
    // borrows only from full credits; a held warp goes at most r past its
    // wait and never borrows.
    const int n = int(p.slots);
    const bool full = x.credits >= cfg_.decq_max;
    bool ok = x.held ? x.ahead + unsigned(n) <= cfg_.held_ahead && n <= x.credits
                     : n <= cfg_.decq_max ? n <= x.credits : full;
    if (brk("credit-over")) ok = true;
    if (!ok) { why = x.held ? Stall::HeldAhead : Stall::DecqCredits; latHold(x); break; }
    // (2) A link credit for this slot of the binding group.
    const unsigned chan = s * cfg_.per_warp + i;
    if (pending_link_.size() > chan && !pending_link_[chan]) { why = Stall::LinkCredits; latHold(x); break; }
    // (3) A free checkpoint, if this is a branch, jump or ret.
    const bool takes = p.kind == Kind::Branch || p.kind == Kind::Jump || p.kind == Kind::Ret;
    int c = -1;
    if (takes && (c = allocCkpt(x)) < 0) {
      why = Stall::CkptFull;
      const bool warm = !cfg_.warp_warm || cfg_.warp_warm(x.warp);
      binW("ckpt_full", warm);
      // F17 (7): a ckpt_full cycle with a jump's checkpoint among the live.
      const Kind jk = brk("bin-kind-swap") ? Kind::Branch : Kind::Jump;
      for (unsigned k = 0; k != cfg_.ckpts; ++k)
        if (x.ck[k].live && x.ck[k].kind == jk) { binW("ckpt_full_jump", warm); break; }
      latHold(x);
      break;
    }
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
    // Issue. F13 (2)'s live check times the first instruction after a cause.
    latCheck(x, len, false);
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
      k->bwd = p.off < 0;   // F17 (7), model-local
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
      // out of the image block is F-FETCH at the target (F7), below.
      target = next + uint64_t(2 * p.off);
      o.pred_taken = true;
      bin("jump");
      break;
    case Kind::Branch:
      // F17 (4)'s predictor, CCV_FET_PRED_BTFN (FA-37): a guarded direct branch
      // with a negative offset is predicted taken at D, on the jump's adder
      // with the jump's bubble, its checkpoint kept with pred_taken 1. A
      // forward branch stays not taken. If not every lane takes, OOE
      // redirects with taken_mask and the target, and the redirect sends the
      // rest to the checkpoint's fall-through (F6; OA 726).
      // brk btfn-fwd: a forward branch predicted taken too.
      if (!cfg_.f18 && cfg_.pred_btfn && (p.off < 0 || brk("btfn-fwd"))) {
        target = next + uint64_t(2 * p.off);
        o.pred_taken = true;
        bin("btfn_taken");
      }
      bin("branch");
      break;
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
    // F18 (4): the block's prediction stands for a control it lists; one it
    // does not list is a BTB miss, which D allocates and predicts itself; a
    // listed control not here is a false hit, invalidated. D redirects A and
    // B (f18_restart) whenever the bytes behind it are not the path it took.
    bool f18_restart = false;
    if (cfg_.f18) {
      // The slot's predictor state at this instruction: the block's at its
      // start, moved by the controls it lists before it.
      bp::Hist ph = fb ? fb->h0 : x.h;
      unsigned rp = 0, rn = 0;
      uint64_t rt = 0;
      if (fb) { rp = fb->ras_ptr; rn = fb->ras_n; rt = fb->ras_top; } else rasSnap(x, rp, rn, rt);
      if (fb)
        for (const BCtl &q2 : vctl(*fb)) {
          if (q2.pc >= x.dpc) break;
          ph = q2.h;
          if (q2.kind == BK::Branch) bp::Dir::shift(ph, q2.pc, q2.taken);
          rp = q2.ras_ptr; rn = q2.ras_n; rt = q2.ras_top;
        }
      if (lf && !brk("false-skip")) {
        binW("btb_false", warmOf(x));
        btbq_[unsigned(lf->pc >> 5) & 1u].push_back({3, lf->pc, 0, lf->kind, lf->c, 0});
        f18_restart = true;   // to the fall-through, unless it redirects anyway
      }
      const uint64_t dt = next + uint64_t(2 * p.off);   // a direct control's own target
      bp::Hist ah = ph;
      if (bk != BK::None && lc) {
        bin("btb_hit");
        if (bk == BK::Branch) {
          o.pred_taken = lc->taken;
          if (o.pred_taken) target = dt;
          ah = lc->h;
          bp::Dir::shift(ah, lc->pc, lc->taken);
        }
        if (o.pred_taken && bk != BK::Ret && lc->target != dt) {
          // A listed direct control whose BTB target is stale: D's own
          // target stands, rewritten into its slot.
          bin("btb_stale_target");
          btbq_[unsigned(x.dpc >> 5) & 1u].push_back({1, x.dpc, dt, bk, 0, p.bytes});
          f18_restart = true;
        }
        rp = lc->ras_ptr; rn = lc->ras_n; rt = lc->ras_top;
        if (k) {
          if (bk == BK::Ret) { k->ptgt = lc->target; k->ptgt_btb = lc->from_btb; }
          k->lk = lc->lk;
          k->listed = true;
          k->h = lc->h;
          k->lh = lc->lh;
          k->lh_idx = lc->lh_idx;
          k->bc = lc->c;
          k->btfn = lc->btfn;
        }
      } else if (bk != BK::None) {
        // A BTB miss: D allocates the window's entry; a ret's target is its
        // fall-through until its redirect writes the last one (FI-26 (5)).
        binW("btb_miss", warmOf(x));
        btbq_[unsigned(x.dpc >> 5) & 1u].push_back({1, x.dpc, bk == BK::Ret ? next : dt, bk, 0, p.bytes});
        // A ret, jump or call ends B's path here (its stop, or D's
        // redirect): the RAS is the point's, moved by the control itself.
        if (bk != BK::Branch) rasRestore(x, rp, rn, rt);
        if (bk == BK::Branch) {
          // BTFN as the fallback (F18 (9)), a decode redirect if taken.
          o.pred_taken = p.off < 0 || brk("btfn-fwd");
          target = o.pred_taken ? dt : next;
          if (o.pred_taken) { f18_restart = true; bin("btfn_taken"); }
        } else if (bk == BK::Ret) {
          // B pops the RAS; on an empty one D's fall-through stands (F18 (4)).
          uint64_t v = next;
          if (!rasPop(x, v)) { v = next; bin("ret_ras_empty"); }
          if (k) k->ptgt = v;
        } else {
          if (bk == BK::Call) rasPush(x, next);
          f18_restart = true;
        }
        if (bk != BK::Branch) rasSnap(x, rp, rn, rt);
        if (k) k->btfn = p.off < 0;
      }
      if (k) {
        k->pred = o.pred_taken;
        if (!lc) k->h = ph;
        k->ras_ptr = rp;
        k->ras_n = rn;
        k->ras_top = rt;
      }
      if (f18_restart) {
        x.h = ah;
        rasRestore(x, rp, rn, rt);
      }
    }
    if (park) {
      x.waiting |= x.group;
      x.longw = (x.longw & ~x.group) | (len == 4 ? x.group : 0u);
      // A park that leaves every live lane waiting is idle (F15 (21) (a)):
      // all_waiting with final_exit (FA-30), which a converged wait never
      // carries. brk idle-unmarked: left unmarked.
      if ((x.live & ~x.waiting) == 0 && !brk("idle-unmarked")) {
        o.all_waiting = o.final_exit = true;
        bin("fet_park_idle");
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
    if (p.kind == Kind::Jump || o.pred_taken) {
      // F15 (13)'s interim hold applies to a branch predicted taken too.
      if (p.kind == Kind::Branch && cfg_.hold_at_branch && !brk("hold-skip")) x.hold_ck = c;
      if (!cfg_.f18 || f18_restart) {
        aRestart(x, target);
        break;
      }
      // F18: predicted taken by its block. A has gone on to the target, so
      // the queue's next bytes are the target's: no bubble but the pairing
      // rule's. D is done with the block.
      if (lc && lc->taken) bpPopFront(x);
      x.bp_tb = true;
      x.bp_tb_landed = !x.bq.empty() && x.bq[0].vis <= now_;
      if (outWin(x, target)) faultAt(x, target, true, false, now_);
      break;
    }
    // F18: a false hit at a control not taken, or at a plain instruction:
    // the stream goes on at the fall-through, the FTQ and queue flushed.
    if (cfg_.f18 && f18_restart && p.kind != Kind::Ret && p.kind != Kind::Exit && !park) {
      aRestart(x, target);
      break;
    }
    // F7: the fall-through's carry out of the image block.
    if (outWin(x, target) && !x.fault_now)
      faultAt(x, target, true, false, now_);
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
      latArm(x, LatK::Switch, now_);
      if (brk("switch-early") && pickGroup(x)) x.a_go = now_ + 1;
      else x.pick_at = now_ + 1;
    }
  }
  done();
}

// ---- Slice 3: migration, kill, invalidate -----------------------------------

void Core::resetSlot(Slot &x) {
  // A new occupant, at a launch or a restore and only there: the generation
  // flips (F3's fill paragraph; F15 (22) (b)), so a fill or walk the old one
  // asked for never loads it. A kill does not flip it: its t+2 cleared the
  // slot's stream and its fill and walk waits, so until the next occupant
  // a return for it installs and wakes nothing.
  const bool gen = brk("launch-gen-keep") ? x.gen : !x.gen;
  const uint64_t occ = x.occ + 1;
  const uint64_t tok = x.tok + 1;   // the last occupant's read in flight loads nothing
  std::vector<uint8_t> lb = std::move(x.lb);
  x = Slot();
  x.lb = std::move(lb);
  x.gen = gen;
  x.occ = occ;
  x.tok = tok;
}

/// Assertion fet_gen_wrap (F15 (22) (b)): one generation bit is enough only
/// if a slot cannot take two new occupants while a fill or walk it asked for
/// is out; past that, the bit is the asker's again. If a kernel reaches it,
/// FA widens the generation.
void Core::genWrap(unsigned slot, uint64_t occ, const char *what) {
  if (slot >= cfg_.slots || slot_[slot].occ < occ + 2 || brk("gen-wrap-skip")) return;
  bin("fet_gen_wrap");
  fail("fet: a %s for slot %u returns after %llu new occupants (fet_gen_wrap, F15 (22) (b))", what,
       slot, (unsigned long long)(slot_[slot].occ - occ));
}

/// F7's code_bounds check: the start and end page of an instruction
/// within the warp's first and last code page (VA[47:16] each, FA-31 (2)).
bool Core::inBounds(const Slot &x, uint64_t va, unsigned bytes) const {
  const uint64_t m = cfg_.vpn_bits >= 64 ? ~uint64_t(0) : (uint64_t(1) << cfg_.vpn_bits) - 1;
  const uint64_t lo = x.code_bounds & m, hi = x.code_bounds >> cfg_.vpn_bits & m;
  const uint64_t sp = va >> cfg_.page_shift & m, ep = (va + (bytes ? bytes : 1) - 1) >> cfg_.page_shift & m;
  return sp >= lo && ep <= hi;
}

/// F7: va is out of the warp's image block. brk window-skip: never.
bool Core::outWin(const Slot &x, uint64_t va) const {
  return cfg_.pc_window < 64 && va >> cfg_.pc_window != x.win && !brk("window-skip");
}

/// F7: the stream's bytes end in a fault at va; A stops there.
void Core::faultAt(Slot &x, uint64_t va, bool now, bool nx, uint64_t vis) {
  x.fault_at = va;
  x.fault_now = now;
  x.fault_nx = nx;
  x.fault_vis = vis;
  if (x.miss != Miss::Fill) x.miss = Miss::Fault;   // a fill in flight still lands
}

/// An epoch notice (A-74): FET takes the epoch (at the end of t) and tells a
/// kill's from a demotion's by its held kill mask (F14 (1)).
void Core::notice(const RedirectIn &r) {
  const unsigned w = r.warp % 32;
  const int s = slotOf(r.warp, kill_held_ >> w & 1u);
  // Assertion (F15 (22) (f)): no kill notice lands for a warp_id after the
  // launch that cleared its held bit. One naming the killed slot while the
  // warp now holds another is the kill's; one naming the slot the warp was
  // relaunched into cannot be told from the new occupant's and is counted.
  if (!(kill_held_ >> w & 1u) && kill_late_[w] && r.tier1 == kill_late_[w] - 1u) {
    if (s != int(r.tier1) && !brk("kill-late-skip")) {
      fail("fet: warp %u's kill notice for slot %u lands after its relaunch (F15 (22) (f))", r.warp, r.tier1);
      return;
    }
    bin("kill_notice_after_relaunch");
  }
  if (kill_held_ >> w & 1u) {
    if (s < 0) { bin("notice_unheld"); return; }   // parked at the kill, or gone
    // The kill's notice: the slot's checkpoints clear, its counter is set
    // full (F14 (1), FI-5 (3)), and OOE sends nothing more for the warp.
    Slot &x = slot_[unsigned(s)];
    for (unsigned c = 0; c != cfg_.ckpts; ++c) freeCkpt(x, c);
    x.credits = cfg_.decq_max;
    discardStream(x);
    x.active = false;
    x.killed = false;
    x.kill_noticed = true;
    kill_wait_ &= ~(1u << w);
    bin("kill_notice");
    return;
  }
  if (s < 0) {
    fail("fet: an epoch notice for warp %u, which holds no tier-1 slot and is not killed", r.warp);
    return;
  }
  Slot &x = slot_[unsigned(s)];
  if (x.demoting) { fail("fet: a second demotion notice for warp %u", r.warp); return; }
  // F4 step 1: the stream stops; A and D empty. No credit is restored: what
  // D issued leaves through U with the old epoch, and OOE walks or drops it.
  if (x.stream) bin("stream_len", x.stream_len);
  discardStream(x);
  x.merge_wait = x.merge_bubble = false;
  x.pick_all = false;
  x.hold_ck = -1;
  x.miss = Miss::None;
  x.prio = false;
  x.demoting = true;
  x.beat_mask = 0;
  x.mig0 = false;
  bin("demote_notice");
}

/// A rewind beat (F4 step 2, TI-24 (3), TI-40): its lanes' PCs, applied the
/// cycle it lands.
void Core::beat(const RedirectIn &r) {
  const int s = slotOf(r.warp, kill_held_ >> (r.warp % 32) & 1u);
  if (kill_held_ >> (r.warp % 32) & 1u) {
    if (s < 0 && !brk("beat-after-kill")) fail("fet: a rewind beat for warp %u after its kill's notice (F13)", r.warp);
    else bin("beat_dropped_kill");
    return;
  }
  if (s < 0 || !slot_[unsigned(s)].demoting) {
    fail("fet: a rewind beat for warp %u, which is not demoting", r.warp);
    return;
  }
  Slot &x = slot_[unsigned(s)];
  const uint32_t lanes = r.taken & ((cfg_.lanes == 32) ? ~0u : ((1u << cfg_.lanes) - 1));
  // F13: no lane in two beats of one demotion. brk beat-twice: unchecked.
  if ((lanes & x.beat_mask) && !brk("beat-twice"))
    fail("fet: warp %u's lanes %08x named in two beats of one demotion", r.warp, lanes & x.beat_mask);
  const unsigned wlen = r.held_long ? 4 : 2;
  uint64_t pc = r.target;
  if (r.own_pc) {
    // OOE has no unretired uop of the held warp: FET's own PC less the
    // wait, and the beat's lanes must be one of its groups (OA 226).
    if (!r.rewind_held) fail("fet: warp %u's own_pc beat without rewind_held", r.warp);
    const unsigned l0 = unsigned(__builtin_ctz(lanes ? lanes : 1u));
    uint32_t g = 0;
    for (unsigned l = 0; l != cfg_.lanes; ++l)
      if ((x.live >> l & 1u) && x.pc[l] == x.pc[l0]) g |= 1u << l;
    if (!lanes || g != lanes)
      fail("fet: warp %u's own_pc beat names lanes %08x, not one group (%08x at %llx)", r.warp, lanes, g,
           (unsigned long long)x.pc[l0]);
    pc = x.pc[l0] - wlen;
    bin("rewind_own_pc");
  } else if (r.rewind_held) {
    pc = r.target - (brk("held-no-step") ? 0 : wlen);   // back over the converged wait, which retired
  }
  if (r.rewind_held) bin("rewind_held");
  for (unsigned l = 0; l != cfg_.lanes; ++l)
    if (lanes >> l & 1u) x.pc[l] = pc;
  x.live |= lanes;    // every lane a beat names is live (TI-27)
  x.beat_mask |= lanes;
  x.held = false;     // a demotion's beat clears held-ahead (TI-46 (b))
  x.ahead = 0;
  bin("rewind_beat");
}

/// ccv_rau_fet_mig, taken on landing, during a kill too (AR 480).
void Core::migCmd(const MigCmdIn &m) {
  const unsigned w = m.warp % cfg_.warps;
  if (kill_held_ >> (m.warp % 32) & 1u) { bin("mig_drop_killed"); return; }
  if (!m.restore) {
    const int s = slotOf(m.warp);
    if (s < 0 || unsigned(s) != m.tier1 || !slot_[unsigned(s)].demoting || slot_[unsigned(s)].mig0) {
      fail("fet: direction 0 for warp %u on tier-1 slot %u, which is not demoting it", m.warp, m.tier1);
      return;
    }
    Slot &x = slot_[unsigned(s)];
    x.mig0 = true;
    x.mig0_at = now_;
    parked_[w] = 1;
    ++migs_owed_;
    mig_owed_w_ |= 1u << (m.warp % 32);
    bin("mig_demote");
    return;
  }
  // Direction 1. A warp without the parked bit, a killed one's forced
  // restore included, returns its credit and does nothing (AR 492).
  if (!parked_[w]) { bin("mig_restore_stray"); return; }
  if (m.tier1 >= cfg_.slots) { fail("fet: a restore into tier-1 slot %u", m.tier1); return; }
  Slot &x = slot_[m.tier1];
  if (ckptLive(m.tier1) || x.restoring || (x.active && !x.killed && (x.live || x.demoting)))
    fail("fet: warp %u restores into slot %u, which still holds warp %u", m.warp, m.tier1, x.warp);
  conserved(x, m.warp, "restores");
  parked_[w] = 0;
  resetSlot(x);
  x.restoring = true;
  x.warp = m.warp;
  x.asid = m.asid;                 // FA-31 (1): direction 1 carries them again
  x.code_bounds = m.code_bounds;
  x.credits = cfg_.decq_max;       // reset at direction 1 (AR 480 (14))
  bin("mig_restore");
}

/// ccv_pca_fet_mig: the restored warp's state; FET takes it on landing,
/// waiting on nothing (AR 489). P at t+2: the PCs are flopped at t and the
/// tree registers at t+1, so the first D is at t+7 on an I-cache hit (F13).
void Core::restore(const MigState &m) {
  int s = -1;
  for (unsigned k = 0; k != cfg_.slots; ++k)
    if (slot_[k].restoring && slot_[k].warp == m.warp) s = int(k);
  if (s < 0) {
    bin(kill_held_ >> (m.warp % 32) & 1u ? "pca_drop_killed" : "pca_stray");   // its credit returns on landing
    return;
  }
  Slot &x = slot_[unsigned(s)];
  x.restoring = false;
  x.active = true;
  x.pc = m.pc;
  x.live = m.live;
  if (m.live && cfg_.pc_window < 64) x.win = m.pc[unsigned(__builtin_ctz(m.live))] >> cfg_.pc_window;
  x.ptr = m.ptr % cfg_.lanes;
  x.cnt = m.cnt;
  x.pick_at = now_ + (brk("restore-early") ? 1 : 2);
  x.start_cause = Stall::Redirect;
  latArm(x, LatK::Restore, now_);
  bin("restore");
}

/// F4 steps 3 to 6, in order.
void Core::demote(unsigned s) {
  Slot &x = slot_[s];
  // 3. Timed waiters back to their wait (AR 535), unless a release already
  // cleared them (FI-5 (2)) or a beat named them (their wait unretired: the
  // beat's PC is the wait's own). Barrier waiters stay past theirs.
  uint32_t back = x.waiting & x.timed & ~x.beat_mask;
  if (brk("timed-no-back")) back = 0;
  for (unsigned l = 0; l != cfg_.lanes; ++l)
    if (back >> l & 1u) x.pc[l] -= x.longw >> l & 1u ? 4 : 2;
  if (back) bin("demote_timed_back", unsigned(__builtin_popcount(back)));
  // 4. The warp's stopped, held-ahead, waiting, long and timed bits clear.
  x.stopped = x.waiting = x.longw = x.timed = 0;
  x.held = false;
  x.ahead = 0;
  // 5. The slot's checkpoints free. F18 (6): its histories, RAS and FTQ
  // clear; nothing of the predictor migrates.
  for (unsigned c = 0; c != cfg_.ckpts; ++c) freeCkpt(x, c);
  x.h = bp::Hist();
  x.ras_ptr = x.ras_n = 0;
  bqFlush(x);
  for (L0E &e : x.l0) e.v = false;
  x.a_i = 0;
  // 6. The pointer moves on to a live lane; the counter is set to N, so
  // lane r's group takes the first pick after the restore (TI-27 (c)).
  MigState m;
  m.warp = x.warp;
  m.pc = x.pc;
  m.live = x.live;
  unsigned ptr = x.ptr % cfg_.lanes;
  for (unsigned k = 0; m.live && !(m.live >> ptr & 1u) && k != cfg_.lanes; ++k) ptr = (ptr + 1) % cfg_.lanes;
  m.ptr = ptr;
  m.cnt = cfg_.fair_n;
  pca_q_.push_back({m, now_ + 1});
  if (brk("mig-twice")) pca_q_.push_back({m, now_ + 2});   // the control: a second one sent
  if (now_ - x.mig0_at > cfg_.mig_wait_watch) bin("mig_wait_cycles_over", now_ - x.mig0_at);
  // 7. The slot is free for a launch or a restore.
  x.active = false;
  x.demoting = false;
  x.mig0 = false;
  bin("demote");
}

/// t+2 of a kill (F14 (1)): the killed warps' streams empty, their slots'
/// generations flip, their parked bits clear. A demotion the kill overtakes
/// sends no ccv_fet_pca_mig (AR 490), nor does a restore go on.
void Core::killClear() {
  const uint32_t mask = kill_flop_->mask;
  kill_held_ |= mask;
  for (unsigned w = 0; w != 32; ++w)
    if (mask >> w & 1u) kill_late_[w] = 0;
  for (unsigned w = 0; w != cfg_.warps && w != 32; ++w)
    if (mask >> w & 1u) parked_[w] = 0;
  mig_owed_w_ &= ~mask;
  for (auto it = pca_q_.begin(); it != pca_q_.end();)
    if (mask >> (it->m.warp % 32) & 1u) {
      it = pca_q_.erase(it);
      --migs_owed_;
      bin("pca_mig_cancel_kill");
    } else {
      ++it;
    }
  for (Slot &x : slot_) {
    if (!(mask >> (x.warp % 32) & 1u)) continue;
    if (x.restoring) {   // PCA's PCs will be dropped on landing
      x.restoring = false;
      bin("kill_restoring");
      continue;
    }
    if (!x.active || x.killed) continue;
    if (x.demoting && x.mig0) --migs_owed_;
    if (x.stream) bin("stream_len", x.stream_len);
    discardStream(x);
    x.u.clear();
    x.redirect.reset();
    x.merge_wait = x.merge_bubble = false;
    x.hold_ck = -1;
    x.miss = Miss::None;
    x.prio = false;
    x.demoting = x.mig0 = false;
    x.killed = true;   // the generation stays: the next occupant flips it
    kill_wait_ |= 1u << (x.warp % 32);
    bin("kill_slot");
  }
  kill_cleared_ = true;
}

/// The ack's flop sets the cycle after the t+2 clear and the last killed
/// warp's notice; a killed slot with no live checkpoint and full credits
/// waits on no notice (FI-6 (1)). The bound runs from kill_valid.
void Core::killAck() {
  if (!kill_pending_ || !kill_cleared_) return;
  for (unsigned k = 0; k != cfg_.slots; ++k) {
    const Slot &x = slot_[k];
    if (!(x.active && x.killed) || !(kill_wait_ >> (x.warp % 32) & 1u)) continue;
    if (!ckptLive(k) && x.credits >= cfg_.decq_max && !brk("kill-ack-early")) {
      kill_wait_ &= ~(1u << (x.warp % 32));
      bin("kill_quiet");
    }
  }
  // A waited warp that holds no killed slot had its notice.
  for (unsigned w = 0; w != 32; ++w)
    if (kill_wait_ >> w & 1u) {
      bool held = false;
      for (const Slot &x : slot_) held = held || (x.active && x.killed && x.warp % 32 == w);
      if (!held) kill_wait_ &= ~(1u << w);
    }
  if (kill_wait_ && !brk("kill-ack-early")) return;
  kill_pending_ = false;
  ack_at_ = now_ + 1;
  bin("kill_ack_cycles", ack_at_ - kill_t_);
  if (ack_at_ - kill_t_ > cfg_.kill_ack_bound)
    fail("fet: the kill's ack at %llu, %llu cycles after kill_valid; CCV_FET_KILL_ACK_BOUND is %u",
         (unsigned long long)ack_at_, (unsigned long long)(ack_at_ - kill_t_), cfg_.kill_ack_bound);
}

/// ccv_cru_fet_inval, with launch closed (F9): every I-cache valid bit and
/// ITLB entry clear (in flops: one cycle), the line buffers and byte queues
/// clear, and every fill and walk outstanding is poisoned. inval_done
/// leaves from a flop once none can install.
void Core::invalidate() {
  for (const Slot &x : slot_)
    if (x.active && (x.live & ~x.waiting) && (x.stream || x.pick_at != UINT64_MAX))
      fail("fet: an invalidate while warp %u fetches (launch is closed)", x.warp);
  for (auto &set : ic_)
    for (Way &w : set) w.valid = false;
  for (Tlb &e : itlb_) e.valid = false;
  for (Slot &x : slot_) {
    x.lb_valid = false;
    x.lb_at = UINT64_MAX;
    x.q.clear();
    dropWait(x);
  }
  c0_.clear();   // c0's read goes too: its tags were read before the clear
  if (!brk("inval-no-poison")) {
    for (FillT &f : fill_)
      if (f.busy) f.poison = true;
    if (walk_.busy) walk_.poison = true;
    landed_.reset();   // a fill still writing: its line goes too
  }
  inval_wait_ = true;
  bin("inval");
}

// ---- F13 (2)'s live checks --------------------------------------------------

/// A cause lands: its slot's next first instruction is timed from t0.
void Core::latArm(Slot &x, LatK k, uint64_t t0) {
  x.lw = LatW();
  x.lw.k = k;
  x.lw.t0 = t0;
}

/// D issues the first instruction since the cause: exact against lat:: when
/// nothing held it and its bytes came in one chunk by one path, else binned
/// lat_<cause>_held. A launch or restore through the line buffer has no
/// stated figure (binned held). Every run in both hosts checks these, so
/// the kernels in the SV-hosted top run M0's microtests too (FI-24).
void Core::latCheck(Slot &x, unsigned len, bool fault) {
  const LatW w = x.lw;
  if (w.k == LatK::None) return;
  x.lw = LatW();
  static const char *const kName[] = {"", "redirect", "launch", "restore", "jump", "switch"};
  static const char *const kHeld[] = {"", "lat_redirect_held", "lat_launch_held", "lat_restore_held",
                                      "lat_jump_held", "lat_switch_held"};
  static const char *const kHit[][2] = {{"", ""},
                                        {"lat_redirect_lb", "lat_redirect_ic"},
                                        {"", "lat_launch_ic"},
                                        {"", "lat_restore_ic"},
                                        {"lat_jump_lb", "lat_jump_ic"},
                                        {"lat_switch_lb", "lat_switch_ic"}};
  const unsigned k = unsigned(w.k);
  const bool straddle = x.dpc % cfg_.chunk + len > cfg_.chunk;
  const bool lb = w.path == 1;
  if (w.k == LatK::Redirect && !fault) {
    // The penalty, held or not: F6's stages by the path the bytes came
    // through (the I-cache's when none), D's waits on B, and the rest.
    // brk pen-skew: a cycle more than D saw (its own control).
    const uint64_t tot = now_ + 1 - w.t0 + (brk("pen-skew") ? 1 : 0);
    const uint64_t fix = std::min<uint64_t>(tot, lb ? lat::kRedirectLb : lat::kRedirectIc);
    const uint64_t bp = std::min<uint64_t>(tot - fix, w.pen_bp);
    binW("pen_n", w.pen_warm);
    binWv("pen_cycles", w.pen_warm, tot);
    binWv("pen_fixed", w.pen_warm, fix);
    binWv("pen_bp_late", w.pen_warm, bp);
    binWv("pen_other", w.pen_warm, tot - fix - bp);
    static const unsigned kEdge[] = {4, 8, 9, 10, 12, 16, 24, 32, 64};
    static const char *const kHist[] = {"pen_le4", "pen_le8", "pen_9", "pen_10", "pen_le12", "pen_le16",
                                        "pen_le24", "pen_le32", "pen_le64", "pen_gt64"};
    unsigned b = 0;
    while (b != 9 && tot > kEdge[b]) ++b;
    binW(kHist[b], w.pen_warm);
  }
  if (fault || w.held || straddle || !w.path || (lb && (w.k == LatK::Launch || w.k == LatK::Restore))) {
    bin(kHeld[k]);
    return;
  }
  const unsigned ic = lb ? 0 : lat::kLbMissExtra;
  unsigned want = 0;
  uint64_t got = now_ + 1 - w.t0;   // leaves at the end of U, d+1
  switch (w.k) {
  case LatK::Redirect: want = lb ? lat::kRedirectLb : lat::kRedirectIc; break;
  case LatK::Launch: want = lat::kLaunchIc; break;
  case LatK::Restore: want = lat::kRestoreIc; break;
  case LatK::Jump: want = 1 + lat::kJumpBubble + ic; got = now_ - w.t0; break;
  case LatK::Switch: want = 1 + lat::kSwitchEmpty + ic; got = now_ - w.t0; break;
  case LatK::None: break;
  }
  // brk lat-skew: the check expects a cycle more (its own control).
  if (brk("lat-skew")) ++want;
  if (got != want)
    fail("fet: warp %u's first instruction at %llx after its %s at %llu took %llu cycles through the %s, "
         "expected %u (F13 (2), nothing held it)",
         x.warp, (unsigned long long)x.dpc, kName[k], (unsigned long long)w.t0, (unsigned long long)got,
         lb ? "line buffer" : "I-cache", want);
  else
    bin(kHit[k][lb ? 0 : 1]);
}

Stall Core::missStall(const Slot &x) const {
  switch (x.miss) {
  case Miss::Fill: return Stall::IcMiss;
  case Miss::Itlb: return Stall::ItlbWalk;
  case Miss::Port: return Stall::PortLost;
  case Miss::Read: return Stall::IcRead;
  case Miss::Fault: return Stall::IcRead;   // the fault's bytes are not yet D's
  case Miss::None: break;
  }
  return Stall::IcRead;
}

// ---- A: the line buffer, or a request to fet_ic ----------------------------

/// A's chunk at a_next into the queue, from its first byte at the head
/// offset, and A on to the next chunk. Under F18 A reads only its block's
/// bytes: a block that ends at a taken control mid-chunk stops there, and
/// aSync takes A to its next PC (no lost cycle).
void Core::pushChunk(Slot &x, uint64_t va, const uint8_t *src, uint64_t vis) {
  const unsigned skip = x.head_skip;
  unsigned lim = cfg_.chunk;
  if (cfg_.f18 && !x.a_free && x.a_i < x.bq.size()) {
    const Block &b = x.bq[x.a_i];
    if (b.end < va + lim) lim = unsigned(b.end - va);
  }
  for (unsigned k = skip; k < lim; ++k) x.q.push_back({src[k], vis, va + k});
  if (lim < cfg_.chunk) {
    x.head_skip = lim;   // A stands at the block's end until aSync moves it
  } else {
    x.head_skip = 0;
    x.a_next += cfg_.chunk;
  }
}

void Core::dropWait(Slot &x) {
  ++x.tok;
  x.lead.on = false;
  x.miss = Miss::None;
  x.retry_own = false;
}

bool Core::ownFill(unsigned s) const {
  for (const FillT &f : fill_)
    if (f.busy && f.slot == s) return true;
  return false;
}

void Core::access(unsigned s, size_t occ) {
  Slot &x = slot_[s];
  if (!x.active || !x.stream || now_ < x.a_go || x.miss != Miss::None) return;
  // F18 (2): A follows the FTQ's head block, and waits only on an empty FTQ.
  if (!aMay(x)) { bin("a_ftq_wait"); return; }
  const uint64_t va = x.a_next, line = lineOf(va);
  // F7: A fetches nothing out of the image block. D faults what needs it.
  if (outWin(x, va)) {
    if (x.fault_now) x.miss = Miss::Fault;   // D already holds the carry's fault
    else faultAt(x, va, false, false, now_ + 1);
    return;
  }
  if (x.lb_valid && x.lb_line == line) {
    if (x.lb_at > now_) {   // the line is still loading (to c6 at two accesses a line)
      bin("lb_load_wait");
      latHold(x);
      return;
    }
    // F14 (9): a chunk from the line buffer while the registered occupancy
    // leaves room for it.
    if (occ + cfg_.chunk > cfg_.byteq) { latHold(x); return; }
    if (!x.lw.path) x.lw.path = 1;
    pushChunk(x, va, &x.lb[va % cfg_.line], now_ + 1);
    bin("lb_hit");
    return;
  }
  // A line-buffer miss asks at once (F16 (0)'s early next-line request,
  // FI-20 (4)): queue room gates only the chunk's entry at c4. brk
  // early-off: it waits for room, as before F16.
  if (brk("early-off") && occ + cfg_.chunk > cfg_.byteq) return;
  if (cfg_.perfect_line) {
    std::vector<uint8_t> data;
    if (cfg_.perfect_line(line, data)) {
      // CCV_FET_PERFECT: a hit granted at once, no ITLB and no banks.
      x.miss = Miss::Read;
      x.miss_line = line;
      x.lead.on = true;
      x.lead.at = now_ + 4;
      x.lead.lb_at = now_ + (accesses() == 1 ? 5 : 7);
      x.lead.va = va;
      x.lead.data = std::move(data);
      if (!x.lw.path) x.lw.path = 2;
      bin("perfect_hit");
      return;
    }
  }
  x.miss = Miss::Port;
  x.miss_line = line;
  if (!x.lw.path) x.lw.path = 2;
  bin("lb_miss");
}

// ---- fet_ic: c0 (grant, ITLB), c1 (tags, result), c3 (rdata), c4 (lead) ---

unsigned Core::accesses() const {
  if (cfg_.line_accesses) return cfg_.line_accesses;
  const uint64_t bank = uint64_t(cfg_.icache_sets) * cfg_.icache_ways * cfg_.chunk;
  return bank >= cfg_.sram_min ? 1u : 2u;
}

bool Core::ceFree(uint64_t c) const {
  return !ce_.count(c - 1) && !ce_.count(c) && !ce_.count(c + 1);
}

void Core::ceBook(uint64_t c, int what) {
  // Assertion sram_ce_every_other: ccv_common_sram_1rw takes ce at most
  // every other cycle (MACRO-1); a read and a fill's write never meet.
  if (ce_.count(c) || ce_.count(c - 1) || ce_.count(c + 1))
    fail("fet: the I-cache banks take ce at %llu next to another (sram_ce_every_other; %s)",
         (unsigned long long)c, what == 2 ? "a fill's write" : "a read");
  ce_[c] = what;
}

void Core::arbitrate() {
  while (!ce_.empty() && ce_.begin()->first + 1 < now_) ce_.erase(ce_.begin());
  std::vector<unsigned> want;
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    const Slot &x = slot_[s];
    if (!x.active || !x.stream) continue;
    if (x.miss == Miss::Port) {
      // F16 (12): a slot whose own fill is out looks up its new line at
      // once; only a miss that took the retry waits for that fill to land
      // (one fill a slot, F3), and does not poll. brk lookup-hold: every
      // request waits for it.
      if (x.retry_own || brk("lookup-hold"))
        if (ownFill(s)) continue;
      want.push_back(s);
    } else if (x.miss == Miss::Itlb && !walk_.busy && now_ >= walk_done_at_) {
      want.push_back(s);
    }
  }
  if (want.empty()) return;
  // F16 (11) (6): request-cycles spent waiting for a grant, beside
  // lb_load_wait (diagnostic since F16 (13): FA rev 117).
  bin("port_wait", want.size() - 1);
  // c0 grants a read only where the banks may take its ce: at c1, and at c3
  // too when a line takes two accesses (F16 (11) (4)). So the port serves a
  // line every 4 cycles at 32 sets (16 KiB), or every 2 at 64 sets and up
  // (F16 (13)'s 64 KiB default), and never meets a fill's write. brk
  // ce-adjacent: the rule ignored.
  const unsigned n = accesses();
  bool ok = true;
  int by = 0;
  for (unsigned a = 0; a != n; ++a) {
    const uint64_t c = now_ + 1 + 2 * a;
    for (uint64_t k = c - 1; k <= c + 1; ++k)
      if (ce_.count(k)) { ok = false; by = std::max(by, ce_.at(k)); }
  }
  if (!ok && !brk("ce-adjacent")) {
    bin(by == 2 ? "port_lost_fill" : "port_busy", want.size());
    bin("port_wait");   // the one the grant would have gone to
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
  Slot &x = slot_[unsigned(g)];
  x.prio = false;
  x.retry_own = false;
  for (unsigned a = 0; a != n; ++a) ceBook(now_ + 1 + 2 * a, 1);
  // c0: the ITLB on the granted VA; PPN, execute and the slot are flopped.
  Rd r;
  r.slot = unsigned(g);
  r.tok = x.tok;
  r.c0 = now_;
  r.va = x.a_next;
  r.gen = x.gen;
  r.occ = x.occ;
  r.asid = x.asid;
  r.tlb = tlbLookup(x, r.va, r.pa, r.exec);
  c0_.push_back(r);
  x.miss = Miss::Read;
}

bool Core::tlbLookup(Slot &x, uint64_t va, uint64_t &pa, bool &exec) {
  const uint64_t vpn = va >> cfg_.page_shift;
  for (const Tlb &e : itlb_)
    if (e.valid && e.asid == x.asid && e.vpn == vpn) {
      pa = e.ppn << cfg_.page_shift | (va & ((uint64_t(1) << cfg_.page_shift) - 1));
      exec = e.exec;
      return true;
    }
  return false;
}

void Core::c1() {
  std::vector<Rd> rs;
  rs.swap(c0_);
  for (const Rd &r : rs) {
    if (r.c0 + 1 != now_) fail("fet: c0's read of %llu acted on at %llu", (unsigned long long)r.c0,
                               (unsigned long long)now_);
    Slot &x = slot_[r.slot];
    // A slot that dropped its request since c0 takes nothing from it; a
    // miss is still tracked and sent, and installs (FI-20 (6)).
    const bool mine = x.active && x.tok == r.tok && x.miss == Miss::Read;
    const uint64_t line = lineOf(r.va);
    if (!r.tlb) {
      // An ITLB miss: the request drops; one walk is outstanding (F3),
      // sent from c1's flop at c2 (FI-20 (3)).
      bin("itlb_miss");
      if (mine) x.miss = Miss::Itlb;
      if (!walk_.busy) {
        walk_ = {true, r.slot, r.gen, r.va >> cfg_.page_shift, r.asid, false, r.occ};
        itlb_out_next_ = ItlbOut{r.va >> cfg_.page_shift, r.asid};
      }
      continue;
    }
    // F3, F7: execute = 0 is F-FETCH at the instruction's PC. Nothing is
    // filled; A stops, and D faults the instruction that needs these bytes
    // once the ones before it are in the queue, when a hit's chunk would
    // be (c5). brk noexec-skip: fetched anyway.
    if (!r.exec && !brk("noexec-skip")) {
      bin("itlb_noexec");
      if (mine) faultAt(x, r.va, false, true, r.c0 + 5);
      continue;
    }
    const uint64_t pa_line = r.pa / cfg_.line * cfg_.line;
    const unsigned set = setOf(pa_line);
    int hit = -1;
    for (unsigned w = 0; w != cfg_.icache_ways && hit < 0; ++w)
      if (ic_[set][w].valid && ic_[set][w].pa_line == pa_line) hit = int(w);
    const bool own = ownFill(r.slot);   // F16 (12): a lookup while its fill is out
    if (own) bin(hit >= 0 ? "lookup_during_fill_hit" : "lookup_during_fill_miss");
    if (hit >= 0) {
      // A hit: the banks read at c1, rdata at c3 with the data lead, and
      // at c4 the slot's line buffer and queue (F16 (0)); under the 32-set
      // knob the other half's read at c3 completes the line at c6.
      plruTouch(set, unsigned(hit));
      bin("ic_hit");
      if (!mine) continue;
      x.lead.on = true;
      x.lead.at = brk("lb-miss-free") ? now_ : r.c0 + 4;
      x.lead.lb_at = r.c0 + (accesses() == 1 ? 5 : 7);
      x.lead.va = r.va;
      x.lead.data = ic_[set][unsigned(hit)].data;
      continue;
    }
    // A miss. Its line's fill landing now: the lookup retries (F16 (3)).
    if (pa_line == landed_now_pa_) {
      bin("ic_retry_fill");
      if (mine) x.miss = Miss::Port;
      continue;
    }
    bin("ic_miss");
    if (mine) {
      x.miss = Miss::Fill;
      x.miss_line = line;
      x.miss_pa = pa_line;
    }
    // A miss to a line already being filled waits on that fill's id.
    // A fill of the slot's own under another generation (its last
    // occupant's) wakes nothing here (F2), so the miss does not join it but
    // takes the retry below.
    bool shared = false;
    for (const FillT &f : fill_)
      if (f.busy && f.pa_line == pa_line && !(f.slot == r.slot && f.gen != r.gen) && !brk("fill-dup"))
        shared = true;
    if (shared) { bin("fill_shared"); continue; }
    // F16 (12): the slot's own fill is out, so this miss takes the retry
    // and asks again at the first c0 after that fill lands (one fill a
    // slot); its line is not yet asked for.
    if (own) {
      bin("lookup_retry");
      if (mine) { x.miss = Miss::Port; x.retry_own = true; }
      continue;
    }
    bool sent = false;
    for (unsigned id = 0; id != cfg_.fill_ids && !sent; ++id)
      if (!fill_[id].busy) {
        fill_[id] = {true, r.slot, r.gen, pa_line, line, false, r.occ};
        ifill_out_next_ = IfillOut{id, pa_line};   // from c1's flop at c2
        sent = true;
      }
    if (!sent) fail("fet: no fill id free for slot %u (one a slot, %u ids)", r.slot, cfg_.fill_ids);
  }
}

void Core::c4(const std::vector<size_t> &occ) {
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    Slot &x = slot_[s];
    if (!x.lead.on || x.lead.at != now_) continue;
    x.lead.on = false;
    // The slot's own copy of the lead: its line buffer takes the line, and
    // its queue the chunk if the registered occupancy leaves room (F16 (0)).
    x.lb_valid = true;
    x.lb_line = lineOf(x.lead.va);
    x.lb = x.lead.data;
    x.lb_at = brk("lb-miss-free") ? now_ + 1 : x.lead.lb_at;
    // A's next chunk, at its current offset: a jump in the line since c0
    // kept the wait (F16 (10) (7)).
    if (lineOf(x.a_next) == x.lb_line && occ[s] + cfg_.chunk <= cfg_.byteq && aMay(x) &&
        lineOf(x.a_next) == x.lb_line) {
      pushChunk(x, x.a_next, &x.lead.data[x.a_next % cfg_.line], now_ + 1);
    } else {
      bin("lead_no_room");
    }
    x.miss = Miss::None;
  }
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

void Core::fillLanded(const FillIn &f, const std::vector<size_t> &occ) {
  if (f.req_id >= cfg_.fill_ids || !fill_[f.req_id].busy) {
    fail("fet: a fill for req_id %u, which is not outstanding", f.req_id);
    return;
  }
  if (f.data.size() != cfg_.line) fail("fet: a fill of %zu bytes", f.data.size());
  if (fill_[f.req_id].poison) {   // asked before an invalidate: dropped on landing (F9)
    fill_[f.req_id] = FillT();
    bin("fill_poisoned");
    return;
  }
  // F16 (10) (2): one fill flop, holding the newest fill. A fill that lands
  // before the last is written replaces it, and the older is not installed
  // (its slots loaded when it landed); its write's ce goes with it. brk
  // fill-drop-newest: the newer is the one dropped.
  // At 32 sets (16 KiB) the older's first write may have cleared its way's valid
  // bit; the way stays invalid (F16 (11) (5)).
  bool install = true;
  if (landed_) {
    bin("fill_install_dropped");
    if (brk("fill-drop-newest")) {
      install = false;
    } else {
      for (size_t k = landed_->done; k != landed_->writes.size(); ++k) {
        const auto it = ce_.find(landed_->writes[k]);
        if (it != ce_.end() && it->second == 2) ce_.erase(it);
      }
      landed_.reset();
    }
  }
  const FillT t = fill_[f.req_id];
  genWrap(t.slot, t.occ, "fill");
  Land l;
  l.data = f.data;
  l.id = f.req_id;
  l.at = now_;
  l.pa_line = t.pa_line;
  // The victim is chosen when the fill lands: an invalid way, else PLRU.
  l.set = setOf(l.pa_line);
  l.way = plruVictim(l.set);
  for (unsigned w = 0; w != cfg_.icache_ways; ++w)
    if (!ic_[l.set][w].valid) { l.way = w; break; }
  // The write's ce: t+1 from the fill flop, unless a read's ce fell at t
  // (granted at t-1, before fet_ic's valid flop held the fill); then the
  // first cycle the banks may take it (FI-20 (1)). Priority (1): no read
  // is granted where it would meet the write.
  // The writes: the first n legal ce from t+1 (t+1, and t+3 at 32 sets,
  // when nothing moves them; F16 (10) (1), F16 (11) (5)).
  if (install) {
    uint64_t w = now_ + 1;
    for (unsigned a = 0; a != accesses(); ++a, w += 2) {
      const uint64_t want = w;
      while (!ceFree(w)) ++w;
      if (w != want) bin("fill_write_slip");
      ceBook(w, 2);
      l.writes.push_back(w);
    }
    landed_ = l;
  }
  landed_now_pa_ = l.pa_line;
  fill_[f.req_id].busy = false;
  // Each waiting slot loads its line buffer and, if A's next chunk is in
  // the line and the queue has room, its queue from the landed payload at
  // the end of t: D at t+1 (F16 (0)). A slot relaunched or restored since
  // it asked (its generation differs) loads nothing (F2, F15 (22) (b)).
  for (unsigned s = 0; s != cfg_.slots; ++s) {
    Slot &x = slot_[s];
    if (!x.active) continue;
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
    x.lb_at = now_ + 1;
    const bool late = brk("fill-d-late");
    if (lineOf(x.a_next) == x.miss_line && occ[s] + cfg_.chunk <= cfg_.byteq && aMay(x) &&
        lineOf(x.a_next) == x.miss_line) {
      pushChunk(x, x.a_next, &l.data[x.a_next % cfg_.line], late ? now_ + 2 : now_ + 1);
    }
    x.miss = Miss::None;
    bin("fill_load");
  }
}

void Core::fillWrite() {
  if (!landed_ || landed_->done == landed_->writes.size() || now_ != landed_->writes[landed_->done]) return;
  // From the fill flop. At 32 sets the first half's write clears the victim
  // way's valid bit and the second writes its tag and sets valid (F16 (11)
  // (5)); at one access a line, one write does both.
  Land &l = *landed_;
  Way &w = ic_[l.set][l.way];
  if (++l.done != l.writes.size()) {
    w.valid = false;
    return;
  }
  w.valid = true;
  w.pa_line = l.pa_line;
  w.data = l.data;
  plruTouch(l.set, l.way);
  landed_.reset();
}


// ---- F18: B, the FTQ, and A following it (FA-41) ---------------------------
//
// B's lookup is computed whole at B1 from the tables and the slot's
// histories then; its block is written to the FTQ at the end of B3 and A
// and D see it from vis = B1 + CCV_FET_BP_LOOP. The histories and RAS move
// at B1 here, which is the same as at B3: nothing else of the slot's moves
// them in between, and a flush discards the lookup in flight. L0 waits on
// FI-28 (1).

void Core::rasSnap(const Slot &x, unsigned &ptr, unsigned &n, uint64_t &top) const {
  ptr = x.ras_ptr;
  n = x.ras_n;
  top = x.ras[x.ras_ptr];
}

void Core::rasRestore(Slot &x, unsigned ptr, unsigned n, uint64_t top) {
  x.ras_ptr = ptr;
  x.ras_n = n;
  x.ras[ptr] = top;
}

void Core::rasPush(Slot &x, uint64_t v) {
  const unsigned m = std::min<unsigned>(cfg_.ras, unsigned(x.ras.size()));
  x.ras_ptr = (x.ras_ptr + 1) % m;
  x.ras[x.ras_ptr] = v;
  // F18 (4): an overflow drops the oldest. ras_over counts the mispredicts
  // it costs, once rets are predicted (slice C); this counts the drops.
  if (x.ras_n == m) binW("ras_overflow", warmOf(x));
  else ++x.ras_n;
}

bool Core::rasPop(Slot &x, uint64_t &v) {
  const unsigned m = std::min<unsigned>(cfg_.ras, unsigned(x.ras.size()));
  if (!x.ras_n || brk("ras-empty")) return false;
  v = x.ras[x.ras_ptr];
  x.ras_ptr = (x.ras_ptr + m - 1) % m;
  --x.ras_n;
  return true;
}

void Core::bpRestart(Slot &x, uint64_t pc) {
  if (!cfg_.f18) return;
  bqFlush(x);
  x.a_i = 0;
  x.a_free = true;
  x.b_pc = pc;
  x.b_at = 0;   // with a_go: B's first lookup at A's first cycle (F18 (2))
  x.bp_tb = x.bp_late_false = false;
}

void Core::bpPopFront(Slot &x) {
  if (x.bq.empty() || x.a_i == 0) {
    fail("fet: warp %u's D passes a block A has not read (F18)", x.warp);
    return;
  }
  if (x.bq.front().l0) x.l0_done.push_back(x.bq.front());   // passed before its B3
  x.bq.pop_front();
  --x.a_i;
  lhTrim(x);
}

Core::Block Core::bLook(Slot &x, unsigned s, const Force *f) {
  // f: the walk along L0's path (FI-29 (2)): the controls before L0's taken
  // control go on not taken, it is taken to L0's next PC, and the walk ends
  // there. Its bins are the full walk's, so it counts none.
  using K = bp::Btb::K;
  Block b;
  b.start = x.b_pc;
  const uint64_t win = b.start >> 5;
  b.end = b.next = (win + 1) << 5;
  b.h0 = x.h;
  rasSnap(x, b.ras_ptr, b.ras_n, b.ras_top);
  bp::Btb::List e;
  if (!brk("btb-off")) e = btb_.list(win, !f);
  bool forced = false;
  auto act = [&](BCtl &k, bool taken) {
    switch (k.kind) {
    case K::Branch: {
      const bp::Look o = dir_.look(s, k.pc, k.c, k.btfn, x.h);
      k.taken = brk("dir-nt") ? false : o.pred;
      if (f) k.taken = taken;
      k.lh = o.lh;
      k.lh_idx = o.lh_idx;
      k.lk = o;
      bp::Dir::shift(x.h, k.pc, k.taken);
      const uint16_t v = uint16_t(o.lh << 1 | (k.taken ? 1u : 0u));
      bLh(x, s, o.lh_idx, v);
      if (!f) bin(o.pred == o.local && o.pred != o.tage ? "bp_pick_local" : "bp_pick_tage");
      break;
    }
    case K::Jump: k.taken = true; break;
    case K::Call: k.taken = true; rasPush(x, k.pc + k.len); break;
    case K::Ret: {
      k.taken = true;
      uint64_t v = 0;
      if (rasPop(x, v)) k.target = v;
      else { if (!f) binW("ret_btb", warmOf(x)); k.from_btb = true; }   // F18 (4): the BTB's held target
      break;
    }
    case K::None: break;
    }
    if (f && k.pc == f->cpc) k.target = f->next;
    rasSnap(x, k.ras_ptr, k.ras_n, k.ras_top);
  };
  {
    // F18 (13), rev 227: c is 0 for the lowest control the window's
    // entries list, and 1 for the rest.
    for (unsigned i = 0; i != e.n; ++i) {
      const bp::Btb::Ctl &t = e.c[i];
      const unsigned c = i == 0 ? 0u : 1u;
      const uint64_t pc = (win << 5) + 2 * t.off;
      if (pc < b.start) continue;
      if (f && f->kind != K::None && pc > f->cpc) break;
      if (f && pc != f->cpc && t.kind != K::Branch) continue;   // not on L0's path
      BCtl k;
      k.pc = pc;
      k.kind = t.kind;
      k.c = c;
      k.len = t.len;
      k.target = t.target;
      k.h = x.h;
      k.btfn = t.target < pc;
      const bool end = f && pc == f->cpc;
      if (end) { k.kind = f->kind; k.len = f->len; forced = true; }
      act(k, end);
      b.ctl.push_back(k);
      if (k.taken) {
        b.taken = true;
        b.end = pc + k.len;
        b.next = k.target;
        break;
      }
    }
  }
  if (f && f->kind != K::None && !forced) {
    // L0 names a control the BTB no longer lists: its own, taken.
    BCtl k;
    k.pc = f->cpc;
    k.kind = f->kind;
    k.len = f->len;
    k.target = f->next;
    k.h = x.h;
    k.btfn = f->next < f->cpc;
    act(k, true);
    b.ctl.push_back(k);
    b.taken = true;
  }
  if (f) { b.end = f->end; b.next = f->next; b.taken = f->kind != K::None; }
  return b;
}

int Core::l0Find(const Slot &x, uint64_t start) const {
  for (unsigned i = 0; i != std::min<unsigned>(cfg_.l0, unsigned(x.l0.size())); ++i)
    if (x.l0[i].v && x.l0[i].start == start) return int(i);
  return -1;
}

void Core::bLh(Slot &x, unsigned s, unsigned idx, uint16_t v) {
  x.lhlog.push_back({idx, dir_.lhAt(s, idx), v});
  dir_.writeLh(s, idx, v);
}

void Core::lhUndo(Slot &x, unsigned s, uint64_t mark) {
  while (lhMark(x) > mark && !x.lhlog.empty()) {
    dir_.writeLh(s, x.lhlog.back().idx, x.lhlog.back().was);
    x.lhlog.pop_back();
  }
}

void Core::lhTrim(Slot &x) {
  const uint64_t keep = x.bq.empty() ? lhMark(x) : x.bq.front().lhpos;
  while (x.lhlog_base < keep && !x.lhlog.empty()) {
    x.lhlog.pop_front();
    ++x.lhlog_base;
  }
}

void Core::l0Write(Slot &x, uint64_t start, uint64_t end, uint64_t next, bool taken, const std::vector<BCtl> &ctl) {
  const unsigned n = std::min<unsigned>(cfg_.l0, unsigned(x.l0.size()));
  if (!n) return;
  int i = l0Find(x, start);
  if (i < 0) {
    i = 0;
    for (unsigned k = 0; k != n; ++k) {
      if (!x.l0[k].v) { i = int(k); break; }
      if (x.l0[k].lru < x.l0[unsigned(i)].lru) i = int(k);
    }
  }
  L0E &e = x.l0[unsigned(i)];
  const BCtl *k = taken && !ctl.empty() ? &ctl.back() : nullptr;
  e.v = true;
  e.start = start;
  e.end = end;
  e.next = next;
  e.kind = k ? k->kind : bp::Btb::K::None;
  e.cpc = k ? k->pc : 0;
  e.len = k ? k->len : 0;
  // FI-29 (6), rev 233: the history record, the block's guarded branches
  // as B3 made them (the lowest l0_rec of them when pricing a short one).
  e.nrec = 0;
  for (const BCtl &q : ctl)
    if (q.kind == bp::Btb::K::Branch && e.nrec < std::min<unsigned>(cfg_.l0_rec, 4))
      e.rec[e.nrec++] = {q.pc, q.lh_idx, q.taken};
  e.lru = ++x.l0_clock;
  bin("l0_write");
}

void Core::bqFlush(Slot &x) {
  x.bq.clear();
  x.lhlog_base += x.lhlog.size();   // the local histories stand as written (repair is the checkpoint's)
  x.lhlog.clear();
  x.l0_done.clear();   // a flush discards the lookups in flight
  x.l0p = false;
}

// F18 (14) and FI-29 (2): an L0 block's B3. Confirmed, L0's entry is
// touched. Differing, B3 overrides while D has not passed the block (its
// block replaces L0's, the FTQ behind it flushes, and B goes on from B3's
// next PC); once D has issued the block's end, L0's prediction stands
// (l0_stand). Either way L0 is rewritten with B3's result. Blocks whose
// start missed L0 are written to it as they land.
void Core::l0Check(Slot &x) {
  const unsigned s = unsigned(&x - slot_.data());
  auto writeAlt = [&](const Block &b) {
    const L0Alt &a = *b.alt;
    l0Write(x, b.start, a.end, a.next, a.taken, a.ctl);
  };
  while (!x.l0_done.empty() && x.l0_done.front().full_vis <= now_) {
    const Block &b = x.l0_done.front();
    if (b.differ) {
      binW("l0_stand", warmOf(x));
      writeAlt(b);
    } else {
      const int i = l0Find(x, b.start);
      if (i >= 0) x.l0[unsigned(i)].lru = ++x.l0_clock;
      bin("l0_confirm");
      // A stale record once D passed the block: L0 takes B3's record and
      // the histories stand, as at an l0_stand (FI's reading of rev 235).
      if (b.rec_stale) {
        binW("l0_rec_stale_late", warmOf(x));
        writeAlt(b);
      }
    }
    x.l0_done.pop_front();
  }
  for (size_t i = 0; i < x.bq.size(); ++i) {
    Block &b = x.bq[i];
    if (b.l0_write && b.vis <= now_) {
      b.l0_write = false;
      l0Write(x, b.start, b.end, b.next, b.taken, b.ctl);
    }
    if (!b.l0 || b.full_vis > now_) continue;
    b.l0 = false;
    const bool hist = !b.differ && b.rec_stale && !brk("l0-stale-keep");
    if (!b.differ) {
      const int e = l0Find(x, b.start);
      if (e >= 0) x.l0[unsigned(e)].lru = ++x.l0_clock;
      bin("l0_confirm");
      if (!hist) continue;
      // Rev 235 (FI-31): a confirm whose branch list differs from L0's
      // record overrides the histories; the block stands.
      binW("l0_hist_override", warmOf(x));
    } else {
      if (brk("l0-override-off")) { binW("l0_stand", warmOf(x)); writeAlt(b); continue; }
      binW("l0_override", warmOf(x));
    }
    writeAlt(b);
    const L0Alt &a = *b.alt;
    // A past the block: its bytes after the block's end leave the queue,
    // and A stands at L0's end of the block again.
    const uint64_t old_end = b.end;
    if (x.a_i > i) {
      size_t keep = 0;
      for (size_t j = 0; j <= i; ++j) keep += x.bq[j].end - (j == 0 ? std::max(x.dpc, x.bq[0].start) : x.bq[j].start);
      if (keep > x.q.size() || (keep && x.q[keep - 1].va != old_end - 1)) {
        fail("fet: warp %u's queue does not end block %llx at %llx (L0 override)", x.warp,
             (unsigned long long)b.start, (unsigned long long)old_end);
        return;
      }
      x.q.erase(x.q.begin() + long(keep), x.q.end());
      x.a_i = unsigned(i);
      aGo(x, old_end);
    }
    b.end = a.end;
    b.next = a.next;
    b.taken = a.taken;
    b.ctl = a.ctl;
    b.differ = false;
    b.rec_stale = false;
    x.bq.erase(x.bq.begin() + long(i) + 1, x.bq.end());
    x.l0p = false;
    // The histories go back to the block's start and take B3's block
    // (rev 233); every younger lookup of the slot restarts.
    lhUndo(x, s, b.lhpos);
    for (const LhW &w : a.lhw) bLh(x, s, w.idx, w.now);
    x.h = a.h;
    rasRestore(x, a.ras_ptr, a.ras_n, a.ras_top);
    x.b_pc = a.next;
    x.b_at = now_;
    break;
  }
}

void Core::bpTrain(const Ckpt &c, bool taken, bool warm) {
  // F18 (13): the duplicate filter checks at enqueue; a duplicate never
  // takes a queue entry (FI's reading, FI-29: the local table and chooser
  // of a duplicate do not train either).
  if (!brk("filter-off") && dir_.dup(c.br_pc, c.h, taken)) { binW("bp_filtered", warm); return; }
  Upd u;
  u.pc = c.br_pc;
  u.c = c.bc;
  u.btfn = c.btfn;
  u.taken = taken;
  u.h = c.h;
  u.lh = c.lh;
  u.lk = c.lk;
  auto &q = updq_[unsigned(u.pc >> 5) & 1u];
  if (q.size() >= cfg_.upd_q) { binW("upd_drop", warm); return; }
  q.push_back(u);
}

void Core::bpBtbWrite(const BtbW &w) {
  if (w.what == 1) {
    bool bumped = false;
    if (btb_.allocate(w.pc, w.kind, w.target, w.len, &bumped, !brk("btb-keep-any")) < 0) bin("btb_unlisted");
    else bin("btb_alloc");
    if (bumped) bin("btb_bump");
  } else if (w.what == 2) {
    btb_.setTarget(w.pc, w.kind, w.target);
  } else if (w.what == 3) {
    btb_.invalidate(w.pc, w.kind);
    bin("btb_inval");
  }
}

void Core::bStage() {
  if (!cfg_.f18) return;
  bool used[2] = {false, false};
  // F18 (13), rev 222: a bank whose update queue is full gives its read
  // port to the update for this cycle; B's lookup there waits (upd_steal).
  bool steal[2];
  for (unsigned bank = 0; bank != 2; ++bank) steal[bank] = updq_[bank].size() >= cfg_.upd_q && !brk("steal-off");
  unsigned pipes = cfg_.bp_pipes;
  int first = -1;
  // F18 (14): an L0 hit's paired lookup enters B1 the cycle after its B0,
  // in the pipe its B0 counted on; a bank conflict or a steal holds it a
  // cycle (its B3, full_vis, a cycle later), keeping the pipe.
  unsigned res_next = 0;   // pipes the paired lookups hold next cycle
  std::vector<uint8_t> held(cfg_.slots, 0);   // 1: its paired lookup entered B1; 2: it waits
  for (unsigned k = 0; k != cfg_.slots; ++k) {
    const unsigned s = (b_rr_ + k) % cfg_.slots;
    Slot &x = slot_[s];
    if (!x.l0p) continue;
    if (pipes) --pipes;
    const unsigned bank = x.l0p_bank;
    const bool st = steal[bank], bc = used[bank] && !brk("bank-free");
    if (st || bc) {
      binW(st ? "upd_steal" : "bank_conflict", warmOf(x));
      for (Block &b : x.bq)
        if (b.l0 && b.full_vis > now_) ++b.full_vis;
      for (Block &b : x.l0_done) ++b.full_vis;
      held[s] = 2;
      ++res_next;
      continue;
    }
    used[bank] = true;
    x.l0p = false;
    held[s] = 1;   // its one B1 this cycle; B0 may hit L0 beside it
    bin("bp_lookup");
  }
  for (unsigned k = 0; k != cfg_.slots; ++k) {
    const unsigned s = (b_rr_ + k) % cfg_.slots;
    Slot &x = slot_[s];
    if (held[s] == 2) continue;
    if (!x.active || !x.stream || x.demoting || x.killed || now_ < x.a_go || now_ < x.b_at) continue;
    if (x.bq.size() - x.a_i >= cfg_.ftq) { bin("ftq_full"); continue; }
    const unsigned bank = unsigned(x.b_pc >> 5) & 1u;
    const unsigned loop = brk("bp-loop-1") ? 1 : cfg_.bp_loop;
    // B0: L0 (F18 (2), (14)). A hit writes its block to the FTQ at B0's
    // end and needs a pipe for its lookup next cycle, or B0 waits. The
    // model reads the tables for that lookup now; its timing is B1's.
    const int li = brk("l0-off") ? -1 : l0Find(x, x.b_pc);
    if (li >= 0) {
      if (res_next >= cfg_.bp_pipes) { bin("l0_pipe_wait"); continue; }
      const L0E e = x.l0[unsigned(li)];
      // The full lookup (its tables read now in the model), then back to
      // the block's start: B goes on with L0's history record (rev 233).
      const uint64_t mark = lhMark(x);
      Block fb = bLook(x, s);
      const BCtl *fk = fb.taken && !fb.ctl.empty() ? &fb.ctl.back() : nullptr;
      const bool same = fb.end == e.end && fb.next == e.next && (fk ? fk->kind : bp::Btb::K::None) == e.kind;
      auto back = [&] {
        lhUndo(x, s, mark);
        x.h = fb.h0;
        rasRestore(x, fb.ras_ptr, fb.ras_n, fb.ras_top);
      };
      const bp::Hist h_full = x.h;   // what B3's block leaves (the record's check)
      // Whether L0's record lists B3's branches (rev 235: a confirm whose
      // list differs overrides the histories; FI-31).
      unsigned nb = 0;
      bool match = true;
      for (const BCtl &q : fb.ctl) {
        if (q.kind != bp::Btb::K::Branch) continue;
        if (nb < e.nrec && (e.rec[nb].pc != q.pc || e.rec[nb].taken != q.taken || e.rec[nb].lh_idx != q.lh_idx)) match = false;
        ++nb;
      }
      if (std::min(nb, std::min<unsigned>(cfg_.l0_rec, 4)) != e.nrec) match = false;
      std::shared_ptr<L0Alt> a;
      if (!same || !match) {   // B3's block and the state it leaves
        a = std::make_shared<L0Alt>();
        a->end = fb.end;
        a->next = fb.next;
        a->taken = fb.taken;
        a->ctl = fb.ctl;
        a->h = x.h;
        rasSnap(x, a->ras_ptr, a->ras_n, a->ras_top);
        a->lhw.assign(x.lhlog.begin() + long(mark - x.lhlog_base), x.lhlog.end());
      }
      Block b;
      if (same) {
        back();
        b = std::move(fb);
        if (!match) {
          b.rec_stale = true;
          b.alt = a;
        }
      } else {
        back();
        // D's view of L0's block: its controls along L0's path.
        Force f;
        f.cpc = e.cpc;
        f.end = e.end;
        f.next = e.next;
        f.kind = e.kind;
        f.len = e.len;
        b = bLook(x, s, &f);
        lhUndo(x, s, mark);
        x.h = b.h0;
        rasRestore(x, b.ras_ptr, b.ras_n, b.ras_top);
        b.alt = a;
        b.differ = true;
      }
      // The record, applied at B0: each branch's global, path and local
      // shift, then the end control's RAS push or pop.
      for (unsigned r = 0; r != (brk("l0-rec-off") ? 0u : e.nrec); ++r) {
        bp::Dir::shift(x.h, brk("l0-rec-nopath") ? 0 : e.rec[r].pc, e.rec[r].taken);
        bLh(x, s, e.rec[r].lh_idx, uint16_t(dir_.lhAt(s, e.rec[r].lh_idx) << 1 | (e.rec[r].taken ? 1u : 0u)));
      }
      // A confirming hit whose record lists B3's branches leaves the
      // histories B3's block would (rev 233); one whose record is stale
      // (written before the BTB listed them) is a history override at B3
      // (rev 235); a short record (l0_rec 2, priced) may also differ.
      if (same) {
        if (!match) binW("l0_rec_stale", warmOf(x));
        else if (nb > e.nrec) bin("l0_rec_short");
        if (match && nb <= e.nrec && !(x.h == h_full) && !brk("l0-rec-off"))
          fail("fet: L0 hit at %#llx: its history record leaves other histories than B3's block", (unsigned long long)e.start);
      }
      if (e.kind == bp::Btb::K::Call) rasPush(x, e.cpc + e.len);
      if (e.kind == bp::Btb::K::Ret) { uint64_t v = 0; rasPop(x, v); }
      b.lhpos = mark;
      b.l0 = true;
      if (b.taken && !b.ctl.empty()) b.ctl0.push_back(b.ctl.back());
      b.vis = now_ + 1;
      b.full_vis = now_ + 1 + loop;
      x.b_pc = b.next;
      x.b_at = now_ + 1;
      x.l0p = true;
      x.l0p_bank = bank;
      ++res_next;
      x.bq.push_back(std::move(b));
      binW("l0_hit", warmOf(x));
      if (first < 0) first = int(s);
      continue;
    }
    // An L0 miss: B1 in B0's cycle (FI-29 (1)), a slot's one B1 a cycle.
    if (held[s]) continue;
    if (!pipes) { bin("bp_pipe_busy"); continue; }
    // F18 (2), (14): each structure banked by win & 1; the later lookup in
    // round-robin order waits a cycle and keeps its pipe.
    if (steal[bank]) { binW("upd_steal", warmOf(x)); --pipes; continue; }
    if (used[bank] && !brk("bank-free")) { binW("bank_conflict", warmOf(x)); --pipes; continue; }
    used[bank] = true;
    --pipes;
    if (first < 0) first = int(s);
    const uint64_t mark = lhMark(x);
    Block b = bLook(x, s);
    b.lhpos = mark;
    b.vis = now_ + loop;
    b.l0_write = cfg_.l0 != 0;
    x.b_pc = b.next;
    x.b_at = now_ + loop;
    x.bq.push_back(b);
    bin("bp_lookup");
  }
  if (first >= 0) b_rr_ = (unsigned(first) + 1) % cfg_.slots;
  // Training (F18 (13), ports): the update read last cycle in a bank B left
  // free is written now, on the write port.
  // Reads first: a read in the cycle of a write sees the old value.
  std::vector<bp::Dir::Plan> reads;
  for (unsigned bank = 0; bank != 2; ++bank) {
    if (used[bank]) continue;
    if (!updq_[bank].empty()) {
      const Upd &u = updq_[bank].front();
      reads.push_back(dir_.read(u.pc, u.c, u.btfn, u.h, u.lh, u.lk, u.taken, !brk("sametag-off")));
      updq_[bank].pop_front();
    }
  }
  for (const bp::Dir::Plan &w : upd_write_) {
    const unsigned did = dir_.write(w);
    bin("bp_train");
    if (did & 2) bin("tage_alloc");
    if (did & 16) bin("tage_prov_gone");
    if (did & 4) bin("tage_sametag");
    if (did & 8) bin("tage_age");
  }
  upd_write_ = std::move(reads);
  for (unsigned bank = 0; bank != 2; ++bank)
    if (!used[bank] && !btbq_[bank].empty()) {
      bpBtbWrite(btbq_[bank].front());
      btbq_[bank].pop_front();
    }
}

void Core::aGo(Slot &x, uint64_t pc) {
  x.a_next = pc / cfg_.chunk * cfg_.chunk;
  x.head_skip = unsigned(pc % cfg_.chunk);
  // A wait in pc's line is kept, as for D's jump (F16 (10) (7)); another
  // line's is dropped. A stop at a fault past the block's end is moot.
  const bool waits = x.miss == Miss::Port || x.miss == Miss::Read || x.miss == Miss::Itlb ||
                     x.miss == Miss::Fill;
  if (waits && lineOf(pc) == x.miss_line) bin("a_go_wait_kept");
  else if (x.miss == Miss::Fault && !x.fault_now) { x.miss = Miss::None; x.fault_at = x.fault_vis = 0; x.fault_nx = false; }
  else if (waits) dropWait(x);
}

void Core::aSync(Slot &x) {
  if (!cfg_.f18 || !x.stream) return;
  l0Check(x);
  while (x.a_i < x.bq.size()) {
    Block &b = x.bq[x.a_i];
    if (b.vis > now_) return;
    x.a_free = false;
    const uint64_t pos = x.a_next + x.head_skip;
    if (pos < b.start) {
      fail("fet: warp %u's A at %llx, before its block at %llx (F18)", x.warp, (unsigned long long)pos,
           (unsigned long long)b.start);
      return;
    }
    if (pos < b.end) return;   // A reads on in b
    ++x.a_i;
    if (!b.taken) continue;
    if (pos > b.end && !brk("cut-off")) {
      // F18 (2): A had read past the taken control before its block landed;
      // those chunks leave the queue. Bytes D took already mean the control
      // is not there: a false hit found late.
      uint64_t cut = 0;
      while (!x.q.empty() && x.q.back().va >= b.end && x.q.back().va < pos) { x.q.pop_back(); ++cut; }
      bin("a_cut_bytes", cut);
      if (cut < pos - b.end) {
        x.bp_late_false = true;
        btbq_[unsigned(b.ctl.back().pc >> 5) & 1u].push_back({3, b.ctl.back().pc, 0, b.ctl.back().kind, b.ctl.back().c, 0});
      }
    }
    aGo(x, b.next);
  }
}

bool Core::aMay(Slot &x) {
  if (!cfg_.f18) return true;
  aSync(x);
  if (x.a_free) return true;
  return x.a_i < x.bq.size() && x.bq[x.a_i].vis <= now_;
}

void Core::aRestart(Slot &x, uint64_t target) {
  // Nothing after it issues in its cycle; the bytes after it and A's chunks
  // in flight are discarded, and A starts at the target's chunk next cycle
  // with a head offset of target[3:0] (F14 (9)).
  x.q.clear();
  // A slot waits on a line: a target in that line keeps the wait, and its
  // hit or fill loads the chunk at the target's offset; a target in another
  // line clears it, and a later hit or fill loads nothing into the slot
  // (F16 (10) (6), (7)). brk jump-wait-drop: cleared in the line too;
  // jump-wait-keep: a fill wait kept out of it.
  const bool waits = x.miss == Miss::Port || x.miss == Miss::Read || x.miss == Miss::Itlb ||
                     x.miss == Miss::Fill;
  if (waits && lineOf(target) == x.miss_line && !brk("jump-wait-drop")) {
    bin("jump_wait_kept");
  } else if (x.miss == Miss::Fill && brk("jump-wait-keep")) {
    ++x.tok;
    x.lead.on = false;
  } else {
    dropWait(x);
  }
  x.a_next = target / cfg_.chunk * cfg_.chunk;
  x.head_skip = unsigned(target % cfg_.chunk);
  x.a_go = brk("jump-free") ? now_ : now_ + 1;
  x.start_cause = Stall::Jump;
  latArm(x, LatK::Jump, now_);
  x.fault_at = x.fault_vis = 0;
  x.fault_now = x.fault_nx = false;
  if (outWin(x, target)) faultAt(x, target, true, false, now_);
  bpRestart(x, target);
}

} // namespace fet
} // namespace ccv
