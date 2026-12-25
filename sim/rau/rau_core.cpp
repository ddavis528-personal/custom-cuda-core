//===-- rau_core.cpp - the RAU's cycle-accurate model -----------------===//
//
// See rau_core.h for the cycle. Each section cites the RAU tab's flow it
// implements and WA's ruling where one settled the timing (WA's tab,
// re:WI-2 to re:WI-17, by question number: A1 ... P5).
//===----------------------------------------------------------------------===//
#include "rau_core.h"

#include <algorithm>
#include <bitset>
#include <cstdarg>
#include <cstdio>

namespace ccv {
namespace rau {

const char *chanName(unsigned c) {
  static const char *const n[kNumChans] = {"ooe_alloc", "ooe_demote", "fet_launch", "miu_cta",
                                           "syu_alloc", "rcu_mig",    "fet_mig",    "pca_mig",
                                           "grid_evt",  "spm_zero"};
  return c < kNumChans ? n[c] : "?";
}

const char *Core::name(W w) {
  switch (w) {
  case W::Free: return "FREE";
  case W::Queued: return "QUEUED";
  case W::Active: return "ACTIVE";
  case W::Demoting: return "DEMOTING";
  case W::DemotingExited: return "DEMOTING_EXITED";
  case W::Parking: return "PARKING";
  case W::Parked: return "PARKED";
  case W::Restoring: return "RESTORING";
  }
  return "?";
}

static unsigned pop(uint64_t v) { return unsigned(std::bitset<64>(v).count()); }
static unsigned lowBit(uint64_t v) { return v ? unsigned(__builtin_ctzll(v)) : 64u; }

Core::Core(const Knobs &k, Hooks h) : k_(k), h_(std::move(h)) {
  const unsigned n = std::min(k_.places, kPlaces);
  place_free_ = n >= 32 ? ~0u : (1u << n) - 1u;
  P_ = k_.P;
  demotion_threshold_ = k_.demotion_threshold;
  t1_rank_.fill(-1);
}

void Core::fail(const char *fmt, ...) {
  char buf[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(buf, sizeof buf, fmt, ap);
  va_end(ap);
  h_.fail(std::string("rau: ") + buf);
}

// ---- helpers ------------------------------------------------------------------

unsigned Core::freePlaces() const { return pop(place_free_); }

uint32_t Core::lowestFree(unsigned n) const {
  uint32_t m = 0;
  for (unsigned c = 0; c != kCtx && pop(m) < n; ++c)
    if (ctx_[c].st == W::Free) m |= 1u << c;
  return m;
}

unsigned Core::barrierRun(unsigned n, uint64_t map) const {
  if (n == 0) return 0;
  for (unsigned i = 0; i + n <= kBars; ++i) {
    const uint64_t run = (n == 64 ? ~0ull : ((1ull << n) - 1)) << i;
    if ((map & run) == run) return i;
  }
  return ~0u;
}

bool Core::spmFits(unsigned base, unsigned g) const {
  if (base + g > kGranules) return false;
  for (unsigned s = 0; s != kCtas; ++s) {
    const Slot &x = slots_[s];
    if (x.st == S::Free || x.spm_base == x.spm_limit) continue;
    // admit-into-dirty: offers a RETIRING or ZEROING interval.
    if (k_.brk == "admit-into-dirty" && x.st != S::Live) continue;
    if (base < x.spm_limit && x.spm_base < base + g) return false;
  }
  return true;
}

unsigned Core::rank(unsigned w) const {
  const Context &c = ctx_[w];
  return occupied(c.tier1) && t1_ctx_[c.tier1] == w && t1_rank_[c.tier1] >= 0 ? unsigned(t1_rank_[c.tier1]) : ~0u;
}

/// The free-slot order's key (WA's D5): the CTA's admission age, then
/// warp_in_cta. The knob sets only the class priority.
bool Core::before(unsigned a, unsigned b) const {
  const Context &x = ctx_[a], &y = ctx_[b];
  if (x.cta != y.cta) return olderSlot(x.cta, y.cta);
  return x.wic < y.wic;
}

/// Readies that join in one cycle enter lowest context first, whatever
/// their source (WA-21 (26); the RAU tab's age matrix, WA-33 (14)): a join
/// marks join_now_, and flushJoins() appends them in context order before
/// the fallback count reads the order. join-by-source: append at once.
void Core::readyJoin(unsigned w) {
  if (std::find(ready_.begin(), ready_.end(), w) != ready_.end()) return;
  vis_[w] = lat();
  if (k_.brk == "join-by-source") {
    if (!((join_now_ >> w) & 1u)) ready_.push_back(w);
    join_now_ |= 1u << w;
    return;
  }
  join_now_ |= 1u << w;
}
void Core::readyLeave(unsigned w) {
  ready_.erase(std::remove(ready_.begin(), ready_.end(), w), ready_.end());
  join_now_ &= ~(1u << w);
}
void Core::flushJoins() {
  if (k_.brk != "join-by-source")
    for (unsigned w = 0; w != kCtx; ++w)
      if ((join_now_ >> w) & 1u) ready_.push_back(w);
  if (__builtin_popcount(join_now_) > 1) h_.hit("ready_join_multi");
  join_now_ = 0;
}

uint32_t Core::liveMask() const {
  uint32_t m = 0;
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].st != W::Free) m |= 1u << c;
  return m;
}

/// re:WI-62: a kill's mask names the contexts admitted in its two cycles
/// before (rau_admit's mask copy through t + 2, held until rau_ctx's table
/// has them). reserve-short: the copy's second cycle dropped.
uint32_t Core::reserveCut() const {
  if (k_.brk != "reserve-short") return 0;
  uint32_t m = 0;
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].adm_pend && now_ > ctx_[c].adm_at) m |= 1u << c;
  return m;
}

uint32_t Core::gridMask(unsigned g) const {
  uint32_t m = 0;
  for (unsigned c = 0; c != kCtx; ++c)
    if (ctx_[c].st != W::Free && slots_[ctx_[c].cta].st == S::Live && slots_[ctx_[c].cta].grid == g)
      m |= 1u << c;
  return m;
}

/// A tier-1 slot frees (an exit's free, PARKING's free, a kill): every rank
/// above it falls by one (WA's D6).
void Core::releaseTier1(unsigned w) {
  const unsigned t = ctx_[w].tier1;
  if (!occupied(t) || t1_ctx_[t] != w) return;
  const int r = t1_rank_[t];
  t1_valid_ &= ~(1u << t);
  t1vis_[t] = lat();
  t1_rank_[t] = -1;
  if (r >= 0)
    for (unsigned u = 0; u != kTier1; ++u)
      if (occupied(u) && t1_rank_[u] > r) --t1_rank_[u];
  resourceFree();   // not an admission resource, but harmless (C8 lists contexts)
}

static int nextRank(uint32_t valid, const std::array<int, kTier1> &rank) {
  int n = 0;
  for (unsigned u = 0; u != kTier1; ++u)
    if ((valid >> u) & 1u && rank[u] >= 0) ++n;
  return n;
}

/// A context goes FREE at its ooe_alloc free's send (WA's H1), or at its
/// kill's last ack. Its CTA retires with its last warp.
void Core::freeContext(unsigned w) {
  mig_open_ &= ~(1u << w);
  Context &c = ctx_[w];
  Slot &s = slots_[c.cta];
  releaseTier1(w);
  readyLeave(w);
  if (c.adm_pend) fail("warp %u frees before its admission's join", w);
  if (unexited_ == 0) fail("the unexited count underflows at warp %u", w);
  else --unexited_;
  s.mask &= ~(1u << w);
  if (s.warps_left == 0) fail("CTA slot %u loses a warp it does not hold (%u)", c.cta, w);
  else if (--s.warps_left == 0) {
    s.last_exit = c.exit_at;
    retire(c.cta);
  } else {
    // A context another CTA still holds frees inside the span: the next
    // admission may wait on it, not on the retire, so PF-58 does not hold.
    pf58_at_ = ~0ull;
  }
  if (h_.note) h_.note("free", w);
  c = Context{};
  freed_now_ |= 1u << w;
  resourceFree();
}

/// A CTA's last warp is gone (Exit and retire): syu_alloc free pends, and
/// the slot waits for its drain bit.
void Core::retire(unsigned s) {
  Slot &x = slots_[s];
  x.st = S::Retiring;
  x.syu_free_pend = true;   // a CTA with no barriers still sends its free (L2)
  x.syu_free_vis = now_ + 1 + k_.syu_free_lat;
  x.drained = false;
  x.drain_waited = false;
  // PF-58 opens at a retire while a CTA waits at the order's head (it was
  // not admitted, so its resources were short) and no kill runs; the latest
  // retire before the admission.
  if (!order_.empty() && !killing() && !dead_) {
    pf58_at_ = now_;
    pf58_excl_ = 0;
  }
}

// ---- the cycle ----------------------------------------------------------------

Out Core::cycle(const In &in) {
  Out o;
  post_.clear();
  late_.clear();
  // A decline is no send: its counter counts a cycle after the decision, from
  // the registered cause, as the RTL does (WA-33 (16)). decline-same-cycle:
  // count at the decision.
  for (auto &d : decl_pend_) stat_[d.first] += d.second;
  decl_pend_.clear();
  // PF-58 leaves the zero out (SPM's rate): every cycle a region is zeroing
  // within the span, whichever CTA's, since the next CTA may wait on any.
  if (pf58_at_ != ~0ull && !zero_fifo_.empty() && k_.brk != "pf58-count-zero") ++pf58_excl_;
  demoted_now_ = -1;
  ended_now_ = false;
  freed_now_ = 0;
  mc_freed_ = false;
  live_at_start_ = 0;
  for (unsigned w = 0; w != kCtx; ++w)
    if (ctx_[w].st != W::Free) live_at_start_ |= 1u << w;
  mc_end_obs_ = false;
  kend_now_ = kend_pend_;   // kend: the cycle after the kill closed
  kend_pend_ = false;
  kedge_prev_ = kedge_now_;   // a kill started or ended at the cycle before's end
  kedge_now_ = false;
  // unlisted-bin: a bin kBins does not name, which rau-test's bin check
  // must catch (WI-19).
  if (k_.brk == "unlisted-bin") h_.hit("unlisted_probe");
  if (!trigq_.empty() && seen(trigq_.front().first)) {
    trig_ = trigq_.front().second;
    trigq_.pop_front();
    ++stat_["lat_trig_delayed"];
  }
  wakeStep();
  decide(in, o);
  wakeCheck(o);
  checkPcaGuarantees(o);
  // kend's cycle counts as a kill for rau_ctx (WA, re:WI-61 Q3(b)): no send
  // names a context its frees take at this cycle's end. kend-unmasked must
  // trip it, or double-count.
  if (kend_now_) {
    auto named = [&](unsigned w, const char *what) {
      if ((kend_mask_ >> w) & 1u) fail("%s for warp %u in kend's cycle, freed at its end (re:WI-61 Q3(b))", what, w);
    };
    if (o.alloc && o.alloc->op != kOpFree) named(o.alloc->warp, "ooe_alloc");
    if (o.demote) named(*o.demote, "ooe_demote");
    if (o.fet_launch) named(o.fet_launch->warp, "fet_launch");
    if (o.mig) named(o.mig->warp, "a migration command");
  }
  // An accepted grid's entry is written in the cycle its event is decided
  // (B2), before the sends' effects mark it sent.
  if (intake_write_) {
    intake_write_ = false;
    Grid &g = grids_[intake_evt_.entry];
    g = intake_grid_;
    g.next_ctaid = g.first_ctaid;   // the ctaid counter loads beat 1 [63:32] (WA, re WI-26 (2))
    if (g.cta_count == 0) {
      // 0 CTAs: straight to DRAINING, never in the grid order; its done
      // pends once its accepted is sent (AR 469 (3), AR 476).
      g.st = G::Draining;
      g.done_pend = true;
      h_.hit("grid_zero_ctas");
    } else {
      g.st = G::Accepted;
      order_.push_back(intake_evt_.entry);
      pushed_ = int(intake_evt_.entry);
      resourceFree();
    }
  }
  for (unsigned i = 0; i != kGrids; ++i)
    seen_[i] = {grids_[i].st != G::Free, grids_[i].kill_cause_set, grids_[i].tag};
  // R4 (release late): the runs freed in the cycle before reach the map now.
  bar_free_ |= rel_pend_;
  rel_pend_ = 0;
  // WA re:WI-99 P1: the reservation's clear a cycle after the take; a set in
  // this cycle's post_ runs after it, so the set wins
  if (fb_resv_clr_) { fb_resv_ = false; fb_resv_clr_ = false; }
  for (auto &f : post_) f();
  // Register: the inputs, in the fixed order (WA's A4).
  trig_.reset();
  if (in.cfg) takeCfg(*in.cfg);
  if (in.beat) takeBeat(*in.beat);
  bool drained_dropped = false;
  if (in.drained) {
    // An ooe_drained that lands with its warp's fault_taken is ignored: the
    // fault kill covers the warp (WA-22 (6), (7); WA's E2).
    if (in.status && in.status->fault_taken && in.status->warp == in.drained->warp) drained_dropped = true;
    else takeDrained(*in.drained);
  }
  (void)drained_dropped;
  if (in.status) takeStatus(*in.status);
  if (in.mig_done) takeMigDone(*in.mig_done);
  if (in.syu_ready) takeReady(*in.syu_ready, true);
  // PF-63/64: CRU's deadline and DCU's monitor, ORed with SYU's ready inside
  // RAU (RAU tab rev 182). wake-or-drop: CRU's wake not ORed in.
  if (in.twake && k_.brk != "wake-or-drop") takeWake(*in.twake, true);
  if (in.mwake) takeWake(*in.mwake, false);
  if (in.miu_ready) takeReady(*in.miu_ready, false);
  if (in.zero_done) takeZeroDone(*in.zero_done);
  selfZero();
  takeDrain(in.drain_level);
  takeAcks(in);
  if (kend_now_) {
    mc_end_obs_ = kend_mc_;
    const uint32_t f0 = freed_now_;
    endKillFree();
    // dcu-clr-skip-kill: a kill's end sends no clear for the contexts it
    // freed (re:WI-125 (2)); the rau_dcu_clr observer must catch it.
    if (k_.brk == "dcu-clr-skip-kill") freed_now_ = f0;
  }
  if (fault_now_ >= 0) {
    if (!pend_mc_) {
      latchFault(unsigned(fault_now_));
      if (h_.note) h_.note("fault", unsigned(fault_now_));
      pend_fault_ = true;   // starts at the cycle's end, or queued behind a running kill (WA-25 (b))
    } else {
      h_.hit("fault_under_mc");
    }
    fault_now_ = -1;
  }
  // Kill requests registered in this cycle start together, at its end, so a
  // fault and a host kill of one cycle merge (I7); a machine check preempts
  // a running kill; anything else waits for the cycle after the last ack (I6).
  if (!dead_ && (pend_mc_ || (!killing() && !ended_now_))) startPending();
  // What waits for the register half: an admission's success, which a kill
  // or launch_enable falling in this same cycle aborts (WA's C10, C11, I2).
  for (auto &f : late_) f(o);
  if (k_.brk == "admit-per-warp") dealWarp(o);
  // Q3(a): admitted contexts join among this cycle's joins, lowest first.
  for (auto it = adm_joins_.begin(); it != adm_joins_.end();) {
    if (it->due != now_) { ++it; continue; }
    for (unsigned w = 0; w != kCtx; ++w)
      if ((it->mask >> w) & 1u && ctx_[w].adm_pend) {
        ctx_[w].adm_pend = false;
        ++unexited_;
        readyJoin(w);
      }
    it = adm_joins_.erase(it);
  }
  flushJoins();
  fallbackCount();
  if (!order_.empty() && grids_[order_.front()].st == G::Accepted) grids_[order_.front()].st = G::Launching;
  // A machine-check-waiting intake event: released a cycle after the
  // kill's end (WI-48; the RTL's release through its valid flop).
  if (mc_rel_ == 2) {
    intake_next_ = intake_wait_mc_;
    intake_wait_mc_ = IntakeEvt{};
    mc_rel_ = 0;
  } else if (mc_rel_ == 1) {
    mc_rel_ = 2;
  }
  // The intake's decision becomes its event and entry write next cycle.
  if (intake_next_.valid && !intake_evt_.valid) {
    intake_evt_ = intake_next_;
    intake_write_ = intake_next_.e.evt == kEvtAccepted;
    intake_next_ = IntakeEvt{};
  }
  // WI-53 (1): a change of the head other than a push into an empty order
  // (the order less this cycle's removals) loads its shape next cycle, and
  // no search starts then.
  {
    const int head = order_.empty() ? -1 : int(order_.front());
    hchg_ = head != head_prev_ && !(pushed_ >= 0 && order_.size() == 1 && head == pushed_);
    head_prev_ = head;
    pushed_ = -1;
  }
  // ccv_rau_dcu_clr: one beat the cycle after the contexts went FREE, from
  // the record of that change (RAU tab, Clearing the monitor).
  o.dcu_clr = mc_freed_ ? ~0u : freed_now_;
  // dcu-clr-late: the beat a cycle late (re:WI-125 (2)).
  if (k_.brk == "dcu-clr-late") o.dcu_clr = freed_prev_;
  freed_prev_ = mc_freed_ ? ~0u : freed_now_;
  {
    // re:WI-125 (2), the observer: rau_dcu_clr names exactly the contexts
    // that went FREE this cycle (not FREE at its start, FREE at its end), by
    // any path, and all ones at a machine check's end; read from the context
    // states, not from the record that drives the port. The beat is in the
    // cycle the free takes effect at the end of (the ooe_alloc free's send,
    // H1; kend's cycle), the model's reading of "the cycle after they become
    // FREE" until WA rules (re:WI-125).
    uint32_t went = 0;
    for (unsigned w = 0; w != kCtx; ++w)
      if (((live_at_start_ >> w) & 1u) && ctx_[w].st == W::Free) went |= 1u << w;
    const uint32_t want = mc_end_obs_ ? ~0u : went;
    if (o.dcu_clr != want) fail("rau_dcu_clr %08x, want %08x (contexts gone FREE this cycle)", o.dcu_clr, want);
  }
  if (o.dcu_clr) {
    h_.hit("dcu_clr_sent");
    stat_["dcu_clr_contexts"] += pop(o.dcu_clr);
  }
  checkInvariants(in);
  ++now_;
  return o;
}

