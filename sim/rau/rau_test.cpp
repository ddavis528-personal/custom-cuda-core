//===-- rau_test.cpp - unit tests of the RAU core ---------------------------===//
//
// Drives ccv::rau::Core directly, cycle by cycle, and checks each output
// against the RAU tab's timing (PF-57's admission walk, and the flows).
// Prints "rau-test: PASS (<n> tests)" and exits 0, or names each failure.
//===----------------------------------------------------------------------===//
#include "rau_core.h"

#include <algorithm>
#include <array>
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <set>
#include <string>
#include <vector>

using namespace ccv::rau;

namespace {

int g_fail = 0, g_tests = 0;
std::string g_brk;   ///< --controls: the CCV_BREAK every bench runs under
#define CHECK(c)                                                                     \
  do {                                                                               \
    if (!(c)) {                                                                      \
      std::fprintf(stderr, "  FAIL %s:%d: %s (cycle %llu)\n", __FILE__, __LINE__, #c, \
                   (unsigned long long)tb.core.now());                               \
      ++g_fail;                                                                      \
    }                                                                                \
  } while (0)

/// Every bin any test hit, and any hit of a name kBins lacks (WI-19).
std::set<std::string> g_hit, g_unlisted;

/// A test bench: the core, its credits held full, its fails and bins.
struct Tb {
  std::vector<std::string> fails;
  std::multiset<std::string> bins;
  Core core;
  In next;   ///< the inputs of the coming cycle
  Out out;   ///< the last cycle's outputs
  uint64_t at = 0;   ///< the last cycle's number

