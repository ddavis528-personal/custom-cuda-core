//===-- pf_tin_tb.cpp - dcu_pf_tin bench: the prefetcher's train intake ---===//
//
// Drives the eight banks' train events as the DCU does: a bank's valid in
// 05, its kind (use, late) and line in 06, with noise on the payload wires
// in every cycle that carries none (random mode), which the module must
// not keep; and clr (a configuration write) now and then. Checks, every
// cycle, the lead ol (a slot held) and the event picked into the stream
// table (ov, and beside it ouse, olate, ola) against a value model of the intake: one slot a bank, an
// event dropped while its bank's slot is held, a round-robin pick of one
// a cycle from the bank after the last one picked (the DCU model's
// CCV_DCU_PF_TRAIN_FIFO=0 form, DI-205).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no event; medium an event in about
// a third of the cycles; high several banks' events nearly every cycle.
// --control fixed models a fixed-priority pick (lowest bank first); it must
// fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_pf_tin.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdlib>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned kBanks = 8, kWla = 41;
constexpr uint64_t kLaMask = (uint64_t(1) << kWla) - 1;

struct Ev {
  bool use = false, late = false;
  uint64_t la = 0;
};

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_pf_tin> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_drop = 0, cov_clr = 0, cov_multi = 0, cov_wrap = 0, cov_late = 0;
  unsigned cov_bank[kBanks] = {};
  bool fixed = false;
  // The value model.
  bool tvq[kBanks] = {}, sv[kBanks] = {};
  Ev slot[kBanks];
  unsigned rr = 0;
  bool ov = false;
  Ev out;

  Bench(const char *vcd_path, bool ctl) : fixed(ctl) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_pf_tin>(ctx.get());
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
  void setLa(unsigned b, uint64_t la) {
    for (unsigned i = 0; i < kWla; ++i) {
      const unsigned bit = b * kWla + i;
      const uint32_t m = 1u << (bit % 32);
      if ((la >> i) & 1) dut->tla_cc06h[bit / 32] |= m;
      else dut->tla_cc06h[bit / 32] &= ~m;
    }
  }
  void reset() {
    dut->rst_n = 0;
    dut->tv_cc05h = 0;
    dut->clr_cc06h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "pf_tin: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  // One cycle: the valids tv, each bank's payload wires w, clr; the edge;
  // then the checks of what it captured.
  void step(unsigned tv, const Ev *w, bool clr) {
    dut->tv_cc05h = tv;
    unsigned use = 0, late = 0;
    for (unsigned b = 0; b < kBanks; ++b) {
      use |= unsigned(w[b].use) << b;
      late |= unsigned(w[b].late) << b;
      setLa(b, w[b].la);
    }
    dut->tuse_cc06h = use;
    dut->tlate_cc06h = late;
    dut->clr_cc06h = clr;
    edge();
    // The model, from the state before the edge.
    bool cap[kBanks];
    unsigned held = 0;
    for (unsigned b = 0; b < kBanks; ++b) {
      cap[b] = tvq[b] && !sv[b];
      cov_drop += tvq[b] && sv[b];
      held += sv[b];
    }
    cov_multi += held > 1;
    cov_clr += clr && held;
    int pb = -1;
    for (unsigned k = 1; k <= kBanks && pb < 0; ++k) {
      const unsigned b = fixed ? k - 1 : (rr + k) % kBanks;
      if (sv[b]) pb = int(b);
    }
    const bool nov = pb >= 0 && !clr;
    Ev nout = out;
    if (pb >= 0) {
      nout = slot[pb];
      cov_wrap += unsigned(pb) < rr;
      ++cov_bank[pb];
      rr = unsigned(pb);
    }
    for (unsigned b = 0; b < kBanks; ++b) {
      if (clr) sv[b] = false;
      else sv[b] = (sv[b] && int(b) != pb) || cap[b];
      if (cap[b]) slot[b] = w[b];
      tvq[b] = (tv >> b) & 1;
    }
    ov = nov;
    out = nout;
    bool anyh = false;
    for (unsigned k = 0; k < kBanks; ++k) anyh |= sv[k];
    ++checked;
    if (bool(dut->ol_cc06h) != anyh) fail("ol_cc06h differs");
    if (bool(dut->ov_cc07h) != ov) fail("ov_cc07h differs");
    if (ov) {
      checked += 3;
      cov_late += out.use && out.late;
      if (bool(dut->ouse_cc07h) != out.use) fail("ouse_cc07h differs");
      if (bool(dut->olate_cc07h) != out.late) fail("olate_cc07h differs");
      if ((uint64_t(dut->ola_cc07h) & kLaMask) != out.la) fail("ola_cc07h differs");
    }
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  Ev ev() {
    Ev e;
    e.use = below(3) == 0;
    e.late = e.use && below(3) == 0;
    e.la = r() & kLaMask;
    return e;
  }
};

int run(const std::string &scenario, const char *vcd, bool ctl, uint64_t seed) {
  Bench b(vcd, ctl);
  Gen g(0x9f0 + seed);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  Ev w[kBanks], next[kBanks];
  unsigned pend = 0;   // last cycle's valids: their payloads go on the wire now
  for (unsigned i = 0; i < n; ++i) {
    unsigned tv = 0;
    for (unsigned k = 0; k < kBanks; ++k) {
      const bool v = scenario == "idle"     ? false
                     : scenario == "medium" ? (i % 3 == 0 && g.below(8) == 0)
                     : scenario == "high"   ? g.below(4) == 0
                                            : (i / 256) % 2 ? g.below(3) == 0 : g.below(24) == 0;
      tv |= unsigned(v) << k;
    }
    for (unsigned k = 0; k < kBanks; ++k) {
      if ((pend >> k) & 1) w[k] = next[k];
      else if (rnd && g.below(2)) w[k] = g.ev();
      if ((tv >> k) & 1) next[k] = g.ev();
    }
    const bool clr = rnd && g.below(500) == 0;
    pend = tv;
    b.step(tv, w, clr);
  }
  bool all = true;
  for (unsigned k = 0; k < kBanks; ++k) all &= b.cov_bank[k] != 0;
  if (rnd && (!b.cov_drop || !b.cov_clr || !b.cov_multi || !b.cov_wrap || !b.cov_late || !all)) {
    std::fprintf(stderr, "pf_tin: coverage: drops %u, clr while held %u, several held %u, wraps %u, late uses %u, every bank %d\n",
                 b.cov_drop, b.cov_clr, b.cov_multi, b.cov_wrap, b.cov_late, int(all));
    ++b.fails;
  }
  if (rnd) std::printf("pf_tin: bins: drops %u, clr while held %u, several held %u\n", b.cov_drop, b.cov_clr, b.cov_multi);
  std::printf("pf_tin%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl ? " control fixed:" : ":", rnd ? "random" : scenario.c_str(),
              (unsigned long long)b.cyc, b.checked, b.fails, b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  bool ctl = false;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "fixed")) ctl = true;
      else {
        std::fprintf(stderr, "pf_tin: unknown control %s\n", argv[i + 1]);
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
        std::fprintf(stderr, "pf_tin: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