void Core::decide(const In &in, Out &o) {
  // The search's per-cycle step first: its clear of the resource-free flag
  // at a start must run before any event of this cycle sets it (C8: set
  // wins over clear).
  search(o);
  decideKill(o);
  // Pairs already started complete, through a kill (Kill; WA-21 (c), (15)).
  if (fet_next_) {
    o.fet_launch = *fet_next_;
    if (pf57_at_ != ~0ull && grids_[slots_[ctx_[fet_next_->warp].cta].grid].tag == pf57_tag_) {
      const uint64_t d = now_ - pf57_at_;
      pf57_max_ = std::max(pf57_max_, d);
      if (d > kPf57Cycles || k_.brk == "pf57-zero")
        fail("PF-57: grid %u's beat 0 to its first fet_launch took %llu cycles; the bar is %u", pf57_tag_,
             (unsigned long long)d, kPf57Cycles);
      pf57_at_ = ~0ull;
    }
    post_.push_back([this] { fet_next_.reset(); });
  }
  if (dir1_next_) {
    o.mig = *dir1_next_;
    post_.push_back([this] { dir1_next_.reset(); });
  }
  syu_cr_dm_ = false;
  bool demoted = decideDemote(in, o);
  if (!demoted) demoted = decideAt(in, o);
  if (!demoted) decideFallback(in, o);
  decideAlloc(in, o);
  syuCreditStall(in);
  if (k_.pick_stages >= 2) pickStage1();
  decideMig(in, o);
  decideGridEvt(in, o);
  decideZero(in, o);
}

/// The trio's wake (re:PI-24; RAU tab rev 184): one level from registered
/// state, high while a PARKED context holds what a restore-allocate needs
/// (its latched ready, or under CCV_RAU_READY=0 a provisional restore's) and
/// through the direction-1 send it leads. It may lapse: a kill or P takes
/// the warp first, and the level drops the cycle after with no command.
void Core::wakeStep() {
  bool pend = dir1_next_.has_value();
  if (restoreOn())
    for (unsigned w = 0; w != kCtx && !pend; ++w) {
      const Context &c = ctx_[w];
      pend = c.st == W::Parked && (isReady(w) || (k_.provisional && c.ready_syu && ready_owed_[w] == 0));
    }
  if (pend && wake_) {
    ++wake_age_;
  } else if (pend) {
    wake_age_ = 0;
    wake_rise_ = now_;
    wake_sent_ = false;
  } else if (wake_) {
    if (!wake_sent_) h_.hit("wake_lapsed");
    wake_age_ = 0;
  }
  wake_ = pend;
}

/// Every direction-1 command trails its wake's rise by CCV_WAKE_LAT, the
/// level still high (re:PI-24 (1)); CCV_RAU_MIG_WAKE_LEAD=0 must trip it.
void Core::wakeCheck(const Out &o) {
  if (!o.mig || o.mig->direction != 1) return;
  if (!wake_ || now_ - wake_rise_ < ccv::kWakeLat)
    fail("rau: warp %u's restore command %llu cycles after the trio's wake rose; CCV_WAKE_LAT is %u (re:PI-24)",
         o.mig->warp, (unsigned long long)(wake_ ? now_ - wake_rise_ : 0), ccv::kWakeLat);
  wake_sent_ = true;
}

// ---- the kill fabric's outputs ---------------------------------------------

/// PI-7 (3): the guarantees PCA's formal assumes, asserted on every send.
/// (1) is checkInvariants' count; RAU counts from its own send, wider than
/// PCA's window from landing to done.
void Core::checkPcaGuarantees(const Out &o) {
  if (o.mig) {
    const Mig &m = *o.mig;
    const unsigned w = m.warp;
    const Context &c = ctx_[w];
    // (2) No second command for a warp whose migration is open.
    if ((mig_open_ >> w) & 1u) fail("a direction-%u migration command for warp %u, whose last is not done (PI-7 (3))", m.direction, w);
    if (m.direction == 0 ? c.st != W::Parking : c.st != W::Restoring)
      fail("a direction-%u migration command for warp %u in %s (PI-7 (3))", m.direction, w, name(c.st));
    // (3) A restore only of the place this warp was demoted to, still bound.
    if (m.direction == 1 && (c.place != m.place || ((place_free_ >> m.place) & 1u)))
      fail("warp %u's restore names place %u: its place is %u, %s (PI-7 (3))", w, m.place, c.place,
           (place_free_ >> m.place) & 1u ? "free" : "bound");
    // The one command for a warp in the kill's mask is the forced direction-1
    // half of a pair begun before the kill, sent with kill_valid, so before
    // any block's ack (RA 200, AR 493, PI's ruling on PI-7 (3)).
    if (ctxInKill(w) && !(m.direction == 1 && o.kill.valid))
      fail("a direction-%u migration command for warp %u in the open kill's mask, %s (PI-7 (3), RA 200)", m.direction,
           w, o.kill.valid ? "beside kill_valid" : "after kill_valid");
    mig_open_ |= 1u << w;
  }
  // (4) The mask and epoch change only with kill_valid (they then hold to the next kill).
  if (!last_kill_.valid && (o.kill.mask != last_kill_.mask || o.kill.epoch != last_kill_.epoch))
    fail("the kill mask or epoch moved (%08x/%u to %08x/%u) with no kill_valid before it (PI-7 (3))", last_kill_.mask,
         last_kill_.epoch, o.kill.mask, o.kill.epoch);
  last_kill_ = o.kill;
}

void Core::decideKill(Out &o) {
  // The mask and epoch hold their values until the next kill (WA-20 (19)).
  // kill-mask-early: the new mask driven with kill_valid, not after it (PI-7 (3)).
  o.kill.mask = k_.brk == "kill-mask-early" && kill_st_ == KillSt::Valid ? kill_mask_ : drv_mask_;
  o.kill.epoch = drv_epoch_;
  if (kill_st_ == KillSt::Valid) {
    o.kill.valid = true;
    post_.push_back([this] {
      kill_st_ = KillSt::Wait;
      drv_mask_ = kill_mask_;
      drv_epoch_ = kill_epoch_;
      acked_ = 0;
      watchdog_ = 0;
      wd_fired_ = false;
    });
  }
}

// ---- demotion (Flows, Demotion; Policy) ---------------------------------------

/// The conditions shared by every demotion, in the tab's order; the first
/// that fails declines it, in its own bin. `kind`: 0 MLC, 1 barrier, 2 the
/// fallback, 3 a forced one (CCV_RAU_DEMOTE=at:).
bool Core::tryDemote(unsigned w, unsigned kind, const Status *s, const In &in, Out &o) {
  const Context &c = ctx_[w];
  auto decline = [&](const char *bin, const char *stat) {
    h_.hit(bin);
    countDecline(stat);
    return false;
  };
  // 1. No kill runs or waits to start, and the warp is ACTIVE (the caller
  // checked ACTIVE). A fault or machine check registered in the cycle a kill
  // ended starts a cycle later (I6); no demote goes out meanwhile, so OOE never
  // sees a demote after its fault_taken (OA 603 (e)).
  if (ctxKill() || dead_ || pend_fault_ || pend_mc_) return decline("decline_kill", "decline_kill");
  // 2. Migrations in flight < CCV_RAU_MIG_MAX, counted from the demote send.
  const bool cap = k_.concurrent ? migs_ >= k_.mig_max : migs_ > 0;
  if (cap && k_.brk != "rau-mig-over-cap") {
    h_.hit("rau_mig_cap");
    countDecline("decline_mig_cap");
    return false;
  }
  // 3. Free places > reserved places (RA-164, AR 431). place-at-drained:
  // reserve nothing at the demote, so a demotion may find no place at drained.
  const bool place_ok = k_.brk == "place-at-drained" ? true : freePlaces() > place_reserved_;
  if (!place_ok && k_.brk != "demote-no-place") {
    h_.hit("demote_no_place");
    countDecline("decline_place");
    return false;
  }
  // 4. occmo3, on an MLC trigger only (WA's E9).
  if (kind == 0 && s && !k_.evict_rule && k_.demote != "fallback") {
    const bool occ = unexited_ > kTier1, cnt = s->memops_out >= ccv::prov::kRauMoThresh;
    if (cnt && !occ) h_.hit("occmo3_by_count");
    if (occ) h_.hit("occmo3_by_occupancy");
    if (!occ && !cnt) {
      h_.hit("occmo3_declined");
      return decline("decline_occmo3", "decline_occmo3");
    }
  }
  // The WAIT trigger demotes only while the ready order is non-empty: with
  // no warp wanting a slot the waiter stays resident (RAU tab rev 182).
  // wait-no-competitor-demotes: demote it anyway.
  if (kind == 4 && ready_.empty() && k_.brk != "wait-no-competitor-demotes")
    return decline("wait_no_competitor", "decline_wait_no_competitor");
  // 5. The residency guard: on an MLC trigger, a restored warp needs P
  // retirements since its restore (WA-22 (a), (c)); the count is the
  // trigger's own (WA's E1). The barrier trigger and the fallback are exempt.
  // A provisionally restored warp waits for no P (Restore).
  if (s && c.restored && (!c.provisional || k_.brk == "guard-at-restore") && P_ > 0 && s->retired < P_) {
    if (kind == 0 && k_.brk != "no-P") return decline("decline_P", "decline_P");
    // P applies to the WAIT trigger too (RAU tab rev 182); P-on-wait-off: not.
    if (kind == 4 && k_.brk != "P-on-wait-off") return decline("wait_p_declined", "decline_P");
    if (kind == 1) {
      if (k_.brk == "P-on-barrier") return decline("decline_P", "decline_P");
      h_.hit("barrier_exempt_P");
    }
  }
  // The stub's swap mode, and a provisional warp: only when a warp waits.
  const bool wanted = !ready_.empty();
  if ((k_.swap_mode || (c.provisional && k_.brk != "demote-unwanted")) && !wanted && kind != 2) return false;
  // 6. Credits: ooe_demote's and syu_alloc's, which leave now, and a test
  // (no reservation) on the three command channels (WA-21 (f); WA's E5).
  // rcu_mig's is a backstop: RAU's own count keeps it from ever declining
  // alone (RA 190; WA, re WI rev 19 (1)).
  // WA rev 273 (B2): a demote's syu_alloc with no hold may not leave beside a held one.
  const unsigned sy_cr = k_.syu_dm_lat || !in.busy_sy ? in.credits[kChSyuAlloc] : 0;
  if (in.credits[kChRcuMig] == 0 && in.credits[kChOoeDemote] && sy_cr &&
      in.credits[kChFetMig] && in.credits[kChPcaMig])
    fail("condition 6 declines warp %u's demotion on rcu_mig's credit alone", w);
  if (sy_cr == 0) syu_cr_dm_ = true;   // stall.syu_alloc_credit
  if (in.credits[kChOoeDemote] == 0 || sy_cr == 0 || in.credits[kChRcuMig] == 0 ||
      in.credits[kChFetMig] == 0 || in.credits[kChPcaMig] == 0)
    return decline("decline_cmd_credit", "decline_cmd_credit");
  // Send: ooe_demote and syu_alloc demote in one cycle (WA-10 (1)). Never a
  // stale demote: OOE answers one with refused (OA 603 (b)).
  if (c.st != W::Active || c.free_pend) fail("stale demote of warp %u in %s", w, name(c.st));
  o.demote = w;
  SyuAlloc y;
  y.op = kSyuDemote;
  y.warp = w;
  y.cta_slot = k_.brk == "cta-shared" ? 0 : c.cta;
  o.syu = y;
  demoted_now_ = int(w);
  const bool woken = kind == 4 && s && s->woken;
  if (kind == 4) h_.hit("wait_demoted");
  post_.push_back([this, w, woken] {
    Context &x = ctx_[w];
    x.st = W::Demoting;
    // Both ready bits clear at the demote send, and a ready landing in this
    // cycle is cleared too (WA-21 (a); G1). latch-stale-ready keeps one.
    x.ready_miu = latched_stale_ & (1u << w) ? true : false;
    // A wake that landed with its WAIT trigger latches, so the warp
    // restores once demoted (RAU tab rev 182).
    x.ready_syu = woken;
    latched_stale_ &= ~(1u << w);
    if (k_.brk != "place-at-drained") ++place_reserved_;
    ++migs_;
    x.demote_at = now_;
    if (x.provisional) {
      x.provisional = false;
      h_.hit("prov_demote");
    }
    ++stat_["demotions"];
    h_.hit("demote");
    if (h_.note) h_.note("demote", w);
  });
  return true;
}