  static Hooks hooks(Tb *t) {
    Hooks h;
    h.fail = [t](const std::string &m) { t->fails.push_back(m); };
    h.hit = [t](const char *b) {
      t->bins.insert(b);
      g_hit.insert(b);
      if (std::none_of(std::begin(kBins), std::end(kBins), [b](const char *n) { return std::string(n) == b; }))
        g_unlisted.insert(b);
    };
    return h;
  }
  static Knobs withBrk(Knobs k) {
    if (k.brk.empty()) k.brk = g_brk;
    return k;
  }
  explicit Tb(Knobs k = Knobs{}) : core(withBrk(k), hooks(this)) { reset(); }
  void reset() {
    next = In{};
    next.credits.fill(ccv::kCreditDepth);
    next.drain_level = 0xff;
  }
  /// One cycle: returns its outputs.
  const Out &step() {
    at = core.now();
    out = core.cycle(next);
    reset();
    return out;
  }
  /// Steps until `pred(out)` holds, at most n cycles; returns the cycle or ~0.
  template <class P> uint64_t until(P pred, unsigned n = 200) {
    for (unsigned i = 0; i != n; ++i)
      if (pred(step())) return at;
    return ~0ull;
  }
  bool hit(const char *b) const { return bins.count(b) != 0; }
  uint64_t stat(const char *n) const {
    const auto m = core.stats();
    const auto it = m.find(n);
    return it == m.end() ? 0 : it->second;
  }
};

uint64_t beat0(unsigned tag, unsigned asid, unsigned T, unsigned bars, unsigned granules) {
  return uint64_t(tag) | uint64_t(asid) << 8 | uint64_t(T) << 16 | uint64_t(bars) << 27 |
         uint64_t(granules) << 32;
}

struct GridDesc {
  unsigned tag = 1, asid = 0, T = 32, bars = 0, granules = 0, ctas = 1;
  uint32_t first_ctaid = 0;
  uint64_t pc = 0x1000;
};

/// Boots the core: cfg with launch_enable, the reset zero answered.
void boot(Tb &tb) {
  Cfg c;
  c.launch_enable = true;
  c.demotion_threshold = ccv::prov::kDemotionThreshold;
  c.progress_threshold = ccv::prov::kProgressThreshold;
  tb.next.cfg = c;
  const Out &o = tb.step();
  if (!o.spm_zero || o.spm_zero->base != 0 || o.spm_zero->limit != ccv::kSpmBytes - 1) {
    std::fprintf(stderr, "  FAIL boot: no reset zero in cycle 0\n");
    ++g_fail;
  }
  tb.next.zero_done = 0u;
  tb.step();
}

std::vector<Beat> gridBeats(const GridDesc &g) {
  const uint64_t d[9] = {beat0(g.tag, g.asid, g.T, g.bars, g.granules), uint64_t(g.ctas) | uint64_t(g.first_ctaid) << 32, g.pc, 0x1000,
                         0x2000, 0x8000, 0x9000, 0x9fff, 0x10000};
  std::vector<Beat> v;
  for (unsigned i = 0; i != 9; ++i) v.push_back(Beat{i, i == 8, d[i]});
  return v;
}

/// Sends a grid's nine beats, one a cycle; the cycle of beat 8 is returned.
uint64_t sendGrid(Tb &tb, const GridDesc &g) {
  for (const Beat &b : gridBeats(g)) {
    tb.next.beat = b;
    tb.step();
  }
  return tb.at;
}

// ---- tests --------------------------------------------------------------------

/// PF-57: beat 8 at c8, accepted at c9, the search c10-c18, miu_cta and
/// syu_alloc alloc at c19, ooe_alloc launch at c22, fet_launch at c23.
/// Table A' (WA rev 276, 277): the join takes rau_admit's adm_v, the X2
/// capture and the row write (admit_join 3), and the pick bypass reads the
/// context in its row-write cycle, so the launch is miu_cta + 3, not + 1.
void testAdmissionTiming() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 32;
  g.bars = 1;
  g.granules = 4;
  const uint64_t c8 = sendGrid(tb, g);
  const Out &e = tb.step();
  CHECK(tb.at == c8 + 1);
  CHECK(e.grid_evt && e.grid_evt->evt == kEvtAccepted && e.grid_evt->tag == 1);
  const uint64_t cfg = tb.until([](const Out &o) { return o.miu_cta.has_value(); });
  CHECK(cfg == c8 + 11);
  CHECK(tb.out.syu && tb.out.syu->op == kSyuAlloc && tb.out.syu->barrier_count == 1 &&
        tb.out.syu->warp_mask == 1u && tb.out.syu->last_lanes == 31);
  CHECK(tb.out.miu_cta->spm_base == 0 && tb.out.miu_cta->spm_limit == 4 * kGranule - 1);
  CHECK(tb.out.admits.empty());
  for (unsigned i = 0; i != 2; ++i) {   // the join's capture and row write
    const Out &j = tb.step();
    CHECK(!j.alloc && !j.fet_launch);
  }
  const Out &l = tb.step();
  CHECK(tb.at == cfg + 3);
  // The two-cycle pick: stage 1 holds out the slot it registered last cycle
  // (0, in the join's capture cycle), so the row-write cycle registers 1.
  CHECK(l.alloc && l.alloc->op == kOpLaunch && l.alloc->warp == 0 && l.alloc->tier1 == 1);
  CHECK(!l.fet_launch);
  const Out &f = tb.step();
  CHECK(f.fet_launch && f.fet_launch->warp == 0 && f.fet_launch->start_pc == 0x1000 &&
        f.fet_launch->live_mask == ~0u);
  CHECK(tb.stat("pf57_max") == 23);   // beat 0 at c0, fet_launch at c23 (PF-57, 40; table A')
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// A grid of one CTA, two warps, through exit, retire, drain and zero to done.
void testGridLifecycle() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 40;   // two warps, the second with 8 lanes
  g.bars = 2;
  g.granules = 3;
  sendGrid(tb, g);
  uint64_t l0 = tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpLaunch; });
  const Out &l1 = tb.step();
  // The two-cycle pick holds out the slot warp 0 took (1, stage 1's register
  // of last cycle), so warp 1 takes the lowest other free slot, 0 (table A').
  CHECK(l1.alloc && l1.alloc->op == kOpLaunch && l1.alloc->warp == 1 && l1.alloc->tier1 == 0 &&
        l1.alloc->warp_in_cta == 1);
  CHECK(l1.fet_launch && l1.fet_launch->warp == 0);
  const Out &f1 = tb.step();
  CHECK(f1.fet_launch && f1.fet_launch->warp == 1 && f1.fet_launch->live_mask == 0xffu);
  CHECK(tb.at == l0 + 2);
  // Both warps exit; each free goes two cycles after its exit registers
  // (table A', free_lat 1: rau_ctx's row update comes before afr), and the
  // CTA's syu_alloc free two after the last free (syu_free_lat 1: esyv_q
  // after hfr_q).
  tb.step();
  Status s;
  s.warp = 0;
  s.exited = true;
  tb.next.status = s;
  const uint64_t e0 = tb.step().alloc ? ~0ull : tb.at;
  CHECK(!tb.step().alloc);   // the row update
  const Out &fr0 = tb.step();
  CHECK(tb.at == e0 + 2 && fr0.alloc && fr0.alloc->op == kOpFree && fr0.alloc->warp == 0);
  s.warp = 1;
  tb.next.status = s;
  const uint64_t e1 = tb.step().alloc ? ~0ull : tb.at;
  CHECK(!tb.step().alloc);
  const Out &fr1 = tb.step();
  CHECK(tb.at == e1 + 2 && fr1.alloc && fr1.alloc->op == kOpFree && fr1.alloc->warp == 1);
  CHECK(!tb.step().syu);   // the retire's esyv_q
  const Out &sf = tb.step();
  CHECK(tb.at == e1 + 4 && sf.syu && sf.syu->op == kSyuFree && sf.syu->barrier_count == 2);
  // The drain bit: done goes without waiting for zero_done (WA-20 (a)), its
  // ready decided a cycle ahead (WI-48), and the zero goes the cycle after
  // the drain bit's, so first.
  std::optional<SpmZero> z;
  const uint64_t d = tb.until([&z](const Out &o) {
    if (o.spm_zero) z = o.spm_zero;
    return o.grid_evt.has_value();
  }, 20);
  CHECK(d != ~0ull && tb.out.grid_evt->evt == kEvtDone && tb.out.grid_evt->tag == 1);
  if (!z) z = tb.step().spm_zero;
  CHECK(z && z->base == 0 && z->limit == 3 * kGranule - 1);
  tb.next.zero_done = 0u;
  for (int i = 0; i != 4; ++i) tb.step();
  CHECK(!tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// first_ctaid (WA, re WI-26 (2)): the CTAs are first_ctaid to first_ctaid +
/// count - 1, the ctaid counter loaded at intake; the grid is done after
/// count CTAs, not at ctaid == count.
void testFirstCtaid() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.first_ctaid = 7;
  g.ctas = 2;
  g.granules = 1;
  sendGrid(tb, g);
  std::vector<unsigned> ctaids, warps;
  for (unsigned i = 0; i != 60; ++i) {
    const Out &o = tb.step();
    if (o.alloc && o.alloc->op == kOpLaunch) {
      ctaids.push_back(o.alloc->ctaid);
      warps.push_back(o.alloc->warp);
    }
    for (const Out::Admit &a : o.admits) CHECK(a.ctaid == 7 || a.ctaid == 8);
  }
  CHECK(ctaids.size() == 2 && ctaids[0] == 7 && ctaids[1] == 8);
  // Both warps exit; every zero is answered 20 cycles after it leaves, past
  // its floor; the grid's done comes after its second CTA, not at ctaid 2.
  std::deque<std::pair<uint64_t, unsigned>> zq;
  unsigned zeros = 0, dones = 0, exits = 0;
  for (unsigned i = 0; i != 160; ++i) {
    if (exits < warps.size() && i % 2 == 0) {
      Status s;
      s.warp = warps[exits++];
      s.exited = true;
      tb.next.status = s;
    }
    if (!zq.empty() && zq.front().first <= tb.at + 1) {
      tb.next.zero_done = zq.front().second;
      zq.pop_front();
    }
    const Out &o = tb.step();
    if (o.spm_zero) {
      zq.push_back({tb.at + 20, o.spm_zero->base});
      ++zeros;
    }
    if (o.grid_evt && o.grid_evt->evt == kEvtDone) ++dones;
  }
  CHECK(dones == 1);
  CHECK(zeros == 2);
  CHECK(!tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// Intake errors: each cause in its priority, one event, no entry.
void testIntakeErrors() {
  struct Case { GridDesc g; unsigned cause; };
  std::vector<Case> cases;
  GridDesc g;
  g.T = 0;
  cases.push_back({g, kErrT});
  g = GridDesc{};
  g.T = 33 * 32;
  cases.push_back({g, kErrT});
  g = GridDesc{};
  g.granules = kGranules + 1;
  cases.push_back({g, kErrSpm});
  g = GridDesc{};
  g.bars = 17;
  cases.push_back({g, kErrBar});
  g = GridDesc{};
  g.asid = 3;
  cases.push_back({g, kErrAsid});
  for (const Case &c : cases) {
    Tb tb;
    boot(tb);
    sendGrid(tb, c.g);
    const Out &e = tb.step();
    CHECK(e.grid_evt && e.grid_evt->evt == kEvtError && e.grid_evt->cause == c.cause);
    for (int i = 0; i != 20; ++i) CHECK(!tb.step().miu_cta);
    CHECK(!tb.core.busy());
    CHECK(tb.fails.empty());
  }
}

/// A demotion and its restore: stalled with mlc_miss at t, demote at t + 1;
/// drained at d, the direction-0 trio at d + 1; PCA's done, the PARKING
/// free; both readies, the restore-allocate into a free slot, direction 1
/// the cycle after; PCA's done, restore-activate the cycle after.
void testDemoteRestore() {
  Knobs k;
  k.evict_rule = true;   // no occmo3: one warp is enough to demote
  Tb tb(k);
  boot(tb);
  GridDesc g;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  tb.next.status = s;
  const uint64_t t = (tb.step(), tb.at);
  const Out &dm = tb.step();
  CHECK(tb.at == t + 1 && dm.demote && *dm.demote == 0u && dm.syu && dm.syu->op == kSyuDemote);
  tb.step();
  Drained d;
  d.warp = 0;
  d.arch_state_ready = true;
  tb.next.drained = d;
  const uint64_t dc = (tb.step(), tb.at);
  const Out &m0 = tb.step();
  // tier1 1: the launch's slot under the two-cycle pick (admission-timing).
  CHECK(tb.at == dc + 1 && m0.mig && m0.mig->direction == 0 && m0.mig->place == 0 && m0.mig->tier1 == 1);
  tb.step();
  tb.next.mig_done = MigDone{0, 0, false};
  tb.step();
  const Out &pf = tb.step();
  CHECK(pf.alloc && pf.alloc->op == kOpFree && pf.alloc->warp == 0);
  // Both readies: the warp is the only waiter, so it restores at once.
  tb.next.miu_ready = 0u;
  tb.next.syu_ready = 0u;
  tb.step();
  // re:PI-24: the trio's wake rises with the latched ready, and the
  // restore-allocate waits until it is CCV_WAKE_LAT - 1 cycles old.
  for (unsigned i = 0; i != ccv::kWakeLat - 1; ++i) CHECK(!tb.step().alloc);
  CHECK(tb.hit("wake_lead_wait"));
  const Out &ra = tb.step();
  CHECK(ra.alloc && ra.alloc->op == kOpRestoreAlloc && ra.alloc->warp == 0);
  const Out &m1 = tb.step();
  CHECK(m1.mig && m1.mig->direction == 1 && m1.mig->place == 0);
  tb.next.mig_done = MigDone{0, 1, false};
  tb.step();
  const Out &act = tb.step();
  CHECK(act.alloc && act.alloc->op == kOpRestoreActivate && act.syu && act.syu->op == kSyuRestore);
  CHECK(tb.stat("demotions") == 1 && tb.stat("restores") == 1);
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// A fault kill: fault registered at t, kill_valid at t + 1, the mask and
/// epoch from t + 2; the acks; the context frees with no ooe_alloc free,
/// the CTA retires, and the grid ends killed with cause fault.
void testFaultKill() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.granules = 2;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.fault_taken = true;
  tb.next.status = s;
  const uint64_t t = (tb.step(), tb.at);
  const Out &kv = tb.step();
  CHECK(tb.at == t + 1 && kv.kill.valid && kv.kill.mask == 0);
  const Out &km = tb.step();
  CHECK(!km.kill.valid && km.kill.mask == 1u && km.kill.epoch == 1);
  for (int i = 0; i != 3; ++i) {
    tb.next.ack.fill(true);
    tb.next.ack_epoch.fill(1);
    CHECK(!tb.step().alloc);
  }
  bool zero = false, killed = false, freed = false;
  for (int i = 0; i != 20 && !(zero && killed); ++i) {
    tb.next.ack.fill(true);
    tb.next.ack_epoch.fill(1);
    const Out &o = tb.step();
    freed = freed || o.alloc.has_value();
    if (o.spm_zero) {
      zero = true;
      tb.next.zero_done = 0u;
    }
    if (o.grid_evt) {
      killed = true;
      CHECK(o.grid_evt->evt == kEvtKilled && o.grid_evt->cause == kCauseFault);
    }
  }
  CHECK(zero && killed && !freed);
  if (zero) {
    tb.next.ack.fill(true);
    tb.next.ack_epoch.fill(1);
    tb.step();   // the zero_done set above lands here at the latest
  }
  CHECK(tb.stat("fault_valid") == 1 && tb.stat("fault_tag") == 1 && tb.stat("fault_warp_id") == 0);
  for (int i = 0; i != 4; ++i) {
    tb.next.ack.fill(true);
    tb.next.ack_epoch.fill(1);
    tb.step();
  }
  CHECK(!tb.core.busy());
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

Cfg liveCfg(unsigned dt = ccv::prov::kDemotionThreshold) {
  Cfg c;
  c.launch_enable = true;
  c.demotion_threshold = dt;
  c.progress_threshold = ccv::prov::kProgressThreshold;
  return c;
}

void acks(Tb &tb, unsigned epoch, uint8_t which = 0xff) {
  for (unsigned i = 0; i != kKillers; ++i) {
    tb.next.ack[i] = (which >> i) & 1u;
    tb.next.ack_epoch[i] = epoch;
  }
}

/// A host kill of grid tag 1: cfg at t, kill_valid at t + 1, mask from t + 2;
/// killed cause 0 once its slot drains; a host kill of an unknown tag is
/// ignored (B8).
void testHostKill() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 64;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
  Cfg stale = liveCfg();
  stale.kill_req = true;
  stale.kill_grid = 7;
  tb.next.cfg = stale;
  CHECK(!tb.step().kill.valid);
  CHECK(!tb.step().kill.valid && tb.hit("kill_host_stale"));
  Cfg c = liveCfg();
  c.kill_req = true;
  c.kill_grid = 1;
  tb.next.cfg = c;
  const uint64_t t = (tb.step(), tb.at);
  CHECK(tb.step().kill.valid && tb.at == t + 1);
  CHECK(tb.step().kill.mask == 3u && tb.out.kill.epoch == 1);
  bool killed = false;
  for (int i = 0; i != 20 && !killed; ++i) {
    acks(tb, 1);
    const Out &o = tb.step();
    CHECK(!o.alloc);
    if (o.grid_evt) {
      killed = true;
      CHECK(o.grid_evt->evt == kEvtKilled && o.grid_evt->cause == kCauseHost && o.grid_evt->tag == 1);
    }
  }
  CHECK(killed);
  for (int i = 0; i != 4; ++i) {
    acks(tb, 1);
    tb.step();
  }
  CHECK(!tb.core.busy());
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// CRU's all-ones kill: a machine check. The mask is all ones, MIU's ack is
/// not waited on, every grid ends killed cause 2 with no drain bit, the core
/// is dead, and no spm_zero goes (Kill, machine check).
void testMachineCheck() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.granules = 8;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Cfg c = liveCfg();
  c.kill_req = true;
  c.kill_grid = kTagNone;
  tb.next.cfg = c;
  tb.step();
  CHECK(tb.step().kill.valid);
  CHECK(tb.step().kill.mask == ~0u);
  bool killed = false, zero = false, clr_all = false;
  for (int i = 0; i != 10; ++i) {
    acks(tb, 1, uint8_t(0xff & ~(1u << kMiuAck)));
    tb.next.drain_level = 0;   // no drain bit: the machine check waits on none
    const Out &o = tb.step();
    zero = zero || o.spm_zero.has_value();
    clr_all = clr_all || o.dcu_clr == ~0u;   // rau_dcu_clr: all ones at its end (PF-64)
    if (o.grid_evt) {
      killed = true;
      CHECK(o.grid_evt->evt == kEvtKilled && o.grid_evt->cause == kCauseMachine);
    }
  }
  CHECK(killed && !zero && tb.hit("mc_skips_drain"));
  CHECK(clr_all);
  CHECK(tb.stat("sticky_origin") == kMcCru);
  CHECK(!tb.core.busy());
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// The watchdog: a fault kill missing SYU's ack escalates at
/// CCV_RAU_KILL_LIMIT to a machine check with a fresh epoch, and the sticky
/// status names SYU (I10, I11).
void testWatchdog() {
  Knobs k;
  k.kill_limit = 20;
  Tb tb(k);
  boot(tb);
  sendGrid(tb, GridDesc{});
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.fault_taken = true;
  tb.next.status = s;
  tb.step();
  tb.step();
  tb.step();
  const uint8_t no_syu = uint8_t(0xff & ~(1u << 6));
  uint64_t mc = ~0ull;
  for (int i = 0; i != 40 && mc == ~0ull; ++i) {
    acks(tb, 1, no_syu);
    if (tb.step().kill.valid) mc = tb.at;
  }
  CHECK(mc != ~0ull && tb.hit("kill_watchdog"));
  acks(tb, 1, no_syu);
  CHECK(tb.step().kill.mask == ~0u && tb.out.kill.epoch == 2);
  CHECK(tb.stat("sticky_out") == (1u << 6) && tb.stat("sticky_origin") == kMcWatchdog);
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// An exit while DEMOTING holds the warp (DEMOTING_EXITED, F3); OOE's
/// refused drained then frees it, the free the cycle after (F5).
void testRefusedAfterExit() {
  Knobs k;
  k.evict_rule = true;
  Tb tb(k);
  boot(tb);
  sendGrid(tb, GridDesc{});
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  tb.next.status = s;
  tb.step();
  CHECK(tb.step().demote.has_value());
  Status e;
  e.warp = 0;
  e.exited = true;
  tb.next.status = e;
  CHECK(!tb.step().alloc);
  CHECK(!tb.step().alloc);
  Drained d;
  d.warp = 0;
  d.refused = true;
  tb.next.drained = d;
  tb.step();
  const Out &f = tb.step();
  CHECK(f.alloc && f.alloc->op == kOpFree && f.alloc->warp == 0 && !f.mig);
  CHECK(tb.hit("refused"));
  tb.until([](const Out &o) { return o.grid_evt.has_value(); }, 20);
  CHECK(tb.out.grid_evt && tb.out.grid_evt->evt == kEvtDone);
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// WA rev 277, B2d: the demote's syu_alloc (op 2) and ooe_demote are held a
/// cycle, so a demote may leave beside a held syu_alloc send (busy_sy) and
/// so may the restore's; a send with no hold (admission, syu free) may not.
/// With the demote unheld (syu_dm_lat 0, table A') the demote waits.
void testB2dPairing() {
  for (unsigned dm : {1u, 0u}) {
    Knobs k;
    k.evict_rule = true;
    k.syu_dm_lat = dm;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    Status s;
    s.warp = 0;
    s.stalled = true;
    s.mlc_miss_seen = true;
    tb.next.status = s;
    tb.step();
    tb.next.busy_sy = true;   // a held syu_alloc send leaves this cycle
    const Out &dmo = tb.step();
    if (dm) CHECK(dmo.demote && *dmo.demote == 0u && dmo.syu && dmo.syu->op == kSyuDemote);
    else CHECK(!dmo.demote && !dmo.syu && tb.hit("decline_cmd_credit"));
    CHECK(tb.fails.empty());
    for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
  }
  {   // the admission's syu_alloc alloc has no hold: it waits out a busy cycle
    Tb tb;
    boot(tb);
    GridDesc g;
    const uint64_t c8 = sendGrid(tb, g);
    tb.step();
    while (tb.at + 1 < c8 + 11) tb.step();
    tb.next.busy_sy = true;
    CHECK(!tb.step().miu_cta && !tb.out.syu);
    CHECK(tb.step().miu_cta && tb.out.syu && tb.out.syu->op == kSyuAlloc && tb.at == c8 + 12);
    CHECK(tb.fails.empty());
    for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
  }
}

/// The fallback: five warps, four tier-1 slots. Warp 4 waits; at
/// demotion_threshold cycles of waiting the oldest-ranked ACTIVE warp (0) is
/// demoted, with no trigger; its slot is reserved for warp 4, which launches
/// into it at the PARKING free (Policy; WA's K3, K4).
void testFallback() {
  Tb tb;
  Cfg c = liveCfg(10);
  tb.next.cfg = c;
  tb.step();
  tb.next.zero_done = 0u;
  tb.step();
  GridDesc g;
  g.T = 5 * 32;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  uint64_t dm = tb.until([](const Out &o) { return o.demote.has_value(); }, 40);
  CHECK(dm != ~0ull && *tb.out.demote == 0u && tb.hit("fallback_fire"));
  tb.step();
  Drained d;
  d.warp = 0;
  d.arch_state_ready = true;
  tb.next.drained = d;
  tb.step();
  CHECK(tb.step().mig && tb.out.mig->direction == 0);
  tb.next.mig_done = MigDone{0, 0, false};
  tb.step();
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpFree && tb.out.alloc->warp == 0);
  const uint64_t fr = tb.at;
  // Table A' (WA rev 276, 277), the two-cycle pick: the freed slot is seen by
  // stage 1 a cycle after the free (t1vis), when stage 1 holds warp 4 out (it
  // registered it the cycle before as the oldest QUEUED warp, with no slot);
  // it registers warp 4 to the reserved slot the cycle after, and stage 2
  // sends it a cycle on: free + 3, into warp 0's slot (1, its launch's).
  CHECK(!tb.step().alloc);
  CHECK(!tb.step().alloc);
  const Out &l = tb.step();
  CHECK(tb.at == fr + 3);
  CHECK(l.alloc && l.alloc->op == kOpLaunch && l.alloc->warp == 4 && l.alloc->tier1 == 1);
  CHECK(tb.hit("fallback_waiter_slot"));
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// CSR BRINGUP (0x34), bring-up (WA, re:WI-61 Q4): bit 0 holds every demotion start,
/// the trigger's and the fallback's; bit 1 every restore. ignore-bringup
/// must demote or restore here.
void testBringup() {
  {   // bit 0: an MLC trigger is not taken
    Knobs k;
    k.evict_rule = true;
    k.bringup = 1;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    Status s;
    s.warp = 0;
    s.stalled = true;
    s.mlc_miss_seen = true;
    tb.next.status = s;
    CHECK(tb.until([](const Out &o) { return o.demote.has_value(); }, 20) == ~0ull);
    CHECK(tb.stat("demotions") == 0 && tb.fails.empty());
  }
  {   // bit 0: nor does the fallback fire
    Knobs k;
    k.bringup = 1;
    Tb tb(k);
    tb.next.cfg = liveCfg(10);
    tb.step();
    tb.next.zero_done = 0u;
    tb.step();
    GridDesc g;
    g.T = 5 * 32;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
    CHECK(tb.until([](const Out &o) { return o.demote.has_value(); }, 60) == ~0ull);
    CHECK(!tb.hit("fallback_fire") && tb.fails.empty());
  }
  {   // bit 1: a parked warp with both readies is not restored
    Knobs k;
    k.evict_rule = true;
    k.bringup = 2;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    Status s;
    s.warp = 0;
    s.stalled = true;
    s.mlc_miss_seen = true;
    tb.next.status = s;
    CHECK(tb.until([](const Out &o) { return o.demote.has_value(); }, 10) != ~0ull);
    tb.step();
    Drained d;
    d.warp = 0;
    d.arch_state_ready = true;
    tb.next.drained = d;
    CHECK(tb.until([](const Out &o) { return o.mig.has_value(); }, 10) != ~0ull);
    tb.step();
    tb.next.mig_done = MigDone{0, 0, false};
    CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpFree; }, 10) != ~0ull);
    tb.next.miu_ready = 0u;
    tb.next.syu_ready = 0u;
    CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreAlloc; }, 30) == ~0ull);
    CHECK(tb.stat("demotions") == 1 && tb.stat("restores") == 0 && tb.fails.empty());
  }
}

