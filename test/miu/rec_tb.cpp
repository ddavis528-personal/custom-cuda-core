//===-- rec_tb.cpp - miu_rec bench: the loads off the hit path -------------===//
//
// MIU spec rev 260, slice 2: miu_rec holds the records of the loads whose
// first pass did not stand, asks miu_pass for their lines one at a time,
// lowest unsent lane first, and marks the lanes of each pass's line sent,
// failed or back by the tag {record, L} the pass carries.
//
// The bench plays every neighbour: A1 (each slot spends a reservation when
// rge allows), A2 (a spent load leaves the hit path at random, with an MQ
// entry, an active mask and lane lines drawn from a few lines; a hit
// returns its reservation a few cycles on), miu_pass (picks an entry whose
// rf is up, reads its line and tag a cycle on), the outcomes of each pass
// (a failure, or a query of its lanes and then its back, each valid a
// cycle ahead of its tag, a few of each a cycle), and miu_late (frees a
// complete record a few cycles on). A value model mirrors the module cycle
// by cycle, and every cycle the bench checks rge, the record each leaving
// load took, rf and every live entry's va and tag, the queried lanes and
// dn with each live record's entry. End to end: the va read a cycle after
// a pick is the line picked, every pass's lanes share its line, every
// active lane of a freed record went back exactly once, and the bench must
// see a record full, two leaving loads in a cycle, a failure asked again,
// a record of one pass and one of 8 or more.
//
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py). Controls, each of which must fail: share-skip (a
// pass marks only its leader lane: the spec's control, caught here as
// extra passes against the model), lowest (the next request from the
// highest unsent lane) and nofail (a failure leaves its lanes sent).
//===----------------------------------------------------------------------===//
#include "Vmiu_rec.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNS = 4, kNR = 8, kNL = 32, kNE = 40, kAW = 41, kNF = 12, kNB = 4, kNQ = 4;
constexpr unsigned kLW = 5, kRW = 3, kTW = kRW + kLW, kEW = 6;
constexpr uint64_t kAM = (uint64_t(1) << kAW) - 1;

int g_argc;
char **g_argv;

template <typename W> uint64_t getb(const W &w, unsigned lsb, unsigned n) {
  uint64_t v = 0;
  for (unsigned i = 0; i < n; ++i) v |= uint64_t((w[(lsb + i) / 32] >> ((lsb + i) % 32)) & 1u) << i;
  return v;
}
template <typename W> void setb(W &w, unsigned lsb, unsigned n, uint64_t v) {
  for (unsigned i = 0; i < n; ++i) {
    const unsigned b = lsb + i;
    w[b / 32] = (w[b / 32] & ~(1u << (b % 32))) | (uint32_t((v >> i) & 1u) << (b % 32));
  }
}

struct In {
  unsigned rq = 0, rr = 0, av = 0;
  unsigned ae[kNS] = {};
  uint32_t am[kNS] = {};
  uint64_t vl[kNS][kNL] = {};
  bool pk = false;
  unsigned pe = 0;
  unsigned fv = 0, bv = 0, qv = 0;   // leads
  unsigned ft[kNF] = {}, bt[kNB] = {}, qt[kNQ] = {};
  unsigned fr = 0;
};

struct Model {
  unsigned cnt = kNR, rge = (1u << kNS) - 1;
  int tg[kNS] = {-1, -1, -1, -1};
  unsigned rrq = 0;               // returns, flopped (counted a cycle late)
  unsigned ar[kNS] = {};
  bool arv = false;               // ar written last cycle
  unsigned fv1 = 0, fv2 = 0, bv1 = 0, bv2 = 0, qv1 = 0, qv2 = 0;
  unsigned ft[kNF] = {}, bt[kNB] = {}, qt[kNQ] = {};
  bool al[kNR] = {}, ru[kNR] = {}, pm[kNR] = {}, frq[kNR] = {};
  bool nxv[kNR] = {}, nxa[kNR] = {};   // stage A found the next request (B loads it)
  unsigned nxn[kNR] = {};
  unsigned ent[kNR] = {};
  uint32_t act[kNR] = {}, snt[kNR] = {}, bk[kNR] = {};
  uint64_t vl[kNR][kNL] = {};
  unsigned ld[kNR][kNL] = {};
  uint64_t rq[kNR] = {};
  unsigned rl[kNR] = {};
  uint64_t rf = 0;
  uint32_t qm[kNQ] = {};
  bool qmv[kNQ] = {};
  unsigned dn = 0;
  Model() {
    for (auto &r : ld)
      for (auto &l : r) l = kNL - 1;
  }
};

unsigned pop(unsigned v) { return unsigned(__builtin_popcount(v)); }

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_rec> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  std::string ctl;
  Model m;

  Bench(const char *vcd_path, std::string c) : ctl(std::move(c)) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_rec>(ctx.get());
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
  void drive(const In &in) {
    dut->rq_cm00h = in.rq;
    dut->rr_cm01h = in.rr;
    dut->av_cm01h = in.av;
    uint32_t ae = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      ae |= in.ae[k] << (k * kEW);
      setb(dut->am_cm01h, k * kNL, kNL, in.am[k]);
      for (unsigned l = 0; l < kNL; ++l) setb(dut->vl_cm01h, (k * kNL + l) * kAW, kAW, in.vl[k][l]);
    }
    dut->ae_cm01h = ae;
    dut->pk_cm01h = in.pk;
    dut->pe_cm01h = in.pe;
    dut->fv_cm00h = in.fv;
    for (unsigned j = 0; j < kNF; ++j) setb(dut->ft_cm01h, j * kTW, kTW, in.ft[j]);
    dut->bv_cm00h = in.bv;
    uint32_t bt = 0, qt = 0;
    for (unsigned j = 0; j < kNB; ++j) bt |= in.bt[j] << (j * kTW);
    for (unsigned j = 0; j < kNQ; ++j) qt |= in.qt[j] << (j * kTW);
    dut->bt_cm01h = bt;
    dut->qv_cm00h = in.qv;
    dut->qt_cm01h = qt;
    dut->fr_cm01h = in.fr;
  }
  void reset() {
    dut->rst_n = 0;
    drive(In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m = Model{};
  }

  // The value model: one cycle, from the state o and the inputs in.
  Model next(const Model &o, const In &in) const {
    Model n = o;
    unsigned frq = 0;
    for (unsigned r = 0; r < kNR; ++r) frq |= unsigned(o.frq[r]) << r;
    n.cnt = o.cnt - pop(in.rq) + pop(o.rrq) + pop(frq);
    n.rrq = in.rr;
    n.rge = 0;
    for (unsigned k = 0; k < kNS; ++k) n.rge |= unsigned(n.cnt >= k + 1) << k;
    unsigned an = 0, al = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if ((in.av >> k & 1) && o.tg[k] >= 0) an |= 1u << o.tg[k];
    for (unsigned r = 0; r < kNR; ++r) al |= unsigned(o.al[r]) << r;
    const unsigned ald = (al & ~frq) | an;
    // The free set from flops only: last cycle's targets are out whether or not they left.
    unsigned tgs = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if (o.tg[k] >= 0) tgs |= 1u << o.tg[k];
    unsigned fr = ~(al & ~frq) & ~tgs & ((1u << kNR) - 1);
    for (unsigned k = 0; k < kNS; ++k) {
      n.tg[k] = -1;
      if (in.rq >> k & 1) {
        if (fr) {
          n.tg[k] = __builtin_ctz(fr);
          fr &= fr - 1;
        }
      }
    }
    bool anytg = false;
    for (unsigned k = 0; k < kNS; ++k) anytg = anytg || o.tg[k] >= 0;
    n.arv = anytg;
    if (anytg)
      for (unsigned k = 0; k < kNS; ++k) n.ar[k] = o.tg[k] >= 0 ? unsigned(o.tg[k]) : 0;
    // The ports' flops.
    n.fv1 = in.fv; n.fv2 = o.fv1;
    n.bv1 = in.bv; n.bv2 = o.bv1;
    n.qv1 = in.qv; n.qv2 = o.qv1;
    if (o.fv1) for (unsigned j = 0; j < kNF; ++j) n.ft[j] = in.ft[j];
    if (o.bv1) for (unsigned j = 0; j < kNB; ++j) n.bt[j] = in.bt[j];
    if (o.qv1) for (unsigned j = 0; j < kNQ; ++j) n.qt[j] = in.qt[j];
    // The records.
    uint32_t mpv[kNR] = {}, fk[kNR] = {}, bkm[kNR] = {};
    bool ldrq[kNR] = {}, na[kNR] = {}, pn[kNR] = {};
    uint64_t nl[kNR] = {};
    unsigned nn[kNR] = {};
    for (unsigned r = 0; r < kNR; ++r) {
      pn[r] = in.pk && o.ru[r] && o.ent[r] == in.pe;
      const uint32_t un = o.act[r] & ~o.snt[r];
      uint32_t mp = 0;
      for (unsigned l = 0; l < kNL; ++l)
        if ((un >> l & 1) && o.vl[r][l] == o.rq[r]) mp |= 1u << l;
      if (ctl == "share-skip") mp &= 1u << o.rl[r];
      mpv[r] = mp;
      const uint32_t cd = o.pm[r] ? un & ~mp : un;
      na[r] = cd != 0;
      if (cd) {
        nn[r] = ctl == "lowest" ? 31 - __builtin_clz(cd) : __builtin_ctz(cd);
        nl[r] = o.vl[r][nn[r]];
      }
      for (unsigned l = 0; l < kNL; ++l) {
        bool f = false, b = false;
        for (unsigned j = 0; j < kNF; ++j)
          f = f || ((o.fv2 >> j & 1) && o.ft[j] >> kLW == r && o.ld[r][l] == (o.ft[j] & (kNL - 1)));
        for (unsigned j = 0; j < kNB; ++j)
          b = b || ((o.bv2 >> j & 1) && o.bt[j] >> kLW == r && o.ld[r][l] == (o.bt[j] & (kNL - 1)));
        const bool live = (o.snt[r] >> l & 1) && !(o.bk[r] >> l & 1);
        if (f && live && ctl != "nofail") fk[r] |= 1u << l;
        if (b && live) bkm[r] |= 1u << l;
      }
      ldrq[r] = o.pm[r] || (o.al[r] && !o.ru[r] && un && !o.nxv[r]);
    }
    for (unsigned r = 0; r < kNR; ++r) {
      n.al[r] = ald >> r & 1;
      n.pm[r] = pn[r];
      n.frq[r] = in.fr >> r & 1;
      n.ru[r] = (pn[r] || o.frq[r]) ? false : o.nxv[r] ? o.nxa[r] : o.ru[r];
      // A2's write.
      for (unsigned k = 0; k < kNS; ++k)
        if (o.tg[k] == int(r)) {
          for (unsigned l = 0; l < kNL; ++l) n.vl[r][l] = in.vl[k][l];
          n.act[r] = in.am[k];
          n.ent[r] = in.ae[k];
        }
      // The lanes.
      if (o.frq[r]) {
        n.snt[r] = 0;
        n.bk[r] = 0;
        for (unsigned l = 0; l < kNL; ++l) n.ld[r][l] = kNL - 1;
      } else {
        const uint32_t mp = o.pm[r] ? mpv[r] : 0;
        n.snt[r] = (o.snt[r] | mp) & ~fk[r];
        n.bk[r] = o.bk[r] | bkm[r];
        for (unsigned l = 0; l < kNL; ++l)
          if (mp >> l & 1) n.ld[r][l] = o.rl[r];
      }
      n.nxv[r] = ldrq[r] && !o.frq[r];
      if (ldrq[r]) {
        n.nxa[r] = na[r];
        n.nxn[r] = nn[r];
      }
      if (o.nxv[r]) {
        n.rq[r] = o.nxa[r] ? o.vl[r][o.nxn[r]] : 0;
        n.rl[r] = o.nxa[r] ? o.nxn[r] : 0;
      }
    }
    // rf: the request up next before any pick, then the pick's entry killed.
    n.rf = 0;
    for (unsigned r = 0; r < kNR; ++r) {
      const bool run = o.frq[r] ? false : o.nxv[r] ? o.nxa[r] : o.ru[r];
      if (o.al[r] && run) n.rf |= uint64_t(1) << o.ent[r];
    }
    if (in.pk) n.rf &= ~(uint64_t(1) << in.pe);
    for (unsigned j = 0; j < kNQ; ++j)
      if (o.qv2 >> j & 1) {
        const unsigned r = o.qt[j] >> kLW, L = o.qt[j] & (kNL - 1);
        uint32_t q = 0;
        for (unsigned l = 0; l < kNL; ++l)
          if (o.ld[r][l] == L && (o.snt[r] >> l & 1) && !(o.bk[r] >> l & 1)) q |= 1u << l;
        n.qm[j] = q;
        n.qmv[j] = true;
      }
    n.dn = 0;
    for (unsigned r = 0; r < kNR; ++r)
      if ((ald >> r & 1) && !(an >> r & 1) && !o.frq[r] && ((o.bk[r] | bkm[r]) == o.act[r]))
        n.dn |= 1u << r;
    return n;
  }

  void bad(const char *what, unsigned i, uint64_t got, uint64_t want) {
    if (++fails <= 20)
      std::fprintf(stderr, "rec: cycle %llu: %s[%u] %llx, model %llx\n", (unsigned long long)cyc, what, i,
                   (unsigned long long)got, (unsigned long long)want);
  }
  void cmp(const char *what, unsigned i, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want) bad(what, i, got, want);
  }
  void check() {
    cmp("rge", 0, dut->rge_cm02h, m.rge);
    if (m.arv)
      for (unsigned k = 0; k < kNS; ++k) cmp("ar", k, getb(&dut->ar_cm02h, k * kRW, kRW), m.ar[k]);
    cmp("rf", 0, dut->rf_cm02h, m.rf);
    // va and rt: the allocated record's request, read where rf is up.
    for (unsigned r = 0; r < kNR; ++r)
      if (m.al[r] && (m.rf >> m.ent[r] & 1)) {
        cmp("va", m.ent[r], getb(dut->va_cm02h, m.ent[r] * kAW, kAW), m.rq[r]);
        cmp("rt", m.ent[r], getb(dut->rt_cm02h, m.ent[r] * kTW, kTW), r << kLW | m.rl[r]);
      }
    for (unsigned j = 0; j < kNQ; ++j)
      if (m.qmv[j]) cmp("qm", j, getb(dut->qm_cm03h, j * kNL, kNL), m.qm[j]);
    cmp("dn", 0, dut->dn_cm02h, m.dn);
    for (unsigned r = 0; r < kNR; ++r)
      if (m.al[r]) cmp("re", r, (uint64_t(dut->re_cm02h) >> (r * kEW)) & 63u, m.ent[r]);
  }
};

