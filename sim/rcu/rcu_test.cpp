//===-- rcu_test.cpp - unit tests of rcu::Core ---------------------------===//
//
// The RCU model's timing, driven at its decoded interface, with no skeleton:
// each test builds issues and inputs cycle by cycle and checks the cycle of
// every output and register-file write against the spec
// (docs/design-snapshots/rcu-arch-*.md; the live doc wins), plus the
// hazards the spec says never happen, each as a negative control that must
// fail. The kernels (tools/check-kernel.sh with the model in place) cover
// the data paths; these pin the cycles and reach what no kernel does yet:
// the bypass window's edges, MIU's guard forward, kill's drain, and a full
// demotion and restore.
//
// Usage: rcu-test [-v]. Exit status 0 iff every test passes.
//===----------------------------------------------------------------------===//
#include "rcu_core.h"

#include <algorithm>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

using namespace ccv::rcu;

namespace {

int g_fail = 0;
bool g_verbose = false;
std::string g_test;

#define EXPECT(c, ...)                                                              \
  do {                                                                              \
    if (!(c)) {                                                                     \
      ++g_fail;                                                                     \
      std::fprintf(stderr, "FAIL %s:%d [%s] %s: ", __FILE__, __LINE__, g_test.c_str(), #c); \
      std::fprintf(stderr, __VA_ARGS__);                                            \
      std::fputc('\n', stderr);                                                     \
    }                                                                               \
  } while (0)

/// A negative control: the hazard must be refused. Each caught one prints
/// "control <name> caught" (TI's rev 310), so the gate can count them.
#define CONTROL(name, c, ...)                                                       \
  do {                                                                              \
    const bool caught_ = (c);                                                       \
    EXPECT(caught_, __VA_ARGS__);                                                   \
    if (caught_) std::printf("control %s caught\n", name);                          \
  } while (0)

/// A core with its own register files, recording failures and events.
struct Env : Hooks {
  std::vector<Word> gpr = std::vector<Word>(kRows);
  std::vector<uint32_t> pred = std::vector<uint32_t>(kPRows);
  std::vector<std::string> fails;
  std::vector<Event> evs;
  Core core;
  uint64_t t = 0;

  explicit Env(const std::string &brk = {}, bool full_row = false)
      : core(Config{0, 0, full_row, brk}, Files{&gpr, &pred}, *this) {
    for (unsigned r = 0; r != kRows; ++r)
      for (unsigned l = 0; l != kLanes; ++l) gpr[r][l] = r == kZero ? 0u : (r * 0x01010101u) ^ (l << 24);
    for (unsigned p = 0; p != kPRows; ++p) pred[p] = p == kPZero ? 0u : 0x5a5a0000u | p;
  }
  void fail(const std::string &m) override {
    fails.push_back(m);
    if (g_verbose) std::fprintf(stderr, "  [%s] core: %s\n", g_test.c_str(), m.c_str());
  }
  void event(const Event &e) override { evs.push_back(e); }

  static In idleIn() {
    In in;
    in.done_can.fill(true);
    in.addr_can.fill(true);
    return in;
  }
  Out step(const In &in) {
    Out o;
    core.cycle(t++, in, o);
    return o;
  }
  Out step() { return step(idleIn()); }
  /// The cycle of the first event of kind e on row (a), or -1.
  long first(Ev e, uint32_t a) const {
    for (const Event &x : evs)
      if (x.ev == e && x.a == a) return long(x.t);
    return -1;
  }
  bool failed(const char *needle) const {
    for (const std::string &f : fails)
      if (f.find(needle) != std::string::npos) return true;
    return false;
  }
};

// ---- issue builders -----------------------------------------------------------------

Issue movi(unsigned dst, uint32_t imm, unsigned tag) {
  Issue is;
  is.tag = tag;
  is.tid = tag;
  is.issue_mask = ~0u;
  is.dst = dst;
  is.imm = imm;
  is.oc.unit = Unit::ROnly;
  is.oc.rk = RKind::Movi;
  is.oc.gdst = true;
  is.oc.imm_used = true;
  is.lead.imm = true;
  return is;
}
Issue pmovImm(unsigned pdst, uint32_t imm, unsigned tag) {
  Issue is = movi(kZero, imm, tag);
  is.oc.gdst = false;
  is.oc.rk = RKind::PmovImm;
  is.pwe = true;
  is.pdst = pdst;
  return is;
}
/// A 32-bit lane op on all four sections, lead S0, reading sources 0 and 1.
Issue laneOp(unsigned dst, unsigned s0, unsigned s1, unsigned tag) {
  Issue is;
  is.tag = tag;
  is.tid = tag;
  is.issue_mask = ~0u;
  is.dst = dst;
  is.src = {s0, s1, kZero};
  is.foot = kAllSecs;
  is.opcode = 1;
  is.oc.unit = Unit::Lane;
  is.oc.gdst = true;
  is.oc.reads = 3;
  is.lead.sec = kAllSecs;
  is.lead.src = 3;
  return is;
}
/// Its four continuations on S1-S3.
void placeLane(In &in, const Issue &is) {
  in.iss[kSlotS0] = is;
  for (unsigned k = 1; k != kSecs; ++k) {
    Issue c;
    c.cont = true;
    c.tag = is.tag;
    c.tid = is.tid;
    in.iss[kSlotS0 + k] = c;
  }
}
LaneRes laneRes(uint32_t v) {
  LaneRes r;
  r.result.fill(v);
  r.sec_valid.fill(uint8_t(kAllSecs));
  return r;
}

// ---- tests ----------------------------------------------------------------------------

/// R's write lands at A+2 (CCV_LAT_RCU 3), its done is launched in A on
/// CCV_DONE_SLOT_RCU.
void testRTiming() {
  g_test = "r-timing";
  Env e;
  e.t = 10;
  In in = Env::idleIn();
  in.iss[kSlotR] = movi(5, 0x1234, 7);
  const uint32_t before = e.gpr[5][0];
  Out o = e.step(in);
  EXPECT(o.dones.size() == 1 && o.dones[0].slot == kDoneRcu && o.dones[0].tag == 7, "done in A on slot %u",
         kDoneRcu);
  e.step();   // A+1
  EXPECT(e.gpr[5][0] == before, "written before A+2");
  e.step();   // A+2
  EXPECT(e.gpr[5][0] == 0x1234 && e.gpr[5][31] == 0x1234, "not written at A+2: %08x", e.gpr[5][0]);
  EXPECT(e.first(Ev::GprWrite, 5) == 12, "GprWrite at %ld, not 12", e.first(Ev::GprWrite, 5));
  EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
}

/// A lane op: the lane message in A, its done launched at A + CCV_LAT_LANE - 2,
/// its results expected and written at A + CCV_LAT_LANE - 1 (kLaneW; A+6 at
/// CCV_LAT_LANE 7, the default since Z). Early or missing results fail.
void testLaneTiming() {
  g_test = "lane-timing";
  for (int mode = 0; mode != 3; ++mode) {   // 0 on time, 1 missing, 2 early
    Env e;
    e.t = 20;
    In in = Env::idleIn();
    placeLane(in, laneOp(9, 3, 4, 2));
    Out o = e.step(in);
    EXPECT(o.lane.has_value(), "no lane message in A");
    if (o.lane) {
      EXPECT(o.lane->opnd[5][0] == e.gpr[3][5] && o.lane->opnd[5][1] == e.gpr[4][5], "operands read wrong");
      for (unsigned k = 0; k != kSecs; ++k) EXPECT(o.lane->sec[k].en && o.lane->sec[k].owner == 0, "section %u", k);
    }
    long done_at = -1;
    const uint64_t a = 20, w = a + kLaneW;
    for (uint64_t c = a + 1; c != w + 1; ++c) {
      In x = Env::idleIn();
      if ((mode == 0 && c == w) || (mode == 2 && c == w - 1)) x.lres = laneRes(0xabcd0000u);
      Out oo = e.step(x);
      if (!oo.dones.empty()) {
        done_at = long(c);
        EXPECT(oo.dones[0].slot == 0 && oo.dones[0].tag == 2, "done slot %u", oo.dones[0].slot);
      }
    }
    if (mode == 0) {
      EXPECT(done_at == long(w - 1), "done launched at %ld, not A+%u", done_at, kLaneW - 1);
      EXPECT(e.gpr[9][0] == 0xabcd0000u, "not written at A+%u", kLaneW);
      EXPECT(e.first(Ev::GprWrite, 9) == long(w), "GprWrite at %ld", e.first(Ev::GprWrite, 9));
      EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
    } else {
      CONTROL(mode == 1 ? "lane-missing" : "lane-early", e.failed(mode == 1 ? "did not arrive" : "nothing in flight"), "control %d passed", mode);
    }
  }
}

/// The bypass window, by the producer's class (AR 636, RA-285): an integer
/// producer (bypass_group 0) forwards ages CCV_LAT_LANE_INT_BYP (kBypInt, 3) to
/// CCV_LAT_LANE - 2 (kBypHi; 5 at CCV_LAT_LANE 7), an FP one from
/// CCV_LAT_LANE_BYP (kBypFp, 4): select forward | lead << 1 | (age - point) << 3,
/// the slot; past kBypHi the PRF holds it; below the point a read is a contract
/// breach. byp-age3 is an FP producer's dependant at 3, byp-int-age2 an integer
/// one's at 2.
void testBypassWindow() {
  g_test = "bypass";
  for (unsigned grp : {0u, 1u}) {
    const unsigned lo = bypPointOf(grp);
    for (unsigned age = lo - 1; age != kBypHi + 3; ++age) {
      Env e;
      e.t = 40;
      In in = Env::idleIn();
      Issue pr = laneOp(11, 3, 4, 1);
      pr.bgroup = grp;
      placeLane(in, pr);
      e.step(in);
      for (unsigned c = 1; c <= std::max(age, kLaneW); ++c) {
        In x = Env::idleIn();
        if (c == kLaneW) x.lres = laneRes(0x77777777u);
        if (c == age) placeLane(x, laneOp(12, 11, 3, 2));
        Out o = e.step(x);
        if (c != age || !o.lane) continue;
        const unsigned sel = o.lane->sec[0].byp[0];
        if (age >= lo && age <= kBypHi)
          EXPECT(sel == (1u | (age - kBypLo) << 3), "group %u age %u select %u", grp, age, sel);  // one origin (TI-1015)
        if (age > kBypHi) {
          EXPECT(sel == 0, "group %u age %u bypasses (%u)", grp, age, sel);
          EXPECT(o.lane->opnd[0][0] == 0x77777777u, "age %u reads %08x, not the PRF's", age, o.lane->opnd[0][0]);
        }
        EXPECT(o.lane->sec[0].byp[1] == 0, "the unrelated port bypasses");
      }
      if (age < lo) {
        if (grp == 0)
          CONTROL("byp-int-age2", e.failed("CCV_LAT_LANE_INT_BYP"), "integer age 2 read passed");
        else
          CONTROL("byp-age3", e.failed("CCV_LAT_LANE_BYP"), "FP age 3 read passed");
      } else {
        // Drain the second op's results.
        while (e.t <= 40 + age + kLaneW) {
          In x = Env::idleIn();
          if (e.t == 40 + age + kLaneW) x.lres = laneRes(0);
          e.step(x);
        }
        EXPECT(e.fails.empty(), "group %u age %u: %s", grp, age, e.fails.empty() ? "" : e.fails[0].c_str());
      }
    }
  }
}

/// A guard read in A sees MIU's predicate write in A (the forward), but a
/// non-MIU write landing in the guard's own A is a hazard; from A+1 it reads.
void testGuardForward() {
  g_test = "guard-forward";
  for (int mode = 0; mode != 3; ++mode) {   // 0 MIU in A, 1 R write in A (fails), 2 R write in A-1
    Env e;
    e.t = 50;
    const unsigned P = 9;
    uint64_t a = 0;
    if (mode == 0) {
      a = 50;
    } else {
      In x = Env::idleIn();
      x.iss[kSlotR] = pmovImm(P, 0x0000ffffu, 1);
      e.step(x);           // writes at 52
      e.step();
      a = mode == 1 ? 52 : 53;
      while (e.t < a) e.step();
    }
    In in = Env::idleIn();
    Issue br = movi(kZero, 0, 3);
    br.oc.rk = RKind::Bra;
    br.oc.gdst = false;
    br.oc.guarded = true;
    br.oc.imm_used = false;
    br.lead = Lead{};
    br.lead.guard = true;
    br.lead.gpred = P;
    br.pguard = P;
    in.iss[kSlotR] = br;
    if (mode == 0) {
      MiuData m;
      m.dst = kZero;
      m.pwe = true;
      m.ppred = P;
      m.active = ~0u;
      m.pred_result = 0x00ff00ffu;
      in.mdat[0] = m;
    }
    Out o = e.step(in);
    const uint32_t want = mode == 0 ? 0x00ff00ffu : 0x0000ffffu;
    if (mode == 1) {
      CONTROL("guard-hazard", e.failed("non-MIU port in its own A"), "same-A predicate hazard passed");
    } else {
      EXPECT(e.fails.empty(), "mode %d: %s", mode, e.fails.empty() ? "" : e.fails[0].c_str());
      EXPECT(o.dones.size() == 1 && o.dones[0].bm == want, "branch mask %08x, not %08x",
             o.dones.empty() ? 0u : o.dones[0].bm, want);
      if (mode == 0) EXPECT(e.first(Ev::GuardFwd, kSlotR) == 50, "no GuardFwd event");
    }
  }
}

/// V-60: two lane ops' footprints overlap.
void testV60() {
  g_test = "v60";
  Env e;
  In in = Env::idleIn();
  placeLane(in, laneOp(9, 3, 4, 1));
  Issue b = laneOp(10, 3, 4, 2);
  b.foot = 0x2;
  b.lead.sec = 0x2;
  in.iss[kSlotS0 + 1] = b;
  e.step(in);
  CONTROL("v60", e.failed("V-60") || e.failed("continuation"), "overlap passed");
}

/// lead_sec_mask is exact (OA 403, RA 133, TI 400): a mask wider than the
/// footprint, or narrower, is refused.
void testLeadSecExact() {
  g_test = "leadsec";
  {
    Env e;
    In in = Env::idleIn();
    Issue a = laneOp(9, 3, 4, 1);
    a.foot = 0x1;
    a.lead.sec = 0x3;
    in.iss[kSlotS0] = a;
    e.step(in);
    CONTROL("leadsec-wide", e.failed("wider than its footprint"), "a lead mask wider than its footprint passed");
  }
  {
    Env e;
    In in = Env::idleIn();
    Issue a = laneOp(9, 3, 4, 1);
    a.foot = 0x3;
    a.lead.sec = 0x1;
    in.iss[kSlotS0] = a;
    in.iss[kSlotS0 + 1] = Issue();
    in.iss[kSlotS0 + 1]->cont = true;
    in.iss[kSlotS0 + 1]->tag = a.tag;
    in.iss[kSlotS0 + 1]->tid = a.tid;
    e.step(in);
    CONTROL("leadsec-narrow", e.failed("outside its lead's mask"), "a lead mask narrower than its footprint passed");
  }
}

/// Kill: the drain is KILL_DRAIN cycles from K's edge; ack-ready after it.
void testKillDrain() {
  g_test = "kill-drain";
  Env e;
  e.t = 100;
  e.step();
  e.core.kill(0x1, 0);
  const unsigned d = e.core.killDrain();
  // No links and, since RA-43, no boundary flop on either end: the params'
  // derived drain itself (RA-42, RA rev 125), 15 at SFU 12.
  const unsigned want = 2 + ccv::prov::kLatSfu + 1;
  EXPECT(d == want && d == ccv::prov::kLatRcuKillDrain, "KILL_DRAIN %u, not %u (CCV_LAT_RCU_KILL_DRAIN %u)", d,
         want, ccv::prov::kLatRcuKillDrain);
  e.step();   // K
  unsigned n = 0;
  while (!e.core.killQuiet() && n < 40) { e.step(); ++n; }
  EXPECT(n == d, "quiet after %u cycles past K, not %u", n, d);
  EXPECT(e.first(Ev::KillAck, 0) >= 0, "no KillAck once quiet");
  EXPECT(e.core.idle(), "not idle once drained");
}

MapMsg mapOf(unsigned warp, unsigned dir, unsigned base) {
  MapMsg m;
  m.warp = warp;
  m.dir = dir;
  for (unsigned i = 0; i != kArchGprs; ++i) m.gpr[i] = base + i;
  for (unsigned p = 0; p != kArchPreds; ++p) m.pred[p] = 1 + p + (base % 4) * kArchPreds;
  return m;
}

/// RA 185 (2): a killed warp's map and command that OOE and RAU sent
/// before the kill reached them land after it; RCU drops both until the
/// ack, returns their credits, and launches nothing. A warp an earlier
/// kill left in mig_kmask relaunches meanwhile and runs. Control
/// late-keep: the late pair launches a demotion of the killed warp.
void testKillLate(const char *brk) {
  g_test = std::string("kill-late") + (*brk ? std::string(":") + brk : "");
  Env e(brk);
  e.t = 300;
  e.step();
  e.core.kill(1u << 3, 0);   // K+1 here: the kill acts
  unsigned mcr = 0, ccr = 0, rows3 = 0;
  for (unsigned c = 0; c != 40; ++c) {
    In x = Env::idleIn();
    if (c == 0) { x.map = mapOf(3, 0, 20); x.cmd = CmdMsg{3, 0}; }   // late: sent in K
    Out o = e.step(x);
    mcr += o.map_credit;
    ccr += o.cmd_credit;
    if (o.pca && o.pca->warp == 3) ++rows3;
  }
  if (*brk) {
    CONTROL("late-keep", rows3 != 0, "late-keep's late pair launched nothing");
    return;
  }
  EXPECT(rows3 == 0, "the killed warp's late pair demoted %u rows", rows3);
  EXPECT(mcr == 1 && ccr == 1, "late credits: %u maps, %u commands", mcr, ccr);
  EXPECT(e.core.stats().late_drops == 2, "%llu late drops", (unsigned long long)e.core.stats().late_drops);
  EXPECT(e.first(Ev::KillAck, 0) >= 0, "no KillAck");
  // After the ack the warp's next map is its own and runs.
  unsigned rows = 0;
  for (unsigned c = 0; c != 40; ++c) {
    In x = Env::idleIn();
    if (c == 0) { x.map = mapOf(3, 0, 20); x.cmd = CmdMsg{3, 0}; }
    Out o = e.step(x);
    if (o.pca && o.pca->warp == 3) ++rows;
  }
  EXPECT(rows == kMigRows, "after the ack, %u rows demoted, not %u", rows, kMigRows);
}

/// RA 198, RA 201: a restore command (dir 1) for a warp still in
/// mig_kmask is stale whenever it lands, here after the kill's ack (RAU's
/// forced dir-1): RCU drops it a cycle on, returns its credit, launches
/// nothing, and a later kill's ack is not held by it. Control dir1-keep:
/// the command sits unpaired and the next kill never acks.
void testDir1Stale(const char *brk) {
  g_test = std::string("dir1-stale") + (*brk ? std::string(":") + brk : "");
  Env e(brk);
  e.t = 500;
  e.step();
  e.core.kill(1u << 3, 0);
  for (unsigned c = 0; c != 40; ++c) e.step();
  EXPECT(e.first(Ev::KillAck, 0) >= 0, "no KillAck for the first kill");
  unsigned ccr = 0;
  for (unsigned c = 0; c != 10; ++c) {
    In x = Env::idleIn();
    if (c == 0) x.cmd = CmdMsg{3, 1};   // stale: after the ack
    ccr += e.step(x).cmd_credit;
  }
  e.core.kill(1u << 6, 1);
  for (unsigned c = 0; c != 40; ++c) ccr += e.step().cmd_credit;
  const bool acked = e.first(Ev::KillAck, 1) >= 0;
  if (*brk) {
    CONTROL("dir1-keep", !acked, "dir1-keep's stale command did not hold the next ack");
    return;
  }
  EXPECT(ccr == 1, "stale dir-1 credits: %u", ccr);
  EXPECT(e.core.stats().late_drops == 1, "%llu late drops", (unsigned long long)e.core.stats().late_drops);
  EXPECT(acked, "the next kill's ack was held by the stale dir-1 command");
}

/// RA 185 (3): a kill that stops a demotion holds its ack, and the next
/// demotion's launch, until every rcu_pca_mig credit is home. Control
/// dmk-off: the ack comes with credits out.
void testKillDemoteCredits(const char *brk) {
  g_test = std::string("kill-dm-credits") + (*brk ? std::string(":") + brk : "");
  Env e(brk);
  e.t = 400;
  {
    In x = Env::idleIn();
    x.map = mapOf(4, 0, 20);
    x.cmd = CmdMsg{4, 0};
    e.step(x);
  }
  unsigned out = 0;
  for (unsigned c = 0; c != 40 && out < 3; ++c) {
    In x = Env::idleIn();
    x.pca_home = out == 0;
    out += bool(e.step(x).pca);
  }
  EXPECT(out == 3, "%u rows out before the kill", out);
  e.core.kill(1u << 4, 0);
  // A second warp's demotion waits behind the stopped one's credits.
  uint64_t home = 0, ack = 0, row5 = 0;
  for (unsigned c = 0; c != 60; ++c) {
    In x = Env::idleIn();
    if (c == 0) { x.map = mapOf(5, 0, 40); x.cmd = CmdMsg{5, 0}; }
    x.pca_home = c >= 30;   // PCA returns the last credit late
    x.pca_can_send = true;
    if (c == 30) home = e.t;
    Out o = e.step(x);
    if (o.pca && o.pca->warp == 5 && !row5) row5 = e.t - 1;
    if (!ack && e.first(Ev::KillAck, 0) >= 0) ack = uint64_t(e.first(Ev::KillAck, 0));
  }
  if (*brk) {
    CONTROL("dmk-off", ack && ack < home, "dmk-off's ack still waited for the credits");
    return;
  }
  EXPECT(ack >= home, "KillAck at %llu, before the credits were home at %llu", (unsigned long long)ack,
         (unsigned long long)home);
  EXPECT(row5 > home, "the next demotion's first row at %llu, before the credits were home at %llu",
         (unsigned long long)row5, (unsigned long long)home);
}

/// Demotion then restore of one warp: rows 0-15 then the predicate row, in
/// order, a row a cycle from CCV_WAKE_LAT after the launch; R2 taken by R
/// stalls it a cycle. The restore writes each row at A+2 and frees its FIFO
/// entry when written. The restore sends back what the demotion sent, and
/// the round-trip check holds it to that (WA-23 (15)); with corrupt, PCA
/// returns one lane of R7 changed, which it must catch (its control).
void testMigration(const char *brk, bool corrupt = false) {
  g_test = std::string("migration") + (*brk ? std::string(":") + brk : "") + (corrupt ? ":rt-corrupt" : "");
  Env e(brk);
  e.t = 200;
  const MapMsg dm = mapOf(2, 0, 20);
  {
    In x = Env::idleIn();
    x.map = dm;
    x.cmd = CmdMsg{2, 0};
    e.step(x);   // 200: land
  }
  std::vector<MigRow> rows;
  std::vector<uint64_t> at;
  bool stalled = false;
  for (unsigned c = 0; c != 40 && rows.size() < kMigRows; ++c) {
    In x = Env::idleIn();
    // An R merge op holding R2 on the fifth row's cycle.
    if (rows.size() == 4 && !stalled) {
      Issue m = movi(40, 1, 9);
      m.merge = true;
      m.old_dst = 41;
      m.lead.merge = true;
      x.iss[kSlotR] = m;
      stalled = true;
    }
    Out o = e.step(x);
    if (o.pca) { rows.push_back(*o.pca); at.push_back(e.t - 1); }
  }
  EXPECT(rows.size() == kMigRows, "%zu rows demoted", rows.size());
  if (*brk) {
    bool order = true;
    for (unsigned i = 0; i != rows.size(); ++i) order = order && rows[i].row == i;
    CONTROL("mig-row-order", !order, "mig-row-order's rows came out in order");
    return;
  }
  for (unsigned i = 0; i != rows.size(); ++i) {
    EXPECT(rows[i].row == i && rows[i].warp == 2, "row %u is %u", i, rows[i].row);
    if (i < kArchGprs) EXPECT(rows[i].data[3] == e.gpr[dm.gpr[i]][3], "row %u's data", i);
  }
  // Pick at 201, the flopped pick holds through 202, launch at the edge that
  // ends it (Migration tab, Launch: c0), 203; wake counter CCV_WAKE_LAT - 1:
  // first row at 206.
  EXPECT(!at.empty() && at[0] == 203 + ccv::kWakeLat - 1, "first row at %llu",
         at.empty() ? 0ull : (unsigned long long)at[0]);
  EXPECT(at.size() == kMigRows && at.back() - at[0] == kMigRows, "%u-row demote took %llu cycles (one R2 wait)",
         kMigRows, at.size() ? (unsigned long long)(at.back() - at[0]) : 0ull);
  EXPECT(e.core.stats().mig_r_waits == 1, "%llu R waits", (unsigned long long)e.core.stats().mig_r_waits);
  // Drain the R op's write.
  e.step();
  e.step();

  // Restore into fresh rows: the map and command, then the rows, two of them
  // ahead of the pairing (the FIFO holds them).
  const MapMsg rm = mapOf(2, 1, 60);
  unsigned sent = 0, credits = 0;
  const uint64_t t0 = e.t;
  uint64_t done_at = 0;
  for (unsigned c = 0; c != 60; ++c) {
    In x = Env::idleIn();
    if (c == 3) { x.map = rm; x.cmd = CmdMsg{2, 1}; }
    // PCA sends a row a cycle while it holds a credit (CCV_CREDIT_DEPTH).
    if (sent < rows.size() && sent - credits < ccv::kCreditDepth && c >= 1) {
      MigRow r = rows[sent];
      if (corrupt && r.row == 7) r.data[5] ^= 0x10u;
      x.pca = r;
      ++sent;
    }
    Out o = e.step(x);
    credits += o.pca_credit;
    for (const Event &ev : e.evs)
      if (ev.ev == Ev::RestoreDone && !done_at) done_at = ev.t;
  }
  if (corrupt) {
    CONTROL("rt-corrupt", e.failed("round trip"), "a restored row PCA changed passed the round-trip check");
    return;
  }
  EXPECT(credits == kMigRows, "%u restore credits, not %u", credits, kMigRows);
  EXPECT(done_at != 0, "the restore never finished");
  // Into fresh rows: each holds what its demoted row held.
  for (unsigned i = 0; i != kArchGprs; ++i)
    EXPECT(e.gpr[rm.gpr[i]][7] == rows[i].data[7] && rm.gpr[i] != dm.gpr[i], "R%u restored as %08x", i,
           e.gpr[rm.gpr[i]][7]);
  for (unsigned p = 0; p != kArchPreds; ++p)
    EXPECT(e.pred[rm.pred[p]] == rows[kArchGprs].data[p], "P%u restored as %08x", p, e.pred[rm.pred[p]]);
  EXPECT(e.core.stats().rt_rows == kMigRows, "%llu rows held to the round trip",
         (unsigned long long)e.core.stats().rt_rows);
  EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
  if (g_verbose) std::fprintf(stderr, "  restore done %llu cycles after its first row\n",
                              (unsigned long long)(done_at - t0));
}

/// A restore map naming the zero register is refused (A-64).
void testRestoreZero() {
  g_test = "restore-zero";
  Env e;
  MapMsg m = mapOf(1, 1, 20);
  m.gpr[3] = kZero;
  In x = Env::idleIn();
  x.map = m;
  e.step(x);
  CONTROL("restore-zero", e.failed("zero register"), "a zero row in a restore map passed");
}

/// A 16-bit load at position 1 (sections 1-2): the Register file tab's MW
/// writes secmask only; AR-24's interim writes the row, zero-extended.
void testNarrowWrite() {
  for (bool fr : {false, true}) {
    g_test = fr ? "narrow-write:full-row" : "narrow-write";
    Env e({}, fr);
    const uint32_t before = e.gpr[30][4];
    In x = Env::idleIn();
    MiuData m;
    m.dst = 30;
    m.pos = 1;
    m.w = 1;
    m.active = ~0u;
    m.data.fill(0x1234abcdu);
    x.mdat[2] = m;
    e.step(x);
    const uint32_t want = fr ? 0x00abcd00u : (before & 0xff0000ffu) | 0x00abcd00u;
    EXPECT(e.gpr[30][4] == want, "row %08x, not %08x", e.gpr[30][4], want);
    EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
  }
}

/// LW writes secmask(dst), never the rest of the footprint (AR 544 (d),
/// RA-236). A 16-bit op at position 0 under a full footprint keeps bytes 2-3,
/// another register's; a 4-bit result leaves bits 7:4 of its byte clear; a
/// merged op's inactive lanes carry old_dst's slice. Controls: lw-footprint
/// writes the footprint over the neighbour; a dirty upper nibble and a wrong
/// inactive slice are refused.
void testNarrowLane() {
  // 0 16-bit pos 0, 1 lw-footprint, 2 4-bit pos 1, 3 4-bit dirty, 4 merge pos 2, 5 merge wrong,
  // 6 an atomic's step merging with that slice (pd's merge, not the GPR's), 7 FULL_ROW
  for (int mode = 0; mode != 8; ++mode) {
    static const char *const names[] = {"narrow-lane", "narrow-lane:lw-footprint", "narrow-lane:4bit",
                                        "narrow-lane:4bit-dirty", "narrow-lane:merge", "narrow-lane:merge-wrong",
                                        "narrow-lane:atom-merge", "narrow-lane:full-row"};
    g_test = names[mode];
    Env e(mode == 1 ? "lw-footprint" : "", mode == 7);
    e.t = 30;
    const uint64_t a = 30, w = a + kLaneW;
    Issue is = laneOp(9, 3, 4, 2);
    const bool nib = mode == 2 || mode == 3, mrg = mode >= 4 && mode <= 6;
    is.dst_w = nib ? 3 : 1;
    is.dst_pos = nib ? 1 : mrg ? 2 : 0;
    if (mrg) {
      is.issue_mask = 0x0000ffffu;
      is.merge = true;
      is.old_dst = 12;
      is.old_pos = 0;
      is.lead.merge = true;
      is.atom = mode == 6;
    }
    const Word before = e.gpr[9];
    LaneRes r = laneRes(0);
    for (unsigned l = 0; l != kLanes; ++l) {
      if (nib) r.result[l] = mode == 3 ? 0x0000f500u : 0x00000500u;
      else if (!mrg) r.result[l] = 0x55551234u;
      else if (l < 16) r.result[l] = 0xbeef0000u;
      else r.result[l] = mode >= 5 ? 0xdead0000u : (e.gpr[12][l] & 0xffffu) << 16;
    }
    for (uint64_t c = a; c != w + 1; ++c) {
      In x = Env::idleIn();
      if (c == a) placeLane(x, is);
      if (c == w) x.lres = r;
      e.step(x);
    }
    bool ok = true;
    for (unsigned l = 0; l != kLanes; ++l) {
      uint32_t want = before[l];
      if (nib) want = (before[l] & 0xffff00ffu) | 0x00000500u;
      else if (!mrg) want = (before[l] & 0xffff0000u) | 0x1234u;
      else want = (before[l] & 0x0000ffffu) | (r.result[l] & 0xffff0000u);
      ok = ok && e.gpr[9][l] == want;
    }
    if (mode == 0 || mode == 2 || mode == 4) {
      EXPECT(ok, "r9 lane 0 %08x (was %08x): written outside secmask(dst)", e.gpr[9][0], before[0]);
      EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
    } else if (mode == 1) {
      CONTROL("lw-footprint", !ok, "the footprint write kept r9's neighbour");
    } else if (mode == 6) {
      EXPECT(e.fails.empty(), "an atomic's step held to a GPR merge: %s", e.fails.empty() ? "" : e.fails[0].c_str());
    } else if (mode == 7) {
      EXPECT(!ok && e.fails.empty(), "FULL_ROW's LW kept r9's neighbour (the AR-24 interim writes the footprint)%s",
             e.fails.empty() ? "" : e.fails[0].c_str());
    } else if (mode == 3) {
      CONTROL("lw-dirty-nibble", e.failed("above the element"), "a 4-bit result with bits 7:4 set passed");
    } else {
      CONTROL("lw-merge-wrong", e.failed("AR 544 (d)(iii)"), "an inactive lane with a wrong slice passed");
    }
  }
}

/// SW (A + CCV_LAT_SFU - 1) writes sfu_result, never result, which is LW's
/// (RA rev 120). An SFU op issued kSfuW - kLaneW cycles before a lane op
/// lands in the same cycle on every lane: SW takes sfu_result into its row,
/// LW result into its own. Controls: sw-from-result feeds SW from result,
/// and an SFU op due with no sfu_valid is refused.
void testSfuWrite() {
  for (int mode = 0; mode != 3; ++mode) {   // 0 clean, 1 sw-from-result, 2 no sfu_valid
    g_test = mode == 0 ? "sfu-write" : mode == 1 ? "sfu-write:sw-from-result" : "sfu-write:no-sfu-valid";
    Env e(mode == 1 ? "sw-from-result" : "");
    e.t = 40;
    const uint64_t a = 40, w = a + kSfuW, b = w - kLaneW;
    Issue sf = laneOp(9, 3, 4, 2);
    sf.oc.unit = Unit::Sfu;
    for (uint64_t c = a; c != w + 1; ++c) {
      In x = Env::idleIn();
      if (c == a) placeLane(x, sf);
      if (c == b) placeLane(x, laneOp(10, 5, 6, 3));
      if (c == w) {
        LaneRes r = laneRes(0xabcd0000u);
        r.sfu_result.fill(0x12345678u);
        if (mode != 2) r.sfu_valid.fill(1);
        x.lres = r;
      }
      e.step(x);
    }
    if (mode == 0) {
      EXPECT(e.gpr[9][0] == 0x12345678u && e.gpr[9][31] == 0x12345678u, "SW wrote %08x, not sfu_result",
             e.gpr[9][0]);
      EXPECT(e.gpr[10][0] == 0xabcd0000u && e.gpr[10][31] == 0xabcd0000u, "LW wrote %08x beside SW",
             e.gpr[10][0]);
      EXPECT(e.first(Ev::GprWrite, 9) == long(w) && e.first(Ev::GprWrite, 10) == long(w),
             "SW at %ld, LW at %ld, not both %llu", e.first(Ev::GprWrite, 9), e.first(Ev::GprWrite, 10),
             (unsigned long long)w);
      EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
    } else if (mode == 1) {
      CONTROL("sw-from-result", e.gpr[9][0] != 0x12345678u, "SW took sfu_result under sw-from-result");
    } else {
      CONTROL("sfu-valid-missing", e.failed("no sfu_valid"), "an SFU op due with no sfu_valid passed");
    }
  }
}

/// A narrow SFU op (RA rev 124, OA-15): the lane sends sfu_result already
/// steered, like result, and RCU writes it as it comes. A 16-bit op at
/// position 2 writes bytes 2-3 only (FULL_ROW 0); under FULL_ROW a 16-bit op
/// at position 0 writes the whole row, the lane's zeros above the width
/// with it. Controls: sw-resteer steers sfu_result a second time; under
/// FULL_ROW, bits outside the element are refused.
void testSfuNarrow() {
  for (int mode = 0; mode != 4; ++mode) {   // 0 pos 2, 1 full-row pos 0, 2 sw-resteer, 3 dirty above width
    const bool fr = mode == 1 || mode == 3;
    g_test = mode == 0 ? "sfu-narrow" : mode == 1 ? "sfu-narrow:full-row" : mode == 2 ? "sfu-narrow:sw-resteer"
                                                                                       : "sfu-narrow:dirty";
    Env e(mode == 2 ? "sw-resteer" : "", fr);
    e.t = 40;
    const unsigned pos = fr ? 0 : 2;
    const uint32_t before = e.gpr[9][0], sres = fr ? (mode == 3 ? 0x0001beefu : 0x0000beefu) : 0xbeef0000u;
    const uint64_t a = 40, w = a + kSfuW;
    Issue sf = laneOp(9, 3, 4, 2);
    sf.oc.unit = Unit::Sfu;
    sf.dst_w = 1;
    sf.dst_pos = pos;
    for (uint64_t c = a; c != w + 1; ++c) {
      In x = Env::idleIn();
      if (c == a) placeLane(x, sf);
      if (c == w) {
        LaneRes r = laneRes(0);
        r.sec_valid.fill(0);   // no lane op due: SW alone
        r.sfu_result.fill(sres);
        r.sfu_valid.fill(1);
        x.lres = r;
      }
      e.step(x);
    }
    const uint32_t want = fr ? sres : (before & 0x0000ffffu) | sres;
    if (mode < 2) {
      EXPECT(e.gpr[9][0] == want && e.gpr[9][31] == want, "row %08x, not %08x", e.gpr[9][0], want);
      EXPECT(e.fails.empty(), "%s", e.fails.empty() ? "" : e.fails[0].c_str());
    } else if (mode == 2) {
      CONTROL("sw-resteer", e.gpr[9][0] != want, "SW wrote %08x, steered twice", e.gpr[9][0]);
    } else {
      CONTROL("sfu-dirty-above-width", e.failed("outside its"), "bits above the width passed under FULL_ROW");
    }
  }
}

/// Idle: nothing in flight is idle; an op keeps it busy until its write.
void testIdle() {
  g_test = "idle";
  Env e;
  e.step();
  EXPECT(e.core.idle(), "not idle at rest");
  In x = Env::idleIn();
  x.iss[kSlotR] = movi(5, 1, 1);
  e.step(x);
  EXPECT(!e.core.idle(), "idle with a write pending");
  e.step();
  e.step();
  e.step();
  EXPECT(e.core.idle(), "not idle after the write");
}

} // namespace

/// V-63 on memops (RA-266): a memop's base lies in its footprint, as rcu_mem's
/// mem_operand_owned asserts. An 8-bit base in a one-pipe load passes; a
/// 32-bit one (banklose8's packing) is refused.
bool memOwnedFails(unsigned base_w) {
  Env e;
  e.t = 20;
  In in = Env::idleIn();
  Issue is;
  is.tag = 9;
  is.tid = 9;
  is.issue_mask = ~0u;
  is.src = {3, kZero, kZero};
  is.src_w = {base_w, 0, 0};
  is.foot = 0x1;
  is.lead.sec = 0x1;
  is.lead.src = 0x1;
  is.oc.unit = Unit::Mem;
  is.oc.mk = MemKind::Load;
  is.oc.reads = 1;
  is.oc.base_src = 0;
  in.iss[kSlotP0] = is;
  e.step(in);
  return e.failed("V-63");
}
void testMemOwned() {
  g_test = "mem-owned";
  EXPECT(!memOwnedFails(2), "an 8-bit base inside a one-pipe footprint was refused");
  CONTROL("mem-operand-owned", memOwnedFails(0), "a 32-bit base outside a one-pipe footprint passed");
}

/// A memop's address (RA rev 148, AR 356 (2)): launched at A + CCV_LAT_RCU_ADDR
/// - 1, so valid at A + CCV_LAT_RCU_ADDR, whatever the param says; base from
/// the operand read in A. addr-late launches it a cycle past the param and
/// must be refused here by name.
bool addrCycleOk(const char *brk, std::string &why) {
  Env e(brk);
  e.t = 20;
  In in = Env::idleIn();
  Issue is;
  is.tag = 9;
  is.tid = 9;
  is.issue_mask = ~0u;
  is.src = {3, kZero, kZero};
  is.oc.unit = Unit::Mem;
  is.oc.mk = MemKind::Load;
  is.oc.reads = 1;
  is.oc.base_src = 0;
  in.iss[kSlotP0] = is;
  const uint64_t a = e.t;
  long at = -1;
  Addr got;
  for (unsigned k = 0; k != kAddrLaunch + 4 && at < 0; ++k) {
    const uint64_t now = e.t;
    Out o = k == 0 ? e.step(in) : e.step();
    if (!o.addrs.empty()) { at = long(now - a); got = o.addrs[0]; }
  }
  if (at != long(kAddrLaunch)) {
    why = "address launched at A+" + std::to_string(at) + ", not A+" + std::to_string(kAddrLaunch) +
          " (CCV_LAT_RCU_ADDR " + std::to_string(ccv::prov::kLatRcuAddr) + ")";
    return false;
  }
  if (got.tag != 9 || got.slot != 0 || got.base[0] != e.gpr[3][0] || got.base[31] != e.gpr[3][31]) {
    why = "address payload wrong";
    return false;
  }
  return true;
}
void testAddrCycle() {
  g_test = "addr-cycle";
  std::string why;
  const bool ok = addrCycleOk("", why);
  EXPECT(ok, "%s", why.c_str());
  CONTROL("addr-late", !addrCycleOk("addr-late", why), "addr-late passed the address-cycle check");
}

/// The address slot (RA-268, RA-270; OA 724): the data register's lowest
/// pipe. A byte load into position 2 with a 32-bit base at position 0 has
/// footprint 0xF (OA 722) and issues on P0; its address goes out on P2.
/// addr-union-lead keeps the issue slot (the footprint's lowest) and must
/// be refused here by name.
bool addrSlotOk(const char *brk, std::string &why) {
  Env e(brk);
  e.t = 20;
  In in = Env::idleIn();
  Issue is;
  is.tag = 9;
  is.tid = 9;
  is.issue_mask = ~0u;
  is.src = {3, kZero, kZero};
  is.src_w = {0, 0, 0};
  is.dst = 5;
  is.dst_w = 2;
  is.dst_pos = 2;
  is.foot = 0xF;
  is.lead.sec = 0xF;
  is.lead.src = 0x1;
  is.oc.unit = Unit::Mem;
  is.oc.mk = MemKind::Load;
  is.oc.reads = 1;
  is.oc.base_src = 0;
  is.oc.gdst = true;
  in.iss[kSlotP0] = is;
  for (unsigned k = 1; k != 4; ++k) {
    in.iss[kSlotP0 + k] = Issue();
    in.iss[kSlotP0 + k]->cont = true;
    in.iss[kSlotP0 + k]->tag = is.tag;
    in.iss[kSlotP0 + k]->tid = is.tid;
  }
  long slot = -1;
  for (unsigned k = 0; k != kAddrLaunch + 4 && slot < 0; ++k) {
    Out o = k == 0 ? e.step(in) : e.step();
    if (!o.addrs.empty()) slot = long(o.addrs[0].slot);
  }
  if (e.failed("")) {
    why = "the load was refused";
    return false;
  }
  if (slot != 2) {
    why = "address on P" + std::to_string(slot) + ", not P2 (the data's lowest pipe)";
    return false;
  }
  return true;
}
void testAddrSlot() {
  g_test = "addr-slot";
  std::string why;
  const bool ok = addrSlotOk("", why);
  EXPECT(ok, "%s", why.c_str());
  CONTROL("addr-union-lead", !addrSlotOk("addr-union-lead", why), "addr-union-lead passed the address-slot check");
}

/// MA 653: a memop with no GPR data sends its address on P0, ctz(pipes),
/// on which MIU pairs it. A predicate load on an 8-bit base at position 2,
/// its footprint widened to all four pipes (OI), issues on P0 and sends on
/// P0; addr-nodata-base sends on the base's pipe, P2, and must be refused
/// here by name. foot set to the base's pipe alone (the footprint before
/// OI's widening, issued on P2): the model refuses it (checkIssues).
bool addrNoDataOk(const char *brk, unsigned foot, std::string &why) {
  Env e(brk);
  e.t = 20;
  In in = Env::idleIn();
  Issue is;
  is.tag = 9;
  is.tid = 9;
  is.issue_mask = ~0u;
  is.src = {3, kZero, kZero};
  is.src_w = {2, 0, 0};
  is.src_pos = {2, 0, 0};
  is.foot = foot;
  is.lead.sec = foot;
  is.lead.src = 0x1;
  is.oc.unit = Unit::Mem;
  is.oc.mk = MemKind::PredLoad;
  is.oc.reads = 1;
  is.oc.base_src = 0;
  const unsigned lo = unsigned(__builtin_ctz(foot));
  in.iss[kSlotP0 + lo] = is;
  for (unsigned k = lo + 1; k != 4; ++k) {
    if (!((foot >> k) & 1u)) continue;
    in.iss[kSlotP0 + k] = Issue();
    in.iss[kSlotP0 + k]->cont = true;
    in.iss[kSlotP0 + k]->tag = is.tag;
    in.iss[kSlotP0 + k]->tid = is.tid;
  }
  long slot = -1;
  for (unsigned k = 0; k != kAddrLaunch + 4 && slot < 0; ++k) {
    Out o = k == 0 ? e.step(in) : e.step();
    if (!o.addrs.empty()) slot = long(o.addrs[0].slot);
  }
  if (e.failed("MA 653")) {
    why = "refused: no P0 in its footprint";
    return false;
  }
  if (e.failed("")) {
    why = "the predicate load was refused";
    return false;
  }
  if (slot != 0) {
    why = "address on P" + std::to_string(slot) + ", not P0 (ctz(pipes))";
    return false;
  }
  return true;
}
void testAddrNoData() {
  g_test = "addr-nodata";
  std::string why;
  const bool ok = addrNoDataOk("", 0xF, why);
  EXPECT(ok, "%s", why.c_str());
  CONTROL("addr-nodata-base", !addrNoDataOk("addr-nodata-base", 0xF, why),
          "addr-nodata-base passed the no-data address-slot check");
  const bool narrow = addrNoDataOk("", 0x4, why);
  EXPECT(!narrow && why.rfind("refused: no P0", 0) == 0,
         "a no-data memop issued on P2 without P0: %s", narrow ? "accepted" : why.c_str());
}

int main(int argc, char **argv) {
  for (int i = 1; i < argc; ++i)
    if (!std::strcmp(argv[i], "-v")) g_verbose = true;
  testRTiming();
  testLaneTiming();
  testBypassWindow();
  testGuardForward();
  testV60();
  testLeadSecExact();
  testKillDrain();
  testKillLate("");
  testKillLate("late-keep");
  testDir1Stale("");
  testDir1Stale("dir1-keep");
  testKillDemoteCredits("");
  testKillDemoteCredits("dmk-off");
  testMigration("");
  testMigration("mig-row-order");
  testMigration("", true);
  testRestoreZero();
  testNarrowWrite();
  testNarrowLane();
  testSfuWrite();
  testSfuNarrow();
  testIdle();
  testAddrCycle();
  testMemOwned();
  testAddrSlot();
  testAddrNoData();
  std::printf("rcu-test: %s (%d failures)\n", g_fail ? "FAIL" : "PASS", g_fail);
  return g_fail ? 1 : 0;
}