/// A soak: a responder that exits each warp `life` cycles after its
/// fet_launch, answers every spm_zero a few cycles later, and runs until the
/// grids are done. Returns the done events' count.
struct Soak {
  Tb &tb;
  unsigned life;
  std::vector<std::pair<uint64_t, unsigned>> exits;   // (cycle, warp)
  std::deque<std::pair<uint64_t, unsigned>> zeros;    // (cycle, base)
  std::deque<Beat> beats;                             // CRU's, one a cycle
  unsigned done = 0, errors = 0, launches = 0;
  Soak(Tb &t, unsigned l) : tb(t), life(l) {}
  void run(unsigned cycles) {
    for (unsigned i = 0; i != cycles; ++i) {
      const uint64_t now = tb.core.now();
      for (auto it = exits.begin(); it != exits.end(); ++it)
        if (it->first <= now) {
          Status s;
          s.warp = it->second;
          s.exited = true;
          tb.next.status = s;   // one status a cycle (rate 1)
          exits.erase(it);
          break;
        }
      if (!beats.empty()) {
        tb.next.beat = beats.front();
        beats.pop_front();
      }
      if (!zeros.empty() && zeros.front().first <= now) {
        tb.next.zero_done = zeros.front().second;
        zeros.pop_front();
      }
      const Out &o = tb.step();
      if (o.fet_launch) {
        exits.push_back({tb.at + life, o.fet_launch->warp});
        ++launches;
      }
      if (o.spm_zero) zeros.push_back({tb.at + 5, o.spm_zero->base});
      if (o.grid_evt && o.grid_evt->evt == kEvtDone) ++done;
      if (o.grid_evt && o.grid_evt->evt == kEvtError) ++errors;
      if (!tb.core.busy() && exits.empty() && zeros.empty() && beats.empty()) return;
    }
  }
};

