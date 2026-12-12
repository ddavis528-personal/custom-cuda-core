//===-- pf_seq_tb.cpp - dcu_pf_seq bench: the prefetcher's sequencer -----===//
//
// Drives dcu_pf_st's trigger as it arrives (its lead tl in 12, which may
// come without a trigger, the trigger in 13), refused as dcu_pf_st does
// when sfull was set in the lead's cycle (MA rev 544), in bursts that fill
// E, W and Q (SEQ_TRIGS triggers, MA rev 547; PF_SEQ_TRIGS, the unit's
// parameter, default 4), with first lines on and past both page edges and strides of 1
// to 7 either way, with noise on the payload in every cycle that carries
// none, and clr now and then. Checks every cycle sfull and the line's lead
// cl, and under cl a cycle later the line and its bank, against a value
// model of the module's pipeline. And a property of the whole: over a run
// with no clr, every taken trigger's lines inside its page (n0, n0+st, ...
// while behind end) are moved, all of them, in order.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no trigger; medium a trigger
// lead in about a fifth of the cycles; high one every cycle.
// The control build (CCV_CTL_SEQ_NO_INFLIGHT, unit dcu_pf_seq_noif) counts
// only E, W and Q in sfull, not the triggers on their way; it must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_pf_seq.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kLpg = 9, kWnx = kLpg + 2, kWpg = 32;
constexpr unsigned kNxMask = (1u << kWnx) - 1;
#ifndef PF_SEQ_TRIGS
#define PF_SEQ_TRIGS 4
#endif
constexpr int kTrigs = PF_SEQ_TRIGS, kNq = kTrigs - 2;

int g_argc;
char **g_argv;

int sxn(unsigned v) { return (v & (1u << (kWnx - 1))) ? int(v) - int(1u << kWnx) : int(v); }
int sx4(unsigned v) { return (v & 8) ? int(v) - 16 : int(v); }
bool inpg(int c) { return c >= 0 && c < int(1u << kLpg); }
bool ahd(int a, int b, bool sg) { return sg ? a < b : a > b; }
bool okl(int c, int e, bool sg) { return inpg(c) && ahd(e, c, sg); }
unsigned wrap(int v) { return unsigned(v) & kNxMask; }

struct Trig {
  uint32_t pg = 0;
  int n0 = 0, end = 0, st = 1;
};
// A trigger's lines inside its page, as Pf::issue moves them.
std::vector<int> linesOf(const Trig &t) {
  std::vector<int> v;
  const bool sg = t.st < 0;
  for (int n = t.n0; okl(n, t.end, sg); n += t.st) v.push_back(n);
  return v;
}

// The module, as the RTL holds it.
struct Model {
  bool tlq = false, clrq = false;
  bool iv = false;
  Trig i;
  bool ev = false, eok = false, elast = false;
  uint32_t epg = 0;
  int ecur = 0, enxt = 0, eend = 0, est = 1;
  bool wv = false;
  Trig w;
  std::deque<Trig> q;   // waiting behind W, oldest first
  bool cl = false, sfull = false;
  uint64_t ca = 0;
  unsigned cbk = 0;
  uint64_t cla = 0;
  unsigned cov_full = 0, cov_wte = 0, cov_edge = 0, cov_lines = 0, cov_qfull = 0;

