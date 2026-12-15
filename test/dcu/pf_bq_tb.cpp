//===-- pf_bq_tb.cpp - dcu_pf_bq bench: the prefetcher's bank queues ------===//
//
// Drives the sequencer's candidates as dcu_pf will: a valid (lead) in 12,
// the line and bank in 13, with noise on the payload wires in every cycle
// that carries none (random mode), which the module must not keep; lines
// from a small pool, so a candidate is often already queued; dcu_bctl's
// pops, each of a head shown the cycle before and never in two cycles
// running; and clr now and then. Checks, every cycle, each bank's head
// (hv, and hla beside it) and the full-drop pulse against a value model of
// the queues: four lines a bank in order, a queued line dropped silently, a
// full bank's candidate dropped and counted (Pf::pushBank).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no candidate; medium a candidate
// in about a third of the cycles and slow pops; high a candidate every
// cycle and pops as fast as the protocol allows.
// --control nodup models no duplicate check; it must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_pf_bq.h"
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

constexpr unsigned kBanks = 8, kQ = 4, kWla = 41;
constexpr uint64_t kLaMask = (uint64_t(1) << kWla) - 1;

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_pf_bq> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_dup = 0, cov_full = 0, cov_clr = 0, cov_pop_push = 0, cov_wrap = 0, cov_pops = 0;
  bool nodup = false;
  // The value model's state.
  bool clq = false, avq = false, clrq = false, dropq = false;
  unsigned pkq = 0, abk = 0;
  uint64_t ala = 0;
  uint64_t e[kBanks][kQ] = {};
  bool v[kBanks][kQ] = {};
  unsigned wp[kBanks] = {}, rp[kBanks] = {};
  // The heads shown (the model's), and last cycle's pops.
  bool hv[kBanks] = {};
  unsigned dhv = 0, dhvp = 0;   // the module's heads, this cycle and the cycle before (the pops follow them)
  uint64_t hla[kBanks] = {};
  unsigned last_pop = 0;

  Bench(const char *vcd_path, bool ctl) : nodup(ctl) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_pf_bq>(ctx.get());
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
  uint64_t dutHla(unsigned b) const {
    uint64_t la = 0;
    for (unsigned i = 0; i < kWla; ++i) {
      const unsigned bit = b * kWla + i;
      la |= uint64_t((dut->hla_cc14h[bit / 32] >> (bit % 32)) & 1) << i;
    }
    return la;
  }
  void reset() {
    dut->rst_n = 0;
    dut->cl_cc12h = 0;
    dut->clr_cc13h = 0;
    dut->pop_cc13h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what, unsigned b = ~0u) {
    if (++fails <= 20) {
      if (b == ~0u) std::fprintf(stderr, "pf_bq: cycle %llu: %s\n", (unsigned long long)cyc, what);
      else std::fprintf(stderr, "pf_bq: cycle %llu: bank %u: %s\n", (unsigned long long)cyc, b, what);
    }
  }
  // One cycle: the lead cl, the payload wires (la, bk), clr and the pops;
  // the edge; then the checks of the heads and the drop.
  void step(bool cl, uint64_t la, unsigned bk, bool clr, unsigned pop) {
    dut->cl_cc12h = cl;
    dut->cla_cc13h = la;
    dut->cbk_cc13h = bk;
    dut->clr_cc13h = clr;
    dut->pop_cc13h = pop;
    edge();
    // The model's edge, from the state before it.
    bool dup = false, full = false;
    if (avq) {
      full = v[abk][0] && v[abk][1] && v[abk][2] && v[abk][3];
      for (unsigned k = 0; k < kQ; ++k) dup |= !nodup && v[abk][k] && e[abk][k] == ala;
      cov_dup += dup;
      cov_full += full;
    }
    const bool push = avq && !dup && !full;
    for (unsigned b = 0; b < kBanks; ++b) {
      const bool pk = (pkq >> b) & 1;
      const bool ab = avq && abk == b;
      cov_pop_push += pk && ab;
      if (ab && !full) e[b][wp[b]] = ala;
      if (clrq) {
        for (unsigned k = 0; k < kQ; ++k) v[b][k] = false;
        wp[b] = rp[b] = 0;
        continue;
      }
      if (pk) {
        v[b][rp[b]] = false;
        cov_wrap += rp[b] == kQ - 1;
        rp[b] = (rp[b] + 1) % kQ;
      }
      if (ab && push) {
        v[b][wp[b]] = true;
        wp[b] = (wp[b] + 1) % kQ;
      }
    }
    dropq = avq && full;
    for (unsigned b = 0; b < kBanks; ++b) {
      bool any = false;
      for (unsigned k = 0; k < kQ; ++k) any |= v[b][k];
      cov_clr += clr && any;
    }
    avq = clq && !clr;
    pkq = clrq ? 0 : pop;   // a pop of a head the clr is emptying is dropped
    clrq = clr;
    if (clq) ala = la, abk = bk;
    clq = cl;
    last_pop = pop;
    cov_pops += __builtin_popcount(pop);
    // The heads after the edge.
    dhvp = dhv;
    dhv = dut->hv_cc14h;
    for (unsigned b = 0; b < kBanks; ++b) {
      hv[b] = !clrq && !((pkq >> b) & 1) && v[b][rp[b]];
      hla[b] = e[b][rp[b]];
      ++checked;
      if (bool((dut->hv_cc14h >> b) & 1) != hv[b]) fail("hv_cc14h differs", b);
      if (hv[b]) {
        ++checked;
        if (dutHla(b) != hla[b]) fail("hla_cc14h differs", b);
      }
    }
    ++checked;
    if (bool(dut->drop_cc15h) != dropq) fail("drop_cc15h differs");
  }
};

