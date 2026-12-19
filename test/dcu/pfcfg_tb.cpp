//===-- pfcfg_tb.cpp - dcu_pfcfg bench: the prefetcher's registers --------===//
//
// Drives ccv_cru_dcu_cfg as CRU does, one access at a time (each answered
// before the next), the valid a cycle ahead of the access; and the
// counters' events, their lead a cycle ahead of the amounts, with noise on
// the amount wires in every cycle that carries none (random mode), which
// the module must not count. Checks, every cycle, the configuration
// outputs, clr, the answer's valid and, a cycle on, its cfg_rdata against a
// value model of the DCU model's cfgAccess (sim/dcu/dcu_core.cpp): the
// fields, their clamps, CLEAR, FREEZE holding the counters, the read-only
// counters and unmapped addresses (MA rev 520, rev 528, MA-72 (3) resets).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py). The access's credit is checked the cycle after it
// lands (crd_cc03h). --control noclamp models the fields unclamped, and
// --control credlate the credit a cycle late; each must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_pfcfg.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

bool g_credlate = false;   // --control credlate

constexpr unsigned kNk = 6, kWk = 4, kNst = 32, kNms = 16, kNq = 4;

int g_argc;
char **g_argv;

struct Regs {
  bool en = true, nl = false, ilru = true, thr = true, prom = true, tst = false, frz = false;
  unsigned deg = 4, dist = 16, smax = 4, trn = 2, nst = kNst, infl = kNms, rsv = 4, nq = kNq;
  unsigned epoch = 12, alo = 25, ahi = 75;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_pfcfg> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_clamp = 0, cov_clear = 0, cov_frzev = 0, cov_cnt = 0, cov_unmapped = 0, cov_wr[4] = {};
  bool noclamp = false;
  // The value model.
  bool cvq = false, avq = false, aop = false, rvq = false, rdv = false;
  unsigned aad = 0;
  uint32_t awd = 0, rdata = 0;
  Regs r;
  bool clr = false, kclr = false, kvq = false, kv2q = false;
  unsigned knq[kNk] = {};
  uint32_t cnt[kNk] = {};

