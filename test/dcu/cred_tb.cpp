//===-- cred_tb.cpp - dcu_cred bench: ccv_dcu_miu_cred's returns ----------===//
//
// Drives the 8 banks' entry-credit pulses (dcu_bctl's ent_ret) and 8
// store-data pulses (dcu_bstd's ret) as their flops do, any subset in any
// cycle, and checks every cycle that ccv_dcu_miu_cred's valid leads a cycle
// later, up if and only if a bit is set, and its payload lands the cycle
// after that with exactly those bits: the value model of the DCU model's
// send (sim/dcu/dcu_block.cpp, cred_dly_ and cred_snd_; MA 636 (2)).
// Lone returns of each kind on every bank are covered, and both kinds at once.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no return; medium a return on about
// a third of the cycles; high one nearly every cycle.
// Controls, which must fail: nodelay, the bench expecting the bits in the
// cycle they arrive (the model before MA 636 (2)); samepay, the bench
// expecting the payload in its valid's cycle (no landing a cycle on, which
// the channel's frame refuses); and the control build
// dcu_cred_eo (CCV_CTL_CRED_ENT_ONLY), whose valid sees only the entry
// returns, which must trip the module's cred_valid_is_or.
//===----------------------------------------------------------------------===//
#include "Vdcu_cred.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_cred> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_ent[8] = {}, cov_std[8] = {}, cov_both = 0, cov_quiet = 0;
  bool nodelay = false, samepay = false;
  uint32_t pe = 0, ps = 0;   // the previous step's bits (the payload due now)

  Bench(const char *vcd_path, bool ctl) : nodelay(ctl) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_cred>(ctx.get());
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
  void reset() {
    dut->rst_n = 0;
    dut->er_cc04h = 0;
    dut->sr_cc04h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "cred: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  // One cycle: the sources' pulses e (entry) and s (store data) on the
  // wires before the edge (cc04h), then the checks of what the edge
  // captured: the valid for these (cc05h) and the payload for the previous
  // step's, if it had a valid (cc06h). nodelay checks before the edge
  // instead; samepay checks this step's bits on the payload.
  void step(uint32_t e, uint32_t s) {
    dut->er_cc04h = e;
    dut->sr_cc04h = s;
    if (nodelay) dut->eval();
    else edge();
    for (unsigned b = 0; b < 8; ++b) {
      cov_ent[b] += (e == (1u << b) && !s);
      cov_std[b] += (s == (1u << b) && !e);
    }
    cov_both += e && s;
    cov_quiet += !e && !s;
    ++checked;
    if (bool(dut->cv_cc05h) != bool(e || s)) fail("cv_cc05h differs");
    const uint32_t we = samepay ? e : pe, ws = samepay ? s : ps;
    if (we || ws) {
      checked += 2;
      if (dut->ent_cc06h != we) fail("ent_cc06h differs");
      if (dut->std_cc06h != ws) fail("std_cc06h differs");
    }
    pe = e;
    ps = s;
    if (nodelay) edge();
  }
};

int run(const std::string &scenario, const char *vcd, bool ctl, const char *cname) {
  Bench b(vcd, ctl);
  b.samepay = cname && !std::strcmp(cname, "samepay");
  std::mt19937_64 r(0xc4ed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 50000 : scenario == "idle" ? 3000 : 4000;
  for (unsigned i = 0; i < n; ++i) {
    const bool any = scenario == "idle"     ? false
                     : scenario == "medium" ? (i % 3 == 0 && below(10) < 8)
                     : scenario == "high"   ? below(10) < 9
                                            : below(3) != 0;
    uint32_t e = 0, s = 0;
    if (any) {
      switch (rnd ? below(4) : 3) {
        case 0: e = 1u << below(8); break;              // a lone entry return
        case 1: s = 1u << below(8); break;              // a lone store-data return
        case 2: e = 1u << below(8); s = 1u << below(8); break;
        default:
          e = unsigned(r()) & 0xff;
          s = below(3) ? 0 : unsigned(r()) & 0xff;      // stores are the rarer
          if (!e && !s) e = 1;
      }
    }
    b.step(e, s);
  }
  if (rnd) {
    bool cov = b.cov_both && b.cov_quiet;
    for (unsigned k = 0; k < 8; ++k) cov = cov && b.cov_ent[k] && b.cov_std[k];
    if (!cov) {
      std::fprintf(stderr, "cred: coverage: a lone return of each kind on every bank, both, quiet\n");
      ++b.fails;
    }
  }
  std::printf("cred%s%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              cname ? " control " : "", cname ? cname : "", cname ? ":" : ":",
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
  const char *cname = nullptr;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      cname = argv[i + 1];
      if (!std::strcmp(cname, "nodelay")) ctl = true;
      else if (std::strcmp(cname, "samepay")) {
        std::fprintf(stderr, "cred: unknown control %s\n", argv[i + 1]);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "cred: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, cname);
}