bool Core::decideDemote(const In &in, Out &o) {
  if (!trig_) return false;
  const Status s = *trig_;
  if (k_.demote == "off" || k_.demote.compare(0, 3, "at:") == 0 || !demoteOn()) return false;
  const unsigned w = s.warp;
  // A trigger while any kill runs is declined by condition 1, in its own
  // bin (WA's E7); one for a warp that is not ACTIVE is stale (WA-22 (d)).
  if (ctxKill() || dead_) {
    h_.hit("decline_kill");
    countDecline("decline_kill");
    return false;
  }
  // A trigger read a cycle late (D, n >= 1) can find its warp exited, its
  // free pending: stale too, as the fallback's victim rule (OA 603 (b)).
  if (ctx_[w].st != W::Active || ctx_[w].free_pend) {
    h_.hit("trigger_stale");
    return false;
  }
  // 4: the WAIT trigger (PF-63/64; RAU tab rev 182), a stalled report with
  // waiting set.
  const unsigned kind = s.mlc_miss_seen || k_.demote == "fallback" ? 0 : s.waiting ? 4 : 1;
  return tryDemote(w, kind, &s, in, o);
}

/// CCV_RAU_DEMOTE=at:<cycle>: a stimulus, not a policy (TI-36): from that
/// cycle, every warp ACTIVE then is demoted, one a cycle (ooe_demote is
/// rate 1), under conditions 1-3 and 6 only. The cycle counts from the
/// first launch, as the stub's does (task 118): a sweep's cycles keep their
/// place in the kernel whatever the grid and the reset zero take before it
/// (re:PI-38).
bool Core::decideAt(const In &in, Out &o) {
  if (k_.demote.compare(0, 3, "at:") != 0 || !demoteOn()) return false;
  const uint64_t at = std::strtoull(k_.demote.c_str() + 3, nullptr, 0);
  if (t_open_ != ~uint64_t(0) && now_ - t_open_ == at)
    for (unsigned w = 0; w != kCtx; ++w)
      if (ctx_[w].st == W::Active) at_set_ |= 1u << w;
  for (unsigned w = 0; w != kCtx; ++w) {
    if (!((at_set_ >> w) & 1u)) continue;
    if (ctx_[w].st != W::Active || ctx_[w].free_pend) {   // exited: nothing to demote
      post_.push_back([this, w] { at_set_ &= ~(1u << w); });
      continue;
    }
    if (tryDemote(w, 3, nullptr, in, o)) {
      post_.push_back([this, w] { at_set_ &= ~(1u << w); });
      return true;
    }
    return false;
  }
  return false;
}

/// The first waiter: the head of the ready order, skipping PARKED warps
/// under CCV_RAU_RESTORE=0, which can never take a slot (WA's G7).
int Core::firstWaiter() const {
  // Under the two-cycle pick, as the RTL: batch join order (WA re:WI-65
  // (16)). The head is the oldest of the batch on the free-slot order;
  // fallbackCount() keeps the batch, so the head moves only when it is
  // served or stops waiting, never when an older warp becomes ready.
  if (k_.pick_stages >= 2) {
    int h = -1;
    for (unsigned w = 0; w < kCtx; ++w)
      if (((fb_batch_ >> w) & 1u) && (h < 0 || before(w, unsigned(h)))) h = int(w);
    return h;
  }
  for (unsigned w : ready_)
    if (ctx_[w].st == W::Queued || restoreOn()) return int(w);
  return -1;
}

/// The fallback trigger (Policy): once per first waiter, at
/// demotion_threshold cycles of waiting while every tier-1 slot is held, the
/// ACTIVE warp with the oldest rank, with no P and no occmo3 (WA-22 (a)).
void Core::decideFallback(const In &in, Out &o) {
  if (!k_.fallback || k_.demote == "off" || !demoteOn() || demotion_threshold_ == 0) return;
  if (fb_waiter_ < 0 || fb_fired_ || fb_count_ < demotion_threshold_ || ctxKill() || dead_) return;
  int victim = -1;
  unsigned best = ~0u;
  for (unsigned t = 0; t != kTier1; ++t) {
    if (!occupied(t)) continue;
    const unsigned w = t1_ctx_[t];
    // An exited warp whose free is pending is not a victim: its slot frees
    // anyway, and OOE would refuse the demote (OA 603 (b)).
    // Under the two-cycle pick, as the RTL: the oldest rank is the victim
    // whatever its free, and an exiting one makes the fallback wait (below).
    const bool exit_ok = k_.pick_stages >= 2 || !ctx_[w].free_pend || k_.brk == "victim-exited";
    if (ctx_[w].st == W::Active && seen(vis_[w]) && exit_ok && t1_rank_[t] >= 0 && unsigned(t1_rank_[t]) < best) {
      best = unsigned(t1_rank_[t]);
      victim = int(w);
    }
  }
  if (victim < 0) return;   // decline; retry next cycle (WA's E10)
  if (ctx_[unsigned(victim)].free_pend && k_.brk != "victim-exited") {
    ++stat_["fallback_victim_exiting"];   // the two-cycle pick: wait for its free
    return;
  }
  if (!tryDemote(unsigned(victim), 2, nullptr, in, o)) return;
  const unsigned t1 = ctx_[unsigned(victim)].tier1, waiter = unsigned(fb_waiter_);
  post_.push_back([this, t1, waiter] {
    fb_fired_ = true;
    fb_resv_ = true;
    fbvis_ = lat() + k_.fb_resv_lat;
    fb_resv_t1_ = t1;
    fb_resv_waiter_ = waiter;
    ++stat_["fallbacks"];
    h_.hit("fallback_fire");
  });
}

/// The fallback's count, on the cycle's registered state (WA's K2): it runs
/// while the first waiter waits with every tier-1 slot held, holds during a
/// kill, and restarts when the waiter changes (it took a slot, or was
/// killed), which also drops the reservation unless the waiter took it (K4).
void Core::fallbackCount() {
  if (k_.pick_stages >= 2) {
    // the batch: its waiters still waiting; once none is, every waiter now
    // the order as the view V shows it (option D): the ready and queued
    // masks of the last cycle's count; restoreOn() is the cycle's own (bu_q)
    uint32_t q = fb_rdy_v_ & (restoreOn() ? ~0u : fb_isq_v_);
    uint32_t rdy_now = 0, isq_now = 0;
    for (unsigned x : ready_) {
      rdy_now |= 1u << x;
      if (ctx_[x].st == W::Queued) isq_now |= 1u << x;
    }
    // 77b (WA re:WI-65 (19)): less the view's members in flight, those served
    // or killed since it was taken, which have left the order by now
    if (k_.fb_view != 2) q &= rdy_now & (restoreOn() ? ~0u : isq_now);
    fb_rdy_v_ = rdy_now; fb_isq_v_ = isq_now;
    fb_batch_ &= q;
    if (!fb_batch_) fb_batch_ = q;
  }
  const int w = firstWaiter();
  if (w != fb_waiter_) {
    fb_waiter_ = w;
    fb_count_ = 0;
    fb_fired_ = false;
    fb_resv_ = false;
    return;
  }
  if (w < 0 || ctxKill() || dead_) return;
  if (t1_valid_ == (1u << kTier1) - 1u && fb_count_ < ~0u) ++fb_count_;
}

// ---- stall.syu_alloc_credit (WA re:SA-20 (d)) ----------------------------------
// A cycle stalls when an op for syu_alloc waits (a demotion declined, a CTA's
// free, a restore-activate, an admission) and syu_alloc's credit is 0. sum
// counts those cycles; peak is the longest unbroken run of them.

void Core::syuCreditStall(const In &in) {
  bool want = syu_cr_dm_ || admit_pend_ >= 0;
  for (unsigned s = 0; s != kCtas && !want; ++s) want = slots_[s].syu_free_pend && !slots_[s].cfg_pend;
  for (unsigned w = 0; w != kCtx && !want; ++w) want = ctx_[w].activate_pend;
  if (want && in.credits[kChSyuAlloc] == 0) {
    ++syu_cr_sum_;
    if (++syu_cr_run_ > syu_cr_peak_) syu_cr_peak_ = syu_cr_run_;
  } else {
    syu_cr_run_ = 0;
  }
}

// ---- ooe_alloc, and syu_alloc's other senders (Output arbitration) -------------

void Core::decideAlloc(const In &in, Out &o) {
  bool alloc_taken = false, syu_taken = o.syu.has_value();
  // WA rev 273 (B): an op with no hold may not leave beside a held send on its
  // channel (busy_*); a held op (B1's restore-activate ooe_alloc excepted) may.
  const unsigned sy0 = in.busy_sy ? 0 : in.credits[kChSyuAlloc];
  const unsigned sya = k_.syu_act_lat ? in.credits[kChSyuAlloc] : sy0;
  const unsigned aoa = k_.act_lead && in.busy_ao ? 0 : in.credits[kChOoeAlloc];
  unsigned alloc_left = in.credits[kChOoeAlloc], syu_left = sy0 - (syu_taken && sy0 ? 1 : 0);
  const unsigned syu_left_a = sya - (syu_taken && sya ? 1 : 0);
  // WA rev 143, WI-65 (8) (ii): one-level static-priority grants over wants.
  // A kind's want reads only its own candidates and credits; its grant is
  // its want and no higher kind's want on a shared channel (ooe_alloc
  // FR > AC > PK; syu_alloc DT/FB > SF > AC > AD). A higher kind that wants
  // but is not granted still blocks (the loser retries: latency only).
  const bool gs = k_.grant_static;
  const bool w_dt = syu_taken;
  bool w_fr = false, w_sf = false, w_ac = false;
  if (gs) {
    const bool ao = in.credits[kChOoeAlloc] != 0, sy = sy0 != 0;
    for (unsigned w = 0; w != kCtx; ++w) {
      w_fr = w_fr || (ao && ctx_[w].free_pend && seen(vis_[w]));
      w_ac = w_ac || (aoa && sya && ctx_[w].activate_pend && seen(vis_[w]));
    }
    for (unsigned s = 0; s != kCtas; ++s)
      w_sf = w_sf || (sy && slots_[s].syu_free_pend && !slots_[s].cfg_pend && seen(slots_[s].syu_free_vis));
  }
  const bool w_ad = admit_pend_ >= 0 && sy0 && in.credits[kChMiuCta];
  // free > restore-activate > restore-allocate > launch; lowest context first.
  if (alloc_left) {
    for (unsigned w = 0; w != kCtx && !alloc_taken; ++w) {
      if (!ctx_[w].free_pend) continue;
      if (!seen(vis_[w])) { ++stat_["lat_wait_free"]; continue; }
      if (gs) grantCheck(o, true, false, in, "free");
      Alloc a;
      a.op = kOpFree;
      a.warp = w;
      a.tier1 = ctx_[w].tier1;
      o.alloc = a;
      alloc_taken = true;
      post_.push_back([this, w] { sendFree(w); });
    }
  }
  // syu_alloc: demote > free > restore > alloc. A retire's free waits for
  // its own alloc, which a kill may have left pending (WA's I2).
  if (gs ? (w_sf && !w_dt) : (!syu_taken && syu_left)) {
    for (unsigned s = 0; s != kCtas; ++s) {
      Slot &x = slots_[s];
      if (!x.syu_free_pend || x.cfg_pend || !seen(x.syu_free_vis)) continue;
      if (gs) grantCheck(o, false, true, in, "syu free");
      SyuAlloc y;
      y.op = kSyuFree;
      y.cta_slot = k_.brk == "cta-shared" ? 0 : s;
      y.barrier_base = x.bar_count ? x.bar_base : 0;
      y.barrier_count = x.bar_count;
      o.syu = y;
      syu_taken = true;
      post_.push_back([this, s] {
        Slot &z = slots_[s];
        z.syu_free_pend = false;
        // The run returns at the free's send (WA's H4).
        if (z.bar_count) rel_pend_ |= (z.bar_count == 64 ? ~0ull : ((1ull << z.bar_count) - 1)) << z.bar_base;
        resourceFree();
      });
      break;
    }
  }
  // restore-activate with its syu_alloc restore: they slip together (E6, G5).
  if (gs ? (w_ac && !w_fr && !w_dt && !w_sf) : (!alloc_taken && alloc_left && aoa && !syu_taken && syu_left_a)) {
    for (unsigned w = 0; w != kCtx; ++w) {
      if (!ctx_[w].activate_pend) continue;
      if (!seen(vis_[w])) { ++stat_["lat_wait_activate"]; continue; }
      if (gs) grantCheck(o, true, true, in, "restore-activate");
      Alloc a;
      a.op = kOpRestoreActivate;
      a.warp = w;
      a.tier1 = ctx_[w].tier1;
      o.alloc = a;
      SyuAlloc y;
      y.op = kSyuRestore;
      y.warp = w;
      y.cta_slot = k_.brk == "cta-shared" ? 0 : ctx_[w].cta;
      o.syu = y;
      alloc_taken = syu_taken = true;
      post_.push_back([this, w] { sendActivate(w); });
      break;
    }
  }
  // An admission's miu_cta and syu_alloc alloc, together (WA-21 (b)).
  if (admit_pend_ >= 0) {
    const unsigned s = unsigned(admit_pend_);
    if (gs && w_ad && w_ac && !w_dt && !w_sf && w_fr) ++stat_["grant_lost"];   // AC wanted, not granted
    // grant-drop-not: AD's grant loses its NOT of AC's want (WA rev 143 (b)).
    const bool ad_no_ac = k_.brk == "grant-drop-not" || !w_ac;
    if (gs ? (w_ad && !w_dt && !w_sf && ad_no_ac) : (!syu_taken && syu_left && in.credits[kChMiuCta])) {
      if (gs) grantCheck(o, false, true, in, "admission");
      sendAdmission(s, o);
      syu_taken = true;
    } else if (!slots_[s].delayed) {
      post_.push_back([this, s] {
        slots_[s].delayed = true;
        h_.hit("syu_alloc_delayed");
      });
    }
  }
  if (gs) {
    if (alloc_left && !w_fr && w_ac && (w_dt || w_sf)) ++stat_["grant_lost"];   // AC wanted, not granted: PK waits
    if (alloc_left && !w_fr && !w_ac) decideSlot(in, o);
  } else if (!alloc_taken && alloc_left) {
    decideSlot(in, o);
  }
}