  Bench(const char *vcd_path, bool ctl) : noclamp(ctl) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_pfcfg>(ctx.get());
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
    dut->cv_cc01h = 0;
    dut->kv_cc02h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "pfcfg: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  unsigned clampv(unsigned v, unsigned lo, unsigned hi) {
    if (noclamp) return v;
    if (v != std::min(std::max(v, lo), hi)) ++cov_clamp;
    return std::min(std::max(v, lo), hi);
  }
  uint32_t read(unsigned a) const {
    switch (a) {
    case 0x00:
      return uint32_t(r.en) | uint32_t(r.nl) << 1 | uint32_t(r.ilru) << 2 | uint32_t(r.thr) << 3 |
             uint32_t(r.prom) << 4 | uint32_t(r.tst) << 5 | uint32_t(r.frz) << 9;
    case 0x01: return r.deg | r.dist << 8 | r.smax << 16 | r.trn << 20 | r.nst << 24;
    case 0x02: return r.infl | r.rsv << 8 | r.nq << 16;
    case 0x03: return r.epoch | r.alo << 8 | r.ahi << 16;
    default: return a >= 0x10 && a < 0x10 + kNk ? cnt[a - 0x10] : 0;
    }
  }
  // One cycle: the access's valid cv, the access (op, addr, wdata), the
  // counters' lead kv and amounts kn; the edge; then the checks.
  void step(bool cv, bool op, unsigned addr, uint32_t wd, bool kv, const unsigned *kn) {
    dut->cv_cc01h = cv;
    dut->cop_cc02h = op;
    dut->caddr_cc02h = addr;
    dut->cwdata_cc02h = wd;
    dut->kv_cc02h = kv;
    uint32_t knw = 0;
    for (unsigned k = 0; k < kNk; ++k) knw |= (kn[k] & 15u) << (k * kWk);
    dut->kn_cc03h = knw;
    edge();
    // The model, from the state before the edge.
    const bool wr = avq && aop;
    const uint32_t w = awd;
    const bool nclr = wr && aad <= 3;
    const bool nkclr = wr && aad == 0 && ((w >> 8) & 1);
    // The answer reads the registers and counters as they stand now.
    const bool nrdv = rvq;
    const uint32_t nrdata = rvq ? (aop ? 0u : read(aad)) : rdata;
    const bool cen = (kv2q && !r.frz) || kclr;
    if (cen) {
      for (unsigned k = 0; k < kNk; ++k) {
        if (kclr) cnt[k] = 0;
        else {
          const uint64_t s = uint64_t(cnt[k]) + knq[k];
          cnt[k] = s > 0xffffffffu ? 0xffffffffu : uint32_t(s);
          cov_cnt += knq[k] != 0;
        }
      }
    }
    cov_frzev += kv2q && r.frz;
    if (rvq && !aop && aad > 3 && !(aad >= 0x10 && aad < 0x10 + kNk)) ++cov_unmapped;
    if (wr) {
      auto f = [&](unsigned lo, unsigned bits) { return (w >> lo) & ((1u << bits) - 1); };
      switch (aad) {
      case 0:
        r.en = f(0, 1); r.nl = f(1, 1); r.ilru = f(2, 1); r.thr = f(3, 1); r.prom = f(4, 1);
        r.tst = f(5, 1); r.frz = f(9, 1);
        cov_clear += f(8, 1);
        break;
      case 1:
        r.deg = f(0, 3); r.dist = clampv(f(8, 6), 1, 63); r.smax = clampv(f(16, 3), 1, 7);
        r.trn = clampv(f(20, 2), 1, 3); r.nst = clampv(f(24, 6), 1, kNst) & 63;
        break;
      case 2:
        r.infl = clampv(f(0, 5), 0, kNms); r.rsv = clampv(f(8, 5), 0, kNms); r.nq = clampv(f(16, 3), 1, kNq);
        break;
      case 3:
        r.epoch = f(0, 4); r.alo = clampv(f(8, 7), 0, 100); r.ahi = clampv(f(16, 7), 0, 100);
        break;
      default: break;
      }
      if (aad <= 3) ++cov_wr[aad];
    }
    if (cvq) {
      aop = op;
      aad = addr;
      awd = wd;
    }
    rvq = avq;
    avq = cvq;
    cvq = cv;
    if (kvq)
      for (unsigned k = 0; k < kNk; ++k) knq[k] = kn[k] & 15u;
    kv2q = kvq;
    kvq = kv;
    clr = nclr;
    kclr = nkclr;
    rdv = nrdv;
    rdata = nrdata;
    // The checks.
    auto chk = [&](uint64_t got, uint64_t want, const char *what) {
      ++checked;
      if (got != want) fail(what);
    };
    chk(dut->rv_cc04h, rvq, "rv_cc04h differs");
    chk(dut->crd_cc03h, g_credlate ? rvq : avq, "crd_cc03h differs");
    if (rdv) chk(dut->rdata_cc05h, rdata, "rdata_cc05h differs");
    chk(dut->clr_cc04h, clr, "clr_cc04h differs");
    chk(dut->en_cc04h, r.en, "en differs");
    chk(dut->nl_cc04h, r.nl, "nl differs");
    chk(dut->ilru_cc04h, r.ilru, "ilru differs");
    chk(dut->thr_cc04h, r.thr, "thr differs");
    chk(dut->prom_cc04h, r.prom, "prom differs");
    chk(dut->tst_cc04h, r.tst, "tst differs");
    chk(dut->deg_cc04h, r.deg, "deg differs");
    chk(dut->dist_cc04h, r.dist & 63, "dist differs");
    chk(dut->smax_cc04h, r.smax & 7, "smax differs");
    chk(dut->trn_cc04h, r.trn & 3, "trn differs");
    chk(dut->nst_cc04h, r.nst & 63, "nst differs");
    chk(dut->infl_cc04h, r.infl & 31, "infl differs");
    chk(dut->rsv_cc04h, r.rsv & 31, "rsv differs");
    chk(dut->nq_cc04h, r.nq & 7, "nq differs");
    chk(dut->epoch_cc04h, r.epoch, "epoch differs");
    chk(dut->alo_cc04h, r.alo & 127, "alo differs");
    chk(dut->ahi_cc04h, r.ahi & 127, "ahi differs");
  }
};