struct Gen {
  std::mt19937_64 rng;
  explicit Gen(uint64_t s) : rng(s) {}
  uint64_t r() { return rng(); }
  unsigned below(unsigned n) { return unsigned(rng() % n); }
  bool pct(unsigned p) { return below(100) < p; }
};

// A pass in flight, as the bench plays its outcome.
struct Pass {
  unsigned tag = 0;
  uint64_t line = 0;
  uint64_t at = 0;                // the earliest cycle of its next step
  int step = 0;                   // 0 sent, 1 queried (lanes due), 2 backing
  uint32_t lanes = 0;
  unsigned qport = 0;
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl) {
  Bench b(vcd, ctl);
  Gen g(0x4ec0);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  unsigned pload = 0, pleave = 0, ppick = 0, pfail = 10, pstep = 0;
  In prev{};
  unsigned pend_rr = 0;                         // hits whose reservation is due back
  std::deque<std::pair<uint64_t, unsigned>> hits;   // (cycle due, count)
  std::vector<Pass> passes;
  std::map<unsigned, uint64_t> freeing;         // record -> cycle its free goes
  bool ent_busy[kNE] = {};
  unsigned rec_ent[kNR] = {};
  uint32_t rec_back[kNR] = {};                  // lanes the bench has seen go back
  uint32_t rec_act[kNR] = {};
  unsigned rec_passes[kNR] = {};
  unsigned hist[kNL + 2] = {};
  unsigned cov_full = 0, cov_two = 0, cov_fail = 0, cov_back = 0, cov_big = 0, cov_one = 0, cov_free = 0;
  bool freed[kNR] = {};
  int pick_e = -1;                              // last cycle's pick
  uint64_t pick_va = 0;
  unsigned pick_rt = 0;
  unsigned leave_k[kNS] = {};
  for (unsigned i = 0; i < n; ++i) {
    if (scenario == "idle") { pload = 3; pleave = 30; ppick = 50; pstep = 40; }
    else if (scenario == "medium") { pload = 10; pleave = 40; ppick = 60; pstep = 50; }
    else if (scenario == "high") { pload = 60; pleave = 60; ppick = 95; pstep = 80; }
    else {
      const bool busy = (i / 512) % 2;
      pload = busy ? 70 : 15; pleave = busy ? 60 : 30; ppick = busy ? 70 : 90; pstep = busy ? 40 : 70;
    }
    In in{};
    const Model &o = b.m;
    // A1: spend under rge.
    unsigned spent = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if (g.pct(pload)) {
        if (o.rge >> spent & 1) { in.rq |= 1u << k; ++spent; }
        else ++cov_full;
      }
    // A2: last cycle's spenders leave or hit.
    unsigned nleave = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      if (!(prev.rq >> k & 1)) continue;
      // A2's flops carry every spender's lanes and entry, a hit's too; only
      // av says it leaves.
      in.am[k] = g.pct(10) ? uint32_t(g.r()) | 1u : g.pct(50) ? 0xffffffffu : uint32_t(g.r());
      if (!in.am[k]) in.am[k] = 1;
      const unsigned nlines = g.pct(40) ? 1 : g.pct(70) ? 1 + g.below(4) : 1 + g.below(kNL);
      uint64_t pool[kNL];
      for (unsigned j = 0; j < nlines; ++j) pool[j] = g.r() & kAM;
      for (unsigned l = 0; l < kNL; ++l) in.vl[k][l] = pool[g.below(nlines)];
      in.ae[k] = g.below(kNE);
      int e = -1;
      if (g.pct(pleave))
        for (unsigned tries = 0; tries < 16 && e < 0; ++tries) {
          const unsigned c = g.below(kNE);
          if (!ent_busy[c]) e = int(c);
        }
      if (e < 0) {
        hits.push_back({b.cyc + g.below(6), 1});
        continue;
      }
      ent_busy[e] = true;
      in.av |= 1u << k;
      in.ae[k] = unsigned(e);
      leave_k[k] = 1;
      ++nleave;
    }
    if (nleave >= 2) ++cov_two;
    // Hits return their reservations.
    unsigned rr = 0;
    while (!hits.empty() && hits.front().first <= b.cyc && rr < kNS) {
      hits.pop_front();
      ++rr;
    }
    for (unsigned k = 0; k < rr; ++k) in.rr |= 1u << k;
    (void)pend_rr;
    // miu_pass: pick an entry whose rf is up.
    const uint64_t rf = b.dut->rf_cm02h;
    if (rf && g.pct(ppick)) {
      unsigned c[kNE], nc = 0;
      for (unsigned e = 0; e < kNE; ++e)
        if (rf >> e & 1) c[nc++] = e;
      in.pk = true;
      in.pe = c[g.below(nc)];
    }
    // The outcomes: leads now, tags next cycle (prev's leads carry theirs).
    unsigned fj = 0, bj = 0, qj = 0;
    for (Pass &p : passes) {
      if (p.at > b.cyc || !g.pct(pstep)) continue;
      if (p.step == 0) {
        if (g.pct(pfail) && fj < kNF) {
          in.fv |= 1u << fj; ++fj; p.step = 9;   // its tag next cycle
        } else if (qj < kNQ) {
          in.qv |= 1u << qj; ++qj; p.step = 10;
        }
      } else if (p.step == 1) {
        if (g.pct(pfail / 2) && fj < kNF) {   // dropped at R1 (no credit, RA-28)
          in.fv |= 1u << fj; ++fj; p.step = 9;
        } else if (bj < kNB) {
          in.bv |= 1u << bj; ++bj; p.step = 11;
        }
      }
    }
    // Tags for last cycle's leads, in the order they were raised.
    {
      unsigned f = 0, bb = 0, q = 0;
      for (Pass &p : passes) {
        if (p.step == 19) { in.ft[f++] = p.tag; p.step = 99; ++cov_fail; }
        else if (p.step == 20) { p.qport = q; in.qt[q++] = p.tag; p.step = 21; p.at = b.cyc + 2; }
        else if (p.step == 21 && p.at <= b.cyc) { }
        else if (p.step == 22) { in.bt[bb++] = p.tag; p.step = 99; ++cov_back; }
      }
    }
    for (Pass &p : passes) {
      if (p.step == 9) p.step = 19;
      else if (p.step == 10) p.step = 20;
      else if (p.step == 11) p.step = 22;
    }
    // miu_late: free a complete record a few cycles on.
    for (unsigned r = 0; r < kNR; ++r)
      if ((b.dut->dn_cm02h >> r & 1) && !freeing.count(r) && !freed[r]) {
        freeing[r] = b.cyc + 1 + g.below(4);
        freed[r] = true;
      }
    for (auto it = freeing.begin(); it != freeing.end();)
      if (it->second <= b.cyc) {
        in.fr |= 1u << it->first;
        it = freeing.erase(it);
      } else {
        ++it;
      }
    // The pass's pick: the line and tag as it picks.
    if (in.pk) {
      pick_va = getb(b.dut->va_cm02h, in.pe * kAW, kAW);
      pick_rt = unsigned(getb(b.dut->rt_cm02h, in.pe * kTW, kTW));
    }
    b.drive(in);
    const Model om = b.m;
    b.edge();
    b.m = b.next(om, in);
    b.check();
    // End to end: the va read a cycle after a pick is the line picked.
    if (in.pk) pick_e = int(in.pe);
    if (pick_e >= 0) {
      const uint64_t va = getb(b.dut->va_cm02h, unsigned(pick_e) * kAW, kAW);
      const unsigned rt = unsigned(getb(b.dut->rt_cm02h, unsigned(pick_e) * kTW, kTW));
      if (va != pick_va || rt != pick_rt) {
        if (++b.fails <= 20) std::fprintf(stderr, "rec: cycle %llu: entry %d's line moved under its pick\n",
                                          (unsigned long long)b.cyc, pick_e);
      }
      Pass p;
      p.tag = rt;
      p.line = va;
      p.at = b.cyc + 2;
      passes.push_back(p);
      ++rec_passes[rt >> kLW];
      pick_e = -1;
    }
    // A query's lanes: two cycles after its tag, then it may go back.
    for (unsigned j = 0, q = 0; j < passes.size(); ++j) {
      Pass &p = passes[j];
      if (p.step != 21 || p.at != b.cyc) continue;
      (void)q;
      // Its lanes: some, every one of them on its line.
      for (unsigned j2 = 0; j2 < kNQ; ++j2)
        if (j2 == p.qport) {
          const uint32_t lanes = uint32_t(getb(b.dut->qm_cm03h, j2 * kNL, kNL));
          const unsigned r = p.tag >> kLW;
          bool ok = lanes != 0;
          for (unsigned l = 0; l < kNL; ++l)
            if (lanes >> l & 1) ok = ok && b.m.vl[r][l] == p.line;
          if (!ok && ++b.fails <= 20)
            std::fprintf(stderr, "rec: cycle %llu: tag %02x's lanes %08x are not all on its line\n",
                         (unsigned long long)b.cyc, p.tag, lanes);
        }
      p.step = 1;
      p.at = b.cyc + 1;
    }
    // Allocation records: which record each leaving load took.
    for (unsigned k = 0; k < kNS; ++k)
      if (leave_k[k]) {
        leave_k[k] = 0;
        const unsigned r = b.m.ar[k];
        rec_ent[r] = in.ae[k];
        rec_act[r] = in.am[k];
        rec_back[r] = 0;
        rec_passes[r] = 0;
        freed[r] = false;
      }
    // Backs: every lane goes back once.
    for (unsigned j = 0; j < kNB; ++j)
      if (in.bv >> j & 1) { }
    for (unsigned r = 0; r < kNR; ++r) {
      const uint32_t nb = b.m.bk[r] & ~rec_back[r];
      rec_back[r] |= nb;
    }
    // Freed records: the entry is free again; their pass count.
    for (unsigned r = 0; r < kNR; ++r)
      if (in.fr >> r & 1) {
        ent_busy[rec_ent[r]] = false;
        if (rec_back[r] != rec_act[r] && ++b.fails <= 20)
          std::fprintf(stderr, "rec: cycle %llu: record %u freed with lanes %08x of %08x back\n",
                       (unsigned long long)b.cyc, r, rec_back[r], rec_act[r]);
        ++hist[rec_passes[r] > kNL ? kNL + 1 : rec_passes[r]];
        if (rec_passes[r] == 1) ++cov_one;
        if (rec_passes[r] >= 8) ++cov_big;
        ++cov_free;
      }
    std::vector<Pass> keep;
    for (Pass &p : passes)
      if (p.step != 99) keep.push_back(p);
    passes.swap(keep);
    prev = in;
  }
  if (rnd && (!cov_full || !cov_two || !cov_fail || !cov_back || !cov_big || !cov_one || cov_free < 100)) {
    std::fprintf(stderr, "rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u "
                 "of one %u freed %u\n", cov_full, cov_two, cov_fail, cov_back, cov_big, cov_one, cov_free);
    ++b.fails;
  }
  std::printf("rec%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && ctl.empty()) {
    std::printf("rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u of one %u "
                "freed %u\n", cov_full, cov_two, cov_fail, cov_back, cov_big, cov_one, cov_free);
    std::printf("rec: passes a record took (1..32, more):");
    for (unsigned i = 1; i <= kNL + 1; ++i) std::printf(" %u", hist[i]);
    std::printf("\n");
  }
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "share-skip" && ctl != "lowest" && ctl != "nofail") {
        std::fprintf(stderr, "rec: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "rec: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
