//===-- park_tb.cpp - dcu_park bench: one bank's response park -------------===//
//
// Drives one bank as dcu_bctl, dcu_rarb and dcu_bdat do (DCU tab rev 209;
// DI-142, DI-143, DI-144): a bank read at most every other cycle, issued
// only while the park's flopped count is under k (the cap); each read's
// carry at its D4 (D1 + 3) with dcu_rarb's lost bit, and at its D5 the CE
// bit of a load that needs its second answer; a go to the park when it
// wants and the bank has no read in the cycles the re-read needs, the
// re-read's access the cycle after the go and its carry at its own D4 and
// D5; and every cycle, at random, the bank's three pin checks (the fill
// victim pick's set, the store write's and the probe invalidate's set and
// way), often aimed at a parked entry or at the one being written.
// Checks every cycle against a value model of the park: want and the
// request's payload, the count, the old bit and the three pin answers.
// --seed n picks the stimulus. --cg <idle|medium|high> <vcd> runs one
// clock-gating scenario (tools/check-cg.py). --control <name> runs a
// control build against the normal model: pinbypass (CCV_CTL_PARK_PIN_BYPASS,
// an entry written in a check's cycle is not compared) and capce
// (CCV_CTL_PARK_CAP_IGNORES_CE, CE entries left out of the count); each must
// fail with mismatches.
//===----------------------------------------------------------------------===//
#include "Vdcu_park.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "ccv_params.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned K = ccv::prov::kDcuParkBank;
#ifdef PARK_NE
constexpr unsigned NE = PARK_NE;   // a trial build at other parameters
#else
constexpr unsigned NE = ccv::prov::kDcuParkBank + ccv::prov::kDcuParkInflight;
#endif
constexpr unsigned PW = ccv::prov::kDcuParkW;
constexpr unsigned RL = 5;   // D1 (the go's flop) + RL - 1 is the re-read's D5
constexpr unsigned AGMAX = 15;

struct Desc {
  uint32_t rid = 0, set = 0, way = 0;
  bool hit = false, own = false, miss = false;
  bool operator==(const Desc &o) const {
    return rid == o.rid && set == o.set && way == o.way && hit == o.hit && own == o.own && miss == o.miss;
  }
};

// The value model, cycle by cycle, of the park's next state from its state
// and this cycle's inputs.
struct Model {
  std::array<bool, NE> ev{}, ein{}, ece{};
  std::array<Desc, NE> eds{};
  std::array<unsigned, NE> eag{};
  bool want = false, qce = false, goq = false;
  unsigned wsel = 0;
  Desc q{};
  std::array<bool, RL> rpv{};
  std::array<unsigned, RL> rpi{};
  bool d5v = false, d5l = false;
  Desc d5ds{};
  unsigned cnt = 0;
  bool old = false;
  unsigned vpin = 0;
  bool spin = false, ppin = false;
  // coverage
  unsigned c_keep = 0, c_ce = 0, c_lost = 0, c_go = 0, c_pin = 0, c_win = 0, c_sat = 0, c_full = 0;

  struct In {
    bool cvl = false;   // the carry's lead, a cycle before cv
    bool cv = false, lost = false, ce = false, go = false;
    Desc c{};
    bool vck = false, sck = false, pck = false;
    uint32_t vset = 0, sset = 0, sway = 0, pset = 0, pway = 0;
  };

