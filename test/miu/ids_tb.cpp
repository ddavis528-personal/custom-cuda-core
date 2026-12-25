//===-- ids_tb.cpp - miu_ids bench: DCU req_ids, picks and the entry table -===//
//
// Plays miu_lead, miu_a2 and the response side around miu_ids. A lookup in
// A1 on slot k (the lead lv) may take slot k's preselected id the next cycle
// (only when it holds one) for a random MQ entry, and A2 drops one take in
// eight a cycle later (dp), its id free two cycles on. A captured response
// (the lead rs) reads up to four distinct held ids through the id-to-entry
// table the next cycle (miu_rcap's req_ids), and a cycle after that each
// read's id is released, seven in eight (the rest a recovered UE's first
// answer, kept live for a later read).
// Checks, every cycle, each slot's preselected id and its valid against a
// value model of miu_ids's scheme (CCV_MIU_DCU_IDS ids, 160, in quarters of
// 40, slot k on quarter k, quarter k's ids q*4 + k; the next pick the lowest free id of the quarter but the one
// preselected; an id released free from the next cycle, a dropped one a
// cycle later), and each read's entry, a cycle on, against the entry its id
// was taken for. The module's assertions (a take holds an id and was led; a
// read was led; a release follows a read and frees an id held; a drop
// follows a take) fail the run if they fire. Slice 2: a take also writes
// whether it is a record's pass, its tag {record, L} and its lanes (MI-80),
// read back with the entry.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and nothing; medium takes on about a
// third of the cycles; high nearly every cycle.
// Controls, each of which must fail: noskip models the next pick taking
// the lowest free id even when it is the one taken now; relnow models a
// release free for the pick of the same cycle; nodrop keeps a dropped
// lookup's id held; notag keeps an id's pass bit, tag and lanes from its
// previous take; nomask keeps its lanes alone from it, noline its line
// (MA rev 312) alone; noent models an offer's MQ entry (xe, MA rev 497)
// as the next entry, not its row's; qidlate drives each read's req_id a
// cycle late (the stale read of qid that CCV-L23 declares in
// ccv_miu.feedback.json: the read takes another id's row); lvlate drives
// the lead lv at A1 (05) on the H-1 port, a cycle late (MA 710: the
// module flops miu_pair's own_q at 04 itself).
// Re-asks (MI-85, MA rev 314): one read in eight is kept (rk) in place of
// its release, its id pending; each quarter's offer (xv, xi, its row's line
// and tag) is checked against the model's round-robin pick, picked at
// random (xg) once shown (a cycle after its pick, with its row), then
// launched (xc) or failed (xd at A2, xm at the TLB, and offered again). A
// keep and a launch reach the pending bits a cycle late, and a launched
// quarter loads its next offer a cycle after that. Controls: lose reads and releases pending ids (rl_pend
// must fire), starve never picks quarter 0's offer (x_prog must fire), norr
// models the pick as the lowest pending id, not round robin.
//===----------------------------------------------------------------------===//
#include <algorithm>
#include "Vmiu_ids.h"
#include "ccv_params.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

// From the generated parameters (TI-590): CCV_MIU_DCU_IDS ids in the
// CCV_P_W_REQ_MIU_DCU-bit req_id, an MQ entry a credit of each pipe.
constexpr unsigned kNS = ccv::kMiuPipes, kNI = ccv::kMiuDcuIds, kQN = kNI / kNS, kIW = ccv::prov::kWReqMiuDcu,
                   kNE = ccv::kMiuPipes * ccv::prov::kMemopCredits, kNR = ccv::kMiuPipes;
constexpr unsigned clog2(unsigned n) { return n <= 1 ? 0 : 1 + clog2((n + 1) / 2); }
constexpr unsigned kEW = clog2(kNE), kIM = (1u << kIW) - 1u, kEM = (1u << kEW) - 1u, kTW = 8,
                   kTM = (1u << kTW) - 1u;