/// 4 CTAs of 20 warps: the second CTA waits for contexts (admit_wait_ctx)
/// until the first's warps free; warps launch four at a time.
void testSoakContexts() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 20 * 32;
  g.ctas = 4;
  g.bars = 3;
  g.granules = 300;
  sendGrid(tb, g);
  Soak sk(tb, 30);
  sk.run(5000);
  CHECK(sk.done == 1 && sk.launches == 80);
  CHECK(tb.hit("admit_wait_ctx") && tb.hit("cta_wider_than_tier1"));
  CHECK(!tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// WI-39 (WA's ruling (b)): 3 CTAs of 12 warps on one barrier each, the
/// widebar3 shape. The T rule holds (12 <= 32 contexts), 3 CTA slots and 3
/// barrier runs fit, so contexts are the only shortage: whole-CTA admission
/// takes two CTAs, and the third waits for the first to retire. Under
/// admit-per-warp the contexts deal 11, 11, 10 and no CTA ever launches.
void testWideCtas() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 12 * 32;
  g.ctas = 3;
  g.bars = 1;
  g.granules = 4;
  sendGrid(tb, g);
  Soak sk(tb, 40);
  sk.run(3000);
  CHECK(sk.done == 1 && sk.launches == 36);
  CHECK(tb.hit("admit_wait_ctx") && tb.hit("cta_wider_than_tier1"));
  CHECK(!tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
}

/// Several grids at once, small CTAs, SPM tight enough to wait (admit_wait_spm).
void testSoakGrids() {
  Tb tb;
  boot(tb);
  Soak sk(tb, 17);
  for (unsigned tag = 1; tag != 6; ++tag) {
    GridDesc g;
    g.tag = tag;
    g.T = 32 * (1 + tag % 3);
    g.ctas = 3 + tag;
    g.bars = tag % 4;
    g.granules = 400;
    for (const Beat &b : gridBeats(g)) sk.beats.push_back(b);
  }
  sk.run(20000);
  unsigned want = 0;
  for (unsigned tag = 1; tag != 6; ++tag) want += (3 + tag) * (1 + tag % 3);
  CHECK(sk.done == 5 && sk.errors == 0 && sk.launches == want);
  CHECK(tb.hit("admit_wait_spm"));
  CHECK(!tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// A random soak with migrations. The responder plays OOE (exits, stall
/// triggers, drained, refused when its exit went first), PCA (each
/// migration's done) and MIU and SYU (readies at random delays), each
/// channel at rate 1. Every invariant the core checks runs each cycle.
struct MigSoak {
  Tb &tb;
  uint64_t seed;
  unsigned life, p_trig;   // p_trig: a trigger in p_trig/1000 of cycles
  enum class R { Off, Active, Demoted, Parked };
  std::array<R, kCtx> st{};
  std::array<uint64_t, kCtx> exit_at{};
  std::array<bool, kCtx> exit_sent{};
  std::deque<Beat> beats;
  std::vector<std::pair<uint64_t, Drained>> drained;
  std::vector<std::pair<uint64_t, MigDone>> dones;
  std::vector<std::pair<uint64_t, unsigned>> miu, syu, zeros;
  unsigned done = 0, killed = 0, launches = 0, demotes = 0, refusals = 0, restores = 0;
  // Host kills: one every kill_every cycles on average (0: none), of a grid
  // RAU has accepted and not yet ended. The receivers ack after a random
  // delay, as levels carrying the epoch (stub.h's killIn/killOut).
  unsigned kill_every = 0;
  Cfg cfg;
  std::set<unsigned> live_tags;
  std::array<bool, kKillers> ack{};
  std::array<unsigned, kKillers> ack_epoch{};
  std::array<uint64_t, kKillers> ack_due{};
  unsigned epoch = 0;
  bool kill_seen = false;
  MigSoak(Tb &t, uint64_t sd, unsigned l, unsigned p) : tb(t), seed(sd), life(l), p_trig(p) {}
  template <class T> static void purge(std::vector<std::pair<uint64_t, T>> &v, uint32_t mask) {
    v.erase(std::remove_if(v.begin(), v.end(),
                           [mask](const std::pair<uint64_t, T> &e) { return (mask >> warpOf(e.second)) & 1u; }),
            v.end());
  }
  static unsigned warpOf(const Drained &d) { return d.warp; }
  static unsigned warpOf(const MigDone &m) { return m.warp; }
  static unsigned warpOf(unsigned w) { return w; }
  unsigned rnd(unsigned n) {
    seed = seed * 6364136223846793005ull + 1442695040888963407ull;
    return unsigned((seed >> 33) % n);
  }
  template <class T> static bool popDue(std::vector<std::pair<uint64_t, T>> &v, uint64_t now, T &out) {
    for (auto it = v.begin(); it != v.end(); ++it)
      if (it->first <= now) {
        out = it->second;
        v.erase(it);
        return true;
      }
    return false;
  }
  void run(unsigned cycles) {
    for (unsigned i = 0; i != cycles; ++i) {
      const uint64_t now = tb.core.now();
      if (!beats.empty()) {
        tb.next.beat = beats.front();
        beats.pop_front();
      }
      // OOE's status: an exit due first, else maybe a trigger.
      bool status = false;
      for (unsigned w = 0; w != kCtx && !status; ++w)
        if (st[w] == R::Active && !exit_sent[w] && exit_at[w] <= now) {
          Status s;
          s.warp = w;
          s.exited = true;
          tb.next.status = s;
          exit_sent[w] = true;
          status = true;
        }
      if (!status && rnd(1000) < p_trig) {
        const unsigned w = rnd(kCtx);
        if (st[w] == R::Active && !exit_sent[w]) {
          Status s;
          s.warp = w;
          s.stalled = true;
          s.mlc_miss_seen = rnd(2);
          s.memops_out = rnd(5);
          s.retired = rnd(16);
          tb.next.status = s;
        }
      }
      Drained d;
      if (popDue(drained, now, d)) tb.next.drained = d;
      MigDone m;
      if (popDue(dones, now, m)) tb.next.mig_done = m;
      unsigned w;
      if (popDue(miu, now, w)) tb.next.miu_ready = w;
      if (popDue(syu, now, w)) tb.next.syu_ready = w;
      if (popDue(zeros, now, w)) tb.next.zero_done = w;
      if (kill_every && !live_tags.empty() && rnd(kill_every) == 0) {
        auto it = live_tags.begin();
        std::advance(it, rnd(unsigned(live_tags.size())));
        Cfg c = cfg;
        c.kill_req = true;
        c.kill_grid = *it;
        tb.next.cfg = c;
      }
      for (unsigned r = 0; r != kKillers; ++r)
        if (ack_due[r] && ack_due[r] <= now) {
          ack[r] = true;
          ack_epoch[r] = epoch;
          ack_due[r] = 0;
        }
      tb.next.ack = ack;
      tb.next.ack_epoch = ack_epoch;
      const Out &o = tb.step();
      const uint64_t t = tb.at;
      if (o.kill.valid) kill_seen = true;
      else if (kill_seen) {
        // The mask and epoch, the cycle after kill_valid: each receiver
        // squashes the masked contexts' traffic and acks later.
        kill_seen = false;
        epoch = o.kill.epoch;
        const uint32_t mask = o.kill.mask;
        purge(drained, mask);
        purge(dones, mask);
        purge(miu, mask);
        purge(syu, mask);
        for (unsigned x = 0; x != kCtx; ++x)
          if ((mask >> x) & 1u) st[x] = R::Off;
        for (unsigned r = 0; r != kKillers; ++r) ack_due[r] = t + 1 + rnd(20);
      }
      if (o.fet_launch) {
        const unsigned x = o.fet_launch->warp;
        st[x] = R::Active;
        exit_sent[x] = false;
        exit_at[x] = t + life + rnd(life);
        ++launches;
      }
      if (o.demote) {
        const unsigned x = *o.demote;
        ++demotes;
        Drained dd;
        dd.warp = x;
        dd.refused = exit_sent[x];
        dd.arch_state_ready = !dd.refused;
        refusals += dd.refused;
        drained.push_back({t + 3 + rnd(8), dd});
        st[x] = dd.refused ? R::Off : R::Demoted;
        if (!dd.refused) {
          miu.push_back({t + 2 + rnd(60), x});
          syu.push_back({t + 2 + rnd(60), x});
        }
      }
      if (o.mig) dones.push_back({t + 4 + rnd(10), MigDone{o.mig->warp, o.mig->direction, false}});
      if (o.alloc && o.alloc->op == kOpRestoreActivate) {
        st[o.alloc->warp] = R::Active;
        ++restores;
      }
      if (o.spm_zero) {
        // SPM answers its zeros in send order (WA's H5).
        const uint64_t due = std::max(zeros.empty() ? 0 : zeros.back().first + 1, t + 3 + rnd(6));
        zeros.push_back({due, o.spm_zero->base});
      }
      if (o.grid_evt && o.grid_evt->evt == kEvtAccepted) live_tags.insert(o.grid_evt->tag);
      if (o.grid_evt && o.grid_evt->evt == kEvtDone) ++done, live_tags.erase(o.grid_evt->tag);
      if (o.grid_evt && o.grid_evt->evt == kEvtKilled) ++killed, live_tags.erase(o.grid_evt->tag);
      if (!tb.fails.empty()) return;
      if (!tb.core.busy() && beats.empty() && zeros.empty() && drained.empty() && dones.empty()) return;
    }
  }
};

void soakMigrations(bool grant, unsigned pick_stages = 1) {
  for (uint64_t seed = 1; seed != 17; ++seed) {
    Knobs k;
    // WA rev 143 (ii): the static grant, its decision a cycle after the
    // change it reads (D, n = 1); grant-drop-not is its control.
    k.grant_static = grant;
    k.decision_lat = grant ? 1 : 0;
    // WA rev 145: the two-cycle pick; pick-no-stale is its control.
    k.pick_stages = pick_stages;
    k.demote = seed % 2 ? "occmo3" : "mlc";
    k.evict_rule = seed % 3 == 0;
    k.slot_order = seed % 4 == 0 ? "restore" : seed % 4 == 1 ? "age" : "launch";
    k.mig_max = 1 + seed % 4;
    Tb tb(k);
    Cfg c = liveCfg(40 + 10 * unsigned(seed));
    c.progress_threshold = 4;
    tb.next.cfg = c;
    tb.step();
    tb.next.zero_done = 0u;
    tb.step();
    MigSoak sk(tb, seed, 60, 150);
    sk.cfg = c;
    sk.kill_every = seed >= 5 ? 400 : 0;
    unsigned want = 0;
    for (unsigned tag = 1; tag != 5; ++tag) {
      GridDesc g;
      g.tag = tag;
      g.T = 32 * (2 + (tag + seed) % 5);
      g.ctas = 2 + tag;
      g.bars = tag % 3;
      g.granules = 100 * tag;
      want += g.ctas * (2 + (tag + unsigned(seed)) % 5);
      for (const Beat &b : gridBeats(g)) sk.beats.push_back(b);
    }
    sk.run(60000);
    CHECK(sk.done + sk.killed == 4 && (sk.killed ? sk.launches <= want : sk.launches == want));
    CHECK(sk.demotes > 0 && (sk.killed || sk.restores + sk.refusals == sk.demotes));
    CHECK(!tb.core.busy());
    // WA rev 147: with stage 1's hold nothing makes stage 2's winner stale;
    // pick-no-hold shows as stale picks (the AND loses them), not as sends.
    const auto st = tb.core.stats();
    CHECK(pick_stages < 2 || !st.count("pick_stale") || st.at("pick_stale") == 0);
    tb.core.finish();
    CHECK(tb.fails.empty());
    for (auto &m : tb.fails) std::fprintf(stderr, "    seed %llu: %s\n", (unsigned long long)seed, m.c_str());
    if (std::getenv("RAU_TEST_BINS"))
      for (const std::string &b : std::set<std::string>(tb.bins.begin(), tb.bins.end()))
        std::printf("bin %s\n", b.c_str());
    if (std::getenv("RAU_TEST_V"))
      std::fprintf(stderr, "    seed %llu: %llu cycles, %u launches, %u demotes, %u refused, %u restores, %u killed, %llu stale\n",
                   (unsigned long long)seed, (unsigned long long)tb.core.now(), sk.launches, sk.demotes,
                   sk.refusals, sk.restores, sk.killed, (unsigned long long)(tb.core.stats().count("pick_stale") ? tb.core.stats().at("pick_stale") : 0));
  }
}

void testSoakMigrations() { soakMigrations(false); }
void testSoakGrant() { soakMigrations(true); }
void testSoakPick() { soakMigrations(true, 2); }

/// Two kills back to back: the second's acks must carry its own epoch.
/// Receivers hold the first kill's acks (epoch 1) high; the second kill
/// (epoch 2) must not end until each acks epoch 2 (I9; ignore-epoch).
void testBackToBackKills() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 64;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
  Status s;
  s.warp = 0;
  s.fault_taken = true;
  tb.next.status = s;
  tb.step();
  CHECK(tb.step().kill.valid);
  // Every receiver acks epoch 1 and holds it: the kill ends, grid 1 is killed.
  bool k1 = false;
  for (int i = 0; i != 20 && !k1; ++i) {
    acks(tb, 1);
    const Out &o = tb.step();
    k1 = o.grid_evt && o.grid_evt->evt == kEvtKilled && o.grid_evt->tag == 1;
  }
  CHECK(k1);
  // Grid 2, a warp launched, then a host kill of it: epoch 2.
  GridDesc g2;
  g2.tag = 2;
  for (const Beat &b : gridBeats(g2)) {
    acks(tb, 1);
    tb.next.beat = b;
    tb.step();
  }
  bool launched = false;
  for (int i = 0; i != 30 && !launched; ++i) {
    acks(tb, 1);
    launched = tb.step().fet_launch.has_value();
  }
  CHECK(launched);
  Cfg c = liveCfg();
  c.kill_req = true;
  c.kill_grid = 2;
  acks(tb, 1);
  tb.next.cfg = c;
  tb.step();
  acks(tb, 1);
  CHECK(tb.step().kill.valid);
  acks(tb, 1);
  CHECK(tb.step().kill.epoch == 2);
  for (int i = 0; i != 12; ++i) {
    acks(tb, 1);   // the old epoch only: the kill must not end
    const Out &o = tb.step();
    CHECK(!(o.grid_evt && o.grid_evt->evt == kEvtKilled));
  }
  CHECK(tb.hit("kill_stale_ack"));
  bool k2 = false;
  for (int i = 0; i != 12 && !k2; ++i) {
    acks(tb, 2);
    const Out &o = tb.step();
    k2 = o.grid_evt && o.grid_evt->evt == kEvtKilled && o.grid_evt->tag == 2;
  }
  CHECK(k2);
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

#define REPORT_FAILS() for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str())

/// A second CTA's payloads: slot 1, its SPM after slot 0's, its barrier run
/// after slot 0's, ctaid 1 (cta-shared, cta-per-warp, spm-shared-region,
/// corrupt-ctaid, bar-count-low).
void testSecondCtaPayloads() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 64;
  g.ctas = 2;
  g.bars = 2;
  g.granules = 10;
  sendGrid(tb, g);
  std::vector<MiuCta> miu;
  std::vector<SyuAlloc> syu;
  std::vector<Alloc> alloc;
  for (int i = 0; i != 60; ++i) {
    const Out &o = tb.step();
    if (o.miu_cta) miu.push_back(*o.miu_cta);
    if (o.syu && o.syu->op == kSyuAlloc) syu.push_back(*o.syu);
    if (o.alloc && o.alloc->op == kOpLaunch) alloc.push_back(*o.alloc);
  }
  CHECK(miu.size() == 2 && syu.size() == 2 && alloc.size() == 4);
  if (miu.size() == 2 && syu.size() == 2 && alloc.size() == 4) {
    CHECK(miu[1].cta_slot == 1 && miu[1].spm_base == 10 * kGranule && miu[1].spm_limit == 20 * kGranule - 1);
    CHECK(syu[1].cta_slot == 1 && syu[1].barrier_base == 2 && syu[1].barrier_count == 2 &&
          syu[1].warp_mask == 0xcu && syu[1].warp == 3 && syu[1].last_lanes == 31);
    for (const Alloc &a : alloc) {
      const unsigned cta = a.warp / 2;
      CHECK(a.cta_slot == cta && a.ctaid == cta && a.warp_in_cta == a.warp % 2 && a.barrier_count == 2);
    }
  }
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// A held drain level: a RETIRING slot neither zeroes nor ends its grid,
/// and its interval is not offered to the next CTA (admit_wait_dirty)
/// until the bit comes (ignore-drain, admit-into-dirty).
void testDirtySpm() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.ctas = 2;
  g.granules = 600;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  for (int i = 0; i != 20; ++i) tb.step();   // CTA 1's search fails: no SPM
  Status s;
  s.warp = 0;
  s.exited = true;
  tb.next.status = s;
  unsigned cfgs = 0;
  for (int i = 0; i != 40; ++i) {
    tb.next.drain_level = 0;
    const Out &o = tb.step();
    CHECK(!o.spm_zero && !o.grid_evt);
    cfgs += o.miu_cta.has_value();
  }
  CHECK(cfgs == 0 && tb.hit("admit_wait_spm") && tb.hit("admit_wait_dirty"));
  const uint64_t z = tb.until([](const Out &o) { return o.spm_zero.has_value(); }, 10);
  CHECK(z != ~0ull && tb.hit("drain_wait"));
  tb.next.zero_done = 0u;
  CHECK(tb.until([](const Out &o) { return o.miu_cta.has_value(); }, 30) != ~0ull);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// Two places, four migrations allowed: a demotion with no unreserved place
/// is declined (demote_no_place), never stranded (demote-no-place,
/// place-at-drained).
void testFewPlaces() {
  for (uint64_t seed = 21; seed != 25; ++seed) {
    Knobs k;
    k.places = 2;
    k.evict_rule = true;
    Tb tb(k);
    Cfg c = liveCfg(30);
    c.progress_threshold = 2;
    tb.next.cfg = c;
    tb.step();
    tb.next.zero_done = 0u;
    tb.step();
    MigSoak sk(tb, seed, 80, 300);
    GridDesc g;
    g.T = 32 * 12;
    g.ctas = 3;
    for (const Beat &b : gridBeats(g)) sk.beats.push_back(b);
    sk.run(40000);
    CHECK(sk.done == 1 && sk.launches == 36);
    CHECK(tb.hit("demote_no_place"));
    tb.core.finish();
    CHECK(tb.fails.empty());
    REPORT_FAILS();
  }
}

/// A free pending when a kill takes its context is dropped: OOE frees that
/// tier-1 slot itself (I4; kill-free).
void testKillDropsFree() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 64;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
  Status e;
  e.warp = 1;
  e.exited = true;
  tb.next.status = e;
  tb.step();
  Status f;
  f.warp = 0;
  f.fault_taken = true;
  tb.next.status = f;
  tb.next.credits[kChOoeAlloc] = 0;   // the free waits for a credit
  CHECK(!tb.step().alloc);
  for (int i = 0; i != 20; ++i) {
    acks(tb, 1);
    CHECK(!tb.step().alloc);
  }
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// A kill that starts in the cycle a normal drained registers, before the
/// bind: the reservation stays until the kill's end releases it, and no
/// place is bound (kill-drops-bind: the bind dropped at the start, so the
/// end frees a stale place and the reservation leaks; the invariants fail).
void testKillKeepsBind() {
  Knobs k;
  k.evict_rule = true;
  k.fallback = false;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 64;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  s.retired = 100;
  tb.next.status = s;
  tb.step();
  CHECK(tb.step().demote.has_value());
  tb.step();
  Drained d;
  d.warp = 0;
  d.arch_state_ready = true;
  tb.next.drained = d;
  Status f;
  f.warp = 1;
  f.fault_taken = true;
  tb.next.status = f;   // the fault kill starts at this cycle's end
  tb.step();
  CHECK(!tb.step().mig);   // no bind, no direction 0, for a killed warp
  for (int i = 0; i != 20; ++i) {
    acks(tb, 1);
    tb.step();
  }
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// Parks warp 0 of a one-warp grid: trigger, demote, drained, direction 0,
/// PCA's done, the free. With `restore`, both readies then the restore.
void park(Tb &tb, bool miu, bool syu) {
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  s.retired = 100;
  tb.next.status = s;
  tb.step();
  tb.step();
  Drained d;
  d.warp = 0;
  d.arch_state_ready = true;
  tb.next.drained = d;
  if (syu) tb.next.syu_ready = 0u;
  tb.step();
  if (miu) tb.next.miu_ready = 0u;
  tb.step();
  tb.next.mig_done = MigDone{0, 0, false};
  tb.step();
  tb.step();   // the PARKING free
}

/// A stale MIU ready: the ready of a demotion whose warp was restored
/// provisionally, landing once the warp is ACTIVE, is dropped (ready_stale)
/// and does not count for the warp's next demotion (latch-stale-ready makes
/// that one ready with SYU's alone). A ready with none owed is MIU's error.
void testStaleReady() {
  Knobs k;
  k.evict_rule = true;
  k.provisional = true;
  k.fallback = false;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 4 * 32;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  park(tb, false, true);
  CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreAlloc; }, 5) != ~0ull);
  CHECK(tb.bins.count("provisional") == 1);
  tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 5);
  tb.next.mig_done = MigDone{0, 1, false};
  tb.step();
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpRestoreActivate);
  tb.step();
  tb.next.miu_ready = 0u;   // the first demotion's ready, late
  tb.step();
  CHECK(tb.hit("ready_stale"));
  // Demoted again, with SYU's ready only: not ready, so restored provisionally
  // a second time; a kept stale ready would make it a ready restore.
  park(tb, false, true);
  CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreAlloc; }, 10) != ~0ull);
  CHECK(tb.bins.count("provisional") == 2);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
  // A ready for a launched warp with none owed: a contract failure.
  Knobs k2;
  k2.evict_rule = true;
  k2.miu_strays = false;   // MI-95's demotion-only ready
  Tb t2(k2);
  boot(t2);
  sendGrid(t2, GridDesc{});
  t2.until([](const Out &o) { return o.fet_launch.has_value(); });
  t2.next.miu_ready = 0u;
  t2.step();
  CHECK(!t2.fails.empty());
  // Under MI-95's stopgap the same ready is dropped into its own bin (MA 380).
  Knobs k3;
  k3.evict_rule = true;
  Tb t3(k3);
  boot(t3);
  sendGrid(t3, GridDesc{});
  t3.until([](const Out &o) { return o.fet_launch.has_value(); });
  t3.next.miu_ready = 0u;
  t3.step();
  CHECK(t3.hit("ready_unowed_stopgap") && !t3.hit("ready_stale") && t3.fails.empty());
}