/// Knobs::pick_stages: a candidate's state alone, no credits. kind 0 a
/// launch, 1 a ready restore, 2 a provisional restore.
bool Core::pickStateOk(unsigned w, int kind) const {
  const Context &c = ctx_[w];
  if (kind == 0) return c.st == W::Queued && seen(vis_[w]) && slots_[c.cta].cfg_sent && !c.adm_pend;
  if (kind == 1) return c.st == W::Parked && isReady(w) && seen(vis_[w]);
  return c.st == W::Parked && !isReady(w) && c.ready_syu && ready_owed_[w] == 0;
}

/// Stage 1 of the two-cycle pick (WA rev 145): each kind's oldest candidate
/// and the lowest free tier-1 slot, registered for stage 2 next cycle. Last
/// cycle's candidates are held out (the in-flight mask's extra cycle), so the
/// two stages never hold the same warp or slot.
void Core::pickStage1() {
  const PickCand last = cand_;
  PickCand n;
  if (!ctxKill() && !dead_) {
    // pick-no-hold (WA rev 147): stage 1 forgets last cycle's candidates, so it
    // re-picks a winner stage 2 sends this cycle; stage 2 finds it stale.
    const bool hold = k_.brk != "pick-no-hold";
    auto held = [&](unsigned w) {
      const int i = int(w);
      return hold && (i == last.q || i == last.p || i == last.o || i == last.r);
    };
    auto t1held = [&](unsigned t) { return hold && (int(t) == last.slot || int(t) == last.rslot); };
    if (fb_resv_ && seen(fbvis_) && !occupied(fb_resv_t1_) && seen(t1vis_[fb_resv_t1_]) && !t1held(fb_resv_t1_) &&
        !held(fb_resv_waiter_) && (pickStateOk(fb_resv_waiter_, 0) || pickStateOk(fb_resv_waiter_, 1)) &&
        k_.brk != "fallback-to-order") {
      n.r = int(fb_resv_waiter_);
      n.rslot = int(fb_resv_t1_);
    }
    for (unsigned t = 0; t != kTier1 && n.slot < 0; ++t)
      if (!occupied(t) && !t1held(t) && !(fb_resv_ && t == fb_resv_t1_ && k_.brk != "fallback-to-order") &&
          seen(t1vis_[t]))
        n.slot = int(t);
    for (unsigned w : ready_) {
      if (held(w)) continue;
      const int kind = ctx_[w].st == W::Queued ? 0 : 1;
      if (!pickStateOk(w, kind)) continue;
      int &b = kind == 0 ? n.q : n.p;
      if (b < 0 || before(w, unsigned(b))) b = int(w);
    }
    // WA rev 273, the pick bypass: a context joining QUEUED this cycle (its
    // admission's row write) is a stage-1 candidate now, not a cycle on.
    bool byp = false;
    if (k_.pick_bypass && k_.admit_join && k_.decision_lat == 0)   // stage 2 must see its join
      for (const AdmJoin &j : adm_joins_) {
        if (j.due != now_) continue;
        for (unsigned w = 0; w != kCtx; ++w) {
          const Context &c = ctx_[w];
          if (!((j.mask >> w) & 1u) || held(w) || !c.adm_pend || c.st != W::Queued || !slots_[c.cta].cfg_sent ||
              !seen(vis_[w]))
            continue;
          if (n.q < 0 || before(w, unsigned(n.q))) n.q = int(w), byp = true;
        }
      }
    if (byp) ++stat_["pick_bypass"];
    for (unsigned w = 0; w != kCtx; ++w)
      if (!held(w) && pickStateOk(w, 2) && (n.o < 0 || before(w, unsigned(n.o)))) n.o = int(w);
  }
  cand_ = n;
}

// WA rev 143 (b): under the static grant no two grants share a channel and
// none passes its credit; a grant that finds its channel taken is the fault.
void Core::grantCheck(const Out &o, bool ao, bool sy, const In &in, const char *what) {
  if (ao && (o.alloc || !in.credits[kChOoeAlloc])) fail("%s granted on ooe_alloc beside another grant or past its credit", what);
  if (sy && (o.syu || !in.credits[kChSyuAlloc])) fail("%s granted on syu_alloc beside another grant or past its credit", what);
}

void Core::sendFree(unsigned w) {
  Context &c = ctx_[w];
  c.free_pend = false;
  if (c.st == W::Parking) {
    // PARKING -> PARKED (F6): the tier-1 slot and the migration count fall
    // at the free's send, and the warp joins the ready order if both bits
    // are already in (G3).
    const unsigned t = c.tier1;
    releaseTier1(w);
    c.st = W::Parked;
    if (migs_) --migs_;
    t1_demoted_ |= 1u << t;
    if (isReady(w)) readyJoin(w);
    h_.hit("parked");
    if (h_.note) h_.note("parked", w);
    return;
  }
  freeContext(w);   // an exit's free (H1)
}

void Core::sendActivate(unsigned w) {
  Context &c = ctx_[w];
  c.activate_pend = false;
  c.st = W::Active;
  c.restored = true;
  t1_rank_[c.tier1] = nextRank(t1_valid_, t1_rank_);
  place_free_ |= 1u << c.place;
  if (migs_) --migs_;
  ++stat_["restores"];
  h_.hit("restored");
  if (h_.note) h_.note("restored", w);
}

void Core::sendAdmission(unsigned s, Out &o) {
  const Slot &x = slots_[s];
  const Grid &g = grids_[x.grid];
  MiuCta m;
  m.cta_slot = k_.brk == "cta-shared" ? 0 : s;
  if (x.spm_base == x.spm_limit) {
    m.spm_base = kGranule;   // an empty region: base 128, limit 0 (WA-24 (c))
    m.spm_limit = 0;
  } else if (k_.brk == "spm-shared-region") {
    m.spm_base = 0;
    m.spm_limit = (x.spm_limit - x.spm_base) * kGranule - 1;
  } else {
    m.spm_base = x.spm_base * kGranule;
    m.spm_limit = x.spm_limit * kGranule - 1;
  }
  m.launch_block = g.launch_block;
  m.const_base = g.const_base;
  m.const_limit = g.const_limit;
  m.local_base = g.local_base;
  o.miu_cta = m;
  SyuAlloc y;
  y.op = kSyuAlloc;
  y.cta_slot = m.cta_slot;
  y.barrier_base = x.bar_count ? x.bar_base : 0;
  y.barrier_count = x.bar_count;
  y.warp_mask = x.mask;
  // The CTA's last warp: its context and its lanes less one (D7).
  unsigned last = 0;
  for (unsigned c = 0; c != kCtx; ++c)
    if ((x.mask >> c) & 1u && ctx_[c].wic + 1 == x.warps) last = c;
  y.warp = last;
  const unsigned first = kLanes * (x.warps - 1);
  y.last_lanes = std::min(kLanes, g.T - first) - 1;
  o.syu = y;
  post_.push_back([this, s] {
    slots_[s].cfg_pend = false;
    slots_[s].cfg_sent = true;
    admit_pend_ = -1;
  });
}

/// A free tier-1 slot's next occupant (Policy, the free-slot order; WA-3,
/// D5): the fallback's waiter first, into its reserved slot; then, by the
/// knob's class priority, the oldest by (CTA admission age, warp_in_cta).
void Core::decideSlot(const In &in, Out &o) {
  if (ctxKill() || dead_) return;
  // dir-0 pending in registered state blocks every restore-allocate (F1).
  bool dir0 = false;
  for (const Context &c : ctx_) dir0 = dir0 || c.dir0_pend || c.bind_pend;
  const unsigned mig_used = o.mig ? 1u : 0u;   // the forced direction-1 send
  const bool demoted = o.demote.has_value();
  auto restoreOk = [&](unsigned w) {
    if (!restoreOn() || dir0) return false;
    // A demotion goes first (A5): this cycle's demote counts against the cap
    // (re:WI-65 (4): a want-level AND; rau-cap-no-demote drops it).
    const unsigned in_flight = migs_ + (demoted && k_.brk != "rau-cap-no-demote" ? 1u : 0u);
    if ((k_.concurrent ? in_flight >= k_.mig_max : in_flight > 0) && k_.brk != "rau-mig-over-cap") return false;
    // A restore-allocate reserves all three channels' credits for t + 1 (A6).
    if (in.credits[kChRcuMig] < 1 + mig_used || in.credits[kChFetMig] < 1 + mig_used ||
        in.credits[kChPcaMig] < 1 + mig_used)
      return false;
    (void)w;
    // re:PI-24: the trio's wake has led by CCV_WAKE_LAT - 1 cycles.
    // wake-no-lead: the control of the lead check (wakeCheck).
    if (wake_age_ < (k_.brk == "wake-no-lead" ? 0u : k_.mig_wake_lead)) {
      h_.hit("wake_lead_wait");
      return false;
    }
    return true;
  };
  const unsigned fet_used = o.fet_launch ? 1u : 0u;
  auto launchOk = [&](unsigned w) {
    // A launch reserves fet_launch's credit for t + 1 (A6), and its CTA's
    // miu_cta and syu_alloc alloc have left (WA-21 (b); D2).
    if (!slots_[ctx_[w].cta].cfg_sent || ctx_[w].adm_pend) return false;
    if (in.credits[kChFetLaunch] >= 1 + fet_used) return true;
    h_.hit("launch_credit_wait");
    return false;
  };
  bool lat_blocked = false;
  auto eligible = [&](unsigned w) {
    const Context &c = ctx_[w];
    if (!seen(vis_[w]) && (c.st == W::Queued || (c.st == W::Parked && isReady(w)))) {
      lat_blocked = true;
      return false;
    }
    if (c.st == W::Queued) return launchOk(w);
    if (c.st == W::Parked && isReady(w)) return restoreOk(w);
    return false;
  };
  int pick = -1;
  unsigned slot = ~0u;
  bool to_reserved = false;
  if (k_.pick_stages >= 2) {
    // Stage 2 (WA rev 145): last cycle's registered candidates, under this
    // cycle's credits, caps and order; a winner gone stale loses the cycle.
    const PickCand c = cand_;
    auto ok = [&](int x) {
      return x >= 0 && (ctx_[unsigned(x)].st == W::Queued ? launchOk(unsigned(x)) : restoreOk(unsigned(x)));
    };
    if (c.r >= 0 && ok(c.r)) {
      pick = c.r;
      slot = unsigned(c.rslot);
      to_reserved = true;
    } else if (c.slot >= 0) {
      slot = unsigned(c.slot);
      const int bq = ok(c.q) ? c.q : -1, bp = ok(c.p) ? c.p : -1;
      if (k_.slot_order == "restore") {
        pick = bp >= 0 ? bp : bq;
        if (bp >= 0 && bq >= 0) h_.hit("slot_restore_first");
      } else if (k_.slot_order == "age") {
        pick = bq < 0 ? bp : bp < 0 ? bq : before(unsigned(bp), unsigned(bq)) ? bp : bq;
        if (bp >= 0 && bq >= 0 && pick == bp) h_.hit("slot_age_restore");
      } else {
        pick = bq >= 0 ? bq : bp;
        unsigned nfree = 0;
        for (unsigned t = 0; t != kTier1; ++t) nfree += occupied(t) ? 0 : 1;
        if (bp >= 0 && bq >= 0 && nfree == 1) h_.hit("slot_launch_first");
      }
      if (pick < 0 && c.o >= 0 && k_.provisional && restoreOn() && restoreOk(unsigned(c.o))) {
        bool any_queued = false;
        for (const Context &y : ctx_) any_queued = any_queued || y.st == W::Queued;
        if (!any_queued) pick = c.o;
      }
    }
    if (pick < 0) return;
    const unsigned pw = unsigned(pick);
    bool fresh = pick == c.o && !to_reserved ? pickStateOk(pw, 2) : (pickStateOk(pw, 0) || pickStateOk(pw, 1));
    fresh = fresh && !occupied(slot) &&
            (to_reserved ? fb_resv_ && fb_resv_waiter_ == pw && fb_resv_t1_ == slot
                         : !(fb_resv_ && slot == fb_resv_t1_ && k_.brk != "fallback-to-order"));
    if (!fresh && k_.brk != "pick-no-stale") {
      ++stat_["pick_stale"];
      return;
    }
  }
  // The fallback's reserved slot goes to its waiter first, under every order.
  // Under the two-cycle pick the waiter comes only through stage 1, as in the
  // RTL: a single-stage pick beside it never changed a run (P2 vs P3, WI g15).
  if (pick < 0 && k_.pick_stages < 2 && fb_resv_ && seen(fbvis_) && !occupied(fb_resv_t1_) && seen(t1vis_[fb_resv_t1_]) && eligible(fb_resv_waiter_) &&
      k_.brk != "fallback-to-order") {
    pick = int(fb_resv_waiter_);
    slot = fb_resv_t1_;
    to_reserved = true;
  }
  if (pick < 0 && k_.pick_stages < 2) {
    for (unsigned t = 0; t != kTier1 && slot == ~0u; ++t)
      if (!occupied(t) && !(fb_resv_ && t == fb_resv_t1_ && k_.brk != "fallback-to-order")) {
        if (seen(t1vis_[t])) slot = t;
        else lat_blocked = true;
      }
    if (slot == ~0u) {
      if (lat_blocked) ++stat_["lat_wait_slot"];
      return;
    }
    int bq = -1, bp = -1;
    for (unsigned w : ready_) {
      if (!eligible(w)) continue;
      int &b = ctx_[w].st == W::Queued ? bq : bp;
      if (b < 0 || before(w, unsigned(b))) b = int(w);
    }
    if (k_.slot_order == "restore") {
      pick = bp >= 0 ? bp : bq;
      if (bp >= 0 && bq >= 0) h_.hit("slot_restore_first");
    } else if (k_.slot_order == "age") {
      pick = bq < 0 ? bp : bp < 0 ? bq : before(unsigned(bp), unsigned(bq)) ? bp : bq;
      if (bp >= 0 && bq >= 0 && pick == bp) h_.hit("slot_age_restore");
    } else {
      pick = bq >= 0 ? bq : bp;
      unsigned nfree = 0;
      for (unsigned t = 0; t != kTier1; ++t) nfree += occupied(t) ? 0 : 1;
      if (bp >= 0 && bq >= 0 && nfree == 1) h_.hit("slot_launch_first");
    }
    // Provisional restore (CCV_RAU_READY=0): a PARKED warp that is not ready,
    // into a slot no QUEUED or ready PARKED warp would take. Only MIU's ready
    // may be missing: syu_alloc restore (op 3) needs its demotion's SYU ready
    // latched (AR 488), and a warp at an open barrier must not run.
    if (pick < 0 && k_.provisional && restoreOn()) {
      int bo = -1;
      for (unsigned w = 0; w != kCtx; ++w)
        if (ctx_[w].st == W::Parked && !isReady(w) && ctx_[w].ready_syu && ready_owed_[w] == 0 && restoreOk(w) &&
            (bo < 0 || before(w, unsigned(bo))))
          bo = int(w);
      bool any_queued = false;
      for (const Context &c : ctx_) any_queued = any_queued || c.st == W::Queued;
      if (bo >= 0 && !any_queued) pick = bo;
    }
  }
  if (pick < 0) {
    if (lat_blocked) ++stat_["lat_wait_pick"];
    return;
  }
  const unsigned w = unsigned(pick);
  const Context &c = ctx_[w];
  // WA rev 145: no launch or restore-allocate to a slot or warp ineligible at
  // its send (pick-no-stale drops stage 2's check).
  if (occupied(slot) || !(c.st == W::Queued || c.st == W::Parked))
    fail("pick of warp %u to tier-1 slot %u, ineligible at its send", w, slot);
  const Slot &x = slots_[c.cta];
  const Grid &g = grids_[x.grid];
  Alloc a;
  a.warp = w;
  a.tier1 = slot;
  a.ctaid = x.ctaid + (k_.brk == "corrupt-ctaid" ? 1u : 0u);
  a.warp_in_cta = c.wic;
  a.barrier_count = k_.brk == "bar-count-low" && g.bar_count ? g.bar_count - 1 : g.bar_count;
  a.cta_slot = k_.brk == "cta-shared" ? 0 : k_.brk == "cta-per-warp" ? w % kCtas : c.cta;
  const bool launch = c.st == W::Queued;
  a.op = launch ? kOpLaunch : kOpRestoreAlloc;
  if (k_.grant_static) grantCheck(o, true, false, in, launch ? "launch" : "restore-allocate");
  o.alloc = a;
  if (launch && t_open_ == ~uint64_t(0)) t_open_ = now_;   // CCV_RAU_DEMOTE=at:
  if (launch) {
    FetLaunch f;
    f.warp = w;
    f.tier1 = slot;
    f.start_pc = g.pc;
    f.code_lo = g.code_lo;
    f.code_hi = g.code_hi;
    f.asid = cfg_.asid;
    f.cta_slot = a.cta_slot;
    const unsigned wic = k_.brk == "whole-cta-mask" ? 0 : c.wic;
    const unsigned n = std::min(kLanes, g.T - kLanes * wic);
    f.live_mask = n >= 32 ? ~0u : (1u << n) - 1u;
    post_.push_back([this, f] { fet_next_ = f; });
  }
  const bool prov = !launch && !isReady(w);
  // a restore's direction-1 send carries the grid's code bounds and cfg's asid (TI-887)
  const unsigned g_asid = cfg_.asid;
  const uint64_t g_lo = g.code_lo, g_hi = g.code_hi;
  post_.push_back([this, w, slot, launch, to_reserved, prov, g_asid, g_lo, g_hi] {
    Context &y = ctx_[w];
    y.tier1 = slot;
    t1_valid_ |= 1u << slot;
    t1_ctx_[slot] = w;
    readyLeave(w);
    if (to_reserved) {
      if (k_.fb_resv_clr_lat) fb_resv_clr_ = true;
      else fb_resv_ = false;
      h_.hit("fallback_waiter_slot");
    }
    if (launch) {
      y.st = W::Active;
      vis_[w] = lat();
      t1_rank_[slot] = nextRank(t1_valid_ & ~(1u << slot), t1_rank_);
      t1_demoted_ &= ~(1u << slot);
      ++stat_["launches"];
      if (!stat_.count("first_launch")) stat_["first_launch"] = now_;
      if (h_.note) h_.note("launch", w);
    } else {
      // restore-allocate: unranked until its activate (D6); the count rises.
      y.st = W::Restoring;
      t1_rank_[slot] = -1;
      ++migs_;
      if (t1_demoted_ & (1u << slot)) h_.hit("slot_refill_parked");
      t1_demoted_ &= ~(1u << slot);
      if (prov) {
        y.provisional = true;
        h_.hit("provisional");
        // MIU's ready is the one missing; a context owes at most one, since
        // provisional restore waits for a count of 0 (WA, re MA-63).
        if (++ready_owed_[w] > 1) fail("warp %u owes %u MIU readies", w, unsigned(ready_owed_[w]));
      }
      Mig m;
      m.warp = w;
      m.tier1 = slot;
      m.direction = 1;
      m.place = y.place;
      m.asid = g_asid;
      m.code_lo = g_lo;
      m.code_hi = g_hi;
      dir1_next_ = m;
    }
  });
}

