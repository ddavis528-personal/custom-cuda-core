//===-- mon_tb.cpp - dcu_mon bench: the MWAIT monitor (PF-64) --------------===//
//
// Drives dcu_mon as DCU does: an arm's lead a cycle ahead of its lookup's
// result (hit, set, way, warp), the 8 banks' writes and the probe port's,
// each naming a line from a small pool so that writes meet armed lines
// often, and RAU's clears. A value model of the table (valid, trig, set,
// way a warp), the arm's flops and the wake is stepped with the same
// inputs, and every cycle the wake (valid, and its id when valid) is
// checked against it. The model's rules are the spec's (dcu_mon.sv's
// header): an arm writes its entry a cycle after its result, with trig on
// a miss or a write to its line at either cycle; a write to an armed line
// sets trig a cycle on; the first triggered entry, not one being armed,
// wakes from flops a cycle on and is freed; a clear wins over all of it
// and drops an arm in flight.
// Coverage (random mode): wakes; one from the probe port alone; one from a
// miss; an arm raced by a write at its result's cycle and at the next; a
// clear taking a pick; a clear dropping an arm in flight; a re-arm.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and nothing armed; medium an arm about
// one cycle in eight, each port writing one in sixteen; high an arm one in
// two, each port writing one in three.
// --control noprb labels the control build (CCV_CTL_MON_NO_PRB: the probe
// port's compare dropped), which must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_mon.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned kNE = 32, kNB = 8, kNW = kNB + 1, kWS = 9, kWW = 3;

int g_argc;
char **g_argv;

struct In {
  bool al = false, ahit = false;
  unsigned aset = 0, away = 0, awarp = 0;
  bool wv[kNW] = {};
  unsigned wset[kNW] = {}, wway[kNW] = {};
  uint32_t clr = 0;
};

// The value model: the same state as the RTL's, stepped by the spec's rules.
struct Model {
  bool am = false;
  bool ap = false, ahit = false, r0 = false, ak = false;
  uint32_t cq = 0;   // the clear's entry flop: the port a cycle late
  unsigned aset = 0, away = 0, awarp = 0;
  bool v[kNE] = {}, t[kNE] = {}, tprb[kNE] = {};
  unsigned eset[kNE] = {}, eway[kNE] = {};
  bool mwv = false;
  unsigned mwid = 0;
  // Coverage events of the last step.
  bool ev_kill = false, ev_clr_pick = false, ev_r0 = false, ev_r1 = false, ev_miss = false, ev_rearm = false;
  bool ev_prb_wake = false;