/// The residency guard: a restored warp's MLC trigger with fewer than P
/// retirements is declined (decline_P); its barrier trigger is exempt
/// (no-P, P-on-barrier).
void testProgressGuard() {
  Knobs k;
  k.evict_rule = true;
  Tb tb(k);
  boot(tb);
  sendGrid(tb, GridDesc{});
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  park(tb, true, true);
  tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 10);
  tb.next.mig_done = MigDone{0, 1, false};
  tb.step();
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpRestoreActivate);
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  s.retired = 3;
  tb.next.status = s;
  tb.step();
  CHECK(!tb.step().demote && tb.hit("decline_P"));
  s.mlc_miss_seen = false;   // a barrier trigger
  tb.next.status = s;
  tb.step();
  CHECK(tb.step().demote && tb.hit("barrier_exempt_P"));
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// The fault identity is sticky: a later fault leaves the first's record
/// (ISA §12.6, DA 141; fault-id-overwrite).
void testFaultSticky() {
  Tb tb;
  boot(tb);
  sendGrid(tb, GridDesc{});
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status f;
  f.warp = 0;
  f.fault_taken = true;
  tb.next.status = f;
  for (int i = 0; i != 20; ++i) {
    tb.step();
    acks(tb, 1);
  }
  GridDesc g2;
  g2.tag = 2;
  for (const Beat &b : gridBeats(g2)) {
    acks(tb, 1);
    tb.next.beat = b;
    tb.step();
  }
  bool launched = false;
  for (int i = 0; i != 30 && !launched; ++i) {
    acks(tb, 1);
    launched = tb.step().fet_launch.has_value();
  }
  CHECK(launched);
  acks(tb, 1);
  tb.next.status = f;
  tb.step();
  for (int i = 0; i != 20; ++i) {
    acks(tb, 2);
    tb.step();
  }
  CHECK(tb.stat("kills_fault") == 2 && tb.stat("fault_tag") == 1 && tb.stat("fault_writes") == 1);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// CCV_RAU_READY=0: a PARKED warp with no ready is restored provisionally
/// into a slot nothing else wants. Then it is demoted again only when a
/// warp waits (demote-unwanted), and with no P (guard-at-restore).
void testProvisional() {
  Knobs k;
  k.evict_rule = true;
  k.provisional = true;
  k.fallback = false;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 4 * 32;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  park(tb, false, true);
  CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreAlloc; }, 5) != ~0ull);
  CHECK(tb.hit("provisional"));
  tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 5);
  tb.next.mig_done = MigDone{0, 1, false};
  tb.step();
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpRestoreActivate);
  // No warp waits: a trigger does not demote it.
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  s.retired = 3;
  tb.next.status = s;
  tb.step();
  CHECK(!tb.step().demote);
  // Grid 2's warp waits for a slot: now it goes, with no P.
  GridDesc g2;
  g2.tag = 2;
  sendGrid(tb, g2);
  for (int i = 0; i != 15; ++i) tb.step();
  tb.next.status = s;
  tb.step();
  CHECK(tb.step().demote && tb.hit("prov_demote"));
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// CRU's beats may come with gaps (its 4-deep credit under a longer loop),
/// and a cfg may land between beats, before a beat in the same cycle (AR's
/// answer to WI-24 U5 (3)). The grid is accepted the cycle after its last
/// beat and admitted at PF-57's offsets from there.
void testGappedBeats() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.T = 32;
  unsigned i = 0;
  for (const Beat &b : gridBeats(g)) {
    for (unsigned gap = 0; gap != i % 3; ++gap) {
      if (i == 5 && gap == 0) tb.next.cfg = liveCfg(50);   // a cfg alone in a gap
      CHECK(!tb.step().grid_evt);
    }
    if (i == 4) tb.next.cfg = liveCfg(60);   // a cfg with a beat
    tb.next.beat = b;
    CHECK(!tb.step().grid_evt);
    ++i;
  }
  const uint64_t c8 = tb.at;
  const Out &e = tb.step();
  CHECK(e.grid_evt && e.grid_evt->evt == kEvtAccepted && e.grid_evt->tag == 1);
  CHECK(tb.until([](const Out &o) { return o.miu_cta.has_value(); }) == c8 + 11);
  // The launch at miu_cta + 3, as admission-timing (table A': the join's
  // capture and row write, then the pick bypass).
  CHECK(!tb.step().alloc);
  CHECK(!tb.step().alloc);
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpLaunch && tb.at == c8 + 14);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// TI-700: MIU holds its kill ack until no ready of the killed warp can
/// follow (MA 374). A ready landing after the kill ends is dropped as defence
/// (ready_after_kill_ack in the crossing's window), and is MIU's error either
/// way (WA, re WI rev 22); with strays legal it is dropped only.
void testKillRace() {
  for (unsigned late : {1u, kKillRaceWindow, kKillRaceWindow + 1}) {
    Knobs k;
    k.miu_strays = false;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    g.T = 64;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
    Cfg c = liveCfg();
    c.kill_req = true;
    c.kill_grid = 1;
    tb.next.cfg = c;
    tb.step();
    CHECK(tb.step().kill.valid);
    tb.step();
    acks(tb, 1);
    tb.step();   // the last ack, latched
    acks(tb, 1);
    tb.step();   // the kill ends on the latch, a cycle on (E; WI-44 (2)(a); end-on-ack)
    for (unsigned i = 1; i != late; ++i) {
      acks(tb, 1);
      tb.step();
    }
    acks(tb, 1);
    tb.next.miu_ready = 0u;
    tb.step();
    CHECK(tb.hit("ready_after_kill_ack") == (late <= kKillRaceWindow));
    CHECK(tb.hit("ready_stale") == (late > kKillRaceWindow));
    CHECK(!tb.fails.empty());
  }
}

/// re:OI-477 (WA rev 254): while a warp's kill is open, MIU may send only the
/// ready it owed when the kill opened. One for an ACTIVE warp, which owes
/// none, is MIU's error with strays off (ready_in_kill), and only dropped
/// with strays legal. CCV_BREAK=kill-ready-unchecked skips the check.
void testReadyInKill() {
  for (bool strays : {false, true}) {
    Knobs k;
    k.miu_strays = strays;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    g.T = 64;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
    Cfg c = liveCfg();
    c.kill_req = true;
    c.kill_grid = 1;
    tb.next.cfg = c;
    tb.step();
    CHECK(tb.step().kill.valid);
    tb.next.miu_ready = 1u;   // warp 1 is ACTIVE at the kill: it owes no ready
    tb.step();
    CHECK(tb.hit("ready_in_kill") && !tb.hit("ready_in_kill_owed"));
    CHECK(tb.fails.empty() == strays);
  }
  // Owed: warp 0 is PARKED with SYU's ready only as the kill opens, so MIU's
  // ready may still come, once (ready_in_kill_owed); a second is MIU's error.
  Knobs k;
  k.evict_rule = true;
  k.provisional = false;
  k.restore = false;
  k.miu_strays = false;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 4 * 32;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  park(tb, false, true);
  CHECK(tb.fails.empty());
  Cfg c = liveCfg();
  c.kill_req = true;
  c.kill_grid = 1;
  tb.next.cfg = c;
  tb.step();
  CHECK(tb.step().kill.valid);
  tb.next.miu_ready = 0u;
  tb.step();
  CHECK(tb.hit("ready_in_kill_owed") && !tb.hit("ready_in_kill") && tb.fails.empty());
  tb.next.miu_ready = 0u;
  tb.step();
  CHECK(tb.hit("ready_in_kill") && !tb.fails.empty());
  // Owed, but a cycle after MIU's ack registered (the kill still open, ending
  // on the latch): one after the ack, failed (re:WI-119 (2)).
  Tb t2(k);
  boot(t2);
  sendGrid(t2, g);
  t2.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  park(t2, false, true);
  t2.next.cfg = c;
  t2.step();
  CHECK(t2.step().kill.valid);
  t2.step();
  acks(t2, 1);
  t2.step();   // the acks register
  acks(t2, 1);
  t2.next.miu_ready = 0u;
  t2.step();   // the kill ends on the latch, after this ready
  CHECK(t2.hit("ready_after_kill_ack") && !t2.hit("ready_in_kill_owed") && !t2.fails.empty());
}