  void step(bool tl, bool tv, const Trig &t, bool clr) {
    // ---- 14: I's next line.
    const bool isg = i.st < 0;
    const int inx = sxn(wrap(i.n0 + i.st));
    // ---- 15.
    const bool emit = ev && eok;
    const bool efree = !ev || !eok || elast;
    const bool etw = efree && wv;
    const bool eti = efree && !wv && iv;
    const bool qne = !q.empty();
    const bool wtq = etw && qne;
    const bool wti = iv && !eti && (!wv || (etw && !qne));
    const bool qti = iv && wv && !(etw && !qne);
    const int wnx = sxn(wrap(w.n0 + w.st));
    const int enn = sxn(wrap(enxt + est));
    int ncur, nnxt;
    bool nok, nlast;
    if (etw) {
      ncur = w.n0; nnxt = wnx; nok = okl(w.n0, w.end, w.st < 0); nlast = !okl(wnx, w.end, w.st < 0);
    } else if (eti) {
      ncur = i.n0; nnxt = inx; nok = okl(i.n0, i.end, isg); nlast = !okl(inx, i.end, isg);
    } else {
      ncur = enxt; nnxt = enn; nok = !elast; nlast = !okl(enn, eend, est < 0);
    }
    if (emit) ++cov_lines;
    cov_full += sfull;
    cov_wte += etw && ev;
    cov_qfull += int(q.size()) == kNq;
    cov_edge += ev && !inpg(ecur);
    // ---- 17 (from 16's flops).
    if (cl) { cla = ca; cbk = unsigned(ca & 7); }
    // ---- 16.
    const bool cl_n = emit && !clrq;
    if (ev) ca = (uint64_t(epg) << kLpg) | (unsigned(ecur) & ((1u << kLpg) - 1));
    cl = cl_n;
    // ---- 15 state.
    const bool ev_n = !clrq && (efree ? (wv || iv) : true);
    const bool ec_en = ev || wv || iv;
    const bool el_en = efree && (wv || iv);
    const bool wv_n = !clrq && (wti || wtq || (wv && !etw));
    if (el_en) {
      epg = etw ? w.pg : i.pg;
      eend = etw ? w.end : i.end;
      est = etw ? w.st : i.st;
    }
    if (ec_en) { ecur = ncur; enxt = nnxt; eok = nok; elast = nlast; }
    if (ev || wv || iv || clrq) ev = ev_n;
    Trig qo;
    if (wtq) { qo = q.front(); q.pop_front(); }
    if (qti) {
      if (int(q.size()) >= kNq) std::fprintf(stderr, "pf_seq model: Q overrun\n");
      q.push_back(i);
    }
    if (wtq) w = qo;
    else if (wti) w = i;
    if (clrq) q.clear();
    if (wv || iv || clrq) wv = wv_n;
    // sfull: next cycle's E, W, Q, I and lead in 13, SEQ_TRIGS or more.
    const bool iv_n = tlq && tv && !clr;
    sfull = int(ev_n) + int(wv_n) + int(q.size()) + int(iv_n) + int(tl) >= kTrigs;
    // ---- 14.
    if (tlq || iv) iv = iv_n;
    if (tlq) i = t;
    clrq = clr;
    tlq = tl;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_pf_seq> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;
  bool clp = false;
  // The whole-run property: lines asked and moved.
  std::deque<int> want;   // every accepted trigger's lines, in arrival order
  uint64_t n_want = 0, n_moved = 0, n_refused = 0;
  bool prop = false;   // the property holds only over a run with no clr

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_pf_seq>(ctx.get());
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
    if (++fails <= 20) std::fprintf(stderr, "pf_seq: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void reset() {
    dut->rst_n = 0;
    dut->tl_cc12h = 0;
    dut->tv_cc13h = 0;
    dut->clr_cc13h = 0;
    for (unsigned k = 0; k < 4; ++k) edge();
    dut->rst_n = 1;
    edge();
    m = Model{};
  }
  void step(bool tl, bool tv, const Trig &tr, bool clr) {
    dut->tl_cc12h = tl;
    dut->tv_cc13h = tv;
    dut->tpg_cc13h = tr.pg;
    dut->tn0_cc13h = wrap(tr.n0);
    dut->tend_cc13h = wrap(tr.end);
    dut->tst_cc13h = unsigned(tr.st) & 15;
    dut->clr_cc13h = clr;
    edge();
    m.step(tl, tv, tr, clr);
    ++checked;
    if (bool(dut->cl_cc16h) != m.cl) fail("cl_cc16h differs");
    if (bool(dut->sfull_cc16h) != m.sfull) fail("sfull_cc16h differs");
    if (clp) {
      checked += 2;
      if (dut->cla_cc17h != m.cla) fail("cla_cc17h differs");
      if (dut->cbk_cc17h != m.cbk) fail("cbk_cc17h differs");
      // The property, on the DUT's own lines.
      ++n_moved;
      const int off = int(dut->cla_cc17h & ((1u << kLpg) - 1));
      if (!prop) {
      } else if (want.empty()) fail("a line moved that no trigger asked for");
      else if (want.front() != off) fail("a line moved out of order, or one asked for lost");
      if (prop && !want.empty()) want.pop_front();
    }
    clp = dut->cl_cc16h;
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  Trig trig() {
    Trig t;
    t.pg = uint32_t(r());
    t.st = int(below(7)) + 1;
    if (below(2)) t.st = -t.st;
    const unsigned k = below(10);
    t.n0 = k == 0 ? int(below(16)) : k == 1 ? 511 - int(below(16)) : k == 2 ? int(below(40)) - 20 + (below(2) ? 512 : 0)
                                                                            : int(below(512));
    t.end = t.n0 + t.st * (int(below(7)) + 1);
    return t;
  }
};

int run(const std::string &scenario, const char *vcd, uint64_t seed) {
  Bench b(vcd);
  Gen g(0x5e9 + seed);
  b.reset();
  const bool rnd = scenario.empty();
  const bool noclr = rnd && (seed & 1);
  b.prop = noclr;
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  bool pend = false, pfull = false, sawclr = false;
  for (unsigned c = 0; c < n; ++c) {
    const bool tail = rnd && c + 64 >= n;   // drain at the end
    const bool lead = tail ? false
                    : scenario == "idle"   ? false
                    : scenario == "medium" ? g.below(5) == 0
                    : scenario == "high"   ? true
                                           : ((c / 256) % 2 ? g.below(2) == 0 : g.below(8) == 0);
    bool tv = false, clr = false;
    Trig tr;
    if (pend) {
      tr = g.trig();
      tv = g.below(4) != 0;
      if (tv && pfull) {   // dcu_pf_st refused it in 12
        tv = false;
        ++b.n_refused;
      }
    } else if (rnd && g.below(2)) {
      tr = g.trig();
      tv = g.below(2);
    }
    if (rnd && !noclr && !tail && g.below(2000) == 0) {
      clr = true;
      sawclr = true;
    }
    if (pend && tv && !clr) {
      for (int x : linesOf(tr)) b.want.push_back(x);
      b.n_want += linesOf(tr).size();
    }
    pfull = b.dut->sfull_cc16h;   // what dcu_pf_st reads with this lead in 12
    b.step(lead, tv, tr, clr);
    pend = lead;
  }
  const Model &m = b.m;
  if (rnd && !sawclr) {
    if (b.n_moved != b.n_want) {
      std::fprintf(stderr, "pf_seq: lines: %llu asked, %llu moved\n", (unsigned long long)b.n_want,
                   (unsigned long long)b.n_moved);
      ++b.fails;
    }
    std::printf("pf_seq: lines: %llu asked, %llu moved; %llu triggers refused\n", (unsigned long long)b.n_want,
                (unsigned long long)b.n_moved, (unsigned long long)b.n_refused);
  }
  if (rnd && (!m.cov_full || !b.n_refused || !m.cov_wte || !m.cov_qfull || !m.cov_edge || !m.cov_lines)) {
    std::fprintf(stderr, "pf_seq: coverage: full %u, W into E %u, Q full %u, page edge %u, lines %u\n",
                 m.cov_full, m.cov_wte, m.cov_qfull, m.cov_edge, m.cov_lines);
    ++b.fails;
  }
  if (rnd)
    std::printf("pf_seq: bins (SEQ_TRIGS %d): full %u, W into E %u, Q full %u, page edge %u, lines %u\n", kTrigs,
                m.cov_full, m.cov_wte, m.cov_qfull, m.cov_edge, m.cov_lines);
  std::printf("pf_seq: %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              rnd ? (noclr ? "random, no clr" : "random") : scenario.c_str(), (unsigned long long)b.cyc, b.checked,
              b.fails, b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "pf_seq: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, seed);
}