  static bool match(const In &x, unsigned k, unsigned set, unsigned way) {
    return x.wv[k] && x.wset[k] == set && x.wway[k] == way;
  }
  void step(const In &x) {
    ev_kill = ev_clr_pick = ev_r0 = ev_r1 = ev_miss = ev_rearm = ev_prb_wake = false;
    const uint32_t clr = cq;
    bool cq_en = cq || am || ap;
    for (unsigned i = 0; i < kNE; ++i) cq_en |= v[i];
    bool r0n = false;
    for (unsigned k = 0; k < kNW; ++k) r0n |= match(x, k, x.aset, x.away);
    const bool akn = (clr >> x.awarp) & 1;
    bool r1 = false;
    for (unsigned k = 0; k < kNW; ++k) r1 |= match(x, k, aset, away);
    const bool at = !ahit || r0 || r1;
    bool hit[kNE] = {}, hprb[kNE] = {};
    for (unsigned i = 0; i < kNE; ++i) {
      bool h = false;
      for (unsigned k = 0; k < kNB; ++k) h |= match(x, k, eset[i], eway[i]);
      hprb[i] = v[i] && !h && match(x, kNB, eset[i], eway[i]);
      hit[i] = v[i] && (h || match(x, kNB, eset[i], eway[i]));
    }
    int pk = -1;
    for (unsigned i = 0; i < kNE && pk < 0; ++i)
      if (t[i] && v[i] && !(ap && awarp == i)) pk = int(i);
    const bool fire = pk >= 0 && !((clr >> pk) & 1);
    ev_clr_pick = pk >= 0 && !fire;
    ev_prb_wake = fire && tprb[pk];
    bool vn[kNE], tn[kNE], tpn[kNE];
    for (unsigned i = 0; i < kNE; ++i) {
      if (((clr >> i) & 1) || int(i) == pk) {
        vn[i] = tn[i] = tpn[i] = false;
      } else if (ap && awarp == i) {
        ev_kill |= ak;
        ev_rearm |= v[i] && !ak;
        ev_r0 |= !ak && ahit && r0;
        ev_r1 |= !ak && ahit && r1;
        ev_miss |= !ak && !ahit;
        vn[i] = !ak;
        tn[i] = !ak && at;
        tpn[i] = false;
      } else {
        vn[i] = v[i];
        tn[i] = t[i] || hit[i];
        tpn[i] = t[i] ? tprb[i] : hprb[i];
      }
    }
    if (ap) {
      eset[awarp] = aset;
      eway[awarp] = away;
    }
    for (unsigned i = 0; i < kNE; ++i) {
      v[i] = vn[i];
      t[i] = tn[i];
      tprb[i] = tpn[i];
    }
    mwv = fire;
    if (fire) mwid = unsigned(pk);
    if (am || ap) {
      ap = am;
      ahit = x.ahit;
      r0 = r0n;
      ak = akn;
      aset = x.aset;
      away = x.away;
      awarp = x.awarp;
    }
    am = x.al;
    if (cq_en) cq = x.clr;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_mon> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_mon>(ctx.get());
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
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "mon: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void drive(const In &x) {
    dut->al_cc01h = x.al;
    dut->ahit_cc02h = x.ahit;
    dut->aset_cc02h = x.aset;
    dut->away_cc02h = x.away;
    dut->awarp_cc02h = x.awarp;
    unsigned wv = 0;
    uint64_t ww = 0;
    for (unsigned k = 0; k < kNW; ++k) {
      wv |= unsigned(x.wv[k]) << k;
      ww |= uint64_t(x.wway[k]) << (k * kWW);
    }
    dut->wv_cc02h = wv;
    // wset is 81 bits: Verilator's wide word array.
    for (unsigned w = 0; w < 3; ++w) dut->wset_cc02h[w] = 0;
    for (unsigned k = 0; k < kNW; ++k)
      for (unsigned b = 0; b < kWS; ++b)
        if ((x.wset[k] >> b) & 1) {
          const unsigned bit = k * kWS + b;
          dut->wset_cc02h[bit / 32] |= 1u << (bit % 32);
        }
    dut->wway_cc02h = uint32_t(ww);
    dut->clr_cc02h = x.clr;
  }
  void reset() {
    drive(In{});
    dut->rst_n = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t s) : r(s) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  const bool rnd = scenario.empty();
  Bench b(vcd);
  Gen g(seed);
  Model m;
  b.reset();
  // Arm and write rates, per thousand; a clear's per ten thousand.
  const unsigned arm = scenario == "idle" ? 0 : scenario == "medium" ? 125 : scenario == "high" ? 500 : 250;
  const unsigned wr = scenario == "idle" ? 0 : scenario == "medium" ? 62 : scenario == "high" ? 333 : 40;
  const unsigned cl = scenario == "idle" ? 0 : scenario == "medium" ? 20 : scenario == "high" ? 100 : 150;
  unsigned cov_wake = 0, cov_prb = 0, cov_miss = 0, cov_r0 = 0, cov_r1 = 0, cov_clr_pick = 0, cov_kill = 0,
           cov_rearm = 0;
  // A line of the pool: set's high bits 0..1 over the bank, way 0..1.
  auto line = [&](unsigned bank, unsigned &set, unsigned &way) {
    set = (g.below(2) << 3) | bank;
    way = g.below(2);
  };
  const unsigned n = rnd ? 100000 : 4000;
  bool lead = false;
  In px{};
  for (uint64_t c = 0; c < n; ++c) {
    In x;
    // The arm's result, if its lead came last cycle; junk otherwise.
    if (lead) {
      x.ahit = g.below(100) < 85;
      line(g.below(kNB), x.aset, x.away);
      x.awarp = g.below(4) ? g.below(6) : g.below(kNE);
    } else if (rnd) {
      x.ahit = g.below(2);
      x.aset = g.below(1u << kWS);
      x.away = g.below(8);
      x.awarp = g.below(kNE);
    } else {
      // A scenario holds the result where its flops left it (CG-3's input
      // activity: idle < medium < high); the random run drives junk.
      x.ahit = px.ahit;
      x.aset = px.aset;
      x.away = px.away;
      x.awarp = px.awarp;
    }
    x.al = arm && g.below(1000) < arm;
    lead = x.al;
    for (unsigned k = 0; k < kNW; ++k) {
      x.wv[k] = wr && g.below(1000) < wr;
      if (x.wv[k])
        line(k < kNB ? k : g.below(kNB), x.wset[k], x.wway[k]);
      else if (rnd) {
        x.wset[k] = g.below(1u << kWS);
        x.wway[k] = g.below(8);
      } else {
        x.wset[k] = px.wset[k];
        x.wway[k] = px.wway[k];
      }
    }
    if (cl && g.below(10000) < cl) x.clr = 1u << (g.below(4) ? g.below(6) : g.below(kNE));
    b.drive(x);
    px = x;
    b.edge();
    m.step(x);
    cov_wake += m.mwv;
    cov_prb += m.ev_prb_wake;
    cov_miss += m.ev_miss;
    cov_r0 += m.ev_r0;
    cov_r1 += m.ev_r1;
    cov_clr_pick += m.ev_clr_pick;
    cov_kill += m.ev_kill;
    cov_rearm += m.ev_rearm;
    ++b.checked;
    const bool dv = b.dut->mwv_cc04h;
    if (dv != m.mwv)
      b.fail(m.mwv ? "no wake where warp " + std::to_string(m.mwid) + " wakes" : "a wake where none is due");
    else if (dv && b.dut->mwid_cc04h != m.mwid)
      b.fail("woke warp " + std::to_string(b.dut->mwid_cc04h) + ", not " + std::to_string(m.mwid));
  }
  if (rnd && (!cov_wake || !cov_prb || !cov_miss || !cov_r0 || !cov_r1 || !cov_clr_pick || !cov_kill || !cov_rearm)) {
    std::fprintf(stderr,
                 "mon: coverage: wakes %u, probe alone %u, miss %u, race at the result %u, race a cycle on %u, "
                 "clear takes a pick %u, clear drops an arm %u, re-arm %u\n",
                 cov_wake, cov_prb, cov_miss, cov_r0, cov_r1, cov_clr_pick, cov_kill, cov_rearm);
    ++b.fails;
  }
  std::printf("mon%s %s: %llu cycles, %u values checked, %u wakes, %u mismatches: %s\n",
              ctl.empty() ? ":" : (" control " + ctl + ":").c_str(), rnd ? "random" : scenario.c_str(),
              (unsigned long long)b.cyc, b.checked, cov_wake, b.fails, b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "noprb") {
        std::fprintf(stderr, "mon: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "mon: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