constexpr unsigned kAW = 41;   // a line, VA[47:7]: miu_ids' AW
constexpr uint64_t kAM = (uint64_t(1) << kAW) - 1u;
static_assert(kNI % kNS == 0 && kNI <= (1u << kIW) && kNS * kIW <= 32 && kNS * kEW <= 32 && kNS * kTW <= 32,
              "ports in a word");
// Quarter k's index q as an id, interleaved as miu_ids does.
constexpr unsigned idOf(unsigned k, unsigned q) { return q * kNS + k; }

enum class Ctl { none, noskip, relnow, nodrop, notag, nomask, noline, lose, starve, norr, noent, qidlate, lvlate };
// The norr build (test/miu/cg-build.sh miu_ids_norr, CCV_CTL_IDS_NORR): the
// RTL picks the lowest pending id, as the model does here, and quarter 0's
// reads are all kept, so its low ids pend again and again and a high one
// waits: x_wait (each id launched within QN x 256 cycles) must fire.
#ifdef CCV_IDS_NORR
static constexpr bool kNorrBuild = true;
#else
static constexpr bool kNorrBuild = false;
#endif

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_ids> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_drop = 0, cov_empty = 0, cov_refill = 0, cov_b2b = 0, cov_rel4 = 0, cov_read[kNS] = {},
           cov_low = 0, cov_pass = 0;
  Ctl ctl;
  // The value model.
  bool free_[kNI];
  bool pv[kNS] = {};
  unsigned pq[kNS] = {};
  unsigned ent[kNI] = {};
  unsigned tag[kNI] = {};
  uint32_t msk[kNI] = {};   // a pass's lanes (MI-80): one word a slot, ML 32
  uint64_t lin[kNI] = {};   // a pass's line, VA[47:7] (MA rev 312): kAW bits
  bool pas[kNI] = {};
  // Re-asks: pending ids, and per quarter the offer and the round robin.
  bool pn[kNI] = {};
  bool xv[kNS] = {}, xf[kNS] = {}, xs[kNS] = {}, xcq[kNS] = {};   // loaded, in flight, shown, launched
  unsigned xq[kNS] = {}, rp[kNS] = {};
  uint64_t xl[kNS] = {};
  unsigned xt[kNS] = {};
  unsigned xe[kNS] = {};             // the offer's MQ entry (MA rev 497)
  unsigned cov_keep = 0, cov_launch = 0, cov_reoffer = 0, cov_wrap = 0, cov_dx = 0;

  Bench(const char *vcd_path, Ctl c) : ctl(c) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->fatalOnError(false);   // an assertion fails the run, below, not abort()
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_ids>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
    for (unsigned i = 0; i < kNI; ++i) free_[i] = true;
    for (unsigned k = 0; k < kNS; ++k) rp[k] = kQN - 1;
  }
  // The offers at an edge (from the pending bits before it): a quarter with
  // no offer, its last launch's bit cleared (xcq), loads the lowest pending
  // index above rp, else the lowest; a launch empties the quarter, and its
  // bit clears at the next edge.
  void offers(const bool *xc, const bool *xg, const bool *xd, const bool *xm) {
    for (unsigned k = 0; k < kNS; ++k) {
      const bool launch = xv[k] && xf[k] && xc[k];
      const bool xfd = xv[k] && !launch && (xf[k] || xg[k]) && !xd[k] && !xm[k];
      const bool xsd = xv[k] && !launch && !xfd;
      const bool was_xcq = xcq[k];
      xcq[k] = launch;
      if (xv[k]) {
        xf[k] = xfd;
        xs[k] = xsd;
        if (launch) {
          xv[k] = false;
          rp[k] = xq[k];
        }
        continue;
      }
      xf[k] = xs[k] = false;
      if (was_xcq) continue;
      int pick = -1, low = -1;
      for (unsigned i = 0; i < kQN; ++i) {
        if (!pn[idOf(k, i)]) continue;
        if (low < 0) low = int(i);
        if (pick < 0 && i > rp[k]) pick = int(i);
      }
      if (pick < 0 || ctl == Ctl::norr || kNorrBuild) pick = low;
      cov_wrap += pick >= 0 && low == pick && unsigned(pick) <= rp[k] && rp[k] != kQN - 1;
      xv[k] = pick >= 0;
      if (pick >= 0) {
        xq[k] = unsigned(pick);
        xl[k] = lin[idOf(k, xq[k])];
        xt[k] = tag[idOf(k, xq[k])];
        xe[k] = (ent[idOf(k, xq[k])] + (ctl == Ctl::noent)) & kEM;
      }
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
  void quiet() {
    dut->lv_cm04h = 0;
    dut->rs_cm04h = 0;
    dut->tk_cm06h = 0;
    dut->dp_cm06h = 0;
    dut->rl_cm06h = 0;
    dut->qv_cm05h = 0;
    dut->rk_cm06h = 0;
    dut->xg_cm06h = 0;
    dut->xc_cm06h = 0;
    dut->xd_cm06h = 0;
    dut->xm_cm06h = 0;
  }
  void reset() {
    dut->rst_n = 0;
    quiet();
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    // The first picks, from the free vector reset full.
    pick(nullptr, nullptr);
    edge();
  }
  // The model's picks at an edge: slot k picks when it took or holds none,
  // from the free vector before the edge, but its preselected id.
  void pick(const bool *tk, const bool *rel) {
    for (unsigned k = 0; k < kNS; ++k) {
      if (pv[k] && !(tk && tk[k])) continue;
      bool f[kQN];
      for (unsigned i = 0; i < kQN; ++i)
        f[i] = free_[idOf(k, i)] || (ctl == Ctl::relnow && rel && rel[idOf(k, i)]);
      if (pv[k] && ctl != Ctl::noskip) f[pq[k]] = false;
      pv[k] = false;
      for (unsigned i = 0; i < kQN; ++i)
        if (f[i]) {
          pv[k] = true;
          pq[k] = i;
          break;
        }
    }
  }
};

// A kAW-bit field at bit lo of a Verilator wide port (32-bit words).
template <class W> void putWide(W &w, unsigned lo, uint64_t v) {
  for (unsigned b = 0; b < kAW; ++b) {
    const unsigned x = lo + b;
    w[x / 32] = (w[x / 32] & ~(1u << (x % 32))) | (uint32_t(v >> b & 1u) << (x % 32));
  }
}
template <class W> uint64_t getWide(const W &w, unsigned lo) {
  uint64_t v = 0;
  for (unsigned b = 0; b < kAW; ++b) v |= uint64_t(w[(lo + b) / 32] >> ((lo + b) % 32) & 1u) << b;
  return v;
}

void setBits(uint32_t &w, unsigned lo, unsigned n, unsigned v) {
  w = (w & ~(((1u << n) - 1u) << lo)) | ((v & ((1u << n) - 1u)) << lo);
}

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
};

