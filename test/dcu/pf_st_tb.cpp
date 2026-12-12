//===-- pf_st_tb.cpp - dcu_pf_st bench: the prefetcher's stream table ----===//
//
// Drives dcu_pf_tin's event as it arrives (its lead in 06, valid, kind and
// line in 07), with noise on the payload in every cycle that carries none,
// and clr with a new configuration (next-line mode, STRIDE_MAX, TRAIN,
// STREAMS_USED) now and then. The traffic is a few strided streams on a
// handful of pages, misses and uses, with stray lines and more pages than
// entries, so that entries hit, allocate, are replaced and are forwarded.
// Checks every cycle the trigger (tv, trep, and with tv the entry, page,
// from, next and stride) against a value model of the module's pipeline:
// A's page match and distances against the table, with forwards from the
// events in B and C; B's pick (C's entry and last cycle's take those
// forwards; most recent hit by age, else the lowest free entry, else the
// least recently used, never C's); C's update of the picked entry as
// Pf::train (sim/dcu/dcu_pf.h) does.
// The forwards approximate the sequential table (C's entry's stride is the
// one before its write, and a forwarded hit's last is C's line, where the
// table's own compare may disagree near the stride's edge): the model holds them as the module does, and
// MA's tolerance covers them against Pf::train (rev 539 (7)).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no event; medium an event in
// about a third of the cycles; high an event every cycle.
// --control nofwd models the pick without the forwards from B and C; it
// must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_pf_st.h"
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

constexpr unsigned kNst = 32, kWla = 41, kLpg = 9, kWnx = kLpg + 2;
constexpr uint64_t kLaMask = (uint64_t(1) << kWla) - 1;
constexpr unsigned kLoMask = (1u << kLpg) - 1, kNxMask = (1u << kWnx) - 1;

int g_argc;
char **g_argv;

// A distance's summary as dsum: {z, p, nm}.
struct Ds {
  bool z = false, p = false, nm = false;
};
Ds dsum(unsigned lo, unsigned last, bool nl, unsigned smax) {
  const int d = int(lo) - int(last);
  Ds r;
  r.z = d == 0;
  r.p = d > 0;
  r.nm = nl ? (d == 1 || d == -1) : (d != 0 && d <= int(smax) && d >= -int(smax));
  return r;
}
int sx4(unsigned v) { return (v & 8) ? int(v) - 16 : int(v); }

struct Cfg {
  bool nl = false;
  unsigned smax = 2, train = 2, nst = 32;
};

// The table and the pipeline, as the RTL holds them.
struct Model {
  // Configuration flops.
  bool nl = false, trn1 = false;
  unsigned smax = 0, train = 0, nst = 0;
  // Table.
  bool v[kNst] = {};
  uint32_t pg[kNst] = {};
  unsigned last[kNst] = {}, nx[kNst] = {}, st[kNst] = {}, cf[kNst] = {};
  bool ag[kNst][kNst] = {};   // [i][j], i < j: i used before j
  // Pipeline.
  bool elq = false, clrq = false, clr2 = false;
  bool eva = false, usea = false;
  uint64_t laa = 0;
  bool evb = false, useb = false, fw1 = false, fw2 = false;
  uint64_t lab = 0;
  bool pm[kNst] = {};
  Ds ds[kNst], dsf1, dsf2;
  bool evc = false, usec = false, allc = false, repc = false;
  uint64_t lac = 0;
  uint32_t w1 = 0, w2 = 0;   // one-hot
  // Outputs.
  bool tv = false, trep = false;
  unsigned te = 0, tfrom = 0, tnext = 0, tst = 0;
  uint32_t tpg = 0;
  bool nofwd = false;
  // Bins.
  unsigned cov_fwc = 0, cov_fww = 0, cov_rep = 0, cov_multi = 0, cov_drop1 = 0, cov_trig = 0;

  bool older(unsigned i, unsigned j) const { return i < j ? ag[i][j] : !ag[j][i]; }

  void reset(const Cfg &c) {
    *this = Model{nofwd};
    takeCfg(c);
  }
  explicit Model(bool nf = false) : nofwd(nf) {}
  void takeCfg(const Cfg &c) {
    nl = c.nl;
    smax = c.smax;
    train = c.train;
    trn1 = c.nl || c.train < 2;
    nst = c.nst;
  }

