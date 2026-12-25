//===-- rec_tb.cpp - miu_rec and miu_snd bench: the loads off the hit path ===//
//
// MIU spec rev 260, slice 2, as split by MA-53 and MI-85 (MA revs 312 and
// 314): miu_rec holds the records of the loads whose first pass did not
// stand (leaders, back, the entry), and each MQ entry's miu_snd its send
// state (lines, sent, the request stages), asking miu_pass for its lines,
// lowest unsent lane first. A pass's lanes are found by the tag {record, L}
// it carries. MA rev 272: an entry's requests run in three stages (nx, vn,
// rq), so an entry may be picked every cycle; rm says a request stands past
// the one picked, vn and tn carry it, and no two requests of an entry in
// the stages share a line (S1 skips the lines of vn and rq exactly, and
// nx's by a 4-bit hash). test/miu/rec_top.sv wires miu_rec to the 40
// entries' miu_snd, as the ccv_miu top will.
//
// The bench plays every neighbour: A1 (each slot spends a reservation when
// rge allows, with an MQ entry no load holds), A2 (a spent load leaves the
// hit path at random, with an active mask and lane lines drawn from a few
// lines; a hit returns its reservation a few cycles on and its entry after
// A2), miu_pass (picks an entry whose rf is up, the entry again only while
// rm stands, and reads its line and tag a cycle on: vn and tn after a pick
// of the same entry, va and rt otherwise), the outcomes of each pass (a
// failure, from the cycle the pick reaches the module, while its mark is
// still on its way to the leaders; or a query of its lanes and then its
// back; each valid a cycle ahead of its tag, a few of each a cycle), and
// miu_late (frees a complete record a few cycles on). A value model mirrors
// both modules cycle by cycle, and every cycle the bench checks rge, the
// record each leaving load took, rf and every live entry's va, tag and sent
// lanes (rec_top's snt_dbg), the queried lanes and dn with each live
// record's entry, and rm, vn and tn where they stand. End to end: the line
// read a cycle after a pick is the line picked, no pass of a (record, line)
// stands while another is picked, every pass's lanes share its line, every
// active lane of a freed record went back exactly once, and the bench must
// see a record full, two leaving loads in a cycle, a failure asked again,
// one of a tag whose mark is in flight (its lanes left sent, so each
// record must still finish: none stands allocated past 4000 cycles), a
// record of one pass and one
// of 8 or more, a hundred back-to-back picks, runs of three, and a request
// held back by nx's hash.
//
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py; units miu_rec and miu_snd). Controls, each of which
// must fail: share-skip (a pass marks only its leader lane: the spec's
// control, caught here as extra passes against the model), lowest (the next
// request from the highest unsent lane), nofail (a failure leaves its lanes
// sent), nxline (S1 blind to nx's line, so a line is asked for twice) and
// markcount (a failure that counts the mark in flight as written, where
// the RTL reads the written leaders only: those lanes stay sent, and return
// with L's re-ask) and nofree (miu_late never frees record 0: the
// liveness check's own control) and ldkeep (the free leaves each lane's
// leader as it was, so a later L may not lead itself at its pick) and nopage
// (a pick's second line kept off the first's page: cap 2's one TLB lookup,
// MA 627) and nobypass (the model without the S1 bypass, MA 694: nx loads
// a cycle later than the RTL's) and presel
// (rge blind to the preselections, MA rev 338) and dnfe (an entry's done
// blind to a failure in hand, MA-54: the entry would free with lanes to ask)
// and, for the record groups' stale reads that CCV-L23 declares in
// ccv_miu.feedback.json, btstale (a back's tag read stale: the port's last
// one kept), qtstale (a query's tag likewise) and qvearly (a query's valid
// read a cycle early, its lanes under the last query's tag). Those are the
// model's; the RTL's own assertions on the same reads (fail_live, back_live,
// query_live, free_live, fr_al: a failure, back, query or free names a record
// in use) have controls that drive the RTL stale, the model on time: ftkeep,
// btkeep and qtkeep (the port's last tag, its record freed since) and frkeep (the free held two
// cycles past its own), each of which must trip its assertion.
// REC_DBG set to an entry traces it for the first 60 cycles.
//===----------------------------------------------------------------------===//
#include "Vrec_top.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "ccv_params.h"

#include <bitset>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <type_traits>
#include <vector>

