//===-- bdat_tb.cpp - dcu_bdat bench: one bank's read data, check and event ===//
//
// Drives one bank's read side as dcu_bctl does: a read's rd at D1, its row
// at D2 and the SRAMs' word on rdata at D3, reads at least two cycles apart
// (the SRAM's every-other-cycle rule), with noise on row and rdata whenever
// they carry nothing (random mode), which the module must not keep. Each
// word is 8 (137,128) code words encoded with sim/skel/secded.h (the RTL's
// code bit for bit); random mode flips bits in some of them: one data bit,
// one stored check bit (MA's DI-87 (2) control: still a CE through the
// XOR), two bits, or three. Checks, every cycle: the flop behind the macro
// (dq) from D4; its recomputed check bits (rc, dcu_fix's) at D5; the event's lead at D6, only for a read with an error; and
// at D7 its valid and, with an error, UE, the code word named (the lowest UE, else the lowest CE), its
// syndrome and the row (DI-85 (b), (c)), against a value model of the
// DCU's classification.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no read; medium a read on about a
// third of the cycles; high one every other cycle; no errors in any (an
// error is rare in real traffic, so the event's gate stays closed).
// Random mode flags about one read in four as dcu_fix's (fxr), whose CE
// raises nothing (MA rev 498 (1)(f)); its UE is raised as any read's. About
// one other read in four is the EvictR's (evr, DI-256), which raises
// nothing at all, CE or UE: dcu_wb raises the victim's.
// --control noxor|cefirst|ce2any|fixce|evraise labels a control build
// (CCV_CTL_BDAT_NOXOR, CCV_CTL_BDAT_CE_FIRST, CCV_CTL_BDAT_CE2_ANY,
// CCV_CTL_BDAT_FIXCE, CCV_CTL_BDAT_EVRAISE), which must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_bdat.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "secded.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNI = 8, kK = 128, kR = 9, kCW = kK + kR, kW = kNI * kCW;   // 1,096
constexpr unsigned kWords = (kW + 31) / 32;

int g_argc;
char **g_argv;

using Word = std::vector<bool>;   // kW bits, instance i at [i*kCW, (i+1)*kCW): data, then check

struct Read {
  uint64_t c = 0;   // its D1 cycle
  unsigned row = 0;
  bool fx = false;   // dcu_fix's read: its CE raises no event (MA rev 498 (1)(f))
  bool ev = false;   // the EvictR's read: it raises nothing (DI-256)
  Word w;
};

