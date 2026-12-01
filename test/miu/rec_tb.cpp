//===-- rec_tb.cpp - miu_rec bench: the loads off the hit path -------------===//
//
// MIU spec rev 260, slice 2: miu_rec holds the records of the loads whose
// first pass did not stand, asks miu_pass for their lines, lowest unsent
// lane first, and marks the lanes of each pass's line sent, failed or back
// by the tag {record, L} the pass carries. MA rev 272: each record's
// requests run in three stages (nx, vn, rq), so a record may be picked
// every cycle; rm says a request stands past the one picked, vn and tn
// carry it, and no two requests of a record in the stages share a line
// (S1 skips the lines of vn and rq exactly, and nx's by a 4-bit hash).
//
// The bench plays every neighbour: A1 (each slot spends a reservation when
// rge allows), A2 (a spent load leaves the hit path at random, with an MQ
// entry, an active mask and lane lines drawn from a few lines; a hit
// returns its reservation a few cycles on), miu_pass (picks an entry whose
// rf is up, the entry again only while rm stands, and reads its line and
// tag a cycle on: vn and tn after a pick of the same entry, va and rt
// otherwise), the outcomes of each pass
// (a failure, or a query of its lanes and then its back, each valid a
// cycle ahead of its tag, a few of each a cycle), and miu_late (frees a
// complete record a few cycles on). A value model mirrors the module cycle
// by cycle, and every cycle the bench checks rge, the record each leaving
// load took, rf and every live entry's va and tag, the queried lanes and
// dn with each live record's entry, and rm, vn and tn where they stand.
// End to end: the line read a cycle after a pick is the line picked, no
// pass of a (record, line) stands while another is picked, every pass's
// lanes share its line, every
// active lane of a freed record went back exactly once, and the bench must
// see a record full, two leaving loads in a cycle, a failure asked again,
// a record of one pass and one of 8 or more, a hundred back-to-back picks,
// runs of three, and a request held back by nx's hash.
//
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py). Controls, each of which must fail: share-skip (a
// pass marks only its leader lane: the spec's control, caught here as
// extra passes against the model), lowest (the next request from the
// highest unsent lane), nofail (a failure leaves its lanes sent) and
// nxline (S1 blind to nx's line, so a line is asked for twice). REC_DBG
// set traces the first 60 cycles.
//===----------------------------------------------------------------------===//
#include "Vmiu_rec.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cstdlib>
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
  bool al[kNR] = {}, pm[kNR] = {}, frq[kNR] = {};
  bool rqv[kNR] = {}, vnv[kNR] = {}, na[kNR] = {}, tr[kNR] = {};   // the stages: rq, vn, nx
  unsigned nx[kNR] = {};          // nx: a lane
  uint64_t vn[kNR] = {};          // vn: a line and its lane
  unsigned vnl[kNR] = {};
  uint32_t eq[kNR] = {}, eqn[kNR] = {};   // the lanes on rq's line, on vn's
  uint64_t hdef = 0;              // S1 searches the hash shut a lane out of (not compared)
  unsigned ent[kNR] = {};
  uint32_t act[kNR] = {}, snt[kNR] = {}, bk[kNR] = {};
  uint64_t vl[kNR][kNL] = {};
  unsigned ld[kNR][kNL] = {};
  uint64_t rq[kNR] = {};
  unsigned rl[kNR] = {};
  uint64_t rf = 0, rm = 0;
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
    uint32_t bkmv[kNR] = {};
    bool r1[kNR] = {}, r2[kNR] = {};
    for (unsigned r = 0; r < kNR; ++r) {
      const bool pn = in.pk && o.al[r] && o.ent[r] == in.pe;
      const uint32_t un = o.act[r] & ~o.snt[r];
      uint32_t fk = 0, bkm = 0;
      bool fel = false, fm = false;
      for (unsigned j = 0; j < kNF; ++j)
        if ((o.fv2 >> j & 1) && o.ft[j] >> kLW == r) {
          fm = true;
          fel = fel || (o.ft[j] & (kNL - 1)) == o.rl[r];
        }
      for (unsigned l = 0; l < kNL; ++l) {
        bool f = false, b = false;
        for (unsigned j = 0; j < kNF; ++j)
          f = f || ((o.fv2 >> j & 1) && o.ft[j] >> kLW == r && o.ld[r][l] == (o.ft[j] & (kNL - 1)));
        for (unsigned j = 0; j < kNB; ++j)
          b = b || ((o.bv2 >> j & 1) && o.bt[j] >> kLW == r && o.ld[r][l] == (o.bt[j] & (kNL - 1)));
        const bool live = (o.snt[r] >> l & 1) && !(o.bk[r] >> l & 1);
        if (f && live && ctl != "nofail") fk |= 1u << l;
        if (b && live) bkm |= 1u << l;
      }
      if (ctl == "nofail") fel = false;
      // pm marks rq's line (eq), unless a failure names rq's lane now.
      uint32_t mp = (o.pm[r] && !fel) ? un & o.eq[r] : 0;
      if (ctl == "share-skip") mp &= 1u << o.rl[r];
      // S1: the lowest unsent lane off rq's and vn's lines and nx's (by 4
      // bits of it).
      uint32_t cd = un;
      if (o.rqv[r]) cd &= ~o.eq[r];
      if (o.vnv[r]) cd &= ~o.eqn[r];
      if (o.na[r]) {
        uint32_t h = 0, x = 0;
        for (unsigned l = 0; l < kNL; ++l) {
          if ((o.vl[r][l] & 15) == (o.vl[r][o.nx[r]] & 15)) h |= 1u << l;
          if (o.vl[r][l] == o.vl[r][o.nx[r]]) x |= 1u << l;
        }
        if (ctl == "nxline") h = 1u << o.nx[r];
        if (cd & h & ~x) ++n.hdef;
        cd &= ~h;
      }
      const unsigned s1 = cd ? (ctl == "lowest" ? 31 - __builtin_clz(cd) : __builtin_ctz(cd)) : 0;
      const bool mr = o.vnv[r] && (o.pm[r] || !o.rqv[r]);
      const bool mv = o.na[r] && (!o.vnv[r] || mr);
      const bool mx = mv || (!o.na[r] && o.al[r] && un && o.tr[r]);
      const uint64_t nl = o.vl[r][o.nx[r]];
      bool wr = false;
      for (unsigned k = 0; k < kNS; ++k) wr = wr || o.tg[k] == int(r);
      n.rqv[r] = !o.frq[r] && (mr || (o.rqv[r] && !o.pm[r]));
      n.vnv[r] = !o.frq[r] && (mv || (o.vnv[r] && !mr));
      n.na[r] = !o.frq[r] && (mx ? cd != 0 : o.na[r] && !mv);
      n.tr[r] = mv || fm || wr;   // events that may free a lane for S1
      if (mx) n.nx[r] = s1;
      if (mv) { n.vn[r] = nl; n.vnl[r] = o.nx[r]; }
      if (mr) { n.rq[r] = o.vn[r]; n.rl[r] = o.vnl[r]; }
      if (mv) {
        uint32_t q = 0;
        for (unsigned l = 0; l < kNL; ++l)
          if (o.vl[r][l] == nl) q |= 1u << l;
        n.eqn[r] = q;
      }
      if (mr) n.eq[r] = o.eqn[r];
      n.al[r] = ald >> r & 1;
      n.pm[r] = pn;
      n.frq[r] = in.fr >> r & 1;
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
        n.snt[r] = (o.snt[r] | mp) & ~fk;
        n.bk[r] = o.bk[r] | bkm;
        for (unsigned l = 0; l < kNL; ++l)
          if (mp >> l & 1) n.ld[r][l] = o.rl[r];
      }
      bkmv[r] = bkm;
      // rf, rm: rq, vn two cycles on (a pick next cycle is read then).
      const bool m1 = n.vnv[r] && (pn || !n.rqv[r]);
      const bool v1 = n.na[r] && (!n.vnv[r] || m1);
      r1[r] = m1 || (n.rqv[r] && !pn);
      r2[r] = v1 || (n.vnv[r] && !m1);
    }
    n.rf = 0;
    n.rm = 0;
    for (unsigned r = 0; r < kNR; ++r) {
      if (!o.al[r]) continue;
      if (r1[r]) n.rf |= uint64_t(1) << o.ent[r];
      if (r2[r]) n.rm |= uint64_t(1) << o.ent[r];
    }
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
      if ((ald >> r & 1) && !(an >> r & 1) && !o.frq[r] && !(in.fr >> r & 1) && !n.rqv[r] && !n.vnv[r] && !n.na[r] &&
          ((o.bk[r] | bkmv[r]) == o.act[r]))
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
    cmp("rm", 0, dut->rm_cm02h, m.rm);
    // va/rt and vn/tn: an allocated record's rq and vn, where they hold one.
    for (unsigned r = 0; r < kNR; ++r) {
      if (!m.al[r]) continue;
      if (m.rqv[r]) {
        cmp("va", m.ent[r], getb(dut->va_cm02h, m.ent[r] * kAW, kAW), m.rq[r]);
        cmp("rt", m.ent[r], getb(dut->rt_cm02h, m.ent[r] * kTW, kTW), r << kLW | m.rl[r]);
      }
      if (m.vnv[r]) {
        cmp("vn", m.ent[r], getb(dut->vn_cm02h, m.ent[r] * kAW, kAW), m.vn[r]);
        cmp("tn", m.ent[r], getb(dut->tn_cm02h, m.ent[r] * kTW, kTW), r << kLW | m.vnl[r]);
      }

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
  int last_pk = -1;                             // last cycle's pick (the pass's pk_q)
  unsigned run_len = 0, cov_b2b = 0, cov_b3 = 0;
  struct Cv { int n = 0; bool failed = false; uint64_t lastfail = 0; };
  std::map<std::pair<unsigned, uint64_t>, Cv> stand;   // (record, line): passes standing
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
    // miu_pass: pick an entry whose rf is up; last cycle's pick only while
    // rm says a further request stands (MA rev 272). Half the time the pass
    // prefers last cycle's entry, so back-to-back runs are common.
    // Its pick reaches the module a cycle on (pk, pe: the pass's flops), as
    // the pass reads the line.
    uint64_t rf = b.dut->rf_cm02h;
    if (last_pk >= 0 && !(b.dut->rm_cm02h >> last_pk & 1)) rf &= ~(uint64_t(1) << last_pk);
    int pick = -1;
    if (rf && g.pct(ppick)) {
      unsigned c[kNE], nc = 0;
      for (unsigned e = 0; e < kNE; ++e)
        if (rf >> e & 1) c[nc++] = e;
      pick = (last_pk >= 0 && (rf >> last_pk & 1) && g.pct(50)) ? last_pk : int(c[g.below(nc)]);
    }
    in.pk = last_pk >= 0;
    in.pe = last_pk >= 0 ? unsigned(last_pk) : 0;
    // The outcomes: leads now, tags next cycle (prev's leads carry theirs).
    unsigned fj = 0, bj = 0, qj = 0;
    for (Pass &p : passes) {
      if (p.at > b.cyc || !g.pct(pstep)) continue;
      if (p.step == 0) {
        if (g.pct(pfail) && fj < kNF) {
          in.fv |= 1u << fj; ++fj; p.step = 9;   // its tag next cycle
          Cv &c = stand[{p.tag >> kLW, p.line}];
          --c.n; c.failed = true; c.lastfail = b.cyc;
        } else if (qj < kNQ) {
          in.qv |= 1u << qj; ++qj; p.step = 10;
        }
      } else if (p.step == 1) {
        if (g.pct(pfail / 2) && fj < kNF) {   // dropped at R1 (no credit, RA-28)
          in.fv |= 1u << fj; ++fj; p.step = 9;
          Cv &c = stand[{p.tag >> kLW, p.line}];
          --c.n; c.failed = true; c.lastfail = b.cyc;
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
    if (std::getenv("REC_DBG") && b.cyc < 60) {
      const unsigned r = unsigned(std::atoi(std::getenv("REC_DBG")));
      const Model &q = b.m;
      std::fprintf(stderr, "c%llu pk%d pe%u | r%u al%d ent%u rqv%d rl%u vnv%d vnl%u na%d nx%u pm%d un%08x snt%08x eq%08x\n",
                   (unsigned long long)b.cyc, in.pk, in.pe, r, q.al[r], q.ent[r], q.rqv[r], q.rl[r], q.vnv[r], q.vnl[r],
                   q.na[r], q.nx[r], q.pm[r], q.act[r] & ~q.snt[r], q.snt[r], q.eq[r]);
    }
    b.drive(in);
    const Model om = b.m;
    b.edge();
    b.m = b.next(om, in);
    b.check();
    // End to end: a cycle after a pick, the pass reads va and rt, or vn and
    // tn after a pick of the same entry the cycle before. The line is its
    // tag's lane's, the record's entry the one picked, and no other pass of
    // the record in flight has that line (a covered request never goes).
    const bool bb = pick >= 0 && last_pk == pick;
    run_len = pick < 0 ? 0 : bb ? run_len + 1 : 1;
    if (bb) ++cov_b2b;
    if (run_len >= 3) ++cov_b3;
    last_pk = pick;
    if (pick >= 0) {
      const unsigned e = unsigned(pick);
      const uint64_t va = getb(bb ? b.dut->vn_cm02h : b.dut->va_cm02h, e * kAW, kAW);
      const unsigned rt = unsigned(getb(bb ? b.dut->tn_cm02h : b.dut->rt_cm02h, e * kTW, kTW));
      const unsigned r = rt >> kLW, L = rt & (kNL - 1);
      // No pass of the line stands (a failed one may still be on its way).
      Cv &c = stand[{r, va}];
      const bool ok = b.m.al[r] && b.m.ent[r] == e && b.m.vl[r][L] == va && c.n == 0;
      if (!ok && ++b.fails <= 20)
        std::fprintf(stderr, "rec: cycle %llu: entry %u's pick read line %011llx tag %02x: not its tag's lane's, "
                     "or a second pass of the line\n", (unsigned long long)b.cyc, e, (unsigned long long)va, rt);
      ++c.n;
      Pass p;
      p.tag = rt;
      p.line = va;
      p.at = b.cyc + 2;
      passes.push_back(p);
      ++rec_passes[rt >> kLW];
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
        for (auto it = stand.begin(); it != stand.end();)
          it = it->first.first == r ? stand.erase(it) : std::next(it);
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
  const uint64_t cov_hdef = b.m.hdef;
  if (rnd && (!cov_full || !cov_two || !cov_fail || !cov_back || !cov_big || !cov_one || cov_free < 100 ||
              cov_b2b < 100 || !cov_b3 || (ctl.empty() && !cov_hdef))) {
    std::fprintf(stderr, "rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u "
                 "of one %u freed %u back-to-back %u runs of 3+ %u hash-deferred %llu\n",
                 cov_full, cov_two, cov_fail, cov_back, cov_big, cov_one, cov_free, cov_b2b, cov_b3,
                 (unsigned long long)cov_hdef);
    ++b.fails;
  }
  std::printf("rec%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && ctl.empty()) {
    std::printf("rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u of one %u "
                "freed %u back-to-back %u runs of 3+ %u hash-deferred %llu\n", cov_full, cov_two,
                cov_fail, cov_back, cov_big, cov_one, cov_free, cov_b2b, cov_b3, (unsigned long long)cov_hdef);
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
      if (ctl != "share-skip" && ctl != "lowest" && ctl != "nofail" && ctl != "nxline") {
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