  // One clock edge with inputs el (06), ev/use/la (07), clr (07) and the
  // configuration on the cc08 inputs.
  void step(bool el, bool ev, bool use, uint64_t la, bool clr, const Cfg &c) {
    const uint32_t w1o = w1;
    const bool evco = evc;
    // ---- A (08)
    const uint32_t pga = uint32_t(laa >> kLpg);
    const unsigned loa = unsigned(laa) & kLoMask;
    bool npm[kNst];
    Ds nds[kNst];
    for (unsigned i = 0; i < kNst; ++i) {
      npm[i] = v[i] && pg[i] == pga;
      nds[i] = dsum(loa, last[i], nl, smax);
    }
    const bool nfw1 = evb && uint32_t(lab >> kLpg) == pga;
    const Ds ndsf1 = dsum(loa, unsigned(lab) & kLoMask, nl, smax);
    const bool nfw2 = evc && uint32_t(lac >> kLpg) == pga;
    const Ds ndsf2 = dsum(loa, unsigned(lac) & kLoMask, nl, smax);
    // ---- B (09)
    bool hit[kNst], avl[kNst], inv[kNst];
    bool hw1 = false, anyhit = false, anyinv = false, anyavl = false;
    unsigned nhit = 0;
    for (unsigned i = 0; i < kNst; ++i) {
      const bool b1 = (w1 >> i) & 1, b2 = (w2 >> i) & 1;
      const bool pme = (!nofwd && b1) ? fw1 : (!nofwd && b2) ? fw2 : pm[i];
      const Ds dse = (!nofwd && b1) ? dsf1 : (!nofwd && b2) ? dsf2 : ds[i];
      hit[i] = pme && (useb ? (st[i] != 0 && (dse.z || dse.p == !(st[i] & 8))) : dse.nm);
      avl[i] = i < nst && !b1;
      inv[i] = !v[i] && avl[i];
      hw1 |= hit[i] && b1;
      anyhit |= hit[i];
      anyinv |= inv[i];
      anyavl |= avl[i];
      nhit += hit[i];
    }
    int mru = -1, lru = -1, finv = -1;
    for (unsigned i = 0; i < kNst; ++i) {
      bool m = hit[i], l = avl[i];
      for (unsigned j = 0; j < kNst; ++j)
        if (j != i) {
          if (hit[j] && older(i, j)) m = false;
          if (avl[j] && older(j, i)) l = false;
        }
      if (m) mru = int(i);
      if (l) lru = int(i);
      if (inv[i] && finv < 0) finv = int(i);
    }
    if (hw1)
      for (unsigned i = 0; i < kNst; ++i)
        if ((w1 >> i) & 1) mru = int(i);
    const bool alloc = !anyhit && !useb;
    uint32_t sel = 0;
    if (mru >= 0) sel = 1u << mru;
    else if (alloc && anyinv) sel = 1u << finv;
    else if (alloc && lru >= 0) sel = 1u << lru;
    const bool wr = evb && !clrq && (anyhit || (!useb && anyavl));
    if (evb && !clrq) {
      cov_fwc += hw1;
      for (unsigned i = 0; i < kNst; ++i) cov_fww += hit[i] && ((w2 >> i) & 1);
      cov_multi += nhit > 1;
      cov_drop1 += !useb && !anyhit && !anyavl;
    }
    // ---- C (10): the picked entry's update.
    const uint32_t pgc = uint32_t(lac >> kLpg);
    const unsigned loc = unsigned(lac) & kLoMask;
    int e = -1;
    for (unsigned i = 0; i < kNst; ++i)
      if ((w1 >> i) & 1) e = int(i);
    unsigned nlast = 0, nnx = 0, nst4 = 0, ncf = 0;
    bool go = false;
    if (e >= 0 || evc) {
      const unsigned l0 = e >= 0 ? last[e] : 0, x0 = e >= 0 ? nx[e] : 0;
      const unsigned s0 = e >= 0 ? st[e] : 0, c0 = e >= 0 ? cf[e] : 0;
      const unsigned d4 = (loc - l0) & 15;
      const unsigned nxs = ((loc << 1) - l0) & kNxMask;
      const bool eq = d4 == s0;
      // last always becomes C's line (a use is written only on a hit, at
      // or ahead of last).
      nlast = loc; nnx = x0; nst4 = s0; ncf = c0;
      if (allc) {
        nlast = loc; nnx = loc; nst4 = 0; ncf = 0;
        if (trn1) { nst4 = 1; ncf = train; nnx = (loc + 1) & kNxMask; }
      } else if (!usec) {
        if (nl) nst4 = 1;
        else if (eq) { nst4 = d4; ncf = c0 == 3 ? 3 : c0 + 1; }
        else { nst4 = d4; ncf = 1; nnx = nxs; }
      }
      go = nst4 != 0 && (allc ? trn1 : (nl || ncf + 1 >= train));
    }
    const bool tg = evc && go && !clrq;
    // ---- Next state.
    // Trigger (11).
    if (evc || tv || trep) {
      tv = tg;
      trep = evc && repc && !clrq;
    }
    if (tg) {
      te = e >= 0 ? unsigned(e) : 0;
      tpg = pgc;
      tfrom = nlast;
      tnext = nnx;
      tst = nst4;
      ++cov_trig;
    }
    // Table writes (C).
    if (clr2) {
      for (unsigned i = 0; i < kNst; ++i) v[i] = false;
    } else if (evc && allc && !repc) {
      for (unsigned i = 0; i < kNst; ++i) v[i] = v[i] || ((w1 >> i) & 1);
    }
    if (e >= 0) {
      if (allc) pg[e] = pgc;
      last[e] = nlast; nx[e] = nnx; st[e] = nst4; cf[e] = ncf;
      for (unsigned j = 0; j < kNst; ++j)
        if (j != unsigned(e)) {
          if (unsigned(e) < j) ag[e][j] = false;
          else ag[j][e] = true;
        }
    }
    if (evc && repc && !clrq) ++cov_rep;
    // B into C.
    if (evb || evc) {
      evc = wr;
      w1 = wr ? sel : 0;
    }
    if (wr) { usec = useb; lac = lab; allc = alloc; repc = alloc && !anyinv; }
    if (evco || w2) w2 = evco ? w1o : 0;
    // Configuration (before clr2/clrq move).
    const bool cf_en = clrq || clr2;
    // Pipeline registers that read pre-edge values are set together.
    const bool evb_n = eva && !clrq && !clr2;
    if (eva || evb) evb = evb_n;
    if (eva) {
      useb = usea; lab = laa;
      for (unsigned i = 0; i < kNst; ++i) { pm[i] = npm[i]; ds[i] = nds[i]; }
      fw1 = nfw1; dsf1 = ndsf1; fw2 = nfw2; dsf2 = ndsf2;
    }
    if (cf_en) takeCfg(c);
    if (clrq || clr2) clr2 = clrq;
    const bool eva_n = elq && ev;
    if (elq || eva) eva = eva_n;
    if (elq) { usea = use; laa = la & kLaMask; }
    clrq = clr;
    elq = el;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_pf_st> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;

  Bench(const char *vcd_path, bool nofwd) : m(nofwd) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_pf_st>(ctx.get());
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
  void drive(const Cfg &c) {
    dut->nl_cc08h = c.nl;
    dut->smax_cc08h = c.smax;
    dut->train_cc08h = c.train;
    dut->nst_cc08h = c.nst;
  }
  void reset(const Cfg &c) {
    drive(c);
    dut->rst_n = 0;
    dut->el_cc06h = 0;
    dut->ev_cc07h = 0;
    dut->clr_cc07h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m.reset(c);
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "pf_st: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void step(bool el, bool ev, bool use, uint64_t la, bool clr, const Cfg &c) {
    dut->el_cc06h = el;
    dut->ev_cc07h = ev;
    dut->euse_cc07h = use;
    dut->ela_cc07h = la & kLaMask;
    dut->clr_cc07h = clr;
    drive(c);
    edge();
    m.step(el, ev, use, la, clr, c);
    ++checked;
    if (bool(dut->tv_cc11h) != m.tv) fail("tv_cc11h differs");
    if (bool(dut->trep_cc11h) != m.trep) fail("trep_cc11h differs");
    if (m.tv) {
      checked += 5;
      if (dut->te_cc11h != m.te) fail("te_cc11h differs");
      if (dut->tpg_cc11h != m.tpg) fail("tpg_cc11h differs");
      if (dut->tfrom_cc11h != m.tfrom) fail("tfrom_cc11h differs");
      if (dut->tnext_cc11h != m.tnext) fail("tnext_cc11h differs");
      if (dut->tst_cc11h != m.tst) fail("tst_cc11h differs");
    }
  }
};

// Traffic: a few streams, each a page and a line moving by its stride.
struct Gen {
  std::mt19937_64 r;
  struct Str {
    uint32_t pg = 0;
    int lo = 0, st = 1;
  } s[6];
  uint32_t pages[40];
  explicit Gen(uint64_t seed) : r(seed) {
    for (auto &p : pages) p = uint32_t(r());
    for (auto &x : s) renew(x);
  }
  unsigned below(unsigned n) { return unsigned(r() % n); }
  void renew(Str &x) {
    x.pg = pages[below(40)];
    x.lo = int(below(1u << kLpg));
    x.st = int(below(4)) + 1;
    if (below(2)) x.st = -x.st;
  }
  // An event: mostly a stream's next line (a miss) or a line it has
  // passed or reached (a use); sometimes a stray line.
  void ev(bool &use, uint64_t &la) {
    if (below(10) == 0) {
      use = below(3) == 0;
      la = (uint64_t(pages[below(40)]) << kLpg) | below(1u << kLpg);
      return;
    }
    Str &x = s[below(6)];
    use = below(3) == 0;
    int lo = x.lo;
    if (use) {
      lo = x.lo - x.st * int(below(3));
    } else {
      x.lo += below(8) == 0 ? x.st + (below(2) ? 1 : -1) : x.st;
      lo = x.lo;
      if (below(64) == 0) x.st = -x.st;
    }
    if (lo < 0 || lo > int(kLoMask)) {
      renew(x);
      lo = x.lo;
    }
    la = (uint64_t(x.pg) << kLpg) | unsigned(lo);
  }
  Cfg cfg() {
    Cfg c;
    c.nl = below(6) == 0;
    c.smax = below(7) + 1;
    c.train = below(3) + 1;
    const unsigned k = below(8);
    c.nst = k == 0 ? 1 : k == 1 ? below(31) + 1 : 32;
    return c;
  }
};

int run(const std::string &scenario, const char *vcd, bool nofwd, uint64_t seed) {
  Bench b(vcd, nofwd);
  Gen g(0x5f7 + seed);
  Cfg c;
  b.reset(c);
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 80000 : scenario == "idle" ? 3000 : 4000;
  bool pend = false;   // last cycle's lead: its event goes on the wire now
  unsigned cfgwait = 0;
  unsigned cov_clr = 0, cov_nl = 0, cov_nst1 = 0;
  for (unsigned i = 0; i < n; ++i) {
    const bool lead = scenario == "idle"     ? false
                      : scenario == "medium" ? g.below(3) == 0
                      : scenario == "high"   ? true
                                             : (i / 512) % 2 ? g.below(4) != 0 : g.below(3) == 0;
    bool use = false, clr = false;
    uint64_t la = 0;
    if (pend) g.ev(use, la);
    else if (rnd && g.below(2)) {
      use = g.below(2);
      la = g.r() & kLaMask;
    }
    // A clr comes with a new configuration, held from the cycle before.
    if (cfgwait) {
      if (--cfgwait == 0) clr = true;
    } else if (rnd && g.below(1500) == 0) {
      c = g.cfg();
      cfgwait = 1;
      cov_nl += c.nl;
      cov_nst1 += c.nst == 1;
    }
    cov_clr += clr;
    b.step(lead, pend, use, la, clr, c);
    pend = lead;
  }
  const Model &m = b.m;
  if (rnd && (!m.cov_fwc || !m.cov_fww || !m.cov_rep || !m.cov_multi || !m.cov_trig || !cov_clr || !cov_nl ||
              !cov_nst1)) {
    std::fprintf(stderr,
                 "pf_st: coverage: forward C %u, forward W %u, replacements %u, multi-hit %u, triggers %u, clr %u, "
                 "next-line %u, one stream %u\n",
                 m.cov_fwc, m.cov_fww, m.cov_rep, m.cov_multi, m.cov_trig, cov_clr, cov_nl, cov_nst1);
    ++b.fails;
  }
  if (rnd)
    std::printf("pf_st: bins: forward C %u, forward W %u, replacements %u, multi-hit %u, triggers %u, "
                "dropped (one stream) %u\n",
                m.cov_fwc, m.cov_fww, m.cov_rep, m.cov_multi, m.cov_trig, m.cov_drop1);
  std::printf("pf_st%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", nofwd ? " control nofwd:" : ":",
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
  bool nofwd = false;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "nofwd")) nofwd = true;
      else {
        std::fprintf(stderr, "pf_st: unknown control %s\n", argv[i + 1]);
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
        std::fprintf(stderr, "pf_st: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, nofwd, seed);
}