/// kill_limit 0: the watchdog's count fires in kill_valid's send cycle,
/// before any ack, so a host kill escalates to a machine check (WA, S11).
/// And a fault registering in the cycle of CRU's all-ones kill is dropped
/// with no record: the machine check wins (WA, V4).
void testKillEdges() {
  {
    Knobs k;
    k.kill_limit = 0;
    Tb tb(k);
    boot(tb);
    GridDesc g;
    g.T = 64;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
    Cfg c = liveCfg();
    c.kill_req = true;
    c.kill_grid = 1;
    tb.next.cfg = c;
    tb.step();
    CHECK(tb.step().kill.valid && tb.hit("kill_watchdog"));
    CHECK(tb.step().kill.valid && tb.hit("kill_machine_check"));
    CHECK(tb.fails.empty());
    REPORT_FAILS();
  }
  {
    Tb tb;
    boot(tb);
    GridDesc g;
    g.T = 64;
    sendGrid(tb, g);
    tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 1; });
    Cfg c = liveCfg();
    c.kill_req = true;
    c.kill_grid = kTagNone;
    tb.next.cfg = c;
    Status s;
    s.warp = 1;
    s.fault_taken = true;
    tb.next.status = s;
    tb.step();
    CHECK(tb.hit("fault_under_mc") && tb.stat("fault_valid") == 0);
    CHECK(tb.step().kill.valid && tb.hit("kill_machine_check"));
    CHECK(tb.fails.empty());
    REPORT_FAILS();
  }
}

/// A grid of 0 CTAs: accepted, then done two cycles after (its entry's write
/// in the accepted's cycle, its ready decided the next; WI-48), and nothing
/// else.
void testZeroCtaGrid() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.ctas = 0;
  sendGrid(tb, g);
  const Out &a = tb.step();
  CHECK(a.grid_evt && a.grid_evt->evt == kEvtAccepted);
  CHECK(!tb.step().grid_evt);
  const Out &d = tb.step();
  CHECK(d.grid_evt && d.grid_evt->evt == kEvtDone && d.grid_evt->tag == 1);
  for (int i = 0; i != 20; ++i) CHECK(!tb.step().miu_cta);
  CHECK(!tb.core.busy());
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// CCV_RAU_SELF_ZERO: RAU answers its own zeros, a row a cycle, and sends
/// nothing on spm_zero (WA's J5). The reset zero holds admission for
/// 131072 / 128 = 1024 cycles.
void testSelfZero() {
  Knobs k;
  k.self_zero = true;
  Tb tb(k);
  tb.next.cfg = liveCfg();
  GridDesc g;
  g.granules = 4;
  Soak sk(tb, 10);
  for (const Beat &b : gridBeats(g)) sk.beats.push_back(b);
  uint64_t launch = ~0ull;
  bool zero_out = false;
  for (int i = 0; i != 1300 && (tb.core.busy() || i < 20); ++i) {
    sk.run(1);
    zero_out = zero_out || tb.out.spm_zero.has_value();
    if (tb.out.fet_launch && launch == ~0ull) launch = tb.at;
  }
  CHECK(!zero_out && launch != ~0ull && launch >= ccv::kSpmBytes / k.self_zero_row);
  CHECK(sk.done == 1 && !tb.core.busy());
  tb.core.finish();
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// CCV_RAU_DEMOTE=at:<c>: every warp ACTIVE c cycles after the first launch
/// is demoted, one a cycle (TI-36), with no trigger; the count starts at the
/// first launch, as the stub's (re:PI-38).
void testDemoteAt() {
  Knobs k;
  k.demote = "at:40";
  k.evict_rule = true;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 3 * 32;
  sendGrid(tb, g);
  std::vector<std::pair<uint64_t, unsigned>> dm;
  uint64_t t0 = ~uint64_t(0);
  for (int i = 0; i != 120; ++i) {
    const Out &o = tb.step();
    if (o.alloc && o.alloc->op == kOpLaunch && t0 == ~uint64_t(0)) t0 = tb.at;
    if (o.demote) dm.push_back({tb.at, *o.demote});
  }
  CHECK(t0 != ~uint64_t(0));
  CHECK(dm.size() == 3);
  if (dm.size() == 3)
    CHECK(dm[0].first == t0 + 40 && dm[1].first == t0 + 41 && dm[2].first == t0 + 42 && dm[2].second == 2);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}


/// A fault and a host kill of its grid registered in one cycle are one kill
/// (I7; WA re WI-33 (d)): one kill_valid, kind fault (it outranks host), the
/// fault record written, and the grid ends killed with cause 1.
void testFaultHostMerge() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.granules = 2;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.fault_taken = true;
  tb.next.status = s;
  Cfg c = liveCfg();
  c.kill_req = true;
  c.kill_grid = g.tag;
  tb.next.cfg = c;
  tb.step();
  unsigned valids = 0;
  bool killed = false;
  for (int i = 0; i != 30 && !killed; ++i) {
    if (i >= 2) {
      tb.next.ack.fill(true);
      tb.next.ack_epoch.fill(1);
    }
    const Out &o = tb.step();
    valids += o.kill.valid ? 1u : 0u;
    if (o.spm_zero) tb.next.zero_done = 0u;
    if (o.grid_evt && o.grid_evt->evt == kEvtKilled) {
      killed = true;
      CHECK(o.grid_evt->cause == kCauseFault);
    }
  }
  CHECK(killed && valids == 1);
  CHECK(tb.stat("kills_fault") == 1 && tb.stat("kills_host") == 0);
  CHECK(tb.stat("fault_valid") == 1 && tb.stat("fault_warp_id") == 0);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// The free-slot order (CCV_RAU_SLOT_ORDER): launch takes the oldest QUEUED
/// warp first, restore the oldest ready PARKED warp first, age the older of
/// the two. Each order, over seeded soaks that keep tier 1 full with warps
/// queued behind it while demotions park others, must meet the choice it
/// decides (its bin) and finish every warp clean.
void testSlotOrder() {
  const struct { const char *order, *bin; } os[] = {
      {"launch", "slot_launch_first"}, {"restore", "slot_restore_first"}, {"age", "slot_age_restore"}};
  for (const auto &o : os) {
    bool met = false;
    for (uint64_t seed = 31; seed != 35; ++seed) {
      Knobs k;
      k.slot_order = o.order;
      k.evict_rule = true;
      Tb tb(k);
      Cfg c = liveCfg(30);
      c.progress_threshold = 2;
      tb.next.cfg = c;
      tb.step();
      tb.next.zero_done = 0u;
      tb.step();
      MigSoak sk(tb, seed, 80, 300);
      GridDesc g;
      g.T = 32 * 12;
      g.ctas = 3;
      for (const Beat &b : gridBeats(g)) sk.beats.push_back(b);
      sk.run(40000);
      CHECK(sk.done == 1 && sk.launches == 36);
      met = met || tb.hit(o.bin);
      tb.core.finish();
      CHECK(tb.fails.empty());
      REPORT_FAILS();
    }
    if (!met) {
      std::fprintf(stderr, "  FAIL slot-order %s: bin %s never met\n", o.order, o.bin);
      ++g_fail;
    }
  }
}

/// PF-58 (S18): two CTAs that each need the whole SPM. CTA 1 waits; CTA 0's
/// warp exits, the slot drains and zeroes, the zero held 100 cycles; CTA 1
/// is admitted. The span from the retire, the zero left out, is held to 64.
void testRetireAdmit() {
  Tb tb;
  boot(tb);
  GridDesc g;
  g.ctas = 2;
  g.granules = kGranules;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  for (int i = 0; i != 30; ++i) tb.step();   // CTA 1's search fails on SPM
  CHECK(tb.hit("admit_wait_spm"));
  Status s;
  s.warp = 0;
  s.exited = true;
  tb.next.status = s;
  tb.step();
  const uint64_t z = tb.until([](const Out &o) { return o.spm_zero.has_value(); }, 40);
  CHECK(z != ~0ull);
  for (int i = 0; i != 100; ++i) CHECK(!tb.step().miu_cta);
  tb.next.zero_done = 0u;
  const uint64_t a = tb.until([](const Out &o) { return o.miu_cta.has_value(); }, 40);
  CHECK(a != ~0ull);
  const uint64_t pf58 = tb.stat("pf58_max");
  CHECK(pf58 > 0 && pf58 <= kPf58Cycles);
  CHECK(tb.fails.empty());
  for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
}

/// Admission aborted in its search's last cycle (C10, C11): launch_enable
/// falls (kill = false) or a fault kill starts (kill = true) in the cycle
/// `off` after beat 8 of a second grid. Returns the bin hit, and whether
/// that grid's miu_cta went within 30 cycles (it must not, until re-searched).
struct AbortRun { bool bin = false, cfg_sent = false; };
AbortRun abortAt(unsigned off, bool kill) {
  Tb tb;
  boot(tb);
  GridDesc g1;
  g1.T = 32;
  sendGrid(tb, g1);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  GridDesc g2;
  g2.tag = 2;
  const uint64_t c8 = sendGrid(tb, g2);
  AbortRun r;
  while (tb.at + 1 < c8 + off) r.cfg_sent |= tb.step().miu_cta.has_value();
  if (kill) {
    Status s;
    s.warp = 0;
    s.fault_taken = true;
    tb.next.status = s;
  } else {
    Cfg c = liveCfg();
    c.launch_enable = false;
    tb.next.cfg = c;
  }
  for (int i = 0; i != 3; ++i) r.cfg_sent |= tb.step().miu_cta.has_value();
  r.bin = tb.hit(kill ? "admit_abort_kill" : "admit_abort_enable");
  return r;
}

/// The bins only an edge reaches (WI-19): each in its own short run, so
/// rau-test reaches every bin in kBins.
void testEdgeBins() {
  {   // zero_credit_wait: the reset zero waits a cycle for spm_zero's credit
    Tb tb;
    Cfg c = liveCfg();
    tb.next.cfg = c;
    tb.next.credits[kChSpmZero] = 0;
    CHECK(!tb.step().spm_zero && tb.hit("zero_credit_wait"));
    CHECK(tb.step().spm_zero.has_value());
    CHECK(tb.fails.empty());
  }
  {   // grid_evt_credit_wait: accepted waits a cycle for grid_evt's credit
    Tb tb;
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.next.credits[kChGridEvt] = 0;
    CHECK(!tb.step().grid_evt && tb.hit("grid_evt_credit_wait"));
    const Out &e = tb.step();
    CHECK(e.grid_evt && e.grid_evt->evt == kEvtAccepted);
    CHECK(tb.fails.empty());
  }
  {   // launch_error_tag: a grid naming a live grid's tag is refused
    Tb tb;
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    sendGrid(tb, GridDesc{});
    const uint64_t e = tb.until([](const Out &o) { return o.grid_evt.has_value(); }, 5);
    CHECK(e != ~0ull && tb.out.grid_evt->evt == kEvtError && tb.out.grid_evt->cause == kErrTag);
    CHECK(tb.hit("launch_error_tag") && tb.fails.empty());
  }
  {   // the all-ones tag (WA re:TI-791): refused with cause 3, no entry, the run goes on
    Tb tb;
    boot(tb);
    GridDesc r;
    r.tag = kTagNone;
    sendGrid(tb, r);
    const uint64_t e = tb.until([](const Out &o) { return o.grid_evt.has_value(); }, 5);
    CHECK(e != ~0ull && tb.out.grid_evt->evt == kEvtError && tb.out.grid_evt->cause == kErrTag);
    CHECK(tb.until([](const Out &o) { return o.fet_launch.has_value() || o.miu_cta.has_value(); }, 40) == ~0ull);
    CHECK(tb.stat("launch_error_tag_reserved") == 1 && tb.hit("launch_error_tag"));
    sendGrid(tb, GridDesc{});   // the next grid is taken as usual
    tb.until([](const Out &o) { return o.grid_evt.has_value(); }, 5);
    CHECK(tb.out.grid_evt && tb.out.grid_evt->evt == kEvtAccepted);
    CHECK(tb.until([](const Out &o) { return o.fet_launch.has_value(); }) != ~0ull);
    CHECK(tb.fails.empty());
  }
  {   // launch_credit_wait: no fet_launch credit, so the launch waits
    Tb tb;
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.miu_cta.has_value(); });
    // The launch's cycle is miu_cta + 3 under table A' (admission-timing):
    // the credit goes in that cycle, not the one after miu_cta.
    CHECK(!tb.step().alloc && !tb.hit("launch_credit_wait"));
    CHECK(!tb.step().alloc && !tb.hit("launch_credit_wait"));
    tb.next.credits[kChFetLaunch] = 0;
    CHECK(!tb.step().alloc && tb.hit("launch_credit_wait"));
    const uint64_t l = tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpLaunch; }, 3);
    CHECK(l != ~0ull && tb.fails.empty());
  }
  {   // stall.syu_alloc_credit (WA re:SA-20 (d)): the admission waits out
      // cycles of no syu_alloc credit, within PF-57's bar; peak and sum
      // count them, one run
    Tb tb;
    boot(tb);
    CHECK(tb.stat("stall.syu_alloc_credit.sum") == 0);
    sendGrid(tb, GridDesc{});
    bool sent = false;
    for (int i = 0; i != 25; ++i) {
      tb.next.credits[kChSyuAlloc] = 0;
      sent = sent || tb.step().miu_cta.has_value();
    }
    CHECK(!sent && tb.hit("syu_alloc_delayed"));
    const uint64_t pk = tb.stat("stall.syu_alloc_credit.peak");
    CHECK(pk >= 10 && pk < 25 && tb.stat("stall.syu_alloc_credit.sum") == pk);
    CHECK(tb.until([](const Out &o) { return o.miu_cta.has_value(); }, 3) != ~0ull);
    for (int i = 0; i != 5; ++i) {   // later cycles without the credit never lower either
      tb.next.credits[kChSyuAlloc] = 0;
      tb.step();
    }
    CHECK(tb.stat("stall.syu_alloc_credit.peak") == pk && tb.stat("stall.syu_alloc_credit.sum") >= pk);
    CHECK(tb.fails.empty());
  }
  {   // admit_wait_cta: nine one-warp CTAs, eight CTA slots
    Tb tb;
    boot(tb);
    GridDesc g;
    g.ctas = kCtas + 1;
    sendGrid(tb, g);
    for (int i = 0; i != 200 && !tb.hit("admit_wait_cta"); ++i) tb.step();
    CHECK(tb.hit("admit_wait_cta") && tb.fails.empty());
  }
  {   // ready_dropped: SYU's ready for an ACTIVE warp is dropped
    Tb tb;
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    tb.next.syu_ready = 0u;
    tb.step();
    tb.step();
    CHECK(tb.hit("ready_dropped") && tb.fails.empty());
  }
  {   // decline_cmd_credit: no fet_mig credit when the demotion is decided
    Knobs k;
    k.evict_rule = true;
    Tb tb(k);
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    Status s;
    s.warp = 0;
    s.stalled = true;
    s.mlc_miss_seen = true;
    tb.next.status = s;
    tb.step();
    tb.next.credits[kChFetMig] = 0;
    CHECK(!tb.step().demote && tb.hit("decline_cmd_credit"));
    CHECK(tb.fails.empty());
  }
  // A restore under way, for the two PCA dones below: warp 0 demoted,
  // drained and parked, restore-allocated, direction 1 sent.
  auto restoring = [](Tb &tb) {
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    Status s;
    s.warp = 0;
    s.stalled = true;
    s.mlc_miss_seen = true;
    tb.next.status = s;
    tb.step();
    tb.step();
    tb.step();
    Drained d;
    d.warp = 0;
    d.arch_state_ready = true;
    tb.next.drained = d;
    tb.until([](const Out &o) { return o.mig.has_value(); }, 5);
  };
  {   // kill_pca_ue: a restore's done with ue is a machine check
    Knobs k;
    k.evict_rule = true;
    Tb tb(k);
    restoring(tb);
    tb.step();
    tb.next.mig_done = MigDone{0, 0, false};
    tb.step();
    tb.step();
    tb.next.miu_ready = 0u;
    tb.next.syu_ready = 0u;
    const uint64_t m1 = tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 10);
    CHECK(m1 != ~0ull);
    tb.next.mig_done = MigDone{0, 1, true};
    tb.step();
    CHECK(tb.hit("kill_pca_ue"));
    CHECK(tb.until([](const Out &o) { return o.kill.valid; }, 4) != ~0ull && tb.out.kill.mask == 0);
    CHECK(tb.fails.empty());
  }
  {   // pca_done_in_kill_race: a demotion's done lands just after its grid's host kill
    Knobs k;
    k.evict_rule = true;
    Tb tb(k);
    restoring(tb);
    Cfg c = liveCfg();
    c.kill_req = true;
    c.kill_grid = 1;
    tb.next.cfg = c;
    tb.step();
    tb.step();
    tb.step();
    tb.next.mig_done = MigDone{0, 0, false};
    tb.step();
    CHECK(tb.hit("pca_done_in_kill_race") && tb.fails.empty());
  }
  {   // admit_wait_bar(_frag): four CTAs of 15 barriers (0-59); CTA 1's
      // exit frees 15-29, so 19 are free and no run of 16 is
    Tb tb;
    boot(tb);
    GridDesc g;
    g.ctas = 4;
    g.bars = 15;
    sendGrid(tb, g);
    for (int i = 0; i != 100; ++i) tb.step();
    Status s;
    s.warp = 1;
    s.exited = true;
    tb.next.status = s;
    for (int i = 0; i != 30; ++i) {
      if (tb.step().spm_zero) tb.next.zero_done = tb.out.spm_zero->base;
    }
    GridDesc g2;
    g2.tag = 2;
    g2.bars = 16;
    sendGrid(tb, g2);
    for (int i = 0; i != 40 && !tb.hit("admit_wait_bar_frag"); ++i) tb.step();
    CHECK(tb.hit("admit_wait_bar") && tb.hit("admit_wait_bar_frag"));
    CHECK(tb.fails.empty());
  }
  // pc_kept_launch, pc_kept_restore: OOE kept the PC at a drain, before and
  // after the warp's first restore
  {
    Knobs k;
    k.evict_rule = true;
    Tb tb(k);
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    for (int round = 0; round != 2; ++round) {
      Status s;
      s.warp = 0;
      s.stalled = true;
      s.mlc_miss_seen = true;
      s.retired = 255;   // past P, so the restored warp may demote again
      tb.next.status = s;
      tb.step();
      tb.step();
      tb.step();
      Drained d;
      d.warp = 0;
      d.arch_state_ready = true;
      d.pc_kept = true;
      tb.next.drained = d;
      CHECK(tb.until([](const Out &o) { return o.mig.has_value(); }, 5) != ~0ull);
      tb.next.mig_done = MigDone{0, 0, false};
      tb.step();
      tb.step();
      tb.next.miu_ready = 0u;
      tb.next.syu_ready = 0u;
      CHECK(tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 10) != ~0ull);
      tb.next.mig_done = MigDone{0, 1, false};
      CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreActivate; }, 5) != ~0ull);
      tb.step();
    }
    CHECK(tb.hit("pc_kept_launch") && tb.hit("pc_kept_restore") && tb.fails.empty());
    for (auto &m : tb.fails) std::fprintf(stderr, "    %s\n", m.c_str());
  }
  // admit_abort_enable, admit_abort_kill: the last search cycle is the one
  // before miu_cta (PF-57: miu_cta at c8 + 11), so the abort lands at c8 + 10.
  for (bool kill : {false, true}) {
    const AbortRun r = abortAt(10, kill);
    if (!r.bin || r.cfg_sent) {
      std::fprintf(stderr, "  FAIL edge-bins: admit_abort_%s bin %d, miu_cta %d\n", kill ? "kill" : "enable",
                   r.bin, r.cfg_sent);
      ++g_fail;
    }
  }
}

}  // namespace