// ---- the migration commands (Drained; Restore) ---------------------------------

void Core::decideMig(const In &in, Out &o) {
  // A normal drained registered at t binds the lowest free place at t + 1,
  // whether or not its commands go then (WA's F2; M2).
  // The lowest binder only: one in the kill takes no bind this cycle, and none
  // other goes in its place (rau_ctx binds the lowest, gated by the kill).
  for (unsigned w = 0; w != kCtx; ++w) {
    if (!ctx_[w].bind_pend) continue;
    if (ctxInKill(w)) break;
    if (!seen(vis_[w])) { ++stat_["lat_wait_bind"]; continue; }
    if (!place_free_) {
      fail("warp %u drained, and PCA has no free place", w);
      post_.push_back([this, w] { ctx_[w].bind_pend = false; });
      break;
    }
    const unsigned pl = lowBit(place_free_);
    post_.push_back([this, w, pl] {
      Context &c = ctx_[w];
      c.bind_pend = false;
      c.dir0_pend = true;
      c.place = pl;
      // pca-place: a place handed out and never taken off the free list.
      if (k_.brk != "pca-place") place_free_ &= ~(1u << pl);
      if (k_.brk != "place-at-drained" && place_reserved_) --place_reserved_;
      if (!place_free_) h_.hit("demote_spare");
    });
    // The bind is this cycle's; its send may also go this cycle.
    if (!o.mig && in.credits[kChRcuMig] && in.credits[kChFetMig] && in.credits[kChPcaMig]) {
      Mig m;
      m.warp = w;
      m.tier1 = ctx_[w].tier1;
      m.direction = 0;
      m.place = pl;
      o.mig = m;
      // mig-resend: the send never clears its pending bit, so it goes again (PI-7 (3)).
      post_.push_back([this, w] { ctx_[w].dir0_pend = k_.brk == "mig-resend"; });
    } else if (in.credits[kChRcuMig] == 0) {
      fail("rcu_mig has no credit for warp %u's direction-0 commands (WA-23 (12))", w);
    }
    break;   // drained is rate 1: one bind a cycle
  }
  if (o.mig) return;
  // A slipped direction-0 send retries each cycle, the lowest context first;
  // it slips behind a forced direction-1 send (WA's F1).
  for (unsigned w = 0; w != kCtx; ++w) {
    if (!ctx_[w].dir0_pend) continue;
    if (!(in.credits[kChRcuMig] && in.credits[kChFetMig] && in.credits[kChPcaMig])) {
      if (in.credits[kChRcuMig] == 0) fail("rcu_mig has no credit for warp %u (WA-23 (12))", w);
      return;
    }
    h_.hit("dir0_slip");
    Mig m;
    m.warp = w;
    m.tier1 = ctx_[w].tier1;
    m.direction = 0;
    m.place = ctx_[w].place;
    o.mig = m;
    post_.push_back([this, w] { ctx_[w].dir0_pend = false; });
    return;
  }
}

// ---- grid events and the zeros -----------------------------------------------

void Core::decideGridEvt(const In &in, Out &o) {
  // The ready snapshot (WI-48): an entry's done or killed is decided a cycle
  // ahead, from this cycle's table less this cycle's send, and sent from the
  // next; a kill started or ended at the cycle before's end masks the
  // decision, and the entry is read again a cycle on with the kill's marks
  // in. The kind and cause are the snapshot's.
  const uint32_t rdy = gev_rdy_, rkill = gev_kill_;
  int sent = -1;
  if (!in.credits[kChGridEvt]) {
    if (intake_evt_.valid || rdy) h_.hit("grid_evt_credit_wait");
  } else if (rdy) {
    // An entry's done or killed first, the lowest entry; each only once the
    // grid's accepted has left (Output arbitration; AR 476).
    const unsigned e = unsigned(__builtin_ctz(rdy));
    const Grid &g = grids_[e];
    if (g.st == G::Free) fail("grid_evt: entry %u's snapshot names a free entry", e);
    const bool killed = (rkill >> e) & 1u;
    GridEvt v;
    v.evt = killed ? kEvtKilled : kEvtDone;
    v.tag = g.tag;
    v.cause = killed ? gev_cause_[e] : 0;
    o.grid_evt = v;
    sent = int(e);
    post_.push_back([this, e, killed] {
      Grid &x = grids_[e];
      if (killed) {
        ++stat_["grids_killed"];
      } else {
        ++stat_["grids_done"];
        h_.hit("grid_done");
      }
      x = Grid{};   // the entry frees in the cycle its event is sent
      // Its kill marks go with it, a host kill still pending for it too, so
      // a grid accepted into the entry later is not killed by it (WA, Q-a of
      // re:WI-48).
      if (k_.brk != "kph-across-free") pend_host_ &= ~(1u << e);
    });
  } else if (intake_evt_.valid) {
    // The intake class: accepted, error, or killed in staging (L4).
    const IntakeEvt *p = &intake_evt_;
    o.grid_evt = p->e;
    const unsigned entry = p->entry;
    const bool acc = p->e.evt == kEvtAccepted;
    post_.push_back([this, entry, acc] {
      intake_evt_ = IntakeEvt{};
      if (acc) grids_[entry].accepted_sent = true;
    });
  }
  // The next cycle's snapshot.
  uint32_t nr = 0, nk = 0;
  if (!kedge_prev_)
    for (unsigned e = 0; e != kGrids; ++e) {
      const Grid &g = grids_[e];
      if (int(e) == sent || g.st == G::Free || !g.accepted_sent || !(g.done_pend || g.killed_pend) || now_ < g.evt_vis) continue;
      nr |= 1u << e;
      if (g.killed_pend) nk |= 1u << e, gev_cause_[e] = g.kill_cause;
    }
  gev_rdy_ = nr;
  gev_kill_ = nk;
}

void Core::decideZero(const In &in, Out &o) {
  if (dead_) return;   // a machine check sends no spm_zero (Kill)
  // In self-zero mode nothing goes on the channel (WA's J5); the FIFO and
  // the timing stay.
  int pick = -2;
  if (reset_zero_pend_) pick = -1;
  else
    for (unsigned s = 0; s != kCtas && pick == -2; ++s)
      if (slots_[s].zero_pend && now_ >= slots_[s].zero_vis) pick = int(s);
  if (pick == -2) return;
  if (!k_.self_zero && !in.credits[kChSpmZero]) {
    h_.hit("zero_credit_wait");
    return;
  }
  SpmZero z;
  if (pick < 0) {
    z.base = 0;
    z.limit = ccv::kSpmBytes - 1;
  } else {
    z.base = slots_[unsigned(pick)].spm_base * kGranule;
    z.limit = slots_[unsigned(pick)].spm_limit * kGranule - 1;
  }
  if (!k_.self_zero) o.spm_zero = z;
  post_.push_back([this, pick, z] {
    if (pick < 0) reset_zero_pend_ = false;
    else slots_[unsigned(pick)].zero_pend = false;
    const uint64_t rows = (uint64_t(z.limit) - z.base + 1 + k_.self_zero_row - 1) / k_.self_zero_row;
    zero_fifo_.push_back({z.base, pick, now_ + rows});
    if (zero_fifo_.size() >= 2) h_.hit("zero_queued_2");
  });
}

void Core::selfZero() {
  if (!k_.self_zero || zero_fifo_.empty() || now_ < zero_fifo_.front().ready) return;
  takeZeroDone(zero_fifo_.front().base);
}

// ---- admission (Flows, Admission; WA-2, WA-4) ----------------------------------

void Core::search(Out &o) {
  const bool kq_hold = kq_hold_ != 0;
  if (kq_hold_) --kq_hold_;
  if (search_ == 0) {
    if (killing() || dead_ || !cfg_.launch_enable || !reset_zero_done_ || order_.empty() || search_failed_)
      return;
    // The RTL's holds (WI-52 K1: a cfg kill_req's grids leave the order a
    // cycle after it is taken; WI-53 (1): the head's shape loads).
    if (kq_hold) {
      h_.hit("admit_hold_kill_req");
      ++stat_["admit_hold_kill_req"];
      return;
    }
    if (hchg_) {
      h_.hit("admit_hold_head");
      ++stat_["admit_hold_head"];
      return;
    }
    // A start clears the resource-free flag; any event of this cycle sets it
    // again, since this runs first (C8).
    const unsigned g = order_.front();
    post_.push_back([this, g] {
      res_free_ = false;
      search_ = 1;
      search_grid_ = g;
      found_spm_ = -1;
      found_ctx_ = 0;
      found_bar_ = -1;
    });
    // The first cycle of the search is this one.
    stepSearch(1, g, o);
    return;
  }
  stepSearch(search_, search_grid_, o);
}

void Core::stepSearch(unsigned j, unsigned gi, Out &o) {
  (void)o;
  const Grid &g = grids_[gi];
  const unsigned warps = g.warps();
  // SPM: one candidate a cycle against the eight intervals as they stand
  // (WA-4; C3, C4): 0, then the spm_limit of slots 0..7, skipping FREE slots
  // and empty regions. The first fit is kept.
  if (g.granules > 0 && j <= kSearchCycles && found_spm_ < 0) {
    int cand = -1;
    if (j == 1) cand = 0;
    else {
      const Slot &x = slots_[j - 2];
      if (x.st != S::Free && x.spm_base != x.spm_limit) cand = int(x.spm_limit);
    }
    if (cand >= 0 && spmFits(unsigned(cand), g.granules)) post_.push_back([this, cand] { if (found_spm_ < 0) found_spm_ = cand; });
  }
  if (j == kFindCycle) {
    const uint32_t m = lowestFree(warps);
    const unsigned r = barrierRun(g.bar_count, bar_free_);
    post_.push_back([this, m, r] {
      found_ctx_ = m;
      found_bar_ = r == ~0u ? -1 : int(r);
    });
  }
  if (j < kSearchCycles) {
    post_.push_back([this] { ++search_; });
    return;
  }
  // The last cycle: check everything again, and succeed or fail. The
  // success itself waits for the register half, since a kill or
  // launch_enable falling in this cycle aborts it (C10, C11).
  late_.push_back([this, gi, warps](Out &out) {
    const Grid &gg = grids_[gi];
    if (search_ == 0 || killing() || dead_ || !cfg_.launch_enable) {
      // Aborted in its last cycle: no state change (S1, S2).
      h_.hit(cfg_.launch_enable ? "admit_abort_kill" : "admit_abort_enable");
      search_ = 0;
      return;
    }
    // The finders' picks (cycle kFindCycle), confirmed still free.
    const uint32_t m = found_ctx_;
    const bool per_warp = k_.brk == "admit-per-warp";
    bool ctx_ok = per_warp || pop(m) == warps;
    for (unsigned c = 0; c != kCtx && ctx_ok; ++c)
      if ((m >> c) & 1u && ctx_[c].st != W::Free) ctx_ok = false;
    bool bar_ok = gg.bar_count == 0;
    if (!bar_ok && found_bar_ >= 0) {
      const uint64_t run = ((gg.bar_count == 64 ? ~0ull : (1ull << gg.bar_count) - 1)) << unsigned(found_bar_);
      bar_ok = (bar_free_ & run) == run;
    }
    int slot = -1;
    for (unsigned s = 0; s != kCtas && slot < 0; ++s)
      if (slots_[s].st == S::Free && !slots_[s].fresh) slot = int(s);
    const bool spm_ok = gg.granules == 0 || found_spm_ >= 0;
    if (ctx_ok && bar_ok && slot >= 0 && spm_ok) {
      // At most one admission's sends pend: wait here, re-checking (C2).
      if (admit_pend_ >= 0) return;
      admit(unsigned(slot), gi, per_warp ? 0u : m, out);
      search_ = 0;
      return;
    }
    // A failed search: every short resource in its bin, once (C9).
    if (!ctx_ok) {
      h_.hit("admit_wait_ctx");
      ++stat_["admit_wait_ctx"];
    }
    if (slot < 0) {
      h_.hit("admit_wait_cta");
      ++stat_["admit_wait_cta"];
    }
    if (!spm_ok) {
      unsigned used = 0;
      for (const Slot &x : slots_)
        if (x.st != S::Free) used += x.spm_limit - x.spm_base;
      if (kGranules - used >= gg.granules) h_.hit("admit_wait_spm_frag");   // free, but in no gap
      h_.hit("admit_wait_spm");
      ++stat_["admit_wait_spm"];
      bool dirty = false;
      for (const Slot &x : slots_)
        dirty = dirty || ((x.st == S::Retiring || x.st == S::Zeroing) && x.spm_base != x.spm_limit);
      if (dirty) {
        h_.hit("admit_wait_dirty");
        ++stat_["admit_wait_dirty"];
      }
    }
    if (!bar_ok) {
      if (unsigned(__builtin_popcountll(bar_free_)) >= gg.bar_count) h_.hit("admit_wait_bar_frag");
      h_.hit("admit_wait_bar");
      ++stat_["admit_wait_bar"];
    }
    search_ = 0;
    // It restarts only after a resource-free event, counting one during
    // the failed search (C8).
    search_failed_ = !res_free_;
  });
}

