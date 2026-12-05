//===-- out_tb.cpp - miu_out bench: ccv_miu_ooe_cmpl, its one driver -------===//
//
// Drives miu_out as its neighbours do. A hit event on cycle c (R2): its
// lead (miu_rcap's rv) at c - 1; at c every rsp slot's capture (read_data,
// and check_bits from the SECDED encoder, sim/skel/secded.h, with one or
// two bits flipped in a word now and then: a CE or a UE), and miu_rsp's R1
// flops per data slot (dv, ps, am, each lane's line select, rob_tag,
// done_row, rs_idx). A late completion is miu_late's: picked at c - 1 on a
// slot the cycle-c hits leave free and whose cr stands (its lead dl at
// c - 1), its valid at c, its payload at c + 1. OOE returns each valid's
// credit two cycles after the valid launches (its no-flop end's capture,
// then its credit flop). Noise on the payload wires in other cycles
// (random mode).
// Checks, every cycle: the valid (a hit that no flagged slot of its active
// lanes withholds, or a late one) a cycle after its R2, wh (a hit
// withheld), the payload a cycle after the valid (the hit's echo, or the
// record's, with its mlc_miss), and that no assertion fires.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario. Controls,
// each of which must fail: collide (a late completion on a hit's slot: the
// collide assertion), stall (OOE stops returning credits: credit_floor),
// noflag (the bench's value model never withholds) and late (a record's
// payload taken a cycle late in the value model).
//===----------------------------------------------------------------------===//
#include "Vmiu_out.h"
#include "ccv_params.h"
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
#include <type_traits>

