//===-- bstm_tb.cpp - dcu_bstm bench: one bank's store merge ------------------===//
//
// Drives dcu_bstm as its bank does: dcu_bctl's merge read grants (mg) and
// CE re-read grants (cr, MA rev 498 (3)(v)), two cycles apart at the least,
// back to back at times; dcu_bdat's line on dq
// from G + 3 (held through G + 4) and its recomputed check bits on rc at
// G + 4, the line stored with single-bit and double-bit errors in some
// code words; dcu_bstd's store data and mask at G + 4; noise on every input
// otherwise.
//
// Checks, every cycle, against a value model of the merge at the RTL's
// stages (rtl/dcu/dcu_bstm.sv's header): the UE and CE pulses at G + 5, and
// at G + 6 the line written (bmd): each code word corrected (sim/skel/
// secded.h, the RTL's code bit for bit), the store's bytes over it under the
// mask (none for a re-read, whose store data is noise), and encoded; held
// while no read follows. A re-read's UE and CE on rue/rce, a merge's on
// mue/mce.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no merge; medium a merge on about
// one cycle in 8; high one in 2 or 3.
// --control nofix|whole|crmerge labels a control build (CCV_CTL_BSTM_NOFIX,
// CCV_CTL_BSTM_WHOLE, CCV_CTL_BSTM_CR_MERGE), which must fail; --control close puts two merge
// reads a cycle apart, which bstm_gap must catch.
//===----------------------------------------------------------------------===//

#include "Vdcu_bstm.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include "secded.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNI = 8, kK = 128, kR = 9, kCW = kK + kR, kWD = kNI * kK, kWM = kWD / 8;

int g_argc;
char **g_argv;

template <typename W> void setBit(W &w, unsigned bit, bool v) {
  const uint32_t m = uint32_t(1) << (bit % 32);
  w[bit / 32] = v ? (w[bit / 32] | m) : (w[bit / 32] & ~m);
}
template <typename W> bool getBit(const W &w, unsigned bit) { return (w[bit / 32] >> (bit % 32)) & 1; }
template <typename W> uint64_t getBits(const W &w, unsigned lsb, unsigned width) {
  uint64_t v = 0;
  for (unsigned i = 0; i < width; ++i) v |= uint64_t(getBit(w, lsb + i)) << i;
  return v;
}
template <typename W> void setBits(W &w, unsigned lsb, unsigned width, uint64_t v) {
  for (unsigned i = 0; i < width; ++i) setBit(w, lsb + i, (v >> i) & 1);
}

ccv::skel::Secded &code() {
  static ccv::skel::Secded s(kK);
  return s;
}
ccv::skel::Bits toBits(const std::vector<bool> &v) {
  ccv::skel::Bits b(kK);
  for (unsigned i = 0; i < kK; ++i) b.setBit(i, v[i]);
  return b;
}

// A line as stored: each code word's data and check bits.
struct Line {
  std::array<std::vector<bool>, kNI> d;
  std::array<uint32_t, kNI> c{};
  Line() {
    for (auto &x : d) x.assign(kK, false);
  }
  bool operator==(const Line &o) const { return d == o.d && c == o.c; }
};

// One merge: the line read (with its errors), the store's data and mask.
struct Merge {
  uint64_t g = 0;
  Line l;
  std::vector<bool> sd, sm;   // kWD data bits, kWM mask bits
  bool cr = false;            // a CE re-read: no merge
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_bstm> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_bstm>(ctx.get());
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
    dut->mg_cc04h = 0;
    dut->cr_cc04h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "bstm: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
  Line getBmd() const {
    Line l;
    for (unsigned i = 0; i < kNI; ++i) {
      for (unsigned b = 0; b < kK; ++b) l.d[i][b] = getBit(dut->bmd_cc10h, i * kCW + b);
      l.c[i] = uint32_t(getBits(dut->bmd_cc10h, i * kCW + kK, kR));
    }
    return l;
  }
  void putDq(const Line &l) {
    for (unsigned i = 0; i < kNI; ++i) {
      for (unsigned b = 0; b < kK; ++b) setBit(dut->dq_cc07h, i * kCW + b, l.d[i][b]);
      setBits(dut->dq_cc07h, i * kCW + kK, kR, l.c[i]);
    }
  }
  void putRc(const Line &l) {
    for (unsigned i = 0; i < kNI; ++i) setBits(dut->rc_cc08h, i * kR, kR, code().encode(toBits(l.d[i])));
  }
  void putStore(const Merge &m) {
    for (unsigned b = 0; b < kWD; ++b) setBit(dut->rd_cc08h, b, m.sd[b]);
    for (unsigned b = 0; b < kWM; ++b) setBit(dut->rm_cc08h, b, m.sm[b]);
  }
};