struct Gen {
  std::mt19937_64 r;
  uint64_t pool[24];
  explicit Gen(uint64_t seed) : r(seed) {
    for (auto &p : pool) p = r() & kLaMask;
  }
  unsigned below(unsigned n) { return unsigned(r() % n); }
};

int run(const std::string &scenario, const char *vcd, bool ctl, uint64_t seed) {
  Bench b(vcd, ctl);
  Gen g(0xb90 + seed);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  bool pend = false;   // last cycle's lead: its payload goes on the wire now
  for (unsigned i = 0; i < n; ++i) {
    const bool cl = scenario == "idle"     ? false
                    : scenario == "medium" ? g.below(3) == 0
                    : scenario == "high"   ? true
                                           : (i / 512) % 2 ? g.below(4) != 0 : g.below(5) == 0;
    uint64_t la = 0;
    unsigned bk = 0;
    if (pend || (rnd && g.below(2))) {
      // A candidate's line: from the pool (often queued already) or new.
      la = rnd && g.below(3) ? g.pool[g.below(24)] : g.r() & kLaMask;
      bk = scenario == "high" ? g.below(kBanks) : g.below(3) ? unsigned(la % kBanks) : g.below(kBanks);
    }
    // dcu_bctl's pops (from its flops): a head shown last cycle, not popped
    // last cycle.
    const unsigned rate = scenario == "high" ? 1 : scenario == "medium" ? 6 : (i / 700) % 2 ? 2 : 9;
    unsigned pop = 0;
    for (unsigned k = 0; k < kBanks; ++k)
      if (((b.dhvp >> k) & 1) && !((b.last_pop >> k) & 1) && g.below(rate) == 0) pop |= 1u << k;
    const bool clr = rnd && g.below(700) == 0;
    pend = cl;
    b.step(cl, la, bk, clr, pop);
  }
  if (rnd && (!b.cov_dup || !b.cov_full || !b.cov_clr || !b.cov_pop_push || !b.cov_wrap)) {
    std::fprintf(stderr, "pf_bq: coverage: dups %u, fulls %u, clr while held %u, pop beside push %u, wraps %u\n",
                 b.cov_dup, b.cov_full, b.cov_clr, b.cov_pop_push, b.cov_wrap);
    ++b.fails;
  }
  if (rnd)
    std::printf("pf_bq: bins: dups %u, fulls %u, clr while held %u, pop beside push %u, pops %u\n", b.cov_dup,
                b.cov_full, b.cov_clr, b.cov_pop_push, b.cov_pops);
  std::printf("pf_bq%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", ctl ? " control nodup:" : ":",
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
  bool ctl = false;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "nodup")) ctl = true;
      else {
        std::fprintf(stderr, "pf_bq: unknown control %s\n", argv[i + 1]);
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
        std::fprintf(stderr, "pf_bq: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