struct Ev {
  bool v = false, ue = false;
  unsigned inst = 0, syn = 0, row = 0;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_bdat> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  ccv::skel::Secded code{kK};
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_ce = 0, cov_ue = 0, cov_chk = 0, cov_ue_ce = 0, cov_multi = 0, cov_noise = 0, cov_fxce = 0, cov_evm = 0;
  std::deque<Read> live;   // reads in flight, oldest first
  Word dq_want;
  bool dq_known = false;
  Ev ev_last;              // the payload held since the last error
  bool ev_known = false;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_bdat>(ctx.get());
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
    if (++fails <= 20) std::fprintf(stderr, "bdat: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void reset() {
    dut->rst_n = 0;
    dut->rd_cc04h = 0;
    dut->fxr_cc04h = 0;
    dut->evr_cc04h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void putWord(const Word &w) {
    for (unsigned i = 0; i < kWords; ++i) {
      uint32_t v = 0;
      for (unsigned b = 0; b < 32 && i * 32 + b < kW; ++b) v |= uint32_t(w[i * 32 + b]) << b;
      dut->rdata_cc06h[i] = v;
    }
  }
  Word getDq() const {
    Word w(kW);
    for (unsigned b = 0; b < kW; ++b) w[b] = (dut->dq_cc07h[b / 32] >> (b % 32)) & 1;
    return w;
  }
  // The value model's event for a word.
  Ev classify(const Word &w, unsigned row, bool count) {
    Ev e;
    int lowue = -1, lownz = -1;
    unsigned syn[kNI];
    unsigned nnz = 0;
    for (unsigned i = 0; i < kNI; ++i) {
      ccv::skel::Bits d(kK);
      for (unsigned b = 0; b < kK; ++b) d.setBit(b, w[i * kCW + b]);
      uint32_t chk = 0;
      for (unsigned b = 0; b < kR; ++b) chk |= uint32_t(w[i * kCW + kK + b]) << b;
      const auto r = code.decode(d, chk);
      syn[i] = r.syn;
      if (r.syn) {
        ++nnz;
        if (lownz < 0) lownz = int(i);
      }
      if (r.ded && lowue < 0) lowue = int(i);
    }
    if (lownz < 0) return e;
    e.v = true;
    e.ue = lowue >= 0;
    e.inst = unsigned(e.ue ? lowue : lownz);
    e.syn = syn[e.inst];
    e.row = row;
    if (count) {
      cov_ue += e.ue;
      cov_ce += !e.ue;
      cov_ue_ce += e.ue && lownz < lowue;
      cov_multi += nnz > 1;
    }
    return e;
  }
  // One cycle: rd, row and rdata as given; the edge; then the checks of the
  // flops' values for the next cycle.
  // A fix read's CE is masked: no lead, no second answer, no event; its UE
  // is raised as on any read (MA rev 498 (1)(c), (f)).
  static Ev masked(Ev e, bool fx, bool ev) {
    if ((fx && e.v && !e.ue) || ev) e = Ev{};
    return e;
  }
  void step(bool rd, bool fx, bool ev, unsigned row, const Word &rdata) {
    dut->rd_cc04h = rd;
    dut->fxr_cc04h = fx;
    dut->evr_cc04h = ev;
    dut->row_cc05h = row;
    putWord(rdata);
    edge();
    // cyc is now the cycle whose flop values the outputs show.
    // dq: the word of the read whose D3 was cyc - 1.
    bool lead = false, ce2 = false;
    const Read *done = nullptr;
    for (const Read &r : live) {
      if (r.c + 3 == cyc) {
        dq_want = r.w;
        dq_known = true;
      }
      if (r.c + 4 == cyc) {   // rc: each code word's check bits recomputed (dcu_fix's)
        for (unsigned i = 0; i < kNI; ++i) {
          ccv::skel::Bits d(kK);
          for (unsigned b = 0; b < kK; ++b) d.setBit(b, r.w[i * kCW + b]);
          uint32_t got = 0;
          for (unsigned b = 0; b < kR; ++b) {
            const unsigned x = i * kR + b;
            got |= uint32_t((dut->rc_cc08h[x / 32] >> (x % 32)) & 1) << b;
          }
          ++checked;
          if (got != code.encode(d)) fail("rc_cc08h differs");
        }
      }
      if (r.c + 5 == cyc) {
        const Ev e0 = classify(r.w, r.row, false);
        const Ev e = masked(e0, r.fx, r.ev);
        cov_fxce += r.fx && e0.v && !e.v;
        cov_evm += r.ev && e0.v;
        lead = e.v;
        ce2 = e.v && !e.ue;   // MA rev 460: a CE (no UE) needs its second answer
      }
      if (r.c + 6 == cyc) done = &r;
    }
    if (dq_known) {
      ++checked;
      if (getDq() != dq_want) fail("dq_cc07h differs");
    }
    ++checked;
    if (bool(dut->evl_cc09h) != lead) fail("evl_cc09h differs");
    ++checked;
    if (bool(dut->ce2_cc09h) != ce2) fail("ce2_cc09h differs");
    Ev want;
    if (done) want = masked(classify(done->w, done->row, true), done->fx, done->ev);
    ++checked;
    if (bool(dut->ev_v_cc10h) != want.v) fail("ev_v_cc10h differs");
    if (want.v) {
      ev_last = want;
      ev_known = true;
    }
    if (ev_known) {   // the payload holds from its error until the next
      ++checked;
      if (bool(dut->ev_ue_cc10h) != ev_last.ue || dut->ev_inst_cc10h != ev_last.inst ||
          dut->ev_syn_cc10h != ev_last.syn || dut->ev_row_cc10h != ev_last.row)
        fail("event payload differs");
    }
    while (!live.empty() && live.front().c + 6 <= cyc) live.pop_front();
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  Word noise() {
    Word w(kW);
    for (unsigned b = 0; b < kW; ++b) w[b] = r() & 1;
    return w;
  }
};

// A line's word: random data, each code word encoded, then (with errors)
// some code words' bits flipped.
Word line(Gen &g, const ccv::skel::Secded &code, bool errors, Bench &b) {
  Word w(kW);
  for (unsigned i = 0; i < kNI; ++i) {
    ccv::skel::Bits d(kK);
    for (unsigned bit = 0; bit < kK; ++bit) {
      const bool v = g.r() & 1;
      d.setBit(bit, v);
      w[i * kCW + bit] = v;
    }
    const uint32_t chk = code.encode(d);
    for (unsigned bit = 0; bit < kR; ++bit) w[i * kCW + kK + bit] = (chk >> bit) & 1;
  }
  if (!errors || g.below(3)) return w;   // two reads in three clean
  const unsigned nerr = 1 + (g.below(4) == 0) + (g.below(8) == 0);   // code words in error
  for (unsigned e = 0; e < nerr; ++e) {
    const unsigned i = g.below(kNI);
    switch (g.below(5)) {
    case 0:
    case 1:   // one data bit
      w[i * kCW + g.below(kK)].flip();
      break;
    case 2:   // one stored check bit
      w[i * kCW + kK + g.below(kR)].flip();
      ++b.cov_chk;
      break;
    case 3: {   // two bits
      const unsigned x = g.below(kCW);
      unsigned y = g.below(kCW - 1);
      y += y >= x;
      w[i * kCW + x].flip();
      w[i * kCW + y].flip();
      break;
    }
    default:   // three distinct bits
      for (unsigned k = 0, x = g.below(kCW - 2); k < 3; ++k) w[i * kCW + x + k].flip();
    }
  }
  return w;
}

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  Gen g(seed * 0x9e3779b97f4a7c15ull + 0xbda7);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  Word rdata = g.noise();
  unsigned row = 0;
  std::deque<Read> sched;   // reads whose row or data are still to drive
  uint64_t last_rd = 0;
  bool any_rd = false;
  for (unsigned i = 0; i < n + 7; ++i) {   // the last 7 drain the reads in flight
    const uint64_t c = b.cyc;   // this step drives cycle c
    const bool can = i < n && (!any_rd || c >= last_rd + 2);
    const bool rd = can && (scenario == "idle"     ? false
                            : scenario == "medium" ? g.below(3) == 0
                            : scenario == "high"   ? true
                                                   : (i / 256) % 2 ? true : g.below(3) == 0);
    bool row_set = false, data_set = false;
    for (const Read &r : sched) {
      if (r.c + 1 == c) {
        row = r.row;
        row_set = true;
      }
      if (r.c + 2 == c) {
        rdata = r.w;
        data_set = true;
      }
    }
    if (rnd && !row_set && g.below(2)) {
      row = g.below(512);
      ++b.cov_noise;
    }
    if (rnd && !data_set && g.below(4) == 0) rdata = g.noise();
    // dcu_fix's flag: on about one read in four in random mode, and as
    // noise on cycles with no read, which the module must ignore.
    const bool fx = rnd && g.below(4) == 0;
    // the EvictR's flag likewise, never with the fix's on a read
    const bool ev = rnd && g.below(4) == 0 && !(rd && fx);
    if (rd) {
      Read r;
      r.c = c;
      r.fx = fx;
      r.ev = ev;
      r.row = g.below(512);
      r.w = line(g, b.code, rnd, b);
      sched.push_back(r);
      b.live.push_back(r);
      last_rd = c;
      any_rd = true;
    }
    b.step(rd, fx, ev, row, rdata);
    while (!sched.empty() && sched.front().c + 2 < b.cyc) sched.pop_front();
  }
  if (rnd && (!b.cov_ce || !b.cov_ue || !b.cov_chk || !b.cov_ue_ce || !b.cov_multi || !b.cov_noise || !b.cov_fxce || !b.cov_evm)) {
    std::fprintf(stderr, "bdat: coverage: CE %u, UE %u, check bit %u, UE above a CE %u, "
                 "multi %u, noise %u, fix read's CE %u, EvictR's error %u\n", b.cov_ce, b.cov_ue, b.cov_chk,
                 b.cov_ue_ce, b.cov_multi, b.cov_noise, b.cov_fxce, b.cov_evm);
    ++b.fails;
  }
  std::printf("bdat%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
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
      if (ctl != "noxor" && ctl != "cefirst" && ctl != "ce2any" && ctl != "fixce" && ctl != "evraise") {
        std::fprintf(stderr, "bdat: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "bdat: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