/// Demotes warp w to PARKED, with only the readies asked for (park()'s
/// sequence for any warp).
void parkW(Tb &tb, unsigned w, bool miu, bool syu) {
  Status s;
  s.warp = w;
  s.stalled = true;
  s.mlc_miss_seen = true;
  s.retired = 100;
  tb.next.status = s;
  tb.step();
  tb.step();
  Drained d;
  d.warp = w;
  d.arch_state_ready = true;
  tb.next.drained = d;
  if (syu) tb.next.syu_ready = w;
  tb.step();
  if (miu) tb.next.miu_ready = w;
  tb.step();
  tb.next.mig_done = MigDone{w, 0, false};
  tb.step();
  tb.step();   // the PARKING free
}

/// Readies that join in one cycle enter lowest context first, whatever their
/// source (WA-21 (26), WA-33 (14)): warp 2 completes by SYU's ready and warp
/// 1 by MIU's in one cycle; SYU registers first, yet 1 is ahead of 2.
void testJoinOrder() {
  Knobs k;
  k.evict_rule = true;
  k.fallback = false;
  k.restore = false;   // PARKED ready warps stay in the order
  Tb tb(k);
  boot(tb);
  GridDesc g;
  g.T = 4 * 32;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  parkW(tb, 1, false, true);
  parkW(tb, 2, true, false);
  CHECK(tb.core.readyOrder().empty());
  tb.next.syu_ready = 2u;
  tb.next.miu_ready = 1u;
  tb.step();
  CHECK((tb.core.readyOrder() == std::vector<unsigned>{1, 2}));
  CHECK(tb.hit("ready_join_multi"));
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// A decline is counted a cycle after its decision, from the registered
/// cause, as the RTL counts it (WA-33 (16)): no place, so warp 0's MLC
/// trigger is declined in the cycle its demote would have gone.
void testDeclineLate() {
  Knobs k;
  k.evict_rule = true;
  k.places = 0;
  Tb tb(k);
  boot(tb);
  GridDesc g;
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Status s;
  s.warp = 0;
  s.stalled = true;
  s.mlc_miss_seen = true;
  tb.next.status = s;
  tb.step();
  const Out &o = tb.step();   // the decision: declined, no demote
  CHECK(!o.demote && tb.hit("demote_no_place"));
  CHECK(tb.stat("decline_place") == 0);
  tb.step();
  CHECK(tb.stat("decline_place") == 1);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// re:WI-62: a kill registered in the cycles just after an admission names
/// the admitted contexts (rau_admit's mask copy through t + 2 until rau_ctx's
/// table holds them), at each offset (a fault needs a launched warp's status,
/// so a host kill); control reserve-short drops the copy's second cycle.
void testKillInReserve() {
  for (unsigned off = 0; off != 4; ++off) {
      Tb tb;
      boot(tb);
      GridDesc a;
      a.T = 128;
      sendGrid(tb, a);
      uint32_t am = 0;
      for (int i = 0; i != 200 && !am; ++i)
        for (const auto &x : tb.step().admits) am |= 1u << x.ctx;
      CHECK(am != 0);
      for (unsigned i = 0; i != off; ++i) tb.step();
      Cfg k = liveCfg();
      k.kill_req = true;
      k.kill_grid = 1;
      tb.next.cfg = k;
      uint32_t km = 0;
      for (int i = 0; i != 8; ++i) km |= tb.step().kill.mask;
      if ((km & am) != am) {
        std::fprintf(stderr, "  FAIL kill-in-reserve: a host kill %u after the admission: mask %08x misses %08x\n",
                     off, km, am & ~km);
        ++g_fail;
      }
      CHECK(tb.fails.empty());
      REPORT_FAILS();
    }
}

/// A done that frees an entry mid-kill drops the entry's kill marks, a host
/// kill still pending for it included: a fault kill runs (SYU's ack held), a
/// 0-CTA grid is accepted, a host kill names it and waits behind the fault's,
/// its done frees the entry, a grid accepted into the entry runs to done
/// once the fault's kill ends, never killed (WA, Q-a of re:WI-48).
void testKillMarksFree() {
  Tb tb;
  boot(tb);
  GridDesc a;
  a.T = 64;
  sendGrid(tb, a);
  tb.until([](const Out &o) { return o.fet_launch.has_value(); });
  Cfg ka = liveCfg();
  ka.kill_req = true;
  ka.kill_grid = 1;
  tb.next.cfg = ka;
  tb.until([](const Out &o) { return o.kill.valid; });
  const unsigned ep = 1;   // the first kill's epoch (on the mask's cycle)
  const uint8_t no_syu = uint8_t(0xff & ~(1u << 6));
  GridDesc c;
  c.tag = 2;
  c.ctas = 0;
  for (const Beat &b : gridBeats(c)) {
    acks(tb, ep, no_syu);
    tb.next.beat = b;
    tb.step();
  }
  acks(tb, ep, no_syu);
  const Out &ca = tb.step();
  CHECK(ca.grid_evt && ca.grid_evt->evt == kEvtAccepted && ca.grid_evt->tag == 2);
  Cfg k = liveCfg();
  k.kill_req = true;
  k.kill_grid = 2;
  tb.next.cfg = k;
  acks(tb, ep, no_syu);
  tb.step();
  acks(tb, ep, no_syu);
  const Out &cd = tb.step();
  CHECK(cd.grid_evt && cd.grid_evt->evt == kEvtDone && cd.grid_evt->tag == 2);
  GridDesc d;
  d.tag = 3;
  for (const Beat &b : gridBeats(d)) {
    acks(tb, ep, no_syu);
    tb.next.beat = b;
    tb.step();
  }
  bool d_acc = false, d_launch = false, d_killed = false;
  for (int i = 0; i != 300; ++i) {
    acks(tb, ep, i < 4 ? no_syu : 0xff);
    const Out &o = tb.step();
    if (o.grid_evt && o.grid_evt->tag == 3) {
      d_acc = d_acc || o.grid_evt->evt == kEvtAccepted;
      d_killed = d_killed || o.grid_evt->evt == kEvtKilled;
    }
    d_launch = d_launch || (d_acc && o.fet_launch.has_value());
  }
  CHECK(d_acc && d_launch && !d_killed);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}


/// PF-63/64, the waiting warp (RAU tab rev 182-183): a WAIT trigger (stalled
/// and waiting) declines with no competitor; with one it demotes, a
/// restored warp under P declines it; a wake landing with its trigger
/// latches, so the warp restores once demoted and a slot frees; each
/// context's free sends its bit on rau_dcu_clr the same cycle's outputs.
void testWaitDemote() {
  Knobs k;
  k.evict_rule = true;   // no occmo3: warp 0's MLC park needs no fifth warp
  Tb tb(k);
  Cfg c = liveCfg(100000);   // no fallback within the test
  tb.next.cfg = c;
  tb.step();
  tb.next.zero_done = 0u;
  tb.step();
  GridDesc g;
  g.T = 4 * 32;   // tier 1 full
  sendGrid(tb, g);
  tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 3; });
  Status w;
  w.stalled = true;
  w.waiting = true;
  w.retired = 100;
  // No warp wants a slot: the waiter stays resident.
  w.warp = 1;
  tb.next.status = w;
  tb.step();
  CHECK(!tb.step().demote && tb.hit("wait_no_competitor"));
  // Warp 0 parks and restores at once (a free slot, no waiter): restored.
  park(tb, true, true);
  CHECK(tb.until([](const Out &o) { return o.mig && o.mig->direction == 1; }, 10) != ~0ull);
  tb.next.mig_done = MigDone{0, 1, false};
  tb.step();
  CHECK(tb.step().alloc && tb.out.alloc->op == kOpRestoreActivate);
  // A second grid's warp 4 waits for a tier-1 slot: a competitor.
  GridDesc g2;
  g2.tag = 2;
  sendGrid(tb, g2);
  for (int i = 0; i != 20; ++i) tb.step();
  // P: warp 0, restored with 3 retired, declines the WAIT trigger.
  w.warp = 0;
  w.retired = 3;
  tb.next.status = w;
  tb.step();
  CHECK(!tb.step().demote && tb.hit("wait_p_declined"));
  // Warp 1 demotes on it; a monitor wake in the trigger's cycle latches.
  w.warp = 1;
  w.retired = 100;
  tb.next.status = w;
  tb.next.mwake = 1u;
  tb.step();
  CHECK(tb.hit("wake_with_trigger"));
  const Out &dm = tb.step();
  CHECK(dm.demote && *dm.demote == 1u && tb.hit("wait_demoted"));
  tb.step();
  Drained d;
  d.warp = 1;
  d.arch_state_ready = true;
  tb.next.drained = d;
  tb.step();
  CHECK(tb.step().mig && tb.out.mig->direction == 0 && tb.out.mig->warp == 1);
  tb.next.miu_ready = 1u;
  tb.step();
  tb.next.mig_done = MigDone{1, 0, false};
  tb.step();
  CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpFree && o.alloc->warp == 1; }, 5) != ~0ull);
  // Warp 4 takes the slot; once it exits, warp 1 restores on the latched
  // wake and MIU's ready alone (no SYU ready).
  CHECK(tb.until([](const Out &o) { return o.fet_launch && o.fet_launch->warp == 4; }, 20) != ~0ull);
  Status x;
  x.warp = 4;
  x.exited = true;
  tb.next.status = x;
  // re:WI-125 (2): exactly bit 4, and only in the cycle of warp 4's
  // ooe_alloc free (the free takes effect at that cycle's end, H1).
  bool clr = false, restored = false, clr_exact = true;
  for (int i = 0; i != 40 && !restored; ++i) {
    const Out &o = tb.step();
    const bool free4 = o.alloc && o.alloc->op == kOpFree && o.alloc->warp == 4;
    clr_exact = clr_exact && o.dcu_clr == (free4 ? (1u << 4) : 0u);
    clr = clr || free4;
    restored = o.alloc && o.alloc->op == kOpRestoreAlloc && o.alloc->warp == 1;
  }
  CHECK(clr && clr_exact && tb.hit("dcu_clr_sent"));
  CHECK(restored);
  CHECK(tb.fails.empty());
  REPORT_FAILS();
}