int run(const std::string &scenario, const char *vcd, bool ctl, uint64_t seed) {
  Bench b(vcd, ctl);
  std::mt19937_64 g(0xcf9 + seed);
  auto below = [&](unsigned n) { return unsigned(g() % n); };
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  unsigned gap = 0;   // cycles until the next access may go (one outstanding)
  bool pend = false, kpend = false;
  bool op = false;
  unsigned addr = 0, kn[kNk] = {};
  uint32_t wd = 0;
  for (unsigned i = 0; i < n; ++i) {
    // The access: its payload on the wire the cycle after its valid.
    bool pop = op;
    unsigned paddr = addr;
    uint32_t pwd = wd;
    if (!pend && rnd) {   // noise on the payload wires
      pop = g() & 1;
      paddr = below(64);
      pwd = uint32_t(g());
    }
    bool cv = false;
    if (gap) --gap;
    else {
      cv = scenario == "idle"     ? false
           : scenario == "medium" ? below(30) == 0
           : scenario == "high"   ? true
                                  : below(6) == 0;
    }
    if (cv) {
      gap = 5;
      op = below(5) < 2;
      static const unsigned as[] = {0, 1, 2, 3, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15};
      addr = below(8) == 0 ? below(64) : as[below(10)];
      wd = uint32_t(g());
      if (addr == 0 && op) {   // CLEAR now and then, FREEZE half the time
        wd = (wd & ~0x300u) | (below(12) == 0 ? 0x100u : 0) | (below(2) ? 0x200u : 0);
        wd |= 1;   // keep EN mostly on
      }
    }
    // The counters' events: the amounts the cycle after their lead.
    unsigned w[kNk];
    for (unsigned k = 0; k < kNk; ++k) w[k] = kpend ? kn[k] : (rnd ? below(16) : 0);
    const bool kv = scenario == "idle" ? false : scenario == "high" ? below(10) < 9 : scenario == "medium" ? below(3) == 0 : below(3) == 0;
    if (kv)
      for (unsigned k = 0; k < kNk; ++k) kn[k] = below(16);
    b.step(cv, pend ? op : pop, pend ? addr : paddr, pend ? wd : pwd, kv, w);
    pend = cv;
    kpend = kv;
  }
  bool wr = true;
  for (unsigned k = 0; k < 4; ++k) wr &= b.cov_wr[k] != 0;
  if (rnd && (!b.cov_clamp || !b.cov_clear || !b.cov_frzev || !b.cov_cnt || !b.cov_unmapped || !wr)) {
    std::fprintf(stderr, "pfcfg: coverage: clamps %u, clears %u, frozen events %u, counted %u, unmapped reads %u, each register written %d\n",
                 b.cov_clamp, b.cov_clear, b.cov_frzev, b.cov_cnt, b.cov_unmapped, int(wr));
    ++b.fails;
  }
  if (rnd) std::printf("pfcfg: bins: clamps %u, clears %u, frozen events %u\n", b.cov_clamp, b.cov_clear, b.cov_frzev);
  std::printf("pfcfg%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl ? " control noclamp:" : g_credlate ? " control credlate:" : ":", rnd ? "random" : scenario.c_str(),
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
      if (!std::strcmp(argv[i + 1], "noclamp")) ctl = true;
      else if (!std::strcmp(argv[i + 1], "credlate")) g_credlate = true;
      else {
        std::fprintf(stderr, "pfcfg: unknown control %s\n", argv[i + 1]);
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
        std::fprintf(stderr, "pfcfg: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