void Core::admit(unsigned s, unsigned gi, uint32_t m, Out &o) {
  Grid &g = grids_[gi];
  Slot &x = slots_[s];
  if (pf58_at_ != ~0ull) {
    const uint64_t d = now_ - pf58_at_ - std::min(pf58_excl_, now_ - pf58_at_);
    pf58_max_ = std::max(pf58_max_, d);
    if (d > kPf58Cycles)
      fail("PF-58: a retire to the next admission took %llu cycles, zeroing excluded; the bar is %u",
           (unsigned long long)d, kPf58Cycles);
    pf58_at_ = ~0ull;
  }
  // The new CTA is younger than every CTA slot not FREE (C15).
  for (unsigned u = 0; u != kCtas; ++u)
    if (u != s && slots_[u].st != S::Free) slots_[u].younger |= 1u << s;
  x = Slot{};
  x.st = S::Live;
  x.grid = gi;
  x.ctaid = g.next_ctaid++;
  if (g.granules) {
    x.spm_base = unsigned(found_spm_);
    x.spm_limit = unsigned(found_spm_) + g.granules;
  }
  x.bar_count = g.bar_count;
  x.bar_base = g.bar_count ? unsigned(found_bar_) : 0;
  if (g.bar_count) bar_free_ &= ~(((g.bar_count == 64 ? ~0ull : (1ull << g.bar_count) - 1)) << x.bar_base);
  x.warps = x.warps_left = g.warps();
  x.mask = m;
  // admit-per-warp (WI-39, WA's ruling (b)): the CTA takes its slot, region
  // and barrier run with no context; dealWarp hands contexts out one warp a
  // cycle, round-robin across the CTAs, and its miu_cta and syu_alloc wait
  // for its last warp's (the alloc names the whole mask), so its warps never
  // launch: contexts held by CTAs that can never complete.
  x.cfg_pend = m != 0;
  unsigned wic = 0;
  for (unsigned c = 0; c != kCtx; ++c) {
    if (!((m >> c) & 1u)) continue;
    Context &y = ctx_[c];
    y = Context{};
    y.st = W::Queued;
    y.cta = s;
    y.wic = wic++;
    y.adm_at = now_;
    if (k_.admit_join) y.adm_pend = true;   // joins at its capture (Q3(a))
    else readyJoin(c);   // a QUEUED warp is ready (the ready order; WA-21 (26))
    o.admits.push_back({g.tag, x.ctaid, y.wic, c, s});
    if (h_.note) h_.note("admit", c);
  }
  if (k_.admit_join) adm_joins_.push_back({m, now_ + k_.admit_join});
  else unexited_ += x.warps;
  ++g.ctas_live;
  if (m) admit_pend_ = int(s);
  if (x.warps > kTier1) h_.hit("cta_wider_than_tier1");
  ++stat_["admissions"];
  if (g.next_ctaid - g.first_ctaid == g.cta_count) {
    g.st = G::Draining;
    order_.erase(std::find(order_.begin(), order_.end(), gi));
  }
}

/// admit-per-warp only: one free context a cycle to the next CTA slot
/// short of its warps, round-robin, once no search could still admit a CTA
/// (none runs, and the grid order is empty or its search failed).
void Core::dealWarp(Out &o) {
  if (killing() || dead_ || search_ != 0 || (!order_.empty() && !search_failed_)) return;
  const uint32_t m = lowestFree(1);
  if (!m) return;
  for (unsigned i = 0; i != kCtas; ++i) {
    const unsigned s = (deal_rr_ + i) % kCtas;
    Slot &x = slots_[s];
    if (x.st != S::Live || x.dealt == x.warps || x.cfg_sent) continue;
    if (x.dealt + 1 == x.warps && admit_pend_ >= 0) continue;   // one admission's sends pend at a time
    const unsigned c = unsigned(__builtin_ctz(m));
    Context &y = ctx_[c];
    y = Context{};
    y.st = W::Queued;
    y.cta = s;
    y.wic = x.dealt++;
    readyJoin(c);
    x.mask |= 1u << c;
    o.admits.push_back({grids_[x.grid].tag, x.ctaid, y.wic, c, s});
    if (h_.note) h_.note("admit", c);
    if (x.dealt == x.warps) {
      x.cfg_pend = true;
      admit_pend_ = int(s);
    }
    deal_rr_ = (s + 1) % kCtas;
    return;
  }
}

// ---- the register half: inputs ------------------------------------------------

void Core::takeCfg(const Cfg &c) {
  const bool rising = c.launch_enable && !cfg_.launch_enable;
  // CRU changes the ASID only with no grid entry live and none staging (AR's
  // answer to WI-24 U5 (4)); an assume in RAU's proof.
  if (cfg_seen_ && c.asid != cfg_.asid) {
    bool live = staging_;
    for (const Grid &g : grids_) live = live || g.st != G::Free;
    if (live) fail("the ASID changes from %u to %u with a grid live or staging", cfg_.asid, c.asid);
  }
  if (!c.launch_enable) pf57_at_ = pf58_at_ = ~0ull;   // a span launch_enable falls in is not held
  cfg_ = c;
  cfg_seen_ = true;
  demotion_threshold_ = c.demotion_threshold;   // compared at once (J2)
  P_ = c.progress_threshold;
  if (rising) resourceFree();
  // launch_enable falling aborts a search with no state change (C11).
  if (!c.launch_enable) search_ = 0;
  if (!c.kill_req) return;
  if (c.kill_grid == kTagNone) {
    requestMc(kMcCru);
    return;
  }
  // A host kill names a grid by its tag: a live entry or the staged grid.
  int e = -1;
  for (unsigned i = 0; i != kGrids && e < 0; ++i)
    if (grids_[i].st != G::Free && grids_[i].tag == c.kill_grid && grids_[i].kill_cause_set == false) e = int(i);
  const bool staged = staging_ && stage_tag_ == c.kill_grid;
  if (e < 0 && !staged) {
    h_.hit("kill_host_stale");   // neither live nor staging: ignored (B8)
    return;
  }
  if (dead_) return;
  if (staged) pend_host_stage_ = true;
  if (e >= 0) {
    kq_hold_ = 2;   // the RTL holds the start the next two cycles (kqc, kpc; WI-52 K1)
    pend_host_ |= 1u << unsigned(e);
    // It leaves the grid order now, a pending one included (M1, I3).
    order_.erase(std::remove(order_.begin(), order_.end(), unsigned(e)), order_.end());
    if (search_ && search_grid_ == unsigned(e)) search_ = 0;
  }
}

void Core::takeBeat(const Beat &b) {
  ++stat_["grid_beats"];
  if (!stat_.count("first_beat")) stat_["first_beat"] = now_;   // M0's cycle count starts at the launch write
  if (!staging_) {
    if (dead_) return;   // dropped, its credit returned, no event (B10)
    if (b.idx != 0) {
      fail("grid beat %u with no grid open", b.idx);
      return;
    }
    // PF-57 opens at beat 0 when the grid will be the order's head with its
    // resources free (no CTA slot taken, no search), launch_enable high, no
    // kill, and the reset zero done.
    bool idle = order_.empty() && search_ == 0;
    for (const Slot &x : slots_) idle = idle && x.st == S::Free;
    if (idle && cfg_.launch_enable && !killing() && !dead_ && reset_zero_done_) {
      pf57_at_ = now_;
      pf57_tag_ = unsigned(b.data & 0xff);
    } else {
      pf57_at_ = ~0ull;
    }
    // Beats go straight into a free entry (M3); one is always free at beat 0.
    int e = -1;
    for (unsigned i = 0; i != kGrids && e < 0; ++i)
      if (grids_[i].st == G::Free && !(intake_evt_.valid && intake_evt_.entry == i)) e = int(i);
    if (e < 0) {
      fail("grid beat 0 finds no free entry");
      return;
    }
    staging_ = true;
    stage_entry_ = unsigned(e);
    stage_beats_ = 0;
    stage_ = Grid{};
    // A grid staged during a fault or machine-check kill ends killed (Kill).
    stage_killed_ = killing() && kill_kind_ != kCauseHost;
    stage_kill_cause_ = kill_kind_;
  }
  if (b.idx != stage_beats_ || b.last != (b.idx == 8)) {
    fail("grid beat %u out of order (expected %u)", b.idx, stage_beats_);
    return;
  }
  const uint64_t d = b.data;
  switch (b.idx) {
  case 0:
    stage_.tag = unsigned(d & 0xff);
    stage_asid_ = unsigned((d >> 8) & 0xff);
    stage_.T = unsigned((d >> 16) & 0x7ff);
    stage_.bar_count = unsigned((d >> 27) & 0x1f);
    stage_.granules = unsigned((d >> 32) & 0x7ff);
    stage_tag_ = stage_.tag;
    if ((d >> 43) & 0xf) fail("grid stride %u, which v1 asserts zero (WA-20 (13))", unsigned((d >> 43) & 0xf));
    break;
  case 1:
    // v1 honours first_ctaid (WA, re WI-26 (2)): the ctaid counter loads it
    // at intake; CRU never sends first_ctaid + count past 2^32 (asserted).
    stage_.cta_count = uint32_t(d);
    stage_.first_ctaid = uint32_t(d >> 32);
    if (uint64_t(stage_.first_ctaid) + stage_.cta_count > (uint64_t(1) << 32))
      fail("first_ctaid %u + count %u passes 2^32 (CRU's contract)", stage_.first_ctaid, stage_.cta_count);
    break;
  case 2: stage_.pc = d; break;
  case 3: stage_.code_lo = d & ((1ull << 48) - 1); break;
  case 4: stage_.code_hi = d & ((1ull << 48) - 1); break;
  case 5: stage_.launch_block = d; break;
  case 6: stage_.const_base = d; break;
  case 7: stage_.const_limit = d; break;
  case 8: stage_.local_base = d & ((1ull << 48) - 1); break;
  default: fail("grid beat %u past 8", b.idx); return;
  }
  ++stage_beats_;
  if (!b.last) return;
  staging_ = false;
  // The intake checks, in one priority (WA-20 (e)), as of this cycle; the
  // entry and the event go the cycle after (B2).
  IntakeEvt ev;
  ev.valid = true;
  ev.e.tag = stage_.tag;
  ev.entry = stage_entry_;
  if (stage_killed_ || pend_host_stage_) {
    // Killed in staging, at its last beat: a machine check's waits for its
    // acks too (B7, I13, I14).
    ev.e.evt = kEvtKilled;
    ev.e.cause = pend_host_stage_ && !stage_killed_ ? kCauseHost : stage_kill_cause_;
    pend_host_stage_ = false;
    stage_killed_ = false;
    if (ev.e.cause == kCauseMachine && killing()) {
      intake_wait_mc_ = ev;
      return;
    }
    intake_next_ = ev;
    return;
  }
  const Grid &g = stage_;
  int cause = -1;
  if (g.T == 0 || g.warps() > kCtx) cause = kErrT;
  else if (g.granules > kGranules) cause = kErrSpm;
  else if (g.bar_count > kBarsPerCta) cause = kErrBar;
  else if (g.tag == kTagNone) {
    // the machine check's tag: CRU never sends it, and RAU refuses it as a
    // tag it cannot take, so no grid ever holds it (WA re:TI-791, RAU rev 181)
    cause = kErrTag;
    ++stat_["launch_error_tag_reserved"];
  } else {
    for (const Seen &x : seen_)
      if (x.live && x.tag == g.tag) cause = kErrTag;
    if (cause < 0 && stage_asid_ != cfg_.asid) cause = kErrAsid;
  }
  if (cause >= 0) {
    ev.e.evt = kEvtError;
    ev.e.cause = unsigned(cause);
    static const char *const bins[] = {"launch_error_T", "launch_error_spm", "launch_error_bar",
                                       "launch_error_tag", "launch_error_asid"};
    h_.hit(bins[cause]);
    ++stat_["launch_errors"];
  } else {
    ev.e.evt = kEvtAccepted;
    intake_grid_ = g;
  }
  intake_next_ = ev;
}

void Core::takeDrained(const Drained &d) {
  const unsigned w = d.warp;
  if (dead_ || ctxInKill(w)) return;   // an input about a killed context
  Context &c = ctx_[w];
  if (c.st != W::Demoting && c.st != W::DemotingExited) {
    fail("warp %u drained, but RAU never demoted it (%s)", w, name(c.st));
    return;
  }
  if (d.arch_state_ready != !d.refused) fail("warp %u: arch_state_ready %d with refused %d (F4)", w,
                                             int(d.arch_state_ready), int(d.refused));
  if (h_.drained) h_.drained(d);
  if (d.refused && k_.brk != "ignore-refused") {
    // Refused (TI-25): the exit retired first. The reservation and the
    // migration go; no undo to SYU (WA-21 (3)). A held exit frees it now (F3, F5).
    const bool exited = c.st == W::DemotingExited;
    c.st = W::Active;
    if (k_.brk != "place-at-drained" && place_reserved_) --place_reserved_;
    if (migs_) --migs_;
    if (exited) {
      c.free_pend = true;
      vis_[w] = lat();
    }
    h_.hit("refused");
    if (h_.note) h_.note("refused", w);
    return;
  }
  if (c.st == W::DemotingExited) {
    fail("warp %u drained normally after its exit, where OOE refuses (TI-25)", w);
    return;
  }
  if (d.pc_kept) h_.hit(c.restored ? "pc_kept_restore" : "pc_kept_launch");
  c.st = W::Parking;
  c.bind_pend = true;
  vis_[w] = lat();
}

