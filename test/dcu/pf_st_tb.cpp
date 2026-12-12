//===-- pf_st_tb.cpp - dcu_pf_st bench: the prefetcher's stream table ----===//
//
// Drives dcu_pf_tin's event as it arrives (its lead in 06, valid, kind and
// line in 07), with noise on the payload in every cycle that carries none,
// and clr with a new configuration (next-line mode, STRIDE_MAX, TRAIN,
// STREAMS_USED, DISTANCE) now and then, and the running degree moving. The traffic is a few strided streams on a
// handful of pages, misses and uses, with stray lines and more pages than
// entries, so that entries hit, allocate, are replaced and are forwarded.
// Checks every cycle the trigger (tv, trep, and with tv the entry, page,
// n0, end and stride) against a value model of the module's pipeline:
// A's page match and distances against the table, with forwards from the
// events in B and C; B's pick (C's entry and last cycle's take those
// forwards; most recent hit by age, else the lowest free entry, else the
// least recently used, never C's); C's update of the picked entry as
// Pf::train (sim/dcu/dcu_pf.h) does; 11-13's next' (MA rev 543 (A)) with
// the forwards from the entry's events in 13-15 and next's write-back.
// And a property of the stream: an entry's trigger starts at or past its
// last trigger's end unless C set its stride or next in between.
// The forwards approximate the sequential table (C's entry's stride is the
// one before its write, and a forwarded hit's last is C's line, where the
// table's own compare may disagree near the stride's edge): the model holds them as the module does, and
// MA's tolerance covers them against Pf::train (rev 539 (7)).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no event; medium an event in
// about a third of the cycles; high an event every cycle.
// --control nofwd models the pick without the forwards from B and C, and
// --control nolfwd next' without the forwards from 13-15; each must fail.
// A trigger with no run-ahead left runs to FIRST_MUL (2) times the degree
// (MA rev 549); the control build dcu_pf_st_fm1 (FIRST_MUL 1 against this
// model's 2) must fail.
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
// A first trigger's degree multiple (MA rev 549), the module's FIRST_MUL.
#ifndef PF_FIRST_MUL
#define PF_FIRST_MUL 2
#endif
constexpr unsigned kFirstMul = PF_FIRST_MUL;
constexpr uint64_t kLaMask = (uint64_t(1) << kWla) - 1;
constexpr unsigned kLoMask = (1u << kLpg) - 1, kNxMask = (1u << kWnx) - 1;

bool g_rfwd = false;   // --control rfwd: the label of the control build dcu_pf_st_rfwd
bool g_fm1 = false;    // --control fm1: the label of the control build dcu_pf_st_fm1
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
  unsigned smax = 2, train = 2, nst = 32, dist = 16;
};
int sxn(unsigned v) { return (v & (1u << (kWnx - 1))) ? int(v) - int(1u << kWnx) : int(v); }

// The table and the pipeline, as the RTL holds them.
struct Model {
  // Configuration flops.
  bool nl = false, trn1 = false;
  unsigned smax = 0, train = 0, nst = 0, dist = 0;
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
  // 11-15: the trigger and next's write-back.
  bool v11 = false, tg11 = false, trep = false, setc11 = false;
  unsigned te11 = 0, f11 = 0, x11 = 0, st11 = 0, dg11 = 0;
  int dk11 = 0;
  bool dz11 = false, dd11 = false;
  uint32_t tpg11 = 0;
  bool v12 = false, tg12 = false, setc12 = false, dz12 = false, dd12 = false;
  unsigned te12 = 0, f12 = 0, x12 = 0, st12 = 0, sm12 = 0;
  int pd = 0, pd1 = 0, pl = 0, pb = 0, pbd = 0;
  uint32_t tpg12 = 0;
  bool v13 = false, v14 = false, v15 = false;
  unsigned te13 = 0, te14 = 0, te15 = 0, n13 = 0, n14 = 0, n15 = 0;
  uint32_t lw = 0;
  bool fresh[kNst] = {};   // the entry's stride or next set since its last trigger
  // Outputs (13).
  bool tv = false;
  unsigned te = 0, tn0 = 0, tend = 0, tst = 0;
  uint32_t tpg = 0;
  bool nofwd = false, nolfwd = false;
  // Bins.
  unsigned cov_refuse = 0;
  unsigned cov_fwc = 0, cov_fww = 0, cov_rep = 0, cov_multi = 0, cov_drop1 = 0, cov_trig = 0;
  unsigned cov_l13 = 0, cov_l14 = 0, cov_l15 = 0, cov_lwx = 0, cov_from = 0, cov_far = 0, cov_b = 0, cov_d = 0;