namespace {

// The records: CCV_MIU_MEMOPS_INFLIGHT, or REC_NR for a build at other
// parameters (with -GNR at the top).
#ifndef REC_NR
#define REC_NR ccv::kMiuMemopsInflight
#endif
constexpr unsigned clog2(unsigned n) { unsigned b = 0; while ((1u << b) < n) ++b; return b; }
// kNF: the failure ports, miu_a2's four (pd) and miu_pass's two (tx, tx1),
// one port a source since MA 705 (f); rec_top splits the bench's list.
constexpr unsigned kNS = 4, kNR = REC_NR, kNL = 32, kNE = 40, kAW = 41, kNF = kNS + 2, kNB = 4, kNQ = 4;
// miu_rec's record groups (MA revs 572, 573; rec_top's NG, none split at 8
// records): each puts out a query's lanes, zero but the query's record's
// group, and the reader ORs them (qmo).
constexpr unsigned kNG = kNR > 8 ? 4 : 1;
constexpr unsigned kLW = 5, kRW = clog2(kNR), kTW = kRW + kLW, kEW = 6;
using Recs = std::bitset<kNR>;   // a bit a record
constexpr uint64_t kAM = (uint64_t(1) << kAW) - 1;
// The copy (MI-187): the echo, the A1 bits and the lane map, first most
// significant (miu_rec's cp).
constexpr unsigned kHW = ccv::prov::kWRobTag + 2 + ccv::prov::kWRsIdx + ccv::prov::kWPhysReg +
                         ccv::kWPhysPos + ccv::prov::kWPhysPred + kNL,   // miu_mq's HI, 64
                   kXA = ccv::kWChwidth + kNS + 3, kLB = 7, kCP = kHW + kXA + kNL * kLB;
static_assert(kHW <= 64, "the echo in one word");
constexpr uint64_t kHM = kHW == 64 ? ~0ull : (1ull << kHW) - 1;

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
// A query's lanes: every record group puts out its copy, zero but the one
// that holds the query's record, and the reader ORs them (MA rev 572).
template <typename D> uint64_t qmo(const D &dut, unsigned j) {
  uint64_t v = 0;
  for (unsigned g = 0; g < kNG; ++g) v |= getb(dut->qm_cm03h, (g * kNQ + j) * kNL, kNL);
  return v;
}
// A port's field, whatever its width: an integer port or a VlWide.
template <typename W> uint64_t rd(const W &w, unsigned lsb, unsigned n) {
  if constexpr (std::is_integral_v<W>) {
    const uint64_t m = n >= 64 ? ~uint64_t(0) : (uint64_t(1) << n) - 1;
    return lsb >= 64 ? 0 : (uint64_t(w) >> lsb) & m;
  } else {
    return getb(w, lsb, n);
  }
}
template <typename W> void wr(W &w, unsigned lsb, unsigned n, uint64_t v) {
  if constexpr (std::is_integral_v<W>) {
    const uint64_t m = n >= 64 ? ~uint64_t(0) : (uint64_t(1) << n) - 1;
    w = W((uint64_t(w) & ~(m << lsb)) | ((v & m) << lsb));
  } else {
    setb(w, lsb, n, v);
  }
}

struct In {
  unsigned rq = 0, rr = 0, av = 0;
  unsigned re[kNS] = {};          // A1: each spend's MQ entry
  unsigned ae[kNS] = {};          // A2: the same, a cycle on
  uint32_t am[kNS] = {};
  uint64_t vl[kNS][kNL] = {};
  uint64_t hi[kNE] = {};           // miu_mq's echo by entry (held, changed as entries are retaken)
  unsigned xa[kNE] = {};           // its A1 bits
  unsigned lo[kNS][kNL] = {};      // slot k's lanes' address [6:0]
  bool pk = false;
  unsigned pe = 0;
  unsigned fv = 0, bv = 0, qv = 0;   // leads
  unsigned ft[kNF] = {}, bt[kNB] = {}, qt[kNQ] = {};
  Recs fr;
  uint64_t fq = 0;                // miu_mq's free list, early-freed entries only (MA-54)
};

// One MQ entry's send state (miu_snd).
struct Snd {
  unsigned we = 0, wa = 0;        // A1's spend of this entry, by slot; a load that left last cycle
  bool al = false, pm = false, frq = false, feq = false, tr = false;
  bool tr2 = false;               // tr held a cycle more: S1b reads what S1a found
  bool rqv = false, vnv = false, na = false;   // the stages: rq, vn, nx (way 0)
  bool r1v = false, v1v = false, n1v = false;  //   and way 1 beside it (cap 2, MA 627)
  unsigned nx = 0, hn = 0, nx1 = 0, hn1 = 0;   // nx: lanes and their lines' hashes
  uint64_t vn = 0, vn1 = 0;       // vn: lines and their lanes
  unsigned vnl = 0, vnl1 = 0;
  uint64_t rq = 0, rq1 = 0;       // rq: lines and their lanes
  unsigned rl = 0, rl1 = 0;
  uint32_t eq = 0, eqn = 0, eq1 = 0, eqn1 = 0;   // the lanes on rq's lines, on vn's
  unsigned fv = 0;                // S1a's found set: hash v has a lane
  unsigned fl[16] = {};           //   its lowest
  uint32_t act = 0, snt = 0, un = 0;
  uint64_t vl[kNL] = {};
  unsigned rec = 0;
  bool mv = false, mo = false;    // the mark out: a cycle ahead, then standing
  unsigned mt = 0, mt1 = 0;
  uint32_t ml = 0, ml1 = 0;
  bool rf = false, rm = false;
  bool dz = false;                // live, every active lane sent (MA-54's done, with !feq, !frq)
};

struct Model {
  unsigned cnt = kNR, rge = 0;      // the preselections fill first
  int tg[kNS] = {-1, -1, -1, -1};
  int ps[kNS] = {-1, -1, -1, -1};  // each quarter's preselected record (MA rev 338)
  unsigned rrq = 0;               // returns, flopped (counted a cycle late)
  unsigned frd = 0;               // frees counted, flopped: in the count two cycles on (MI-105)
  unsigned ar[kNS] = {};
  bool arv = false;               // ar written last cycle
  unsigned fv1 = 0, fv2 = 0, bv1 = 0, bv2 = 0, qv1 = 0, qv2 = 0;
  unsigned ft[kNF] = {}, bt[kNB] = {}, qt[kNQ] = {};
  // The records (miu_rec).
  bool al[kNR] = {}, frq[kNR] = {}, mq[kNR] = {};
  unsigned ent[kNR] = {};
  uint64_t cph[kNR] = {};          // the copy: the echo
  unsigned cpx[kNR] = {};          //   the A1 bits
  unsigned cpl[kNR][kNL] = {};     //   the lane map
  uint32_t act[kNR] = {}, bk[kNR] = {};
  unsigned ld[kNR][kNL] = {};
  uint64_t fe = 0;                // the failed lanes out, by entry: a cycle ahead
  uint32_t fl[kNE] = {};          //   then the lanes
  uint32_t qm[kNQ] = {};
  bool qmv[kNQ] = {};
  Recs dn;
  Snd s[kNE];
  Model() {
    for (auto &r : ld)
      for (unsigned l = 0; l < kNL; ++l) r[l] = l;
  }
};

unsigned pop(unsigned v) { return unsigned(__builtin_popcount(v)); }

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vrec_top> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  std::string ctl;
  Model m;
  mutable uint64_t cov_mfl = 0;    // a failure of a tag whose mark is in flight
  mutable uint64_t ldchk_bad = 0;  // picks whose L did not lead itself
  mutable uint64_t byps = 0;      // S1 bypasses taken (MA 694)
  mutable uint64_t hdef = 0;      // S1 searches the hash shut a lane out of (not compared)

