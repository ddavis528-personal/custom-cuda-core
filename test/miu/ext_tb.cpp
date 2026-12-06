//===-- ext_tb.cpp - miu_ext bench: one data slot's lane octet of load_data -===//
//
// Drives one instance as R2 does: a lead (miu_rcap's rv on some rsp slot)
// a cycle ahead of the captures and selects it reads (every rsp slot's
// read_data, the octet's lane selects {rsp slot, address [6:0]}, the slot's
// chwidth and {xfer_size, xfer_signed}), and noise on those wires in every
// other cycle (random mode), which the module must not keep. Each lane's
// address is aligned to its transfer (F-ALIGN). Checks, every cycle after
// the first lead, the octet's load_data against a value model: the MIU
// model's dataMsg() lane rule (sim/miu/miu_block.cpp: bytes from the line
// at the lane's offset, O-80's sized fill, elemMask(chwidth)), held from
// the edge after the lead's next cycle until the next one's.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no lead, the wires still; medium a
// lead on about a third of the cycles; high one nearly every cycle; the
// wires change only after a lead. Controls, each of which must fail:
// early (taken with the lead, as if the captures led), nofill (a sized
// load zero-filled whatever xfer_signed), nomask (chwidth's mask ignored)
// and line (every lane's line taken from its own slot's rsp slot 0).
//===----------------------------------------------------------------------===//
#include "Vmiu_ext.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned kNS = 4, kNU = 8, kWD = 1024, kWW = kWD / 32, kLB = 7, kSB = 2,
                   kXW = kSB + kLB, kLineB = kWD / 8;

struct In {
  uint32_t rd[kNS][kWW] = {};
  unsigned sl[kNU] = {}, off[kNU] = {};
  unsigned chw = 0, xsize = 0, xsigned = 0;
};

enum Ctl { kNone, kEarly, kNoFill, kNoMask, kLine };

int g_argc;
char **g_argv;