void Core::takeStatus(const Status &s) {
  const unsigned w = s.warp;
  if (dead_) return;
  if (ctxInKill(w)) return;   // an input about a killed context
  Context &c = ctx_[w];
  if (s.fault_taken) {
    // A fault, and nothing else (WA-22 (6); E2).
    if (c.st != W::Active && c.st != W::Demoting && c.st != W::DemotingExited) {
      fail("warp %u faults in %s", w, name(c.st));
      return;
    }
    // Latched at the register half's end, unless a machine check registers
    // in this cycle (CRU's all-ones kill, or the watchdog): then it is dropped
    // with no record (WA, V4; A4).
    fault_now_ = int(w);
    return;
  }
  if (s.exited) {
    if (c.st == W::Active && !c.free_pend) {
      c.free_pend = true;
      vis_[w] = lat() + k_.free_lat;
      c.exit_at = now_;
      if (h_.note) h_.note("exit", w);
    } else if (c.st == W::Demoting) {
      c.st = W::DemotingExited;   // held until refused (F3)
      c.exit_at = now_;
      if (h_.note) h_.note("exit", w);
    } else {
      fail("warp %u exits in %s%s", w, name(c.st), c.free_pend ? " (a second exit)" : "");
    }
    return;
  }
  if (s.stalled) {   // decided at t + 1 (A1)
    if (k_.decision_lat) trigq_.push_back({lat(), s});
    else trig_ = s;
  }
}

void Core::takeMigDone(const MigDone &m) {
  const unsigned w = m.warp;
  mig_open_ &= ~(1u << w);
  if (m.ue) {
    if (m.direction == 0) {
      fail("PCA's direction-0 done for warp %u carries ue (WA's G6)", w);
      return;
    }
    // A restore's ue: a core-wide machine check, even for a context in a
    // running kill's mask (WA-20 (20), WA-27 (1)).
    h_.hit("kill_pca_ue");
    requestMc(kMcPcaUe);
    return;
  }
  // PCA sends no done for a killed lifetime (PI's ruling on PI-7 (3) (f)): one
  // that lands in a kill is one PCA sent before the mask reached it.
  if (!dead_ && ctxInKill(w)) {
    if (now_ > kill_start_at_ + kKillRaceWindow)
      fail("PCA's direction-%u done for warp %u lands %llu cycles into its kill (PI-7 (3) (f))", m.direction, w,
           (unsigned long long)(now_ - kill_start_at_));
    else
      h_.hit("pca_done_in_kill_race");
  }
  if (dead_ || ctxInKill(w)) return;
  Context &c = ctx_[w];
  if (m.direction == 0) {
    if (c.st != W::Parking || c.bind_pend || c.dir0_pend) {
      fail("PCA acks a direction-0 migration of warp %u that RAU did not start (%s)", w, name(c.st));
      return;
    }
    c.free_pend = true;   // ooe_alloc free, then PARKED (F6)
    vis_[w] = lat();
    const uint64_t d = now_ - c.demote_at;
    mig_done_max_ = std::max(mig_done_max_, d);
    return;
  }
  if (c.st != W::Restoring || c.activate_pend) {
    fail("PCA acks a direction-1 migration of warp %u that RAU did not start (%s)", w, name(c.st));
    return;
  }
  c.activate_pend = true;
  vis_[w] = lat();
}

void Core::takeReady(unsigned w, bool syu) {
  const char *drop = syu ? "ready_dropped" : "ready_stale";
  if (dead_) return;
  Context &c = ctx_[w];
  // The ready of a demotion whose warp was restored provisionally: dropped,
  // whatever the context holds now (MA's answer to WI-24 U3). latch-stale-ready
  // keeps it for an ACTIVE warp.
  // kend's cycle: the context is still masked, its frees land at the cycle's
  // end, and MIU's ack is in, so a ready now is one after the ack (MA 374).
  if (!syu && kend_now_ && !inKill(w) && ctxInKill(w)) {
    if (!k_.miu_strays) fail("MIU sends warp %u a ready after its kill ack (kend's cycle)", w);
    h_.hit("ready_after_kill_ack");
    return;
  }
  // re:OI-477 (WA rev 254): while the warp's kill is open, MIU may send only
  // the one ready it owed when the kill opened (kill_owed_); any other is
  // MIU's error unless strays are still legal. Either is dropped, as before.
  // MIU's ack, once registered (acked_ holds the cycles before this one), ends
  // what it may send: an owed ready after it is one after the ack, failed as
  // kend's is (re:WI-119 (2)); the kill itself closes a cycle later, on the latch.
  if (!syu && inKill(w) && kill_st_ == KillSt::Wait && ((acked_ >> kMiuAck) & 1u)) {   // acked_ clears entering Wait
    if (!k_.miu_strays) fail("MIU sends warp %u a ready after its kill ack", w);
    h_.hit("ready_after_kill_ack");
    return;
  }
  if (!syu && inKill(w)) {
    if ((kill_owed_ >> w) & 1u) {
      if (k_.brk != "kill-owed-sticky") kill_owed_ &= ~(1u << w);
      h_.hit("ready_in_kill_owed");
    } else {
      if (!k_.miu_strays && k_.brk != "kill-ready-unchecked")
        fail("MIU sends warp %u a ready during its kill, none owed", w);
      h_.hit("ready_in_kill");
    }
    return;
  }
  if (!syu && !ctxInKill(w) && ready_owed_[w]) {
    if (--ready_owed_[w] == 0) c.provisional = false;
    if (k_.brk == "latch-stale-ready" && c.st == W::Active) latched_stale_ |= 1u << w;
    h_.hit(drop);
    return;
  }
  const bool ok = c.st == W::Demoting || c.st == W::DemotingExited || c.st == W::Parking || c.st == W::Parked;
  if (int(w) == demoted_now_ || ctxInKill(w) || !ok) {
    // latch-stale-ready: a stale MIU ready for an ACTIVE warp is kept and
    // survives the warp's next demote.
    // MIU's contract: one ready per demotion, none after a kill's landing
    // (MA's answer to WI-24 U3); with none owed, a stale MIU ready is MIU's error.
    // Outside the owed count, a MIU ready RAU did not ask for is dropped, and
    // is MIU's error unless strays are still legal (before MI-95). One for a
    // killed context in the crossing's window after the kill ends breaks
    // MIU's ack gap (MA 374); RAU drops it as defence and its bin must read 0
    // (WA, re WI rev 22).
    if (!syu && !ctxInKill(w) && !ok && int(w) != demoted_now_) {
      const bool race = now_ <= killed_until_[w];
      if (!k_.miu_strays)
        fail(race ? "MIU sends warp %u a ready after its kill ack (%s)" : "MIU sends a ready for warp %u in %s, none owed",
             w, name(c.st));
      if (race) {
        h_.hit("ready_after_kill_ack");   // its own bin, apart from ready_stale (WA, re MA-63)
        return;
      }
      // MI-95's stopgap: MIU owes a ready per bulk discard, so a run whose
      // discards exceed RAU's demotions (predkill) sends an unowed one. It is
      // dropped into its own bin; the kernel check holds it to the run's
      // excess, and to 0 once MI counts demotions only (MA 380, MI-115).
      if (k_.miu_strays) {
        h_.hit("ready_unowed_stopgap");
        return;
      }
    }
    h_.hit(drop);
    return;
  }
  bool &bit = syu ? c.ready_syu : c.ready_miu;
  if (!syu && (c.st == W::Demoting || c.st == W::DemotingExited)) h_.hit("ready_on_parking");
  h_.hit(syu ? "syu_ready" : "ready");
  if (bit) return;
  bit = true;
  if (!syu && c.provisional) c.provisional = false;
  if (c.st == W::Parked && isReady(w)) readyJoin(w);
}

/// PF-63/64 (RAU tab rev 182): a timed (CRU) or monitored (DCU) wake sets the
/// warp's event ready, the bit SYU's ready sets, under SYU's rules: latched
/// for a DEMOTING, PARKING or PARKED warp, or one whose WAIT trigger landed
/// with it; dropped for any other state or under a kill; a set bit is kept.
/// RAU never learns which source woke it.
void Core::takeWake(unsigned w, bool timed) {
  (void)timed;
  if (dead_ || w >= kCtx) return;
  Context &c = ctx_[w];
  // Its WAIT trigger, registered this cycle or queued for the decision.
  Status *t = trig_ && trig_->warp == w ? &*trig_ : nullptr;
  if (!t && !trigq_.empty() && trigq_.back().second.warp == w) t = &trigq_.back().second;
  if (!ctxInKill(w) && int(w) != demoted_now_ && c.st == W::Active && !c.free_pend && t && t->waiting) {
    t->woken = true;
    h_.hit("wake_with_trigger");
    return;
  }
  const bool ok = c.st == W::Demoting || c.st == W::DemotingExited || c.st == W::Parking || c.st == W::Parked;
  if (int(w) == demoted_now_ || ctxInKill(w) || !ok) {
    h_.hit("wake_dropped");
    return;
  }
  if (c.ready_syu) return;
  c.ready_syu = true;
  if (c.st == W::Parked && isReady(w)) readyJoin(w);
}

void Core::takeZeroDone(unsigned base) {
  if (zero_fifo_.empty()) {
    fail("zero_done at %u with no zero outstanding", base);
    return;
  }
  const ZeroQ q = zero_fifo_.front();
  if (q.base != base) {
    fail("zero_done at %u, where the zero FIFO's head is at %u", base, q.base);
    return;
  }
  zero_fifo_.pop_front();
  if (dead_) return;   // pops, and changes nothing else (I13)
  if (q.slot < 0) {
    reset_zero_done_ = true;
    stat_["reset_zero_done"] = now_;
  } else {
    slots_[unsigned(q.slot)] = Slot{};   // ZEROING -> FREE: the interval is clean
  }
  resourceFree();
}

void Core::takeDrain(unsigned level) {
  // Ignored until RAU's own reset zero is done (WA-24 (11)); none read under
  // a machine check (dead).
  // rau_admit applies a drain a cycle after its condition first holds, while
  // it still holds (C3, WA re:WI-55: dr1, some slot's held the cycle before).
  // A slot a drain frees straight to FREE joins the search's pick a cycle
  // later (fresh; rau_admit keeps its late bits off the lowest-FREE priority).
  for (Slot &x : slots_) x.fresh = false;
  const bool prev = drain_prev_;
  drain_prev_ = false;
  if (!reset_zero_done_ || dead_) return;
  unsigned cond = 0;
  for (unsigned s = 0; s != kCtas; ++s) {
    Slot &x = slots_[s];
    if (x.st != S::Retiring || x.drained || x.syu_free_pend) continue;
    if (now_ < x.last_exit + kDrainRead) continue;
    const bool bit = ((level >> s) & 1u) || k_.brk == "ignore-drain";
    if (!bit) {
      x.drain_waited = true;
      continue;
    }
    cond |= 1u << s;
  }
  drain_prev_ = cond != 0;
  if (!prev) return;
  for (unsigned s = 0; s != kCtas; ++s) {
    if (!((cond >> s) & 1u)) continue;
    Slot &x = slots_[s];
    x.drained = true;
    const uint64_t d = now_ - x.last_exit;
    drain_wait_max_ = std::max(drain_wait_max_, d);
    // MIU bounds the wait by CCV_MIU_KILL_QUIESCE from the last exit's landing
    // at MIU (MA's answer to WI-24 U3); RAU sees the exit and the level a hop
    // each from there. Never under a machine check (dead reads no level).
    if (d > uint64_t(ccv::prov::kMiuKillQuiesce) + 2 * kDrainRead)
      fail("CTA slot %u waits %llu cycles for its drain bit, over CCV_MIU_KILL_QUIESCE", s,
           (unsigned long long)d);
    if (x.drain_waited) h_.hit("drain_wait");
    Grid &g = grids_[x.grid];
    if (g.ctas_live) --g.ctas_live;
    if (g.ctas_live == 0) {
      if (g.kill_cause_set && !g.in_kill) g.killed_pend = true;
      else if (g.st == G::Draining && !g.kill_cause_set) g.done_pend = true;
      g.evt_vis = now_ + 1 + k_.retire_lat;   // now_ + 1: as ruled (a drain's marks are read next cycle)
    }
    if (x.spm_base != x.spm_limit) {
      x.st = S::Zeroing;
      x.zero_pend = true;
      x.zero_vis = now_ + 1 + k_.retire_lat;
    } else {
      x = Slot{};   // an empty region: straight to FREE (WA-24 (c))
      x.fresh = true;
      resourceFree();
    }
  }
}

// ---- the kill (Flows, Kill) ---------------------------------------------------

void Core::latchFault(unsigned w) {
  // The first fault's identity is sticky (ISA §12.6; DA 141); read from the
  // tables as at the fault's registration (I15).
  if (fid_.valid && k_.brk != "fault-id-overwrite") return;
  const Context &c = ctx_[w];
  const Slot &x = slots_[c.cta];
  fid_.tag = grids_[x.grid].tag;
  fid_.ctaid = x.ctaid;
  fid_.wic = c.wic;
  fid_.warp = w;
  fid_.valid = true;
  ++fid_writes_;
}

void Core::requestMc(unsigned origin) {
  // A second machine check while one runs or the core is dead is ignored
  // (WA-20 (2)).
  if (dead_ || (killing() && kill_kind_ == kCauseMachine) || pend_mc_) return;
  pend_mc_ = true;
  pend_mc_origin_ = origin;   // starts at the cycle's end, preempting any kill
}

void Core::startPending() {
  if (pend_mc_) {
    pend_mc_ = false;
    sticky_origin_ = pend_mc_origin_;
    if (pend_mc_origin_ == kMcCru || pend_mc_origin_ == kMcPcaUe) sticky_out_ = 0;
    pend_host_ = 0;
    pend_host_stage_ = false;
    pend_fault_ = false;
    startKill(kCauseMachine, ~0u, 0);
    return;
  }
  if (killing()) return;
  if (pend_fault_) {
    pend_fault_ = false;
    // they clear into the fault's mask (I7); host-after-fault: a second kill
    if (k_.brk != "host-after-fault") pend_host_ = 0;
    startKill(kCauseFault, liveMask() & ~reserveCut(), 0);
    return;
  }
  // A host kill of the staged grid alone broadcasts nothing: the grid has no
  // warps; pend_host_stage_ waits for its last beat.
  if (pend_host_) {
    uint32_t m = 0;
    for (unsigned e = 0; e != kGrids; ++e)
      if ((pend_host_ >> e) & 1u) m |= gridMask(e);
    const uint32_t grids = pend_host_;
    pend_host_ = 0;
    // The staged grid keeps its bit to its last beat (pend_host_stage_).
    startKill(kCauseHost, m & ~reserveCut(), grids);
  }
}