  Bench(const char *vcd_path, std::string c) : ctl(std::move(c)) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    // An assertion is reported, counted at the end, and the run goes on to
    // its own stop, so two assertions one fault trips in a cycle both print.
    ctx->fatalOnError(false);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vrec_top>(ctx.get());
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
    for (unsigned k = 0; k < kNS; ++k) {
      wr(dut->ae_cm01h, k * kEW, kEW, in.ae[k]);
      wr(dut->re_cm00h, k * kEW, kEW, in.re[k]);
      setb(dut->am_cm01h, k * kNL, kNL, in.am[k]);
      for (unsigned l = 0; l < kNL; ++l) setb(dut->vl_cm01h, (k * kNL + l) * kAW, kAW, in.vl[k][l]);
      for (unsigned l = 0; l < kNL; ++l) setb(dut->lo_cm01h, (k * kNL + l) * kLB, kLB, in.lo[k][l]);
    }
    for (unsigned e = 0; e < kNE; ++e) {
      setb(dut->hi_cm01h, e * kHW, kHW, in.hi[e]);
      setb(dut->xa_cm01h, e * kXA, kXA, in.xa[e]);
    }
    dut->pk_cm01h = in.pk;
    dut->pe_cm01h = in.pe;
    dut->fv_cm00h = in.fv;
    for (unsigned j = 0; j < kNF; ++j) wr(dut->ft_cm01h, j * kTW, kTW, in.ft[j]);
    dut->bv_cm00h = in.bv;
    for (unsigned j = 0; j < kNB; ++j) wr(dut->bt_cm01h, j * kTW, kTW, in.bt[j]);
    dut->qv_cm00h = in.qv;
    for (unsigned j = 0; j < kNQ; ++j) wr(dut->qt_cm01h, j * kTW, kTW, in.qt[j]);
    for (unsigned r = 0; r < kNR; ++r) wr(dut->fr_cm01h, r, 1, in.fr[r]);
    dut->fq_cm01h = in.fq;
  }
  void reset() {
    dut->rst_n = 0;
    drive(In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m = Model{};
  }

  // One entry's send state, a cycle on (miu_snd).
  void next_snd(const Model &om, const Snd &o, Snd &n, unsigned e, const In &in) const {
    unsigned we = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if ((in.rq >> k & 1) && in.re[k] == e) we |= 1u << k;
    n.we = we;
    const bool wr = o.we != 0;
    const bool lv = (o.we & in.av) != 0;
    uint32_t ad = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if (o.we >> k & 1) {
        ad = in.am[k];
        for (unsigned l = 0; l < kNL; ++l) n.vl[l] = in.vl[k][l];
      }
    // The marks: rq's lines' unsent lanes; a failure's lanes from miu_rec.
    uint32_t mk = o.pm ? o.un & o.eq : 0;
    uint32_t mk1 = o.pm && o.r1v ? o.un & o.eq1 : 0;
    if (ctl == "share-skip") { mk &= 1u << o.rl; mk1 &= 1u << o.rl1; }
    uint32_t fk = o.feq ? om.fl[e] : 0;
    if (ctl == "nofail") fk = 0;
    // S1a: per hash value (4 bits of the line) the lowest unsent lane off
    // rq's and vn's lines and nx's hashes, flopped.
    uint32_t cd = o.un;
    if (o.rqv) cd &= ~o.eq;
    if (o.r1v) cd &= ~o.eq1;
    if (o.vnv) cd &= ~o.eqn;
    if (o.v1v) cd &= ~o.eqn1;
    {
      uint32_t h = 0, x = 0;
      for (unsigned l = 0; l < kNL; ++l) {
        const unsigned hl = unsigned(o.vl[l] & 15);
        if ((o.na && hl == o.hn) || (o.n1v && hl == o.hn1)) h |= 1u << l;
        if ((o.na && o.vl[l] == o.vl[o.nx]) || (o.n1v && o.vl[l] == o.vl[o.nx1])) x |= 1u << l;
      }
      if (ctl == "nxline") h = (o.na ? 1u << o.nx : 0) | (o.n1v ? 1u << o.nx1 : 0);
      if (cd & h & ~x) ++hdef;
      cd &= ~h;
    }
    unsigned fvd = 0, fld[16] = {};
    for (unsigned v = 0; v < 16; ++v) {
      uint32_t m = 0;
      for (unsigned l = 0; l < kNL; ++l)
        if ((cd >> l & 1) && (o.vl[l] & 15) == v) m |= 1u << l;
      if (m) { fvd |= 1u << v; fld[v] = ctl == "lowest" ? 31 - __builtin_clz(m) : __builtin_ctz(m); }
    }
    // S1b: the two lowest hash values found, off nx's current hashes.
    int s1h = -1, s1h1 = -1;
    for (unsigned v = 0; v < 16; ++v) {
      if (!(o.fv >> v & 1) || (o.na && o.hn == v) || (o.n1v && o.hn1 == v)) continue;
      if (s1h < 0) s1h = int(v);
      else if (s1h1 < 0) s1h1 = int(v);
    }
    const bool mr = o.vnv && (o.pm || !o.rqv);
    const bool mn = o.na && (!o.vnv || mr);
    const bool mx = mn || (!o.na && o.al && o.un && o.tr2);
    const uint64_t nl = o.vl[o.nx], nl1 = o.vl[o.nx1];
    const bool pg = (nl1 >> 9) == (nl >> 9) || ctl == "nopage";
    n.rqv = !o.frq && (mr || (o.rqv && !o.pm));
    n.vnv = !o.frq && (mn || (o.vnv && !mr));
    // The S1 bypass (MA 694): the cycle after a leaving load's write, a found
    // set of one hash value loads nx at once with the lowest unsent lane.
    const bool by = o.wa && !mx && fvd && !(fvd & (fvd - 1)) && ctl != "nobypass";
    n.na = !o.frq && (mx ? s1h >= 0 : (o.na && !mn) || by);
    n.r1v = !o.frq && (mr ? o.v1v : o.r1v && !o.pm);
    n.v1v = !o.frq && (mn ? o.n1v && pg : o.v1v && !mr);
    n.n1v = !o.frq && (mx ? s1h1 >= 0 : o.n1v && !mn);
    n.tr = mn || o.feq || wr;   // events that may free a lane for S1
    n.tr2 = o.tr;
    if (o.al || wr) {
      n.fv = (wr || o.frq) ? 0 : fvd;
      for (unsigned v = 0; v < 16; ++v) n.fl[v] = fld[v];
    }
    if (mx) {
      n.nx = s1h >= 0 ? o.fl[s1h] : 0; n.hn = s1h >= 0 ? unsigned(s1h) : 0;
      n.nx1 = s1h1 >= 0 ? o.fl[s1h1] : 0; n.hn1 = s1h1 >= 0 ? unsigned(s1h1) : 0;
    }
    if (by) { n.nx = unsigned(__builtin_ctz(o.un)); n.hn = unsigned(__builtin_ctz(fvd)); ++byps; }
    if (mn) {
      n.vn = nl; n.vnl = o.nx; n.vn1 = nl1; n.vnl1 = o.nx1;
      uint32_t q = 0, q1 = 0;
      for (unsigned l = 0; l < kNL; ++l) {
        if (o.vl[l] == nl) q |= 1u << l;
        if (o.vl[l] == nl1) q1 |= 1u << l;
      }
      n.eqn = q; n.eqn1 = q1;
    }
    if (mr) { n.rq = o.vn; n.rl = o.vnl; n.eq = o.eqn; n.rq1 = o.vn1; n.rl1 = o.vnl1; n.eq1 = o.eqn1; }
    const bool pn = in.pk && o.al && in.pe == e;
    n.pm = pn;
    n.mv = pn;
    n.al = (o.al && !o.frq) || lv;
    n.frq = (o.al && !o.wa && in.fr[o.rec]) || ((in.fq >> e & 1) && o.al);
    n.wa = o.we & in.av;
    for (unsigned k = 0; k < kNS; ++k)
      if (o.we >> k & 1) n.rec = om.tg[k] >= 0 ? unsigned(om.tg[k]) : 0;
    n.feq = om.fe >> e & 1;
    // The lanes.
    const uint32_t sd = o.frq ? 0 : (o.snt | mk | mk1) & ~fk;
    n.snt = wr ? 0 : sd;
    if (wr) { n.act = ad; n.un = ad; }
    else if (o.pm || o.feq || o.frq) n.un = o.act & ~sd;
    // Done (MA-54) under un's enable: al moves only on a write or a free.
    if (wr || o.pm || o.feq || o.frq) n.dz = !o.frq && (o.al || lv) && n.un == 0;
    // The mark out, a cycle after pm, cleared the cycle after.
    n.mo = o.pm;
    if (o.pm) { n.mt = o.rec << kLW | o.rl; n.ml = mk; n.mt1 = o.r1v ? o.rec << kLW | o.rl1 : 0; n.ml1 = mk1; }
    else if (o.mo) { n.mt = 0; n.ml = 0; n.mt1 = 0; n.ml1 = 0; }
    // rf, rm: rq, vn two cycles on (a pick next cycle is read then).
    const bool m1 = n.vnv && (pn || !n.rqv);
    const bool v1 = n.na && (!n.vnv || m1);
    n.rf = o.al && (m1 || (n.rqv && !pn));
    n.rm = o.al && (v1 || (n.vnv && !m1));
  }

  // The value model: one cycle, from the state o and the inputs in.
  Model next(const Model &o, const In &in) const {
    Model n = o;
    Recs frq;
    for (unsigned r = 0; r < kNR; ++r) frq[r] = o.frq[r];
    // freelag: the model counts a free a cycle on, as before MI-105's
    // flopped sum; the RTL's count then runs a cycle behind it.
    n.cnt = o.cnt - pop(in.rq) + pop(o.rrq) + (ctl == "freelag" ? unsigned(frq.count()) : o.frd);
    n.frd = ctl == "freelag" ? 0 : unsigned(frq.count());
    n.rrq = in.rr;
    Recs an, al;
    for (unsigned k = 0; k < kNS; ++k)
      if ((in.av >> k & 1) && o.tg[k] >= 0) an.set(unsigned(o.tg[k]));
    for (unsigned r = 0; r < kNR; ++r) al[r] = o.al[r];
    const Recs ald = (al & ~frq) | an;
    // The free set from flops only: last cycle's targets are out whether or not they left.
    Recs tgs;
    for (unsigned k = 0; k < kNS; ++k)
      if (o.tg[k] >= 0) tgs.set(unsigned(o.tg[k]));
    Recs fr = ~(al & ~frq) & ~tgs;
    // The k-th spending slot takes the k-th valid preselection, by quarter;
    // a quarter whose preselection went, or has none, takes its lowest free
    // record but that one (MA rev 338, MIU tab rev 288).
    constexpr unsigned kQN = kNR / kNS;
    bool tk[kNS] = {};
    unsigned qn = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      n.tg[k] = -1;
      if (!(in.rq >> k & 1)) continue;
      while (qn < kNS && o.ps[qn] < 0) ++qn;
      if (qn < kNS) { n.tg[k] = o.ps[qn]; tk[qn] = true; ++qn; }
    }
    unsigned npv = 0;
    for (unsigned q = 0; q < kNS; ++q) {
      if (o.ps[q] >= 0 && !tk[q]) { ++npv; continue; }
      n.ps[q] = -1;
      for (unsigned i = 0; i < kQN; ++i) {
        const unsigned rr = q * kQN + i;
        if (fr[rr] && int(rr) != o.ps[q]) { n.ps[q] = int(rr); break; }
      }
      npv += n.ps[q] >= 0;
    }
    n.rge = 0;
    for (unsigned k = 0; k < kNS; ++k) n.rge |= unsigned(n.cnt >= k + 1 && (ctl == "presel" || npv >= k + 1)) << k;
    bool anytg = false;
    for (unsigned k = 0; k < kNS; ++k) anytg = anytg || o.tg[k] >= 0;
    n.arv = anytg;
    for (unsigned k = 0; k < kNS; ++k) n.ar[k] = o.tg[k] >= 0 ? unsigned(o.tg[k]) : 0;
    // The ports' flops.
    n.fv1 = in.fv; n.fv2 = o.fv1;
    n.bv1 = in.bv; n.bv2 = o.bv1;
    // --control qvearly: a query's valid read a cycle early (its lanes read
    // under the last query's tag); --control btstale and qtstale: a back's
    // or a query's tag read stale (the port's last tag kept).
    n.qv1 = in.qv; n.qv2 = ctl == "qvearly" ? in.qv : o.qv1;
    if (o.fv1) for (unsigned j = 0; j < kNF; ++j) n.ft[j] = in.ft[j];
    if (o.bv1 && ctl != "btstale") for (unsigned j = 0; j < kNB; ++j) n.bt[j] = in.bt[j];
    if (o.qv1 && ctl != "qtstale") for (unsigned j = 0; j < kNQ; ++j) n.qt[j] = in.qt[j];
    // The entries.
    for (unsigned e = 0; e < kNE; ++e) next_snd(o, o.s[e], n.s[e], e, in);
    // The claim miu_snd's mv rests on: at its pick, L leads itself already
    // (its written leader is L), so a mark of L alone writes nothing and
    // miu_snd raises mv only for a mark with lanes beyond L.
    for (unsigned e = 0; e < kNE; ++e)
      if (o.s[e].pm && (o.ld[o.s[e].rec][o.s[e].rl] != o.s[e].rl ||
                        (o.s[e].r1v && o.ld[o.s[e].rec][o.s[e].rl1] != o.s[e].rl1))) ++ldchk_bad;
    // The mark standing at the records: its tag and lanes, ORed over entries.
    unsigned mll0 = 0, mll1 = 0;
    uint32_t mm0 = 0, mm1 = 0;
    for (unsigned e = 0; e < kNE; ++e) {
      mll0 |= o.s[e].mt & (kNL - 1); mm0 |= o.s[e].ml;
      mll1 |= o.s[e].mt1 & (kNL - 1); mm1 |= o.s[e].ml1;
    }
    const uint32_t mm = mm0 | mm1;
    // The records.
    uint32_t bkmv[kNR] = {}, fkr[kNR] = {};
    for (unsigned r = 0; r < kNR; ++r) {
      uint32_t fk = 0, bkm = 0;
      for (unsigned l = 0; l < kNL; ++l) {
        // A failure reads the written leaders only; markcount (the control)
        // counts the mark standing this cycle as written.
        const bool inf = o.mq[r] && (mm >> l & 1);
        const unsigned mll = (mm0 >> l & 1) ? mll0 : mll1;   // the lane's mark's L
        const unsigned ldl = inf && ctl == "markcount" ? mll : o.ld[r][l];
        bool f = false, b = false;
        for (unsigned j = 0; j < kNF; ++j)
          f = f || ((o.fv2 >> j & 1) && o.ft[j] >> kLW == r && ldl == (o.ft[j] & (kNL - 1)));
        for (unsigned j = 0; j < kNF; ++j)       // a failure the mark in flight would have found
          if (inf && mll != o.ld[r][l] && (o.fv2 >> j & 1) && o.ft[j] >> kLW == r && mll == (o.ft[j] & (kNL - 1)))
            ++cov_mfl;
        for (unsigned j = 0; j < kNB; ++j)
          b = b || ((o.bv2 >> j & 1) && o.bt[j] >> kLW == r && o.ld[r][l] == (o.bt[j] & (kNL - 1)));
        if (f && !(o.bk[r] >> l & 1)) fk |= 1u << l;
        if (b && !(o.bk[r] >> l & 1)) bkm |= 1u << l;
      }
      fkr[r] = fk;
      bkmv[r] = bkm;
      bool wr = false;
      for (unsigned k = 0; k < kNS; ++k)
        if (o.tg[k] == int(r)) {
          wr = true;
          n.act[r] = in.am[k];
          n.ent[r] = in.ae[k];
          n.cph[r] = in.hi[in.ae[k]];
          n.cpx[r] = in.xa[in.ae[k]];
          for (unsigned l = 0; l < kNL; ++l) n.cpl[r][l] = in.lo[k][l];
        }
      if (o.frq[r] && ctl != "ldkeep")
        for (unsigned l = 0; l < kNL; ++l) n.ld[r][l] = l;
      else if (o.mq[r])
        for (unsigned l = 0; l < kNL; ++l)
          if (mm0 >> l & 1) n.ld[r][l] = mll0;
          else if (mm1 >> l & 1) n.ld[r][l] = mll1;
      n.bk[r] = o.frq[r] ? 0 : o.bk[r] | bkm;
      bool mv = false;
      for (unsigned e = 0; e < kNE; ++e) mv = mv || (o.s[e].mv && o.ent[r] == e);
      n.mq[r] = mv && o.al[r];
      n.al[r] = ald[r];
      n.frq[r] = in.fr[r];
    }
    // The failed lanes, to the entries: fe from the ports' first flops, fl a
    // cycle on.
    n.fe = 0;
    for (unsigned j = 0; j < kNF; ++j)
      if (o.fv1 >> j & 1)
        for (unsigned r = 0; r < kNR; ++r)
          if (in.ft[j] >> kLW == r && o.al[r]) n.fe |= uint64_t(1) << o.ent[r];
    for (unsigned e = 0; e < kNE; ++e)
      if (o.fe >> e & 1) {
        uint32_t d = 0;
        for (unsigned r = 0; r < kNR; ++r)
          if (o.al[r] && o.ent[r] == e) d |= fkr[r];
        n.fl[e] = d;
      }
    for (unsigned j = 0; j < kNQ; ++j)
      if (o.qv2 >> j & 1) {
        const unsigned r = o.qt[j] >> kLW, L = o.qt[j] & (kNL - 1);
        uint32_t q = 0;
        for (unsigned l = 0; l < kNL; ++l)
          if (o.ld[r][l] == L && !(o.bk[r] >> l & 1)) q |= 1u << l;
        n.qm[j] = q;
        n.qmv[j] = true;
      }
    n.dn.reset();
    for (unsigned r = 0; r < kNR; ++r)
      if (o.al[r] && !o.frq[r] && !an[r] && ((o.bk[r] | bkmv[r]) == o.act[r]))
        n.dn.set(r);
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
  // Each entry's done (MA-54): dz, ended in their own cycle by a failure in
  // hand and a free (dnfe, the control: blind to the failure).
  uint64_t done_mask() const {
    uint64_t d = 0;
    for (unsigned e = 0; e < kNE; ++e) {
      const Snd &q = m.s[e];
      d |= uint64_t(q.dz && (ctl == "dnfe" || !q.feq) && !q.frq) << e;
    }
    return d;
  }
  void check() {
    cmp("rge", 0, dut->rge_cm02h, m.rge);
    for (unsigned k = 0; k < kNS; ++k)
      if (m.tg[k] >= 0) cmp("ar", k, rd(dut->ar_cm01h, k * kRW, kRW), unsigned(m.tg[k]));
    uint64_t rf = 0, rm = 0;
    for (unsigned e = 0; e < kNE; ++e) {
      rf |= uint64_t(m.s[e].rf) << e;
      rm |= uint64_t(m.s[e].rm) << e;
    }
    cmp("rf", 0, dut->rf_cm02h, rf);
    cmp("rm", 0, dut->rm_cm02h, rm);
    cmp("ed", 0, dut->ed_cm02h, done_mask());
    // va/rt and vn/tn: a live entry's rq and vn, where they hold one.
    for (unsigned e = 0; e < kNE; ++e) {
      const Snd &q = m.s[e];
      if (!q.al) continue;
      if (q.rqv) {
        cmp("va", e, getb(dut->va_cm02h, e * kAW, kAW), q.rq);
        cmp("rt", e, getb(dut->rt_cm02h, e * kTW, kTW), q.rec << kLW | q.rl);
      }
      cmp("snt", e, getb(dut->snt_dbg, e * kNL, kNL), q.snt);
      if (q.vnv) {
        cmp("vn", e, getb(dut->vn_cm02h, e * kAW, kAW), q.vn);
        cmp("tn", e, getb(dut->tn_cm02h, e * kTW, kTW), q.rec << kLW | q.vnl);
      }
      cmp("p1", e, rd(dut->p1_cm02h, e, 1), q.r1v);
      cmp("pn1", e, rd(dut->pn1_cm02h, e, 1), q.v1v);
      if (q.r1v) {
        cmp("va1", e, getb(dut->va1_cm02h, e * kAW, kAW), q.rq1);
        cmp("rt1", e, getb(dut->rt1_cm02h, e * kTW, kTW), q.rec << kLW | q.rl1);
      }
      if (q.v1v) {
        cmp("vn1", e, getb(dut->vn1_cm02h, e * kAW, kAW), q.vn1);
        cmp("tn1", e, getb(dut->tn1_cm02h, e * kTW, kTW), q.rec << kLW | q.vnl1);
      }
    }
    for (unsigned j = 0; j < kNQ; ++j)
      if (m.qmv[j]) cmp("qm", j, qmo(dut, j), m.qm[j]);
    for (unsigned r = 0; r < kNR; ++r) cmp("dn", r, rd(dut->dn_cm02h, r, 1), m.dn[r]);
    for (unsigned r = 0; r < kNR; ++r)
      if (m.al[r]) cmp("re", r, rd(dut->re_cm02h, r * kEW, kEW), m.ent[r]);
    // The copy (MI-187): an allocated record's, as written at A2, whatever
    // its entry holds since.
    for (unsigned r = 0; r < kNR; ++r) {
      if (!m.al[r]) continue;
      const unsigned b = r * kCP;
      cmp("cp_hi", r, getb(dut->cp_cm02h, b + kNL * kLB + kXA, kHW), m.cph[r]);
      cmp("cp_xa", r, getb(dut->cp_cm02h, b + kNL * kLB, kXA), m.cpx[r]);
      for (unsigned l = 0; l < kNL; ++l) cmp("cp_lm", r * kNL + l, getb(dut->cp_cm02h, b + l * kLB, kLB), m.cpl[r][l]);
    }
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
  uint64_t qat = 0;               // the earliest of its query (a failure may come sooner)
  int step = 0;                   // 0 sent, 1 queried (lanes due), 2 backing
  uint32_t lanes = 0;
  unsigned qport = 0;
};

#ifndef PLOAD_MED80
#define PLOAD_MED80 6
#endif
int run(const std::string &scenario, const char *vcd, const std::string &ctl) {
  Bench b(vcd, ctl);
  Gen g(0x4ec0);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  unsigned pload = 0, pleave = 0, ppick = 0, pfail = 10, pstep = 0;
  In prev{};
  Recs fr_k1, fr_k2;   // --control frkeep: the frees of the last two cycles
  unsigned kft[kNF] = {}, kbt[kNB] = {}, kqt[kNQ] = {};   // ftkeep, btkeep, qtkeep: each port's last tag
  bool kff[kNF] = {}, kbf[kNB] = {}, kqf[kNQ] = {};       //   and whether its record has been freed since
  const bool rtl_stale = ctl == "ftkeep" || ctl == "btkeep" || ctl == "qtkeep" || ctl == "frkeep";
  // miu_mq's echo and A1 bits by entry: held, and some entries' changed each
  // cycle (a new memop there), so a copy is a snapshot of A2's values.
  uint64_t hi_cur[kNE], xa_cur[kNE];
  for (unsigned e = 0; e < kNE; ++e) { hi_cur[e] = g.r() & kHM; xa_cur[e] = g.below(1u << kXA); }
  unsigned pend_rr = 0;                         // hits whose reservation is due back
  std::deque<std::pair<uint64_t, unsigned>> hits;   // (cycle due, count)
  std::vector<Pass> passes;
  std::map<unsigned, uint64_t> freeing;         // record -> cycle its free goes
  bool ent_busy[kNE] = {};
  std::vector<unsigned> unheld;                 // entries a hit frees after this cycle
  unsigned rec_ent[kNR] = {};
  uint32_t rec_back[kNR] = {};                  // lanes the bench has seen go back
  uint32_t rec_act[kNR] = {};
  unsigned rec_passes[kNR] = {};
  unsigned hist[kNL + 2] = {};
  unsigned cov_full = 0, cov_two = 0, cov_fail = 0, cov_back = 0, cov_big = 0, cov_one = 0, cov_free = 0;
  bool freed[kNR] = {};
  bool rec_early[kNR] = {};                     // the record's entry went back early (MA-54)
  std::deque<std::pair<uint64_t, unsigned>> ent_back;   // (cycle, entry) an early free's entry is free again
  unsigned cov_early = 0;
  uint64_t failat[kNR] = {};                    // the cycle of a record's last failure tag
  uint64_t earlyat[kNR] = {};                   // the cycle its entry's early free began
  uint64_t fqhi[kNE] = {};                      // an early-freed entry stands free in miu_mq's list to this cycle
  unsigned age[kNR] = {};                       // cycles allocated, unfreed
  int last_pk = -1;                             // last cycle's pick (the pass's pk_q)
  unsigned run_len = 0, cov_b2b = 0, cov_b3 = 0, cov_pair = 0;
  struct Cv { int n = 0; bool failed = false; uint64_t lastfail = 0; };
  std::map<std::pair<unsigned, uint64_t>, Cv> stand;   // (record, line): passes standing
  unsigned leave_k[kNS] = {};
  for (unsigned i = 0; i < n; ++i) {
    // A control has shown its mismatch: stop, since the bench drives the DUT
    // off the (broken) model, and MA-54's early free then hands it picks of
    // entries already freed (pk_live) before the summary could print.
    // The RTL-side stale reads (ftkeep, btkeep, qtkeep, frkeep) run on to
    // the end instead: the model's checks fail first, and the assertion each
    // is for (fail_live, say) fires only once a kept tag's record is still
    // free, not yet retaken; other assertions (miu_snd's fl_snt) may fire on
    // the way, and are reported too.
    if (!rtl_stale && !ctl.empty() && b.fails) break;
    if (scenario == "idle") { pload = 3; pleave = 30; ppick = 50; pstep = 40; }
    else if (scenario == "medium") {
      // At 80 records miu_snd's input activity saturates by a 10% spend rate
      // (medium 0.087 against high 0.084 toggles a bit a cycle), so medium
      // spends less there: check-cg orders the scenarios by input activity.
      pload = kNR > 8 ? PLOAD_MED80 : 8; pleave = 40; ppick = 60; pstep = 50;
    }
    else if (scenario == "high") { pload = 60; pleave = 60; ppick = 95; pstep = 80; }
    else {
      const bool busy = (i / 512) % 2;
      pload = busy ? 70 : 15; pleave = busy ? 60 : 30; ppick = busy ? 70 : 90; pstep = busy ? 40 : 70;
    }
    In in{};
    for (unsigned i = 0; i < 3; ++i) {
      const unsigned e = g.below(kNE);
      hi_cur[e] = g.r() & kHM;
      xa_cur[e] = g.below(1u << kXA);
    }
    for (unsigned e = 0; e < kNE; ++e) { in.hi[e] = hi_cur[e]; in.xa[e] = unsigned(xa_cur[e]); }
    const Model &o = b.m;
    // A1: spend under rge, each spend with an MQ entry no load holds.
    unsigned spent = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if (g.pct(pload)) {
        // The DUT's rge as well, equal to the model's but under a control,
        // so a control's wider rge shows as mismatches, not an RTL assertion.
        if (!((o.rge & b.dut->rge_cm02h) >> spent & 1)) { ++cov_full; continue; }
        int e = -1;
        for (unsigned tries = 0; tries < 16 && e < 0; ++tries) {
          const unsigned c = g.below(kNE);
          if (!ent_busy[c]) e = int(c);
        }
        if (e < 0) continue;
        ent_busy[e] = true;
        in.rq |= 1u << k;
        in.re[k] = unsigned(e);
        ++spent;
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
      // Lines on one page or two (VA[47:16], the line's bits above 9), so a
      // pick's pair (cap 2, MA 627) often shares its page and sometimes not.
      const uint64_t pg0 = g.r() & (kAM >> 9), pg1 = g.pct(30) ? g.r() & (kAM >> 9) : pg0;
      for (unsigned j = 0; j < nlines; ++j) pool[j] = ((g.pct(80) ? pg0 : pg1) << 9) | (g.r() & 511);
      for (unsigned l = 0; l < kNL; ++l) in.vl[k][l] = pool[g.below(nlines)];
      for (unsigned l = 0; l < kNL; ++l) in.lo[k][l] = g.below(1u << kLB);
      in.ae[k] = prev.re[k];
      if (!g.pct(pleave)) {
        hits.push_back({b.cyc + g.below(6), 1});
        unheld.push_back(prev.re[k]);   // a hit's entry is free again after A2
        continue;
      }
      in.av |= 1u << k;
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
        } else if (qj < kNQ && p.qat <= b.cyc) {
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
        if (p.step == 19) { in.ft[f++] = p.tag; p.step = 99; ++cov_fail; failat[p.tag >> kLW] = b.cyc; }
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
      // Only once MA-54's free has cleared the record's entry (miu_snd's
      // fr_gone): the early free is the entry's only free (MA rev 589).
      if (rd(b.dut->dn_cm02h, r, 1) && !freeing.count(r) && !freed[r] && !(ctl == "nofree" && r == 0) &&
          rec_early[r] && b.cyc >= earlyat[r] + 2) {
        freeing[r] = b.cyc + 1 + g.below(4);
        freed[r] = true;
      }
    for (auto it = freeing.begin(); it != freeing.end();)
      if (it->second <= b.cyc) {
        in.fr.set(it->first);
        it = freeing.erase(it);
      } else {
        ++it;
      }
    // miu_mq's early free (MA-54): an entry done, with no pass of its record
    // and no pick of it in flight (the bench's stages, wider than miu_mq's:
    // a query's lanes are checked against the entry's lines), freed now and
    // then before its record. The entry is free to take a few cycles on.
    {
      Recs busy;
      for (const Pass &p : passes)
        if (p.step != 99) busy.set(p.tag >> kLW);
      // A failure's tag reaches the entry's lanes a few cycles on (miu_rec's
      // fe, miu_snd's fe and fl).
      for (unsigned r = 0; r < kNR; ++r)
        if (failat[r] && b.cyc < failat[r] + 6) busy.set(r);
      for (unsigned e = 0; e < kNE; ++e) {
        const Snd &q = b.m.s[e];
        if (!(b.done_mask() >> e & 1) || !q.al || q.wa) continue;
        const unsigned r = q.rec;
        if (freed[r] || rec_early[r] || busy[r] || last_pk == int(e) || pick == int(e) || !g.pct(30)) continue;
        fqhi[e] = b.cyc + 3;
        rec_early[r] = true;
        earlyat[r] = b.cyc;
        ent_back.push_back({b.cyc + 3, e});
        ++cov_early;
      }
    }
    // The list keeps the entry free until a memop takes it, before its spend.
    for (unsigned e = 0; e < kNE; ++e)
      if (b.cyc < fqhi[e]) in.fq |= uint64_t(1) << e;
    while (!ent_back.empty() && ent_back.front().first <= b.cyc) {
      ent_busy[ent_back.front().second] = false;
      ent_back.pop_front();
    }
    if (std::getenv("REC_DBG") && b.cyc < 60) {
      const unsigned e = unsigned(std::atoi(std::getenv("REC_DBG")));
      const Snd &q = b.m.s[e];
      std::fprintf(stderr, "c%llu pk%d pe%u | e%u al%d rec%u rqv%d rl%u vnv%d vnl%u na%d nx%u pm%d un%08x snt%08x eq%08x\n",
                   (unsigned long long)b.cyc, in.pk, in.pe, e, q.al, q.rec, q.rqv, q.rl, q.vnv, q.vnl,
                   q.na, q.nx, q.pm, q.un, q.snt, q.eq);
    }
    {
      // RTL-side stale reads (the module's own assertions, ccv_miu.feedback.json):
      // ftkeep, btkeep and qtkeep drive under a failure's, back's or query's
      // valid the port's last tag before it, once that tag's record has been
      // freed (the tag read stale, a pass's that went before);
      // frkeep holds miu_late's free two cycles past its own (a free read
      // after the record has dropped). The model sees them on time. fail_live
      // (miu_rec and the groups), back_live, query_live and free_live (the
      // groups) and fr_al (miu_rec) must fire.
      In dr = in;
      auto keep = [&](bool on, unsigned v, unsigned n, unsigned *t, unsigned *k, bool *kf, unsigned *d) {
        for (unsigned j = 0; j < n; ++j) {
          if (in.fr[k[j] >> kLW]) kf[j] = true;   // the kept tag's record is freed
          if (!(v >> j & 1)) continue;
          if (on && kf[j]) d[j] = k[j];           // read stale: a tag of a record freed since
          else { k[j] = t[j]; kf[j] = false; }
        }
      };
      keep(ctl == "ftkeep", prev.fv, kNF, in.ft, kft, kff, dr.ft);
      keep(ctl == "btkeep", prev.bv, kNB, in.bt, kbt, kbf, dr.bt);
      keep(ctl == "qtkeep", prev.qv, kNQ, in.qt, kqt, kqf, dr.qt);
      if (ctl == "frkeep") dr.fr |= fr_k1 | fr_k2;
      fr_k2 = fr_k1;
      fr_k1 = in.fr;
      b.drive(dr);
    }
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
      const bool ok = b.m.al[r] && b.m.ent[r] == e && b.m.s[e].vl[L] == va && c.n == 0;
      if (!ok && ++b.fails <= 20)
        std::fprintf(stderr, "rec: cycle %llu: entry %u's pick read line %011llx tag %02x: not its tag's lane's, "
                     "or a second pass of the line\n", (unsigned long long)b.cyc, e, (unsigned long long)va, rt);
      ++c.n;
      Pass p;
      p.tag = rt;
      p.line = va;
      // A failure from the cycle the pick reaches the module (its mark still
      // in flight to the leaders); a query two cycles on, as before.
      p.at = b.cyc;
      p.qat = b.cyc + 2;
      passes.push_back(p);
      ++rec_passes[rt >> kLW];
      // The pair's second line (cap 2, MA 627): on the first's page, another
      // line, its own lane's, of the same record.
      if (rd(bb ? b.dut->pn1_cm02h : b.dut->p1_cm02h, e, 1)) {
        const uint64_t v1 = getb(bb ? b.dut->vn1_cm02h : b.dut->va1_cm02h, e * kAW, kAW);
        const unsigned t1 = unsigned(getb(bb ? b.dut->tn1_cm02h : b.dut->rt1_cm02h, e * kTW, kTW));
        const unsigned L1 = t1 & (kNL - 1);
        Cv &c1 = stand[{t1 >> kLW, v1}];
        const bool ok1 = (t1 >> kLW) == r && v1 != va && (v1 >> 9) == (va >> 9) && b.m.s[e].vl[L1] == v1 && c1.n == 0;
        if (!ok1 && ++b.fails <= 20)
          std::fprintf(stderr, "rec: cycle %llu: entry %u's pair read line %011llx tag %02x: not its tag's lane's, "
                       "off the first's page, or a second pass of the line\n", (unsigned long long)b.cyc, e,
                       (unsigned long long)v1, t1);
        ++c1.n;
        Pass p1 = p;
        p1.tag = t1;
        p1.line = v1;
        passes.push_back(p1);
        ++rec_passes[r];
        ++cov_pair;
      }
    }
    // A query's lanes: two cycles after its tag, then it may go back.
    for (unsigned j = 0, q = 0; j < passes.size(); ++j) {
      Pass &p = passes[j];
      if (p.step != 21 || p.at != b.cyc) continue;
      (void)q;
      // Its lanes: some, every one of them on its line.
      for (unsigned j2 = 0; j2 < kNQ; ++j2)
        if (j2 == p.qport) {
          const uint32_t lanes = uint32_t(qmo(b.dut, j2));
          const unsigned r = p.tag >> kLW;
          bool ok = lanes != 0;
          for (unsigned l = 0; l < kNL; ++l)
            if (lanes >> l & 1) ok = ok && b.m.s[b.m.ent[r]].vl[l] == p.line;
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
        rec_early[r] = false;
      }
    // Backs: every lane goes back once.
    for (unsigned j = 0; j < kNB; ++j)
      if (in.bv >> j & 1) { }
    for (unsigned r = 0; r < kNR; ++r) {
      const uint32_t nb = b.m.bk[r] & ~rec_back[r];
      rec_back[r] |= nb;
    }
    // Liveness: a lane a failure left sent must come back with its leader's
    // re-ask, so every record finishes.
    for (unsigned r = 0; r < kNR; ++r) {
      age[r] = b.m.al[r] && !in.fr[r] ? age[r] + 1 : 0;
      if (age[r] == 4000 && ++b.fails <= 20)
        std::fprintf(stderr, "rec: cycle %llu: record %u allocated 4000 cycles, lanes %08x back of %08x\n",
                     (unsigned long long)b.cyc, r, rec_back[r], rec_act[r]);
    }
    // Freed records: the entry is free again; their pass count.
    for (unsigned r = 0; r < kNR; ++r)
      if (in.fr[r]) {
        for (auto it = stand.begin(); it != stand.end();)
          it = it->first.first == r ? stand.erase(it) : std::next(it);
        if (!rec_early[r]) ent_busy[rec_ent[r]] = false;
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
    for (unsigned e : unheld) ent_busy[e] = false;
    unheld.clear();
    prev = in;
  }
  const uint64_t cov_hdef = b.hdef;
  // Every reservation out (full) needs more records taken than MQ entries
  // while a record holds its entry to its free: reachable only where NR is
  // at most NE. run-rtl.sh also builds this bench at 8 records
  // (miu_rec_r8), where it is required.
  const bool full_reach = kNR <= kNE;
  if (rnd && ((full_reach && !cov_full) || !cov_two || !cov_fail || !cov_back || !cov_big || !cov_one || cov_free < 100 || cov_early < 100 ||
              cov_b2b < 100 || !cov_b3 || cov_pair < 100 || (ctl.empty() && (!cov_hdef || !b.cov_mfl || !b.byps)))) {
    std::fprintf(stderr, "rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u "
                 "of one %u freed %u back-to-back %u runs of 3+ %u hash-deferred %llu mark in flight %llu early frees %u "
                 "pairs %u S1 bypasses %llu\n",
                 cov_full, cov_two, cov_fail, cov_back, cov_big, cov_one, cov_free, cov_b2b, cov_b3,
                 (unsigned long long)cov_hdef, (unsigned long long)b.cov_mfl, cov_early, cov_pair,
                 (unsigned long long)b.byps);
    ++b.fails;
  }
  if (b.ctx->gotError()) {
    std::fprintf(stderr, "rec: an assertion failed\n");
    ++b.fails;
  }
  std::printf("rec%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && ctl.empty()) {
    std::printf("rec: coverage: full %u two leaving %u failures %u backs %u records of 8+ passes %u of one %u "
                "freed %u back-to-back %u runs of 3+ %u hash-deferred %llu mark in flight %llu pairs %u S1 bypasses %llu\n", cov_full,
                cov_two, cov_fail, cov_back, cov_big, cov_one, cov_free, cov_b2b, cov_b3, (unsigned long long)cov_hdef,
                (unsigned long long)b.cov_mfl, cov_pair, (unsigned long long)b.byps);
    std::printf("rec: passes a record took (1..32, more):");
    for (unsigned i = 1; i <= kNL + 1; ++i) std::printf(" %u", hist[i]);
    std::printf("\n");
  }
  if (b.ldchk_bad) {
    std::fprintf(stderr, "rec: %llu picks whose L did not lead itself\n", (unsigned long long)b.ldchk_bad);
    ++b.fails;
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
      if (ctl != "share-skip" && ctl != "lowest" && ctl != "nofail" && ctl != "nxline" && ctl != "markcount" && ctl != "nofree" && ctl != "ldkeep" && ctl != "presel" && ctl != "freelag" && ctl != "dnfe" && ctl != "nopage" && ctl != "nobypass" &&
          ctl != "btstale" && ctl != "qtstale" && ctl != "qvearly" && ctl != "ftkeep" && ctl != "btkeep" &&
          ctl != "qtkeep" && ctl != "frkeep") {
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