namespace {

constexpr unsigned kNS = ccv::kMiuPipes, kNL = ccv::kWLaneMask, kWD = ccv::kWData, kWW = kWD / 32,
                   kKW = ccv::kDcuEccCheckW, kK = 128, kR = 9, kSB = 2, kLB = 7, kXW = kSB + kLB,
                   kTW = ccv::prov::kWRobTag, kDW = 2, kIW = ccv::prov::kWRsIdx, kDep = ccv::kCreditDepth, kCRT = 3;
static_assert(kNS == 4, "kSB assumes 4 slots");

enum Ctl { kNone, kCollide, kStall, kNoFlag, kLate };

int g_argc;
char **g_argv;

using ccv::skel::Bits;
using ccv::skel::Secded;

template <class W> void setW(W &w, unsigned lsb, unsigned n, uint64_t v) {
  if constexpr (std::is_integral_v<W>) {
    const W m = W(((n >= 64) ? ~0ull : ((1ull << n) - 1)) << lsb);
    w = W((w & ~m) | (W(v << lsb) & m));
    return;
  } else
  for (unsigned i = 0; i < n; ++i) {
    const unsigned p = lsb + i;
    if (v >> i & 1u) w[p / 32] |= 1u << (p % 32);
    else w[p / 32] &= ~(1u << (p % 32));
  }
}
template <class W> uint64_t getW(const W &w, unsigned lsb, unsigned n) {
  if constexpr (std::is_integral_v<W>) return (uint64_t(w) >> lsb) & ((n >= 64) ? ~0ull : ((1ull << n) - 1));
  else {
  uint64_t v = 0;
  for (unsigned i = 0; i < n; ++i) {
    const unsigned p = lsb + i;
    v |= uint64_t(w[p / 32] >> (p % 32) & 1u) << i;
  }
  return v;
  }
}

struct Echo { unsigned rt = 0, dr = 0, ri = 0; uint32_t lm = 0; };
struct Hit { bool dv = false, ps = false; Echo e; uint8_t sel[kNL] = {}; };
struct Late { bool v = false, mlc = false; Echo e; };
struct Cyc {
  uint32_t rd[kNS][kWW] = {}, cb[kNS][(kKW + 31) / 32] = {};
  bool flag[kNS] = {};
  Hit h[kNS];
  Late l[kNS];
};

struct Gen {
  std::mt19937_64 r;
  Secded sec{kK};
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  Echo echo() { return {below(1u << kTW), below(1u << kDW), below(1u << kIW), uint32_t(r())}; }
  // rsp slot k's line and check bits; flagged now and then (bad: a word's
  // check bits off by one or two bits).
  void line(Cyc &c, unsigned k, unsigned bad_pct) {
    for (unsigned j = 0; j < kWW; ++j) c.rd[k][j] = uint32_t(r());
    for (auto &x : c.cb[k]) x = 0;
    for (unsigned w = 0; w < kWD / kK; ++w) {
      Bits d(kK);
      for (unsigned j = 0; j < kK / 32; ++j) d.set(32 * j, 32, c.rd[k][w * (kK / 32) + j]);
      setW(c.cb[k], w * kR, kR, sec.encode(d));
    }
    c.flag[k] = below(100) < bad_pct;
    if (c.flag[k]) {
      const unsigned w = below(kWD / kK), b = below(kR);
      setW(c.cb[k], w * kR + b, 1, getW(c.cb[k], w * kR + b, 1) ^ 1u);
      if (below(2)) {   // a second bit: a UE's look
        const unsigned b2 = (b + 1 + below(kR - 1)) % kR;
        setW(c.cb[k], w * kR + b2, 1, getW(c.cb[k], w * kR + b2, 1) ^ 1u);
      }
    }
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_out> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->fatalOnError(false);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_out>(ctx.get());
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
  // Cycle c's R2 wires (13) and miu_late's valid; the payload of last
  // cycle's late valids (14); the leads for c + 1; the credit returns.
  void drive(const Cyc &c, const Cyc &prev, unsigned rv_next, bool ll_next, unsigned cg) {
    auto &d = *dut;
    d.rv_cm12h = rv_next;
    d.ll_cm12h = ll_next;
    d.cg_cm14h = cg;
    unsigned dv = 0, ps = 0, lv = 0, lc = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      for (unsigned j = 0; j < kWW; ++j) d.rd_cm13h[k * kWW + j] = c.rd[k][j];
      setW(d.cb_cm13h, k * kKW, 32, c.cb[k][0]);
      setW(d.cb_cm13h, k * kKW + 32, 32, c.cb[k][1]);
      setW(d.cb_cm13h, k * kKW + 64, kKW - 64, c.cb[k][2]);
    }
    for (unsigned a = 0; a < kNS; ++a) {
      const Hit &h = c.h[a];
      dv |= unsigned(h.dv) << a;
      ps |= unsigned(h.ps) << a;
      d.am_cm13h[a] = h.e.lm;
      setW(d.rt_cm13h, a * kTW, kTW, h.e.rt);
      setW(d.dr_cm13h, a * kDW, kDW, h.e.dr);
      setW(d.ri_cm13h, a * kIW, kIW, h.e.ri);
      for (unsigned l = 0; l < kNL; ++l) setW(d.xs_cm13h, (a * kNL + l) * kXW + kLB, kSB, h.sel[l]);
      lv |= unsigned(c.l[a].v) << a;
      const Late &p = prev.l[a];
      lc |= unsigned(p.mlc) << a;
      setW(d.lt_cm14h, a * kTW, kTW, p.e.rt);
      setW(d.ld_cm14h, a * kDW, kDW, p.e.dr);
      setW(d.li_cm14h, a * kIW, kIW, p.e.ri);
      d.lm_cm14h[a] = p.e.lm;
    }
    d.dv_cm13h = dv;
    d.ps_cm13h = ps;
    d.lv_cm13h = lv;
    d.lc_cm14h = lc;
  }
};

int run(const std::string &scenario, const char *vcd, Ctl ctl, const char *cname) {
  Bench b(vcd);
  Gen g(0x0a7c);
  auto &d = *b.dut;
  d.rst_n = 0;
  d.rv_cm12h = 0;
  d.ll_cm12h = 0;
  d.lv_cm13h = 0;
  d.dv_cm13h = 0;
  d.cg_cm14h = 0;
  for (unsigned i = 0; i < 4; ++i) b.edge();
  d.rst_n = 1;
  b.edge();   // the flopped reset releases a cycle on (RST-1)
  b.edge();

  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  const unsigned hit_pct = scenario == "idle" ? 0 : scenario == "medium" ? 30 : scenario == "high" ? 90 : 0;
  Cyc cur{}, prev{}, nxt{};
  std::deque<unsigned> ret(3, 0);     // OOE's credit returns, two cycles behind each valid
  unsigned cov_wh = 0, cov_late = 0, cov_hit = 0, cov_ps = 0, cov_floor = 0;
  // Expected: the valids and wh from last cycle's inputs, the payload from
  // the cycle before's.
  unsigned want_v = 0, want_wh = 0;
  Echo want_e[kNS]{};
  bool want_mc[kNS]{}, want_late[kNS]{};
  unsigned pv = 0;                     // last cycle's expected valids (their payload now)
  bool have = false;
  // Plan the first cycle's events.
  auto plan = [&](Cyc &c, bool use_cr, unsigned crv, unsigned i) {
    // A clock-gating scenario holds what no event moves (a slot's line, a
    // hit's echo and selects, a late one's echo), so its input activity
    // follows its event rate (CG-3: idle < medium < high); the random run
    // redraws everything each cycle.
    if (rnd) {
      c = Cyc{};
    } else {
      for (unsigned a = 0; a < kNS; ++a) c.h[a].dv = c.h[a].ps = c.l[a].v = false;
    }
    const unsigned hp = rnd ? ((i / 200) % 2 ? 85 : 25) : hit_pct;
    const unsigned bad = rnd ? 12 : 4;
    for (unsigned k = 0; k < kNS; ++k)
      if (rnd || g.below(100) < hp) g.line(c, k, bad);
    for (unsigned a = 0; a < kNS; ++a) {
      Hit &h = c.h[a];
      h.dv = g.below(100) < hp;
      h.ps = h.dv && g.below(8) == 0;
      if (rnd || h.dv) {
        h.e = g.echo();
        for (unsigned l = 0; l < kNL; ++l) h.sel[l] = uint8_t(g.below(kNS));
      }
    }
    const unsigned lp = scenario == "idle" ? 0 : scenario == "medium" ? 20 : scenario == "high" ? 40 : 45;
    for (unsigned a = 0; a < kNS; ++a) {
      const bool hitv = c.h[a].dv && !c.h[a].ps;
      bool v = g.below(100) < lp && (!use_cr || (crv >> a & 1u));
      if (hitv && !(ctl == kCollide && i > 500)) v = false;
      c.l[a].v = v;
      if (rnd || v) {
        c.l[a].mlc = g.below(2);
        c.l[a].e = g.echo();
      }
    }
    if (rnd && !c.h[0].dv && g.below(3) == 0)   // noise on idle wires
      for (unsigned a = 0; a < kNS; ++a) c.h[a].e = g.echo();
  };
  // The first cycle carries nothing: its leads were never driven.
  nxt = Cyc{};
  for (unsigned i = 0; i < n; ++i) {
    prev = cur;
    cur = nxt;
    // The leads for cycle i + 1: plan it now, reading cr as miu_late does.
    plan(nxt, true, unsigned(d.cr_cm14h), i + 1);
    unsigned rv = 0;
    bool ll = false;
    for (unsigned a = 0; a < kNS; ++a) {
      rv |= unsigned(nxt.h[a].dv) << a;
      ll = ll || nxt.l[a].v;
    }
    if (rnd && !rv && g.below(4) == 0) rv = 1u << g.below(kNS);   // a response with no hit
    if (rnd && !ll && g.below(4) == 0) ll = true;                 // a record waits, none picked
    // OOE's return now: the valid launched two cycles ago.
    unsigned cg = ret.front();
    ret.pop_front();
    if (ctl == kStall && i > 300) cg = 0;
    b.drive(cur, prev, rv, ll, cg);
    b.edge();
    ret.push_back(unsigned(d.cv_cm14h));
    if (Verilated::gotError() || b.ctx->gotFinish()) {
      ++b.fails;
      std::fprintf(stderr, "out: cycle %llu: an assertion fired\n", (unsigned long long)b.cyc);
      break;
    }
    // This edge took cycle i's R2 (cur) into the valid; the payload of
    // last cycle's (prev's hits, cur's late payload wires carry prev's).
    unsigned ev = 0, ew = 0;
    Echo ee[kNS];
    bool em[kNS], el[kNS];
    for (unsigned a = 0; a < kNS; ++a) {
      const Hit &h = cur.h[a];
      const bool hitv = h.dv && !h.ps;
      bool fl = false;
      for (unsigned l = 0; l < kNL; ++l)
        if (h.e.lm >> l & 1u) fl = fl || cur.flag[h.sel[l]];
      if (ctl == kNoFlag) fl = false;
      const bool w = hitv && fl;
      const bool late = cur.l[a].v;
      ev |= unsigned((hitv && !w) || late) << a;
      ew |= unsigned(w) << a;
      el[a] = late;
      ee[a] = late ? (ctl == kLate ? nxt.l[a].e : cur.l[a].e) : h.e;
      em[a] = late && (ctl == kLate ? nxt.l[a].mlc : cur.l[a].mlc);
      cov_wh += w;
      cov_late += late;
      cov_hit += hitv && !w;
      cov_ps += h.dv && h.ps;
    }
    // The valids and wh of this edge.
    ++b.checked;
    if ((unsigned(d.cv_cm14h) != ev || unsigned(d.wh_cm14h) != ew) && ++b.fails <= 20)
      std::fprintf(stderr, "out: cycle %llu: valid %x wh %x, want %x %x\n", (unsigned long long)b.cyc,
                   unsigned(d.cv_cm14h), unsigned(d.wh_cm14h), ev, ew);
    // The payload of last edge's valids lands now.
    if (have)
      for (unsigned a = 0; a < kNS; ++a) {
        if (!(pv >> a & 1u)) continue;
        ++b.checked;
        const Echo &e = want_e[a];
        const bool ok = getW(d.rt_cm15h, a * kTW, kTW) == e.rt && getW(d.dr_cm15h, a * kDW, kDW) == e.dr &&
                        getW(d.ri_cm15h, a * kIW, kIW) == e.ri && uint32_t(d.lm_cm15h[a]) == e.lm &&
                        bool(d.mc_cm15h >> a & 1u) == want_mc[a];
        if (!ok && ++b.fails <= 20)
          std::fprintf(stderr, "out: cycle %llu: slot %u payload differs (%s)\n", (unsigned long long)b.cyc, a,
                       want_late[a] ? "late" : "hit");
      }
    // The late payload's wires are driven a cycle on (prev in drive), so
    // the record's expected echo is cur's late, carried next cycle.
    pv = ev;
    for (unsigned a = 0; a < kNS; ++a) {
      want_e[a] = ee[a];
      want_mc[a] = em[a];
      want_late[a] = el[a];
    }
    have = true;
    for (unsigned a = 0; a < kNS; ++a) cov_floor += !(d.cr_cm14h >> a & 1u);
  }
  if (rnd && ctl == kNone && (!cov_wh || !cov_late || !cov_hit || !cov_ps || !cov_floor)) {
    std::fprintf(stderr, "out: coverage: withheld %u, late %u, hits %u, pass msgs %u, cr low %u\n", cov_wh,
                 cov_late, cov_hit, cov_ps, cov_floor);
    ++b.fails;
  }
  std::printf("out%s%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", ctl ? " control " : ":",
              ctl ? cname : "", ctl ? ":" : "", rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc,
              b.checked, b.fails, b.fails ? "FAIL" : "PASS");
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
      ctl = c == "collide" ? kCollide : c == "stall" ? kStall : c == "noflag" ? kNoFlag : c == "late" ? kLate : kNone;
      if (ctl == kNone) {
        std::fprintf(stderr, "out: unknown control %s\n", cname);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "out: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, cname);
}