/// PF-63/64: each wake source alone readies a parked warp (CRU's deadline,
/// DCU's monitor); a wake for a resident warp with no WAIT trigger, or for
/// a FREE context, is dropped (wake_dropped). wake-or-drop must hang the
/// timed case.
void testWakeSources() {
  for (int src = 0; src != 2; ++src) {
    Knobs k;
    k.evict_rule = true;
    Tb tb(k);
    boot(tb);
    sendGrid(tb, GridDesc{});
    tb.until([](const Out &o) { return o.fet_launch.has_value(); });
    tb.next.twake = 0u;   // resident, no trigger: dropped
    tb.step();
    CHECK(tb.hit("wake_dropped"));
    park(tb, true, false);   // MIU's ready only
    for (int i = 0; i != 10; ++i) CHECK(!tb.step().alloc || tb.out.alloc->op != kOpRestoreAlloc);
    if (src == 0) tb.next.twake = 0u;
    else tb.next.mwake = 0u;
    CHECK(tb.until([](const Out &o) { return o.alloc && o.alloc->op == kOpRestoreAlloc && o.alloc->warp == 0; }, 10) != ~0ull);
    CHECK(tb.fails.empty());
    REPORT_FAILS();
  }
}


int main(int argc, char **argv) {
  struct T { const char *name; void (*fn)(); };
  const T tests[] = {{"admission-timing", testAdmissionTiming},
                     {"grid-lifecycle", testGridLifecycle},
                     {"intake-errors", testIntakeErrors},
                     {"demote-restore", testDemoteRestore},
                     {"bringup", testBringup},
                     {"fault-kill", testFaultKill},
                     {"host-kill", testHostKill},
                     {"machine-check", testMachineCheck},
                     {"watchdog", testWatchdog},
                     {"refused-after-exit", testRefusedAfterExit},
                     {"fallback", testFallback}, {"b2d-pairing", testB2dPairing},
                     {"soak-contexts", testSoakContexts},
                     {"soak-grids", testSoakGrids},
                     {"soak-migrations", testSoakMigrations},
                     {"back-to-back-kills", testBackToBackKills},
                     {"second-cta-payloads", testSecondCtaPayloads},
                     {"dirty-spm", testDirtySpm},
                     {"few-places", testFewPlaces},
                     {"kill-drops-free", testKillDropsFree},
                     {"stale-ready", testStaleReady},
                     {"progress-guard", testProgressGuard},
                     {"fault-sticky", testFaultSticky},
                     {"provisional", testProvisional},
                     {"zero-cta-grid", testZeroCtaGrid},
                     {"gapped-beats", testGappedBeats},
                     {"first-ctaid", testFirstCtaid},
                     {"kill-race", testKillRace},
                     {"kill-edges", testKillEdges},
                     {"self-zero", testSelfZero},
                     {"demote-at", testDemoteAt},
                     {"slot-order", testSlotOrder},
                     {"fault-host-merge", testFaultHostMerge},
                     {"edge-bins", testEdgeBins},
                     {"retire-admit", testRetireAdmit},
                     {"wide-ctas", testWideCtas},
                     {"join-order", testJoinOrder},
                     {"decline-late", testDeclineLate},
                     {"kill-marks-free", testKillMarksFree},
                     {"ready-in-kill", testReadyInKill},
                     {"wait-demote", testWaitDemote},
                     {"wake-sources", testWakeSources},
                     {"kill-in-reserve", testKillInReserve},
                     {"kill-keeps-bind", testKillKeepsBind},
                     {"soak-grant", testSoakGrant},
                     {"soak-pick", testSoakPick}};
  // --controls: each CCV_BREAK the core reads, the whole suite under it; a
  // control is caught when some test fails. The ones a unit test cannot see
  // (a payload only a receiver or an oracle checks) are the kernels' to catch.
  if (argc > 1 && std::string(argv[1]) == "--controls") {
    const char *const brks[] = {"admit-into-dirty", "bar-count-low", "corrupt-ctaid", "cta-per-warp", "admit-per-warp",
                                "cta-shared", "decline-same-cycle", "demote-no-place", "demote-unwanted", "drain-waits-in-mc",
                                "fallback-to-order", "fault-id-overwrite", "grant-drop-not", "guard-at-restore",
                                "ignore-drain", "ignore-epoch", "end-on-ack", "join-by-source", "victim-exited", "host-after-fault", "ignore-refused", "kill-free", "kill-drops-bind", "kend-unmasked", "kill-ready-unchecked", "kill-owed-sticky", "ignore-bringup", "kill-mask-early", "kph-across-free",
                                "latch-stale-ready", "mig-resend", "no-kill", "no-P", "no-watchdog", "P-on-barrier",
                                "pca-place", "pf57-zero", "pick-no-hold", "pf58-count-zero", "place-at-drained", "rau-cap-no-demote", "rau-mig-over-cap", "reserve-short", "wake-no-lead",
                                "wait-no-competitor-demotes", "P-on-wait-off", "wake-or-drop", "dcu-clr-late", "dcu-clr-skip-kill",
                                "spm-shared-region", "unlisted-bin", "whole-cta-mask"};
    std::FILE *null = std::fopen("/dev/null", "w");
    unsigned missed = 0, n = 0;
    for (const char *b : brks) {
      ++n;
      g_brk = b;
      std::string caught;
      g_unlisted.clear();
      for (const T &t : tests) {
        const int before = g_fail;
        std::FILE *err = stderr;
        stderr = null;
        t.fn();
        stderr = err;
        if (g_fail != before) caught += std::string(caught.empty() ? "" : ",") + t.name;
      }
      if (!g_unlisted.empty()) caught += std::string(caught.empty() ? "" : ",") + "bin-check";
      missed += caught.empty();
      std::printf("%-20s %s\n", b, caught.empty() ? "- (NOT CAUGHT)" : caught.c_str());
    }
    if (missed) {
      std::printf("rau-test: controls FAIL (%u of %u not caught)\n", missed, n);
      return 1;
    }
    std::printf("rau-test: controls PASS (%u caught)\n", n);
    return 0;
  }

  // CCV_BREAK runs the plain suite under one control, so a caller (the gate's
  // check-rau-unit) can show that a broken core loses the PASS line.
  if (const char *b = std::getenv("CCV_BREAK")) g_brk = b;
  for (const T &t : tests) {
    const int before = g_fail;
    t.fn();
    ++g_tests;
    std::fprintf(stderr, "%s %s\n", g_fail == before ? "ok  " : "FAIL", t.name);
  }
  // Bins (WI-19): a hit of a name kBins lacks fails; a listed bin no test
  // reaches is named.
  for (const std::string &b : g_unlisted) {
    std::fprintf(stderr, "FAIL bin %s is hit but not in kBins\n", b.c_str());
    ++g_fail;
  }
  for (const char *b : kBins)
    if (!g_hit.count(b)) {
      std::fprintf(stderr, "FAIL bin %s is in kBins but no test reaches it\n", b);
      ++g_fail;
    }
  if (g_fail) {
    std::printf("rau-test: FAIL (%d checks)\n", g_fail);
    return 1;
  }
  std::printf("rau-test: PASS (%d tests)\n", g_tests);
  return 0;
}