// The line written: each word corrected (as read if uncorrectable), the
// store's bytes over it, encoded. ue/ce: the merge read's.
Line merged(const Merge &m, bool &ue, bool &ce) {
  Line o;
  ue = ce = false;
  for (unsigned i = 0; i < kNI; ++i) {
    const auto res = code().decode(toBits(m.l.d[i]), m.l.c[i]);
    ue = ue || res.ded;
    ce = ce || res.sec;
    std::vector<bool> w(kK);
    for (unsigned b = 0; b < kK; ++b) {
      const unsigned bit = i * kK + b;
      w[b] = !m.cr && m.sm[bit / 8] ? bool(m.sd[bit]) : (res.ded ? bool(m.l.d[i][b]) : res.q.bit(b));
    }
    o.d[i] = w;
    o.c[i] = code().encode(toBits(w));
  }
  ce = ce && !ue;
  return o;
}

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  const bool rnd = scenario.empty();
  const uint64_t n = rnd ? 20000 : 4000;
  const unsigned rate = scenario == "high" ? 2 : 8;   // a merge on 1 in rate cycles, where allowed
  b.reset();

  std::deque<Merge> live;   // merges between their grant and G + 6
  bool have = false;        // bmd holds a merge's line
  Line hold;
  uint64_t last = 0;
  bool any = false;
  unsigned merges = 0, ceN = 0, ueN = 0, full = 0, none = 0, close = 0, rereads = 0, rueN = 0, rceN = 0;
  for (uint64_t c = 0; c < n; ++c) {
    auto &d = *b.dut;
    // ---- Outputs against the model --------------------------------------------
    bool wantUe = false, wantCe = false, wantRue = false, wantRce = false;
    for (const auto &m : live) {
      if (c == m.g + 5) merged(m, m.cr ? wantRue : wantUe, m.cr ? wantRce : wantCe);
      if (c == m.g + 6) {
        bool u, e;
        hold = merged(m, u, e);
        have = true;
      }
    }
    b.expect(bool(d.mue_cc09h) == wantUe, std::string("UE ") + (d.mue_cc09h ? "1" : "0"));
    b.expect(bool(d.mce_cc09h) == wantCe, std::string("CE ") + (d.mce_cc09h ? "1" : "0"));
    b.expect(bool(d.rue_cc09h) == wantRue, std::string("re-read UE ") + (d.rue_cc09h ? "1" : "0"));
    b.expect(bool(d.rce_cc09h) == wantRce, std::string("re-read CE ") + (d.rce_cc09h ? "1" : "0"));
    if (have) b.expect(b.getBmd() == hold, "the line written is not the read's, corrected and merged");
    while (!live.empty() && c >= live.front().g + 6) live.pop_front();

    // ---- Inputs: noise, then the merges' data -----------------------------------
    // (medium refreshes the noise on about 1 cycle in 4, so its activity
    // sits between idle's and high's)
    const bool noise = scenario == "medium" ? below(4) == 0 : scenario != "idle";
    if (noise) {
      for (unsigned w = 0; w < (kNI * kCW + 31) / 32; ++w) d.dq_cc07h[w] = uint32_t(r());
      for (unsigned w = 0; w < (kNI * kR + 31) / 32; ++w) d.rc_cc08h[w] = uint32_t(r());
      for (unsigned w = 0; w < kWD / 32; ++w) d.rd_cc08h[w] = uint32_t(r());
      for (unsigned w = 0; w < kWM / 32; ++w) d.rm_cc08h[w] = uint32_t(r());
    }
    for (const auto &m : live) {
      if (c == m.g + 3 || c == m.g + 4) b.putDq(m.l);
      if (c == m.g + 4) b.putRc(m.l), b.putStore(m);
    }

    // ---- A new merge read --------------------------------------------------------
    d.mg_cc04h = 0;
    d.cr_cc04h = 0;
    const bool allowed = !any || c >= last + 2 || (ctl == "close" && c == last + 1);
    if (scenario != "idle" && allowed && below(rate) == 0) {
      if (any && c == last + 1) ++close;
      Merge m;
      m.g = c;
      for (unsigned i = 0; i < kNI; ++i) {
        for (unsigned bit = 0; bit < kK; ++bit) m.l.d[i][bit] = r() & 1;
        m.l.c[i] = code().encode(toBits(m.l.d[i]));
        const unsigned e = below(40);   // a stored error: one bit (1 in 10), two (1 in 40)
        const unsigned nb = e == 0 ? 2 : e < 4 ? 1 : 0;
        unsigned b0 = kCW;
        for (unsigned k = 0; k < nb; ++k) {
          unsigned bit = below(kCW);
          while (bit == b0) bit = below(kCW);
          b0 = bit;
          if (bit < kK) m.l.d[i][bit] = !m.l.d[i][bit];
          else m.l.c[i] ^= 1u << (bit - kK);
        }
      }
      m.sd.resize(kWD), m.sm.resize(kWM);
      for (unsigned bit = 0; bit < kWD; ++bit) m.sd[bit] = r() & 1;
      m.cr = below(4) == 0;   // a CE's re-read, its store data noise
      const unsigned kind = below(8);   // the whole line (AcquirePerm's), none, or bytes
      for (unsigned y = 0; y < kWM; ++y) m.sm[y] = kind == 0 ? true : kind == 1 ? false : (r() & 1);
      full += kind == 0, none += kind == 1;
      bool u, e;
      merged(m, u, e);
      ueN += u, ceN += e;
      ++merges;
      if (m.cr) {
        ++rereads;
        rueN += u, rceN += e;
      }
      (m.cr ? d.cr_cc04h : d.mg_cc04h) = 1;
      last = c, any = true;
      live.push_back(m);
    }
    b.edge();
  }
  if (rnd && ctl.empty() && (!merges || !ceN || !ueN || !full || !none || !rereads || !rueN || !rceN)) {
    std::fprintf(stderr, "bstm: coverage: merges %u ce %u ue %u full %u none %u rereads %u rue %u rce %u\n", merges,
                 ceN, ueN, full, none, rereads, rueN, rceN);
    ++b.fails;
  }
  if (rnd)
    std::printf("bstm: coverage: reads=%u ce=%u ue=%u whole_line=%u no_bytes=%u close=%u rereads=%u rue=%u rce=%u\n",
                merges, ceN, ueN, full, none, close, rereads, rueN, rceN);
  const std::string tag = ctl.empty() ? ":" : " control " + ctl + ":";
  std::printf("bstm%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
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
      if (ctl != "nofix" && ctl != "whole" && ctl != "close" && ctl != "crmerge") {
        std::fprintf(stderr, "bstm: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "bstm: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
