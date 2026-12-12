//===-- wake_tb.cpp - dcu_wake bench: DCU's outbound wakes ----------------===//
//
// Drives dcu_wake's terms as DCU's modules do: the three inbound wakes as
// short pulses, and each busy term as a run of cycles an entry is held.
// Random mode holds every term rarely and briefly, so a lone term often
// carries the whole wake, the writeback buffer's among them. Checks, every
// cycle: each of the six wakes is the OR of last cycle's terms. And the
// contract (CCV_WAKE_LAT): the bench makes an outbound valid at T from a
// term held from T - 5 to T, or from an inbound wake at T - 6 (its valid
// at T - 2, the first outbound a cycle or more on), and checks the wake was
// high at T - CCV_WAKE_LAT.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and nothing held; medium a term held
// on about one cycle in six; high on about two in three.
// --control nowb labels the control build (CCV_CTL_WAKE_NO_WB: the
// writeback buffer's term dropped), which must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_wake.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNB = 8, kTerms = 3 + 3 * kNB + 5, kWB = 3 + 3 * kNB + 1;   // term index of wb
constexpr unsigned kLat = 4;   // CCV_WAKE_LAT (rtl/generated/ccv_params_pkg.sv; dcu_wake asserts it)

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_wake> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0, cov_valid = 0, cov_wb_alone = 0, cov_inbound = 0;
  std::vector<bool> wake_hist;   // the wake in cycles 1, 2, ... of the run

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_wake>(ctx.get());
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
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "wake: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void drive(const bool *x) {
    unsigned k = 0;
    dut->iw_cc01h = 0;
    for (unsigned i = 0; i < 3; ++i) dut->iw_cc01h |= unsigned(x[k++]) << i;
    dut->lq_cc01h = 0;
    for (unsigned i = 0; i < kNB; ++i) dut->lq_cc01h |= unsigned(x[k++]) << i;
    dut->ms_cc01h = 0;
    for (unsigned i = 0; i < kNB; ++i) dut->ms_cc01h |= unsigned(x[k++]) << i;
    dut->sd_cc01h = 0;
    for (unsigned i = 0; i < kNB; ++i) dut->sd_cc01h |= unsigned(x[k++]) << i;
    dut->fb_cc01h = x[k++];
    dut->wb_cc01h = x[k++];
    dut->fx_cc01h = x[k++];
    dut->pr_cc01h = x[k++];
    dut->pk_cc01h = x[k++];
  }
  void reset() {
    bool z[kTerms] = {};
    drive(z);
    dut->rst_n = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  // One cycle c: the terms x; the edge; the wake the flop now shows, for
  // cycle c + 1, against the OR of x. wake(c) is wake_hist from cycle 1 on.
  void step(const bool *x) {
    drive(x);
    edge();
    const unsigned w = dut->ow_cc02h;
    bool any = false;
    for (unsigned k = 0; k < kTerms; ++k) any |= x[k];
    ++checked;
    if (w != 0 && w != 0x3f) fail("the six wakes differ");
    const bool wake = w != 0;
    if (wake != any) fail(any ? "wake low with a term held" : "wake high with nothing held");
    wake_hist.push_back(wake);
  }
  // The wake in cycle c (c >= 1 from the run's first step).
  bool wakeAt(uint64_t c) const { return c >= 1 && c - 1 < wake_hist.size() && wake_hist[c - 1]; }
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
  b.reset();
  unsigned left[kTerms] = {};    // a busy term's cycles still held
  unsigned held[kTerms] = {};    // its cycles held so far, through this one
  std::vector<uint64_t> iw_at;   // inbound wakes' cycles
  std::vector<uint64_t> wb_valid, other_valid, iw_valid;   // valids to check, by source
  const unsigned n = rnd ? 60000 : 4000;
  for (uint64_t c = 0; c < n; ++c) {
    bool x[kTerms] = {};
    for (unsigned k = 0; k < kTerms; ++k) {
      const bool inbound = k < 3;
      if (left[k] == 0) {
        // Start a run (busy) or a pulse (inbound wake).
        const bool p = scenario == "idle"     ? false
                       : scenario == "medium" ? g.below(6 * kTerms) == 0
                       : scenario == "high"   ? g.below(kTerms) < 1
                                              : g.below(40 * kTerms) == 0;
        if (p) left[k] = inbound ? 1 : 1 + g.below(rnd ? 12 : 8);
      }
      if (left[k]) {
        x[k] = true;
        --left[k];
      }
      held[k] = x[k] ? held[k] + 1 : 0;
      if (inbound && x[k]) iw_at.push_back(c);
    }
    // A valid in cycle c, if a source allows one: a term held from c - 5
    // through c, or an inbound wake at c - 6.
    bool from_wb = held[kWB] >= 6, from_other = false, from_iw = false;
    for (unsigned k = 3; k < kTerms; ++k)
      if (k != kWB && held[k] >= 6) from_other = true;
    for (uint64_t w : iw_at) from_iw |= w + 6 == c;
    if ((from_wb || from_other || from_iw) && g.below(2)) {
      ++b.cov_valid;
      b.cov_wb_alone += from_wb && !from_other && !from_iw;
      b.cov_inbound += from_iw;
      (from_other ? other_valid : from_wb ? wb_valid : iw_valid).push_back(c);
    }
    b.step(x);
  }
  // The contract: a busy term's valid at T met a wake at T - LAT; an
  // inbound wake's at W + 1 = T - LAT - 1, the wake's own lead.
  for (uint64_t T : other_valid) {
    ++b.checked;
    if (!b.wakeAt(T - kLat)) b.fail("a valid met no wake CCV_WAKE_LAT ahead");
  }
  for (uint64_t T : wb_valid) {
    ++b.checked;
    if (!b.wakeAt(T - kLat)) b.fail("a writeback's valid met no wake CCV_WAKE_LAT ahead");
  }
  for (uint64_t T : iw_valid) {
    ++b.checked;
    if (!b.wakeAt(T - kLat - 1)) b.fail("an inbound wake's valid met no wake");
  }
  if (rnd && (!b.cov_valid || !b.cov_wb_alone || !b.cov_inbound)) {
    std::fprintf(stderr, "wake: coverage: valids %u, the writeback's alone %u, from an inbound wake %u\n",
                 b.cov_valid, b.cov_wb_alone, b.cov_inbound);
    ++b.fails;
  }
  std::printf("wake%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? ":" : (" control " + ctl + ":").c_str(), rnd ? "random" : scenario.c_str(),
              (unsigned long long)b.cyc, b.checked, b.fails, b.fails ? "FAIL" : "PASS");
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
      if (ctl != "nowb") {
        std::fprintf(stderr, "wake: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "wake: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