/// A kill registers at t (Flows, Kill): kill_valid at t + 1, the mask and
/// epoch at t + 2.
void Core::startKill(unsigned kind, uint32_t mask, uint32_t host_grids) {
  if (k_.brk == "no-kill") return;
  kedge_now_ = true;
  // PI-7 (3) (5): a new epoch while acks are open only by a preempting machine check.
  if (killing() && kind != kCauseMachine) fail("a kill of cause %u starts while epoch %u's acks are open", kind, kill_epoch_);
  // A kill aborts a search with no state change (C10); a host kill with no
  // broadcast holds nothing (WA, V3).
  if (!(kind == kCauseHost && mask == 0)) search_ = 0;
  // A pending free of a context in the mask is dropped: OOE's kill frees that
  // tier-1 slot itself (I4); so are the other pending ops of the masked.
  for (unsigned w = 0; w != kCtx; ++w) {
    if (!((mask >> w) & 1u) || ctx_[w].st == W::Free) continue;
    Context &c = ctx_[w];
    if (k_.brk != "kill-free") c.free_pend = false;
    c.activate_pend = false;
    c.dir0_pend = false;
    if (k_.brk == "kill-drops-bind") c.bind_pend = false;
    // bind_pend stays: no bind goes for a killed context (decideMig), and
    // endKill releases its reservation by it. Dropping it here left a
    // PARKING context looking bound, so endKill freed a stale place and
    // leaked the reservation (WI, the rau_ctx bench).
  }
  // Which grids end killed by it, and with what cause.
  auto mark = [&](unsigned e, unsigned cause) {
    Grid &g = grids_[e];
    if (g.st == G::Free) return;
    if (g.kill_cause_set && kind != kCauseMachine) return;   // a kill already took it
    g.kill_cause_set = true;
    g.kill_cause = cause;
    g.in_kill = true;
    g.done_pend = false;   // killed replaces done (B8)
    order_.erase(std::remove(order_.begin(), order_.end(), e), order_.end());
  };
  if (kind == kCauseHost) {
    for (unsigned e = 0; e != kGrids; ++e)
      if ((host_grids >> e) & 1u) mark(e, kCauseHost);
    if (mask == 0) {
      // No LIVE slot: no broadcast, but its killed still waits for its slots'
      // drain bits (Kill step 5; I3).
      for (unsigned e = 0; e != kGrids; ++e)
        if ((host_grids >> e) & 1u) endGridKill(e);
      ++stat_["kills_host"];
      return;
    }
    if (mask != liveMask()) h_.hit("kill_host_partial");
    ++stat_["kills_host"];
  } else {
    for (unsigned e = 0; e != kGrids; ++e) mark(e, kind);
    order_.clear();
    if (staging_) {
      stage_killed_ = true;
      stage_kill_cause_ = kind;
    }
    if (intake_next_.valid && intake_next_.e.evt == kEvtAccepted) {
      // Accepted but not yet written: it is lost with the rest (Kill step 5).
      intake_next_.e.evt = kEvtKilled;
      intake_next_.e.cause = kind;
    }
    ++stat_[kind == kCauseFault ? "kills_fault" : "kills_machine"];
    if (kind == kCauseMachine) h_.hit("kill_machine_check");
  }
  for (unsigned w = 0; w != kCtx; ++w)
    if ((mask >> w) & 1u) {
      const W s = ctx_[w].st;
      if (s == W::Demoting || s == W::DemotingExited || s == W::Parking || s == W::Restoring) {
        h_.hit("kill_mid_migration");
        break;
      }
    }
  kill_kind_ = kind;
  kill_mask_ = mask;
  // re:OI-477 (WA rev 254): which warps owe MIU a ready as the kill opens.
  // A warp already in a kill this one preempts keeps its bit.
  {
    uint32_t owed = kill_owed_ & mask;
    for (unsigned w = 0; w != kCtx; ++w)
      if ((mask >> w) & 1u) {
        const Context &c = ctx_[w];
        const bool mig = c.st == W::Demoting || c.st == W::DemotingExited || c.st == W::Parking || c.st == W::Parked;
        if (ready_owed_[w] || (mig && !c.ready_miu)) owed |= 1u << w;
      }
    kill_owed_ = owed;
  }
  kill_grids_ = host_grids;
  kill_epoch_ = (kill_epoch_ + 1) % kEpochs;
  kill_start_at_ = now_;
  kill_st_ = KillSt::Valid;
  pf57_at_ = pf58_at_ = ~0ull;   // no kill runs: a span a kill crosses is not held
  h_.hit("kill");
  if (h_.note) h_.note("kill", mask);
}

void Core::endGridKill(unsigned e) {
  Grid &g = grids_[e];
  g.in_kill = false;
  if (g.ctas_live == 0) g.killed_pend = true;
}

void Core::takeAcks(const In &in) {
  if (kill_st_ != KillSt::Wait) return;
  const bool mc = kill_kind_ == kCauseMachine;
  const uint8_t need = mc ? uint8_t(0xff & ~(1u << kMiuAck)) : uint8_t(0xff);
  // Each ack is latched first and the kill ends on the latch, a cycle after
  // the ack registers (WI-44 (2)(a), WA rev 103): the end and the watchdog
  // both read the latch as it stood at this cycle's start.
  const uint8_t latched = k_.brk == "end-on-ack" ? 0 : acked_;
  for (unsigned i = 0; i != kKillers; ++i) {
    const bool cur = in.ack[i] && (in.ack_epoch[i] == kill_epoch_ || k_.brk == "ignore-epoch");
    if (in.ack[i] && in.ack_epoch[i] != kill_epoch_) h_.hit("kill_stale_ack");
    // A receiver holds its ack until the next kill (I9).
    if ((acked_ >> i) & 1u && !cur && !(k_.brk == "ignore-epoch"))
      fail("kill ack %u fell at epoch %u before the next kill", i, kill_epoch_);
    if (cur) acked_ |= uint8_t(1u << i);
  }
  if (((k_.brk == "end-on-ack" ? acked_ : latched) & need) == need) {
    endKill();
    return;
  }
  // The watchdog: fault and host kills only, once a kill (WA-20 (2); I10).
  // The count is 0 in kill_valid's send cycle and compared before it rises,
  // so kill_limit 0 escalates every fault and host kill (WA, S11); an ack
  // registered in the cycle the count reaches the limit counts first.
  const bool fire = watchdog_ >= k_.kill_limit;
  ++watchdog_;
  if (!mc && !wd_fired_ && fire && k_.brk != "no-watchdog") {
    wd_fired_ = true;
    sticky_out_ = uint8_t(need & ~(k_.brk == "end-on-ack" ? acked_ : latched));
    h_.hit("kill_watchdog");
    requestMc(kMcWatchdog);
  }
}

/// The last ack is in (Kill step 4): the kill closes. rau_kill's kend is high
/// in the cycle after, and rau_ctx frees the killed contexts at that cycle's
/// end, which counts as a kill for its decisions and inputs (WA, re:WI-61
/// Q3(b)): endKillFree. What is rau_kill's, rau_admit's and rau_intake's
/// stays here.
void Core::endKill() {
  const bool mc = kill_kind_ == kCauseMachine;
  // kend, the next cycle, is no earlier than kv + 3 (WA rev 144, re:WI-65
  // (9)): the acks are latched a cycle before the kill reads them.
  if (now_ < kill_start_at_ + 2)
    fail("kill ends %llu cycle(s) after kill_valid; kend comes before kv + 3 (kend_min_gap)",
         (unsigned long long)(now_ - kill_start_at_));
  kend_pend_ = true;
  kend_mask_ = kill_mask_;
  if (k_.brk != "kill-owed-sticky") kill_owed_ = 0;   // re:OI-477: the snapshot ends with the kill
  kend_mc_ = mc;
  kill_st_ = KillSt::None;
  ended_now_ = true;
  kedge_now_ = true;
  resourceFree();   // a kill ending (C8)
  if (mc) {
    for (unsigned e = 0; e != kGrids; ++e) {
      Grid &g = grids_[e];
      if (g.st == G::Free) continue;
      g.kill_cause_set = true;
      g.kill_cause = kCauseMachine;
      g.in_kill = false;
      g.done_pend = false;
      // No drain bit waited on (MA 344); drain-waits-in-mc waits as a fault
      // kill does, and the dead core never reads the level again.
      g.killed_pend = g.ctas_live == 0 || k_.brk != "drain-waits-in-mc";
      if (g.ctas_live) h_.hit("mc_skips_drain");
    }
    if (intake_wait_mc_.valid) mc_rel_ = 1;
    for (Slot &x : slots_) x.zero_pend = false;
    dead_ = true;
  }
}

/// kend's cycle's end: each killed context goes FREE, with its tier-1 slot
/// and its place, and no ooe_alloc free; each CTA it emptied retires,
/// counting its drain read from now (H2); then each grid the kill held ends.
void Core::endKillFree() {
  const bool mc = kend_mc_;
  if (mc) mc_freed_ = true;
  for (unsigned w = 0; w != kCtx; ++w) {
    if (!((kend_mask_ >> w) & 1u)) continue;
    Context &c = ctx_[w];
    if (c.st == W::Free) continue;
    switch (c.st) {
    case W::Demoting:
    case W::DemotingExited:
      if (k_.brk != "place-at-drained" && place_reserved_) --place_reserved_;
      if (migs_) --migs_;
      break;
    case W::Parking:
      if (c.bind_pend) {
        if (k_.brk != "place-at-drained" && place_reserved_) --place_reserved_;
      } else {
        place_free_ |= 1u << c.place;
      }
      if (migs_) --migs_;
      break;
    case W::Parked: place_free_ |= 1u << c.place; break;
    case W::Restoring:
      place_free_ |= 1u << c.place;
      if (migs_) --migs_;
      break;
    default: break;
    }
    mig_open_ &= ~(1u << w);   // PCA drops a killed warp's command at its ack
    c.exit_at = now_;
    ready_owed_[w] = 0;   // MIU clears a killed warp's pending ready
    killed_until_[w] = now_ - 1 + kKillRaceWindow;   // from the kill's close, a cycle before
    if (h_.note) h_.note("killed", w);
    if (mc) {
      // Dead: nothing retires, nothing is zeroed (Kill, machine check).
      releaseTier1(w);
      readyLeave(w);
      if (unexited_) --unexited_;
      c = Context{};
      freed_now_ |= 1u << w;
      continue;
    }
    freeContext(w);
  }
  if (mc) return;
  for (unsigned e = 0; e != kGrids; ++e)
    if (grids_[e].st != G::Free && grids_[e].in_kill) endGridKill(e);
}

// ---- the end of the cycle -------------------------------------------------------

void Core::checkInvariants(const In &in) {
  (void)in;
  // Formal property 2 (N6): migrations in flight = DEMOTING + PARKING +
  // RESTORING, every cycle.
  unsigned m = 0, bound = 0, reserved = 0, held = 0;
  for (const Context &c : ctx_) {
    if (c.st == W::Demoting || c.st == W::DemotingExited || c.st == W::Parking || c.st == W::Restoring) ++m;
    if (c.st == W::Demoting || c.st == W::DemotingExited || (c.st == W::Parking && c.bind_pend)) ++reserved;
    if ((c.st == W::Parking && !c.bind_pend) || c.st == W::Parked || c.st == W::Restoring) ++bound;
    if (c.st != W::Free && !c.adm_pend) ++held;
  }
  if (m != migs_) fail("migration count %u, but %u contexts migrate", migs_, m);
  if (migs_ > (k_.concurrent ? k_.mig_max : 1u))
    fail("%u migrations in flight, past %s (%u)", migs_, k_.concurrent ? "CCV_RAU_MIG_MAX" : "one (not concurrent)",
         k_.concurrent ? k_.mig_max : 1u);
  if (migs_ > 1) h_.hit("rau_mig_overlap");
  if (k_.brk != "place-at-drained" && k_.brk != "pca-place") {
    const unsigned places = std::min(k_.places, kPlaces);
    // A reservation takes no place off the free list; it only promises one
    // (RA-164): free + bound = places, and reserved <= free.
    if (reserved != place_reserved_ || freePlaces() + bound != places || reserved > freePlaces())
      fail("places: %u free (%u reserved, %u counted) + %u bound != %u", freePlaces(), reserved,
           place_reserved_, bound, places);
  }
  if (!dead_ && held != unexited_) fail("unexited count %u, but %u contexts are held", unexited_, held);
  for (unsigned t = 0; t != kTier1; ++t) {
    if (!occupied(t)) continue;
    const Context &c = ctx_[t1_ctx_[t]];
    if (c.tier1 != t || c.st == W::Free || c.st == W::Queued || c.st == W::Parked)
      fail("tier-1 slot %u names warp %u in %s", t, t1_ctx_[t], name(c.st));
  }
}

bool Core::busy() const {
  if (dead_) return false;
  for (const Context &c : ctx_)
    if (c.st != W::Free) return true;
  for (const Slot &s : slots_)
    if (s.st != S::Free) return true;
  for (const Grid &g : grids_)
    if (g.st != G::Free) return true;
  return staging_ || intake_next_.valid || intake_evt_.valid || killing() || !zero_fifo_.empty() ||
         reset_zero_pend_ || fet_next_ || dir1_next_ || admit_pend_ >= 0 || rel_pend_ != 0;
}

void Core::finish() {
  if (dead_) return;
  for (unsigned w = 0; w != kCtx; ++w)
    if (ctx_[w].st != W::Free) fail("at the run's end warp %u is still %s", w, name(ctx_[w].st));
  for (unsigned e = 0; e != kGrids; ++e)
    if (grids_[e].st != G::Free) fail("at the run's end grid entry %u (tag %u) is not done", e, grids_[e].tag);
  const unsigned places = std::min(k_.places, kPlaces);
  if (freePlaces() != places && k_.brk != "pca-place") fail("at the run's end %u of %u places are free", freePlaces(), places);
  if ((bar_free_ | rel_pend_) != ~0ull) fail("at the run's end barrier entries %#llx are not returned", (unsigned long long)~bar_free_);
}

std::map<std::string, uint64_t> Core::stats() const {
  std::map<std::string, uint64_t> s = stat_;
  s["drain_wait"] = drain_wait_max_;
  s["mig_done_max"] = mig_done_max_;
  s["pf57_max"] = pf57_max_;
  s["pf58_max"] = pf58_max_;
  s["stall.syu_alloc_credit.peak"] = syu_cr_peak_;
  s["stall.syu_alloc_credit.sum"] = syu_cr_sum_;
  s["sticky_out"] = sticky_out_;
  s["sticky_origin"] = sticky_origin_;
  s["fault_valid"] = fid_.valid;
  s["fault_tag"] = fid_.tag;
  s["fault_ctaid"] = fid_.ctaid;
  s["fault_warp_in_cta"] = fid_.wic;
  s["fault_warp_id"] = fid_.warp;
  s["fault_writes"] = fid_writes_;
  return s;
}

}  // namespace rau
}  // namespace ccv