  void step(const In &in) {
    const bool rr5 = rpv[RL - 1];
    const unsigned i5 = rpi[RL - 1];
    const bool keep = rr5 && in.ce && !ece[i5];
    const bool a4 = d5v && d5l;
    const bool a5 = d5v && !d5l && !rr5 && in.ce;
    const bool alc = a4 || a5;
    unsigned aidx = 0;
    bool afree = false;
    for (unsigned e = NE; e-- > 0;)
      if (!ev[e]) {
        aidx = e;
        afree = true;
      }
    const bool take = goq;   // the go's flop: the re-read's D1
    const bool gx = in.go || goq;
    // The pins, from the state and the entry being written now.
    unsigned nvpin = 0;
    bool nspin = false, nppin = false;
    for (unsigned e = 0; e != NE; ++e) {
      if (!ev[e]) continue;
      if (in.vck && eds[e].set == in.vset) nvpin |= 1u << eds[e].way;
      nspin |= in.sck && eds[e].set == in.sset && eds[e].way == in.sway;
      nppin |= in.pck && eds[e].set == in.pset && eds[e].way == in.pway;
    }
    if (alc) {
      const Desc &a = d5ds;
      bool hit = false;
      if (in.vck && a.set == in.vset) nvpin |= 1u << a.way, hit = true;
      if (in.sck && a.set == in.sset && a.way == in.sway) nspin = true, hit = true;
      if (in.pck && a.set == in.pset && a.way == in.pway) nppin = true, hit = true;
      c_win += hit;
    }
    c_pin += nvpin != 0 || nspin || nppin;
    // The count and the old bit, from the state.
    unsigned ncnt = 0;
    bool nold = false;
    for (unsigned e = 0; e != NE; ++e) {
      ncnt += ev[e];
      nold = nold || (ev[e] && !ein[e] && eag[e] >= PW);
    }
    // The pick, from the state.
    bool pany = false;
    unsigned psel = 0, page = 0;
    for (unsigned e = 0; e != NE; ++e)
      if (ev[e] && !ein[e] && !(gx && wsel == e) && (!pany || eag[e] > page)) {
        psel = e;
        pany = true;
        page = eag[e];
      }
    // Next state.
    Model n = *this;
    n.d5v = in.cv;
    if (in.cv) {
      n.d5l = in.lost;
      n.d5ds = in.c;
    }
    for (unsigned e = 0; e != NE; ++e) {
      if (alc && afree && aidx == e) {
        n.ev[e] = true;
        n.ein[e] = false;
        n.ece[e] = a5;
        n.eds[e] = d5ds;
      } else if (rr5 && i5 == e) {
        n.ev[e] = keep;
        n.ein[e] = false;
        n.ece[e] = keep;
      } else if (take && wsel == e) {
        n.ein[e] = true;
      }
    }
    bool anyv = alc;
    for (unsigned e = 0; e != NE; ++e) anyv = anyv || ev[e];
    if (anyv)
      for (unsigned e = 0; e != NE; ++e) {
        if (alc && afree && aidx == e) n.eag[e] = 5;
        else if (keep && i5 == e) n.eag[e] = 5;
        else if (eag[e] != AGMAX) n.eag[e] = eag[e] + 1;
        else c_sat += ev[e];
      }
    n.goq = in.go;
    if (in.go || take || !want) n.want = pany;
    if ((!want && pany) || take) {
      n.wsel = psel;
      n.q = eds[psel];
      n.qce = ece[psel];
    }
    {
      n.rpv[1] = take;
      for (unsigned s = 2; s != RL; ++s) n.rpv[s] = rpv[s - 1];
      n.rpi[1] = wsel;
      for (unsigned s = 2; s != RL; ++s) n.rpi[s] = rpi[s - 1];
    }
    n.cnt = ncnt;
    n.old = nold;
    n.vpin = nvpin;
    n.spin = nspin;
    n.ppin = nppin;
    c_keep += keep;
    c_ce += a5;
    c_lost += a4;
    c_go += take;
    c_full += ncnt == NE;
    n.c_keep = c_keep, n.c_ce = c_ce, n.c_lost = c_lost, n.c_go = c_go, n.c_pin = c_pin,
    n.c_win = c_win, n.c_sat = c_sat, n.c_full = c_full;
    *this = n;
  }
};

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_park> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_park>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(t);
    t += 5;
  }
  void edge() {
    dut->dcu_core_clk = 0;
    eval();
    dut->dcu_core_clk = 1;
    eval();
    ++cyc;
  }
  void drive(const Model::In &in) {
    dut->cv_cc05h = in.cvl;
    dut->crid_cc06h = in.c.rid;
    dut->cset_cc06h = in.c.set;
    dut->cway_cc06h = in.c.way;
    dut->chit_cc06h = in.c.hit;
    dut->cown_cc06h = in.c.own;
    dut->cmiss_cc06h = in.c.miss;
    dut->lost_cc06h = in.lost;
    dut->ce_cc07h = in.ce;
    dut->go_cc07h = in.go;
    dut->vck_cc07h = in.vck;
    dut->vset_cc07h = in.vset;
    dut->sck_cc07h = in.sck;
    dut->sset_cc07h = in.sset;
    dut->sway_cc07h = in.sway;
    dut->pck_cc07h = in.pck;
    dut->pset_cc07h = in.pset;
    dut->pway_cc07h = in.pway;
  }
  void reset() {
    dut->rst_n = 0;
    drive(Model::In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "park: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void step(const Model::In &in) {
    drive(in);
    edge();
    m.step(in);
    checked += 6;
    if (bool(dut->want_cc08h) != m.want) fail("want differs");
    if (m.want) {
      ++checked;
      Desc g;
      g.rid = dut->qrid_cc08h;
      g.set = dut->qset_cc08h;
      g.way = dut->qway_cc08h;
      g.hit = dut->qhit_cc08h;
      g.own = dut->qown_cc08h;
      g.miss = dut->qmiss_cc08h;
      if (!(g == m.q) || bool(dut->qce_cc08h) != m.qce) {
        char w[160];
        std::snprintf(w, sizeof w, "request payload differs: rid %u set %u way %u ce %d, model rid %u set %u way %u ce %d",
                      g.rid, g.set, g.way, int(dut->qce_cc08h), m.q.rid, m.q.set, m.q.way, int(m.qce));
        fail(w);
      }
    }
    if (dut->cnt_cc08h != m.cnt) fail("count differs");
    if (bool(dut->old_cc08h) != m.old) fail("old bit differs");
    if (dut->vpin_cc08h != m.vpin) fail("victim pin mask differs");
    if (bool(dut->spin_cc08h) != m.spin) fail("store pin differs");
    if (bool(dut->ppin_cc08h) != m.ppin) fail("probe pin differs");
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  Desc desc() {
    Desc d;
    d.rid = unsigned(r()) & 63;
    d.set = below(8);   // few sets, so the pins meet
    d.way = below(8);
    d.hit = r() & 1;
    d.own = r() & 1;
    d.miss = r() & 1;
    return d;
  }
};

int run(const std::string &scenario, const char *vcd, const char *ctl, uint64_t seed) {
  Bench b(vcd);
  Gen g(0xa4c0 + seed);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : 4000;
  // The bank's reads in flight: issue cycle, re-read or not, its descriptor.
  struct Rd { uint64_t at; bool rr; Desc d; };
  std::deque<Rd> rds;
  uint64_t last_read = 0;
  bool have_read = false;
  for (unsigned i = 0; i < n; ++i) {
    const uint64_t now = i;
    // How busy: idle none; medium a read on about a third of the cycles;
    // high as many as the cadence takes; random, phases of both.
    const unsigned p = scenario == "idle"     ? 0
                       : scenario == "medium" ? 30
                       : scenario == "high"   ? 95
                                              : ((i / 500) % 2 ? 90 : 35);
    const unsigned plost = rnd ? ((i / 1500) % 3 == 0 ? 70 : 25) : 40;
    Model::In in;
    // A read's D4 and D5 this cycle.
    for (const Rd &r : rds) {
      if (now == r.at + 2) in.cvl = true;
      if (now == r.at + 3) {
        in.cv = true;
        in.c = r.d;
        in.lost = !r.rr && g.below(100) < plost;
      }
      if (now == r.at + 4) in.ce = g.below(100) < (rnd ? 20 : 10);
    }
    while (!rds.empty() && rds.front().at + 4 < now) rds.pop_front();
    // The bank may read at now + 1 if its last read was 2 or more before.
    const bool free1 = !have_read || now + 1 >= last_read + 2;
    // A go: a re-read at now + 1, the park's oldest.
    if (b.m.want && free1 && g.below(100) < (p ? 60 : 0)) {
      in.go = true;
      rds.push_back({now + 1, true, b.m.q});
      last_read = now + 1;
      have_read = true;
    } else if (free1 && b.m.cnt < K && g.below(100) < p) {
      rds.push_back({now + 1, false, g.desc()});
      last_read = now + 1;
      have_read = true;
    }
    // The checks: aimed at a parked entry, at the one being written (its
    // D5 copy), or anywhere.
    auto aim = [&](uint32_t &set, uint32_t *way) {
      const unsigned w = g.below(3);
      if (w == 0 && b.m.d5v) {
        set = b.m.d5ds.set;
        if (way) *way = b.m.d5ds.way;
        return;
      }
      for (unsigned e = 0; e != NE && w == 1; ++e)
        if (b.m.ev[e] && g.below(2)) {
          set = b.m.eds[e].set;
          if (way) *way = b.m.eds[e].way;
          return;
        }
      set = g.below(8);
      if (way) *way = g.below(8);
    };
    if (p && g.below(100) < 30) { in.vck = true; aim(in.vset, nullptr); }
    if (p && g.below(100) < 30) { in.sck = true; aim(in.sset, &in.sway); }
    if (p && g.below(100) < 30) { in.pck = true; aim(in.pset, &in.pway); }
    b.step(in);
  }
  const Model &m = b.m;
  if (rnd && (!m.c_keep || !m.c_ce || !m.c_lost || !m.c_go || !m.c_pin || !m.c_win || !m.c_sat ||
              !m.c_full)) {
    std::fprintf(stderr,
                 "park: coverage: keeps %u, CE entries %u, lost entries %u, gos %u, pins %u, "
                 "write-in pins %u, saturated ages %u, full (%u) %u\n",
                 m.c_keep, m.c_ce, m.c_lost, m.c_go, m.c_pin, m.c_win, m.c_sat, NE, m.c_full);
    ++b.fails;
  }
  const std::string tag = ctl ? std::string(" control ") + ctl + ":" : std::string(":");
  std::printf("park%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  const char *ctl = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i < argc; ++i) {
    if (!std::strcmp(argv[i], "--control") && i + 1 < argc) ctl = argv[++i];
    else if (!std::strcmp(argv[i], "--seed") && i + 1 < argc) seed = std::strtoull(argv[++i], nullptr, 10);
    else if (!std::strcmp(argv[i], "--cg") && i + 2 < argc) {
      scenario = argv[++i];
      vcd = argv[++i];
    }
  }
  return run(scenario, vcd, ctl, seed);
}