  bool older(unsigned i, unsigned j) const { return i < j ? ag[i][j] : !ag[j][i]; }

  void reset(const Cfg &c) {
    *this = Model{nofwd, nolfwd};
    takeCfg(c);
  }
  explicit Model(bool nf = false, bool nlf = false) : nofwd(nf), nolfwd(nlf) {}
  void takeCfg(const Cfg &c) {
    nl = c.nl;
    smax = c.smax;
    train = c.train;
    trn1 = c.nl || c.train < 2;
    nst = c.nst;
    dist = c.dist;
  }

  // One clock edge with inputs el (06), ev/use/la (07), clr (07) and the
  // configuration on the cc08 inputs.
  void step(bool el, bool ev, bool use, uint64_t la, bool clr, const Cfg &c, unsigned deg, bool sfull) {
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
    bool go = false, setc = false;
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
        setc = true;
        nlast = loc; nnx = loc; nst4 = 0; ncf = 0;
        if (trn1) { nst4 = 1; ncf = train; nnx = (loc + 1) & kNxMask; }
      } else if (!usec) {
        if (nl) nst4 = 1;
        else if (eq) { nst4 = d4; ncf = c0 == 3 ? 3 : c0 + 1; }
        else { nst4 = d4; ncf = 1; nnx = nxs; setc = true; }
      }
      go = nst4 != 0 && (allc ? trn1 : (nl || ncf + 1 >= train));
    }
    const bool tg = evc && go && !clrq;
    // ---- Next state.
    // ---- 12: next' and the trigger (from pre-edge state).
    const bool sg = (st12 & 8) != 0;
    auto ahd = [&](int a, int b) { return sg ? a < b : a > b; };
    auto mv = [&](int a, int p) { return sxn(unsigned(sg ? a - p : a + p) & kNxMask); };
    const bool h13 = !nolfwd && v13 && te13 == te12, h14 = !nolfwd && v14 && te14 == te12,
               h15 = !nolfwd && v15 && te15 == te12;
    int x = sxn(x12);
    if (!setc12) x = h13 ? sxn(n13) : h14 ? sxn(n14) : h15 ? sxn(n15) : x;
    const int f = int(f12);
    const int f1 = mv(f, int(sm12)), fd1 = mv(f, pd1), lim = mv(f, pl), bb = mv(f, pb), bd = mv(f, pbd),
              xd = mv(x, pd);
    const bool ax = ahd(x, f), alim = ahd(x, lim), abd = ahd(x, bd);
    const int n0 = ax ? x : f1;
    const int nend = ax ? (alim ? x : (abd ? bb : xd)) : (dd12 ? bb : fd1);
    const bool trig0 = tg12 && !dz12 && !(ax && alim);
    const bool trig = trig0 && !sfull;   // refused (MA rev 544): next not moved
    cov_refuse += v12 && trig0 && sfull;
    const int nxp = trig ? nend : x;
    uint32_t lwn = 0;
    const bool fwd = !setc12 && (h13 || h14 || h15);
    if (v12 && (trig || fwd || setc12) && !(v11 && te11 == te12) && !((w1 >> te12) & 1)) lwn = 1u << te12;
    if (v12) {
      cov_l13 += !setc12 && h13;
      cov_l14 += !setc12 && !h13 && h14;
      cov_l15 += !setc12 && !h13 && !h14 && h15;
      cov_lwx += !lwn;
      if (trig) {
        cov_from += !ax;
        cov_far += ax && abd;
        cov_b += !ax && dd12;
        cov_d += ax && !abd;
      }
    }
    // The table's next write-back (13), before 13 moves; C's own wins.
    const uint32_t lwo = lw;
    const unsigned n13o = n13;
    // 15, 14, 13.
    if (v14) { te15 = te14; n15 = n14; }
    if (v14 || v15) v15 = v14;
    if (v13) { te14 = te13; n14 = n13; }
    if (v13 || v14) v14 = v13;
    if (v12 || v13) { v13 = v12; tv = v12 && trig; }
    if (v12 || lw) lw = lwn;
    if (v12 && setc12) fresh[te12] = true;
    if (v12) {
      te13 = te12; n13 = unsigned(nxp) & kNxMask;
      te = te12; tpg = tpg12; tn0 = unsigned(n0) & kNxMask; tend = unsigned(nend) & kNxMask; tst = st12;
      if (trig) ++cov_trig;
    }
    // 11 into 12: the products.
    if (v11 || v12) { v12 = v11; tg12 = v11 && tg11; }
    if (v11) {
      const unsigned sm = (st11 & 8) ? (16 - st11) & 7 : st11 & 7;
      te12 = te11; tpg12 = tpg11; f12 = f11; x12 = x11; st12 = st11; sm12 = sm;
      setc12 = setc11; dz12 = dz11; dd12 = dd11;
      pd = int(dg11 * sm); pd1 = int((kFirstMul * dg11 + 1) * sm); pl = int(dist * sm); pb = int((dist + 1) * sm);
      pbd = dk11 * int(sm);
    }
    // C into 11.
    if (evc || v11 || trep) {
      v11 = evc;
      tg11 = tg;
      trep = evc && repc && !clrq;
    }
    if (evc) {
      te11 = e >= 0 ? unsigned(e) : 0;
      tpg11 = pgc; f11 = nlast; x11 = nnx; st11 = nst4; setc11 = setc;
      dg11 = deg; dk11 = int(dist) + 1 - int(deg); dz11 = deg == 0; dd11 = kFirstMul * deg > dist;
    }
    // Table writes (C).
    if (clr2) {
      for (unsigned i = 0; i < kNst; ++i) v[i] = false;
    } else if (evc && allc && !repc) {
      for (unsigned i = 0; i < kNst; ++i) v[i] = v[i] || ((w1 >> i) & 1);
    }
    if (e >= 0) {
      if (allc) pg[e] = pgc;
      last[e] = nlast; st[e] = nst4; cf[e] = ncf;
      for (unsigned j = 0; j < kNst; ++j)
        if (j != unsigned(e)) {
          if (unsigned(e) < j) ag[e][j] = false;
          else ag[j][e] = true;
        }
    }
    for (unsigned i = 0; i < kNst; ++i) {
      if ((lwo >> i) & 1) nx[i] = n13o;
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
  unsigned fails = 0, checked = 0, cov_seq = 0;
  Model m;
  // The stream property next' exists for: an entry's trigger starts at or
  // past its last one's end unless C set its stride or next in between
  // (no line queued twice).
  bool endv[kNst] = {};
  bool tlp = false;   // last cycle's tl_cc12h
  unsigned endl[kNst] = {};

  Bench(const char *vcd_path, bool nofwd, bool nolfwd) : m(nofwd, nolfwd) {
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
    dut->dist_cc08h = c.dist;
  }
  void reset(const Cfg &c) {
    drive(c);
    dut->rst_n = 0;
    dut->el_cc06h = 0;
    dut->ev_cc07h = 0;
    dut->clr_cc07h = 0;
    dut->deg_cc10h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m.reset(c);
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "pf_st: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  void step(bool el, bool ev, bool use, uint64_t la, bool clr, const Cfg &c, unsigned deg, bool sfull) {
    dut->deg_cc10h = deg;
    dut->sfull_cc12h = sfull;
    dut->el_cc06h = el;
    dut->ev_cc07h = ev;
    dut->euse_cc07h = use;
    dut->ela_cc07h = la & kLaMask;
    dut->clr_cc07h = clr;
    drive(c);
    edge();
    m.step(el, ev, use, la, clr, c, deg, sfull);
    ++checked;
    if (bool(dut->tv_cc13h) != m.tv) fail("tv_cc13h differs");
    if (m.tv && !tlp) fail("tv_cc13h without its lead");
    tlp = dut->tl_cc12h;
    if (bool(dut->trep_cc11h) != m.trep) fail("trep_cc11h differs");
    if (m.tv) {
      checked += 5;
      if (dut->te_cc13h != m.te) fail("te_cc13h differs");
      if (dut->tpg_cc13h != m.tpg) fail("tpg_cc13h differs");
      if (dut->tn0_cc13h != m.tn0) fail("tn0_cc13h differs");
      if (dut->tend_cc13h != m.tend) fail("tend_cc13h differs");
      if (dut->tst_cc13h != m.tst) fail("tst_cc13h differs");
    }
    if (dut->tv_cc13h) {
      const unsigned e = dut->te_cc13h % kNst;
      const int n0 = sxn(dut->tn0_cc13h), pe = sxn(endl[e]);
      const bool sg = (dut->tst_cc13h & 8) != 0;
      if (!m.fresh[e] && endv[e]) {
        ++cov_seq;
        if (sg ? n0 > pe : n0 < pe) fail("a trigger starts behind its entry's last end");
      }
      m.fresh[e] = false;
      endv[e] = true;
      endl[e] = dut->tend_cc13h;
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
    x.st = int(below(7)) + 1;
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
    const unsigned j = below(4);
    c.dist = j == 0 ? below(4) + 1 : j == 1 ? below(63) + 1 : 16;
    return c;
  }
};

int run(const std::string &scenario, const char *vcd, bool nofwd, bool nolfwd, uint64_t seed) {
  Bench b(vcd, nofwd, nolfwd);
  Gen g(0x5f7 + seed);
  Cfg c;
  b.reset(c);
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 80000 : scenario == "idle" ? 3000 : 4000;
  bool pend = false;   // last cycle's lead: its event goes on the wire now
  bool sfon = false;   // dcu_pf_seq full, in bursts
  unsigned deg = 4;    // the running degree: the throttle moves it now and then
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
    if (rnd && g.below(300) == 0) deg = g.below(8);
    // dcu_pf_seq's full flag, in bursts (MA rev 544).
    if (rnd && g.below(40) == 0) sfon = !sfon;
    const bool sfull = sfon && g.below(4) != 0;
    b.step(lead, pend, use, la, clr, c, deg, sfull);
    pend = lead;
  }
  const Model &m = b.m;
  const bool lbins = (!rnd || m.cov_refuse) && b.cov_seq && m.cov_l13 && m.cov_l14 && m.cov_l15 && m.cov_lwx && m.cov_from && m.cov_far && m.cov_b && m.cov_d;
  if (rnd && (!m.cov_fwc || !m.cov_fww || !m.cov_rep || !m.cov_multi || !m.cov_trig || !cov_clr || !cov_nl ||
              !cov_nst1 || !lbins)) {
    std::fprintf(stderr,
                 "pf_st: coverage: forward C %u, forward W %u, replacements %u, multi-hit %u, triggers %u, clr %u, "
                 "next-line %u, one stream %u\n",
                 m.cov_fwc, m.cov_fww, m.cov_rep, m.cov_multi, m.cov_trig, cov_clr, cov_nl, cov_nst1);
    ++b.fails;
  }
  if (rnd) {
    std::printf("pf_st: bins: forward C %u, forward W %u, replacements %u, multi-hit %u, triggers %u, "
                "dropped (one stream) %u\n",
                m.cov_fwc, m.cov_fww, m.cov_rep, m.cov_multi, m.cov_trig, m.cov_drop1);
    std::printf("pf_st: next' bins: forward 13 %u, 14 %u, 15 %u, no write-back %u, from from %u, "
                "past the limit's window %u, distance-bound from from %u, degree-bound %u\n",
                m.cov_l13, m.cov_l14, m.cov_l15, m.cov_lwx, m.cov_from, m.cov_far, m.cov_b, m.cov_d);
    std::printf("pf_st: stream property checked %u times\n", b.cov_seq);
  }
  std::printf("pf_st%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              nofwd ? " control nofwd:" : nolfwd ? " control nolfwd:" : g_rfwd ? " control rfwd:" : g_fm1 ? " control fm1:" : ":",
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
  bool nofwd = false, nolfwd = false;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "nofwd")) nofwd = true;
      else if (!std::strcmp(argv[i + 1], "nolfwd")) nolfwd = true;
      else if (!std::strcmp(argv[i + 1], "rfwd")) g_rfwd = true;   // names the control build dcu_pf_st_rfwd
      else if (!std::strcmp(argv[i + 1], "fm1")) g_fm1 = true;     // names the control build dcu_pf_st_fm1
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
  return run(scenario, vcd, nofwd, nolfwd, seed);
}