int run(const std::string &scenario, const char *vcd, Ctl ctl) {
  Bench b(vcd, ctl);
  Gen g(0x1d5);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  bool rd_prev = false;
  unsigned want_qe[kNR] = {}, want_qt[kNR] = {};
  uint32_t want_qm[kNR] = {};
  uint64_t want_ql[kNR] = {};
  bool want_qp[kNR] = {};
  bool want_qv[kNR] = {};
  unsigned tk_prev = 0;
  unsigned lva = 0;  // the lead driven at H-1 last cycle: in A1 now (MA 710)
  unsigned lv = 0;   // the leads driven last cycle: a lookup in A1 a slot,
  bool rs = false;   // a response captured
  unsigned dp = 0;   // drops due now, of the ids taken last cycle
  unsigned tkl = 0;  // last cycle's takes: a drop elsewhere is a re-ask's, which took none
  unsigned dpid[kNS] = {};
  std::vector<unsigned> dpend;   // ids dropped last cycle, freed at this edge
  std::vector<unsigned> kq;      // ids kept last cycle, pending from this edge
  auto inKq = [&](unsigned id) { return std::find(kq.begin(), kq.end(), id) != kq.end(); };
  unsigned rdid[kNR] = {};       // the ids read last cycle
  uint32_t qid_prev = 0;         // --control qidlate: last cycle's qid word
  for (unsigned i = 0; i < n; ++i) {
    // The DUT's picks now, against the model's.
    ++b.checked;
    bool ok = true;
    for (unsigned k = 0; k < kNS; ++k) {
      const bool dv = b.dut->pv_cm06h >> k & 1u;
      const unsigned did = b.dut->pid_cm06h >> (k * kIW) & kIM;
      if (dv != b.pv[k] || (dv && did != idOf(k, b.pq[k]))) {
        ok = false;
        if (b.fails < 20)
          std::fprintf(stderr, "ids: cycle %llu: slot %u pick %u/%u, want %u/%u\n",
                       (unsigned long long)b.cyc, k, dv, did, b.pv[k], idOf(k, b.pq[k]));
      }
      b.cov_empty += !b.pv[k];
    }
    // The offers now, against the model's.
    for (unsigned k = 0; k < kNS; ++k) {
      const bool dv = b.dut->xv_cm06h >> k & 1u;
      const bool mv = b.xs[k];
      const unsigned di = b.dut->xi_cm06h >> (k * kIW) & kIM;
      const uint64_t dl = getWide(b.dut->xl_cm06h, k * kAW);
      const unsigned dt = b.dut->xt_cm06h >> (k * kTW) & kTM;
      const unsigned de = b.dut->xe_cm06h >> (k * kEW) & kEM;
      if (dv != mv || (mv && (di != idOf(k, b.xq[k]) || dl != b.xl[k] || dt != b.xt[k] || de != b.xe[k]))) {
        ok = false;
        if (b.fails < 20)
          std::fprintf(stderr, "ids: cycle %llu: quarter %u offer %u id %u line %011llx tag %u entry %u, want %u %u %011llx %u %u\n",
                       (unsigned long long)b.cyc, k, dv, di, (unsigned long long)dl, dt, de, mv, idOf(k, b.xq[k]),
                       (unsigned long long)b.xl[k], b.xt[k], b.xe[k]);
      }
    }
    // Last cycle's reads, flopped now.
    if (rd_prev)
      for (unsigned j = 0; j < kNR; ++j)
        if (want_qv[j]) {
          const unsigned got = b.dut->qe_cm06h >> (j * kEW) & kEM;
          const bool gp = b.dut->qp_cm06h >> j & 1u;
          const unsigned gt = b.dut->qt_cm06h >> (j * kTW) & kTM;
          const uint32_t gm = b.dut->qm_cm06h[j];
          const uint64_t gl = getWide(b.dut->ql_cm06h, j * kAW);
          if (got != want_qe[j] || gp != want_qp[j] || gt != want_qt[j] || gm != want_qm[j] ||
              gl != want_ql[j]) {
            ok = false;
            if (b.fails < 20)
              std::fprintf(stderr,
                           "ids: cycle %llu: read %u entry %u pass %u tag %u lanes %08x line %011llx, "
                           "want %u %u %u %08x %011llx\n",
                           (unsigned long long)b.cyc, j, got, gp, gt, gm, (unsigned long long)gl,
                           want_qe[j], want_qp[j], want_qt[j], want_qm[j], (unsigned long long)want_ql[j]);
          }
          b.cov_pass += gp;
        }
    if (!ok) ++b.fails;
    // Activity: bursts that empty a quarter, then quiet that refills it.
    const unsigned dens = scenario == "idle"     ? 0
                          : scenario == "medium" ? (i % 3 == 0 ? 8 : 0)
                          : scenario == "high"   ? 9
                                                 : (i / 200) % 2 ? 10 : 3;
    const unsigned rdens = scenario == "idle" ? 0 : rnd ? ((i / 200) % 2 ? 2 : 9) : dens;
    // Leads for the next cycle: a lookup in A1 on slot k; a response.
    // lvf: a lookup at H-1 (driven now on lv_cm04h); lvn: the one in A1
    // now, driven last cycle (MA 710).
    unsigned lvf = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if (g.below(10) < dens) lvf |= 1u << k;
    const unsigned lvn = lva;
    const bool rsn = g.below(10) < rdens;
    // Takes: a lookup in A2 (led last cycle) that is not dropped.
    bool tk[kNS] = {};
    uint32_t tkw = 0, tew = 0, tpw = 0, ttw = 0;
    uint32_t tmw[kNS] = {};
    uint64_t tlw[kNS] = {};
    unsigned dpn = 0;
    for (unsigned k = 0; k < kNS; ++k)
      if ((lv >> k & 1u) && b.pv[k] && g.below(10) < 9) {
        tk[k] = true;
        tkw |= 1u << k;
        const unsigned e = g.below(kNE);
        setBits(tew, k * kEW, kEW, e);
        if (g.below(2)) tpw |= 1u << k;   // a record's pass, else a first pass
        setBits(ttw, k * kTW, kTW, g.below(1u << kTW));
        tmw[k] = uint32_t(g.below(1u << 16)) << 16 | g.below(1u << 16);
        tlw[k] = (uint64_t(g.below(1u << 21)) << 20 | g.below(1u << 20)) & kAM;
        b.cov_b2b += tk_prev >> k & 1u;
        b.cov_low += b.pq[k] == 0;
        if (g.below(8) == 0) dpn |= 1u << k;   // A2 drops it
      }
    // Held ids, before this cycle's takes, but one dropped now or to be, and
    // one read last cycle (its release, or not, is now).
    bool doomed[kNI] = {};
    for (unsigned k = 0; k < kNS; ++k)
      if (dp >> k & 1u) doomed[dpid[k]] = true;
    for (unsigned id : dpend) doomed[id] = true;
    for (unsigned j = 0; j < kNR; ++j)
      if (want_qv[j]) doomed[rdid[j]] = true;
    // Releases: of last cycle's reads, seven in eight (the rest a recovered
    // UE's first answer, whose id stays live for a later read).
    bool rel[kNI] = {};
    uint32_t rlw = 0, rkw = 0;
    std::vector<unsigned> kept;
    for (unsigned j = 0; j < kNR; ++j) {
      if (!want_qv[j]) continue;
      const unsigned r = g.below(8);
      if ((r == 1 || (kNorrBuild && rdid[j] % kNS == 0)) && !b.pn[rdid[j]]) {
        rkw |= 1u << j;
        kept.push_back(rdid[j]);
      } else if (r != 0) {
        rel[rdid[j]] = true;
        rlw |= 1u << j;
      }
    }
    // The offers: picked at random (never quarter 0's under starve), and
    // those in flight launched or failed.
    bool xg[kNS] = {}, xc[kNS] = {}, xd[kNS] = {}, xm[kNS] = {};
    uint32_t xgw = 0, xcw = 0, xdw = 0, xmw = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      if (b.xs[k] && !(ctl == Ctl::starve && k == 0) && g.below(2)) { xg[k] = true; xgw |= 1u << k; }
      if (b.xv[k] && b.xf[k]) {
        const unsigned r = g.below(10);
        if (r < 4) { xc[k] = true; xcw |= 1u << k; ++b.cov_launch; }
        else if (r == 4) { xd[k] = true; xdw |= 1u << k; ++b.cov_reoffer; }
        else if (r == 5) { xm[k] = true; xmw |= 1u << k; ++b.cov_reoffer; }
      }
    }
    b.cov_rel4 += rlw == (1u << kNR) - 1u;
    // Reads, given a response (led last cycle): distinct held ids, the first
    // slot always, if any id is held, the others at random.
    const unsigned rp = rnd ? ((i / 200) % 2 ? 3 : 9) : 6;
    std::vector<unsigned> h;
    for (unsigned id = 0; id < kNI; ++id)
      if (!b.free_[id] && !doomed[id] && ((!b.pn[id] && !inKq(id)) || ctl == Ctl::lose)) h.push_back(id);
    uint32_t qvw = 0, qidw = 0;
    bool rd = false;
    for (unsigned j = 0; j < kNR; ++j) {
      want_qv[j] = false;
      if (!rs || h.empty() || (j && g.below(10) >= rp)) continue;
      const unsigned x = g.below(unsigned(h.size()));
      const unsigned id = h[x];
      h.erase(h.begin() + x);
      qvw |= 1u << j;
      setBits(qidw, j * kIW, kIW, id);
      want_qv[j] = true;
      want_qe[j] = b.ent[id];
      want_qp[j] = b.pas[id];
      want_qt[j] = b.tag[id];
      want_qm[j] = b.msk[id];
      want_ql[j] = b.lin[id];
      rdid[j] = id;
      ++b.cov_read[id % kNS];
      rd = true;
    }
    // Drive and clock.
    b.dut->lv_cm04h = ctl == Ctl::lvlate ? lvn : lvf;
    b.dut->rs_cm04h = rsn;
    b.dut->tk_cm06h = tkw;
    {
      // A re-ask's drop (MI-85) on a slot that took no id: nothing to give back.
      const unsigned dx = g.below(8) == 0 ? (1u << g.below(kNS)) & ~tkl : 0u;
      b.cov_dx += dx != 0;
      b.dut->dp_cm06h = dp | dx;
    }
    b.dut->te_cm06h = tew;
    b.dut->tp_cm06h = tpw;
    b.dut->tt_cm06h = ttw;
    for (unsigned k = 0; k < kNS; ++k) b.dut->tm_cm06h[k] = tmw[k];
    for (unsigned k = 0; k < kNS; ++k) putWide(b.dut->tl_cm06h, k * kAW, tlw[k]);
    b.dut->rl_cm06h = rlw;
    b.dut->rk_cm06h = rkw;
    b.dut->xg_cm06h = xgw;
    b.dut->xc_cm06h = xcw;
    b.dut->xd_cm06h = xdw;
    b.dut->xm_cm06h = xmw;
    b.dut->qv_cm05h = qvw;
    // --control qidlate: each read's req_id a cycle late (the module reads
    // last cycle's qid under this cycle's qv).
    b.dut->qid_cm05h = ctl == Ctl::qidlate ? qid_prev : qidw;
    qid_prev = qidw;
    b.edge();
    // The model at the edge.
    bool was_empty[kNS];
    for (unsigned k = 0; k < kNS; ++k) was_empty[k] = !b.pv[k];
    if (ctl != Ctl::nodrop)
      for (unsigned id : dpend) rel[id] = true;   // freed as a release, a cycle late
    dpend.clear();
    for (unsigned k = 0; k < kNS; ++k)
      if (dp >> k & 1u) dpend.push_back(dpid[k]);
    std::vector<unsigned> taken;
    for (unsigned k = 0; k < kNS; ++k)
      if (tk[k]) {
        const unsigned id = idOf(k, b.pq[k]);
        taken.push_back(id);
        dpid[k] = id;
        b.ent[id] = tew >> (k * kEW) & kEM;
        if (ctl != Ctl::notag && ctl != Ctl::nomask) b.msk[id] = tmw[k];
        if (ctl != Ctl::notag && ctl != Ctl::noline) b.lin[id] = tlw[k];
        if (ctl != Ctl::notag) {
          b.pas[id] = tpw >> k & 1u;
          b.tag[id] = ttw >> (k * kTW) & kTM;
        }
      }
    b.pick(tk, rel);
    // The pending bits take last cycle's keeps and launches.
    std::vector<unsigned> launched;
    for (unsigned k = 0; k < kNS; ++k)
      if (b.xcq[k]) launched.push_back(idOf(k, b.xq[k]));
    b.offers(xc, xg, xd, xm);
    for (unsigned id : kq) { b.pn[id] = true; ++b.cov_keep; }
    for (unsigned id : launched) b.pn[id] = false;
    kq = kept;
    for (unsigned id : taken) b.free_[id] = false;
    for (unsigned id = 0; id < kNI; ++id)
      if (rel[id]) b.free_[id] = true;
    for (unsigned k = 0; k < kNS; ++k) b.cov_refill += was_empty[k] && b.pv[k];
    rd_prev = rd;
    dp = dpn;
    tkl = tkw;
    b.cov_drop += dpn != 0;
    lv = lvn;
    lva = lvf;
    rs = rsn;
    tk_prev = tkw;
    if (Verilated::gotError() || b.ctx->gotFinish()) {
      ++b.fails;
      std::fprintf(stderr, "ids: cycle %llu: an assertion fired\n", (unsigned long long)b.cyc);
      break;
    }
  }
  if (rnd && (!b.cov_keep || !b.cov_launch || !b.cov_reoffer || !b.cov_wrap)) {
    std::fprintf(stderr, "ids: coverage: keeps %u, launches %u, offered again %u, round robin wrapped %u\n",
                 b.cov_keep, b.cov_launch, b.cov_reoffer, b.cov_wrap);
    ++b.fails;
  }
  if (rnd && (!b.cov_drop || !b.cov_empty || !b.cov_refill || !b.cov_b2b || !b.cov_rel4 || !b.cov_low || !b.cov_pass ||
              !b.cov_read[0] || !b.cov_read[1] || !b.cov_read[2] || !b.cov_read[3] || !b.cov_dx)) {
    std::fprintf(stderr,
                 "ids: coverage: drops %u, empty %u, refilled %u, back to back %u, four releases %u, "
                 "id 0 of a quarter %u, passes read %u, reads %u %u %u %u\n",
                 b.cov_drop, b.cov_empty, b.cov_refill, b.cov_b2b, b.cov_rel4, b.cov_low, b.cov_pass, b.cov_read[0],
                 b.cov_read[1], b.cov_read[2], b.cov_read[3]);
    ++b.fails;
  }
  const char *cn = ctl == Ctl::noskip   ? " control noskip:"
                   : ctl == Ctl::relnow ? " control relnow:"
                   : ctl == Ctl::nodrop ? " control nodrop:"
                   : ctl == Ctl::notag  ? " control notag:"
                   : ctl == Ctl::nomask ? " control nomask:"
                   : ctl == Ctl::noline ? " control noline:"
                   : ctl == Ctl::lose   ? " control lose:"
                   : ctl == Ctl::starve ? " control starve:"
                   : ctl == Ctl::norr   ? " control norr:"
                   : ctl == Ctl::noent  ? " control noent:"
                   : ctl == Ctl::qidlate ? " control qidlate:"
                   : ctl == Ctl::lvlate ? " control lvlate:"
                                        : ":";
  std::printf("ids%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", cn,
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
  Ctl ctl = Ctl::none;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "noskip")) ctl = Ctl::noskip;
      else if (!std::strcmp(argv[i + 1], "relnow")) ctl = Ctl::relnow;
      else if (!std::strcmp(argv[i + 1], "nodrop")) ctl = Ctl::nodrop;
      else if (!std::strcmp(argv[i + 1], "notag")) ctl = Ctl::notag;
      else if (!std::strcmp(argv[i + 1], "nomask")) ctl = Ctl::nomask;
      else if (!std::strcmp(argv[i + 1], "noline")) ctl = Ctl::noline;
      else if (!std::strcmp(argv[i + 1], "lose")) ctl = Ctl::lose;
      else if (!std::strcmp(argv[i + 1], "starve")) ctl = Ctl::starve;
      else if (!std::strcmp(argv[i + 1], "norr")) ctl = Ctl::norr;
      else if (!std::strcmp(argv[i + 1], "noent")) ctl = Ctl::noent;
      else if (!std::strcmp(argv[i + 1], "qidlate")) ctl = Ctl::qidlate;
      else if (!std::strcmp(argv[i + 1], "lvlate")) ctl = Ctl::lvlate;
      else {
        std::fprintf(stderr, "ids: unknown control %s\n", argv[i + 1]);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "ids: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