// The MIU model's lane rule (dataMsg): the transfer's bytes from the line
// at the lane's offset, filled to 32 bits, held to the element's width.
uint32_t lane(const In &in, unsigned i, Ctl c) {
  const unsigned bytes = in.xsize == 1 ? 1u : in.xsize == 2 ? 2u
                         : in.chw == 0 ? 4u : in.chw == 1 ? 2u : 1u;
  const unsigned sl = c == kLine ? 0u : in.sl[i];
  uint32_t v = 0;
  for (unsigned b = 0; b != bytes; ++b) {
    const unsigned o = in.off[i] + b;
    v |= (in.rd[sl][o / 4] >> (8 * (o % 4)) & 0xffu) << (8 * b);
  }
  if (bytes != 4 && in.xsigned && c != kNoFill && (v >> (8 * bytes - 1) & 1u)) v |= ~0u << (8 * bytes);
  if (c != kNoMask) v &= in.chw == 0 ? ~0u : (1u << (32u >> in.chw)) - 1u;
  return v;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_ext> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0, cov_b2b = 0, cov_hold = 0, cov_signed = 0, cov_narrow = 0;
  Ctl ctl = kNone;
  bool lprev = false, known = false;
  uint32_t want[kNU] = {};

  Bench(const char *vcd_path, Ctl c) : ctl(c) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_ext>(ctx.get());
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
    dut->miu_core_clk = 0;
    eval();
    dut->miu_core_clk = 1;
    eval();
    ++cyc;
  }
  void reset() {
    dut->rst_n = 0;
    dut->rv_cm12h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  // One cycle: lead rv on the wire, captures and selects w; the edge; then
  // the check of what it captured.
  void step(unsigned rv, const In &w) {
    dut->rv_cm12h = rv;
    for (unsigned k = 0; k < kNS; ++k)
      for (unsigned j = 0; j < kWW; ++j) dut->rd_cm13h[k * kWW + j] = w.rd[k][j];
    for (unsigned j = 0; j < (kNU * kXW + 31) / 32; ++j) dut->xs_cm13h[j] = 0;
    for (unsigned i = 0; i < kNU; ++i)
      for (unsigned q = 0; q < kXW; ++q) {
        const unsigned p = i * kXW + q;
        if ((w.sl[i] << kLB | w.off[i]) >> q & 1u) dut->xs_cm13h[p / 32] |= 1u << (p % 32);
      }
    dut->dw_cm13h = w.chw;
    dut->xz_cm13h = w.xsize << 1 | w.xsigned;
    edge();
    const bool take = ctl == kEarly ? rv != 0 : lprev;
    if (take) {
      for (unsigned i = 0; i < kNU; ++i) want[i] = lane(w, i, ctl);
      known = true;
      cov_b2b += lprev && rv;
      cov_signed += w.xsigned && w.xsize;
      cov_narrow += w.chw != 0;
    } else if (known) {
      ++cov_hold;
    }
    lprev = rv != 0;
    if (!known) return;
    for (unsigned i = 0; i < kNU; ++i) {
      ++checked;
      const uint32_t got = dut->ld_cm14h[i];
      if (got != want[i] && ++fails <= 20)
        std::fprintf(stderr, "ext: cycle %llu: lane %u load_data %08x, want %08x\n",
                     (unsigned long long)cyc, i, got, want[i]);
    }
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  In in() {
    In m;
    for (unsigned k = 0; k < kNS; ++k)
      for (unsigned j = 0; j < kWW; ++j) m.rd[k][j] = uint32_t(r());
    m.chw = below(4);
    m.xsize = below(4);   // 3 is not an encoding the ISA uses: it reads as 0 (the model's rule)
    m.xsigned = below(2);
    const unsigned bytes = m.xsize == 1 ? 1u : m.xsize == 2 ? 2u : m.chw == 0 ? 4u : m.chw == 1 ? 2u : 1u;
    for (unsigned i = 0; i < kNU; ++i) {
      m.sl[i] = below(kNS);
      m.off[i] = below(kLineB / bytes) * bytes;
    }
    return m;
  }
};

int run(const std::string &scenario, const char *vcd, Ctl ctl, const char *cname) {
  Bench b(vcd, ctl);
  Gen g(0xe7a1);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  In w{}, next{};
  bool pend = false;   // a lead went out last cycle: its captures are on the wires now
  for (unsigned i = 0; i < n; ++i) {
    const bool v = scenario == "idle"     ? false
                   : scenario == "medium" ? (i % 3 == 0 && g.below(10) < 8)
                   : scenario == "high"   ? g.below(10) < 9
                                          : (i / 64) % 2 ? g.below(10) < 9 : g.below(4) == 0;
    const unsigned rv = v ? 1u + g.below((1u << kNS) - 1) : 0u;
    if (pend) w = next;
    else if (rnd && g.below(2)) w = g.in();
    if (v) next = g.in();
    pend = v;
    b.step(rv, w);
  }
  if (rnd && (!b.cov_b2b || !b.cov_hold || !b.cov_signed || !b.cov_narrow)) {
    std::fprintf(stderr, "ext: coverage: back to back %u, holds %u, signed %u, narrow %u\n",
                 b.cov_b2b, b.cov_hold, b.cov_signed, b.cov_narrow);
    ++b.fails;
  }
  std::printf("ext%s%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl ? " control " : ":", ctl ? cname : "", ctl ? ":" : "", rnd ? "random" : scenario.c_str(),
              (unsigned long long)b.cyc, b.checked, b.fails, b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr, *cname = "";
  Ctl ctl = kNone;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      cname = argv[i + 1];
      const std::string c = cname;
      ctl = c == "early" ? kEarly : c == "nofill" ? kNoFill : c == "nomask" ? kNoMask
            : c == "line" ? kLine : kNone;
      if (ctl == kNone) {
        std::fprintf(stderr, "ext: unknown control %s\n", cname);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "ext: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, cname);
}
