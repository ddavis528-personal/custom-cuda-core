//===-- pass_tb.cpp - miu_pass bench: pick, TLB lookup, candidates at H-1 -===//
//
// MI-52 (MA rev 224): miu_pass picks every MQ-sourced lookup, the walker's
// first, then a drain whose guard fired, then fills and later passes, then
// the other drains, oldest MQ entry first in each; looks its page up on
// miu_tlb's pass port; and holds a candidate on each lookup slot until
// slot k, free of a first pass, takes it under A1's credit gate.
//
// The bench plays every neighbour: miu_mq's allocations (mv, then the
// entry a cycle on), the requester (each live entry asks in one of three
// classes, drops its level once picked, asks again after a TLB miss or once
// its candidate is taken, and is freed only with nothing in flight),
// miu_tlb's pass port (a queue of the VPNs it is sent, granted at random,
// the result a cycle after the grant from a page table of its own), the
// walker (one read at a time, only while wb is low), and A1 (own, ge1, ge2,
// used at random). A value model mirrors the module cycle by cycle, its age
// order from allocation sequence numbers (not the RTL's pair bits), and
// every cycle the bench checks the pick (pk, pe), the VPN sent a cycle on,
// a miss's return (tx, te, tt), wb, and every valid candidate's PA line, fold,
// kind, tag and entry. End to end, every pick ends in a miss or a taken
// candidate, and the bench must see each class, the room run out, the walker
// wait for room, a candidate held by its slot's first pass and by its
// bank's gate, two loads in a cycle, and a TLB queue of NS.
//
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py). Controls, each of which must fail: young (the model
// picks the youngest), order (fills and later passes before a fired drain),
// owned (a candidate taken on a slot a first pass owns: MI-52's
// pass-on-owned-slot), nogate (taken whatever its bank's credit gate) and
// noroom (a pick with no register to come back to), norm (rf never follows
// itself: rm ignored) and bbva (a back-to-back pick reads va, not vn).
//
// MA rev 272: an rf entry may hold several requests (miu_rec's stages); rm
// says one stands past the last pick, and while it does the entry may be
// picked again the next cycle, that pick reading vn and tn. The requester
// queues up to three fills an entry, raises rm at random, and drives va,
// vn and the tags so that only the right one names the request picked; the
// bench must see a back-to-back pick and an rm held low after a pick.
//
// MI-85 (MA rev 314): re-asks. The bench plays miu_ids' offers, one a
// quarter (a pending id of the quarter with a line and tag), held while
// picked and through the TLB, dropped a cycle after xg, offered again after
// a miss (xm) and freed once its candidate is taken. The model picks the
// lowest quarter offering, above rf and below rg, masking last cycle's,
// sends it to the TLB with no entry pick (pk low), returns a miss on xm by
// the id's quarter (not tx), and its candidate carries cr and the id.
// Controls: xorder (rf before ri) and xmask (last cycle's quarter not
// masked).
//
// The full A1 gate (MIU tab rev 327; MA rev 497): each allocation carries
// its memop's footprint (mp), kept per entry; a later pass (kind 0, and
// every re-ask, by the entry miu_ids offers, xe) carries it to its
// candidate; the model takes candidates oldest loaded first, skipping one
// whose footprint meets a first pass's (own) or an older one taken this
// cycle. The bench must see a candidate held by a first pass's footprint,
// one held by an older candidate's, and a younger disjoint one taken past
// it. own is played as A1 co-issues first passes: the OR of one or two
// disjoint footprints a cycle. Controls: overpass (MIU's pass-over-pass: the gate among candidates
// off) and overfirst (the gate against first passes' footprints off).
// The RTL built with CCV_CTL_PASS_OVER_PASS (unit miu_pass_pop), the bench
// modelling the same, must trip the module's a1_fp assertion.
//
// Pairs (cap 2: MA 626, 627, 657): an rf request may carry a second line on
// its page (p1 with va1's offset and rt1's tag beside va; pn1, vn1, tn1
// beside vn). The model reserves a register a pick, and in its read cycle a
// second for way 1 when one is spare past a pick or walker's load beside it
// (else way 1 is dropped, its tag back on tx1 with the result), keeps the
// count (nr), sends one VPN, queues way 1's offset and tag, loads way 1
// after way 0 on a hit (the highest free register), returns
// both tags on a miss (tx1, tt1; tv1, tt1 a cycle on), and exempts the pair
// from each other in the A1 gate. The bench must see a pair loaded, three
// loads in a cycle, a pair taken together over one footprint, a pair's miss
// and a way 1 dropped for room. Controls: pairgate (the pair gated as any
// two), pairroom (way 1 always keeps a register), pairmiss (a pair's miss
// returns way 0's tag alone) and pairdrop (a dropped way 1 not returned) and
// slotfree (MA 696: every loaded register offered, not each slot's elder alone) and
// qroom (a pick past the TLB's pass queue of kNS).
//===----------------------------------------------------------------------===//
#include "Vmiu_pass.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "wayfold.h"
#include "../../sim/generated/ccv_params.h"   // CCV_W_PA_FOLD, the fold width

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNS = 4, kNC = 7, kNE = 40, kNB = 8, kFW = ccv::prov::kWPaFold, kOW = 9, kKW = 3, kWalk = 7, kTW = 8;
#ifdef CCV_PASS_POP
constexpr bool kPopBuild = true;    // the RTL built with pass-over-pass (CCV_CTL_PASS_OVER_PASS)
#else
constexpr bool kPopBuild = false;
#endif
constexpr unsigned kVW = 32, kAW = kVW + kOW, kLW = 32 + kOW, kEW = 6;

int g_argc;
char **g_argv;

// Bits of a Verilator wide port (an array of 32-bit words).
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
  unsigned mv = 0;               // per arrival slot
  unsigned me[kNS] = {};
  unsigned mp[kNS] = {};         // its footprint (pipes)
  uint64_t rg = 0, rf = 0, rd = 0;
  uint64_t va[kNE] = {};
  unsigned kd[kNE] = {};
  unsigned tg[kNE] = {};         // the pass tag {record, L} (slice 2)
  uint64_t rm = 0;               // rf: another request stands past the one last picked (MA rev 272)
  uint64_t vn[kNE] = {};         // rf: the request after va's
  unsigned tn[kNE] = {};
  uint64_t p1 = 0, pn1 = 0;      // pairs: way 1 beside va, beside vn
  unsigned va1[kNE] = {}, rt1[kNE] = {}, vn1[kNE] = {}, tn1[kNE] = {};
  bool wv = false;
  uint64_t wpa = 0;
  unsigned wf = 0;
  bool pg = false, ph = false;
  uint32_t pp = 0;
  unsigned pf = 0;
  unsigned own = 0, ge1 = 0, ge2 = 0, used = 0;
  unsigned xv = 0;               // re-asks: quarter k offers
  unsigned xi[kNS] = {}, xt[kNS] = {};
  uint64_t xl[kNS] = {};
  unsigned xe[kNS] = {};         // the offer's MQ entry
};

struct Q { unsigned e = 0, k = 0, off = 0, t = 0; bool x = false; unsigned id = 0; unsigned fp = 0;
           bool y = false, d = false; unsigned off1 = 0, t1 = 0; };

struct Model {
  unsigned mvq = 0;
  bool raq = false, wlq = false;
  int pk = -1;                    // last cycle's pick
  int px = -1;                    // last cycle's re-ask pick, its quarter
  bool pv = false;                // a pick of either
  bool pkv = false;               // an entry's
  bool bb = false;                // and the same entry's the cycle before (reads vn, tn)
  unsigned pe = 0;
  uint32_t vq = 0;
  unsigned ni = 0;
  unsigned nr = 0;                // registers the picks at the TLB reserve
  bool rel = false;               // last cycle's read took a spare register for no pair
  bool pgq = false;
  std::deque<Q> q;
  bool tx = false;
  unsigned te = 0, tt = 0;
  bool tx1 = false;               // a pair's miss: way 1's tag
  unsigned tt1 = 0;
  unsigned xm = 0;
  bool ws = false;
  uint64_t wa = 0;
  unsigned wf = 0;
  bool cv[kNC] = {};
  unsigned rr = 0;   // the round robin's pointer (miu_pass tm)
  unsigned tq = 0;       // the take, flopped (miu_lead's select at H)
  uint64_t ca[kNC] = {};
  unsigned cf[kNC] = {}, ck[kNC] = {}, ce[kNC] = {}, ct[kNC] = {};
  bool cr[kNC] = {};
  unsigned ci[kNC] = {};
  unsigned cp[kNC] = {};          // a later pass's footprint
  uint64_t cs[kNC] = {};          // load order: lower is older
  bool py[kNC] = {};              // loaded from a pair's hit
  unsigned pw[kNC] = {};          //   its partner
  uint64_t ncs = 0;
};

unsigned lofold(unsigned off) {   // PA[15:TL] at 512 sets: TL = 16, none
  (void)off;
  return 0;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_pass> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  std::string ctl;
  Model m;
  uint64_t seq[kNE] = {}, nseq = 0;   // the age order: allocation sequence numbers
  unsigned fpe[kNE] = {};             // each entry's footprint
  // Coverage.
  unsigned cov_g = 0, cov_f = 0, cov_d = 0, cov_full = 0, cov_wwait = 0, cov_own = 0, cov_gate = 0,
           cov_two = 0, cov_q = 0, cov_tx = 0, cov_take = 0, cov_walk = 0, cov_race = 0, cov_bb = 0, cov_rmlow = 0,
           cov_x = 0, cov_xm = 0, cov_xtake = 0, cov_xoverf = 0, cov_fpo = 0, cov_fpc = 0, cov_skip = 0,
           cov_pair = 0, cov_three = 0, cov_pairtk = 0, cov_pairmiss = 0, cov_pairroom = 0, cov_slotwait = 0;
  unsigned cov_occ[kNS + 1] = {};

  Bench(const char *vcd_path, std::string c) : ctl(std::move(c)) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_pass>(ctx.get());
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
    dut->mv_cm00h = in.mv;
    unsigned me = 0, mp = 0;
    for (unsigned s = 0; s < kNS; ++s) { me |= in.me[s] << (s * kEW); mp |= in.mp[s] << (s * kNS); }
    dut->me_cm01h = me;
    dut->mp_cm01h = mp;
    dut->rg_cm01h = in.rg;
    dut->rf_cm01h = in.rf;
    dut->rd_cm01h = in.rd;
    dut->rm_cm01h = in.rm;
    for (unsigned e = 0; e < kNE; ++e) {
      setb(dut->va_cm01h, e * kAW, kAW, in.va[e]);
      setb(dut->kd_cm01h, e * kKW, kKW, in.kd[e]);
      setb(dut->tg_cm01h, e * kTW, kTW, in.tg[e]);
      setb(dut->vn_cm01h, e * kAW, kAW, in.vn[e]);
      setb(dut->tn_cm01h, e * kTW, kTW, in.tn[e]);
      // va1, vn1: miu_snd's whole line (MA 705 (f)), way 0's page over the offset.
      setb(dut->va1_cm01h, e * kAW, kAW, (in.va[e] >> kOW << kOW) | in.va1[e]);
      setb(dut->rt1_cm01h, e * kTW, kTW, in.rt1[e]);
      setb(dut->vn1_cm01h, e * kAW, kAW, (in.vn[e] >> kOW << kOW) | in.vn1[e]);
      setb(dut->tn1_cm01h, e * kTW, kTW, in.tn1[e]);
    }
    dut->p1_cm01h = in.p1;
    dut->pn1_cm01h = in.pn1;
    dut->wv_cm00h = in.wv;
    dut->wpa_cm01h = in.wpa;
    dut->wf_cm01h = in.wf;
    dut->pg_cm01h = in.pg;
    dut->ph_cm01h = in.ph;
    dut->pp_cm01h = in.pp;
    dut->pf_cm01h = in.pf;
    dut->own_cm01h = in.own;
    dut->ge1_cm01h = in.ge1;
    dut->ge2_cm01h = in.ge2;
    dut->used_cm01h = in.used;
    dut->xv_cm01h = in.xv;
    unsigned xi = 0, xt = 0, xe = 0;
    for (unsigned k = 0; k < kNS; ++k) {
      xi |= in.xi[k] << (k * 8);
      xt |= in.xt[k] << (k * kTW);
      xe |= in.xe[k] << (k * kEW);
      setb(dut->xl_cm01h, k * kAW, kAW, in.xl[k]);
    }
    dut->xi_cm01h = xi;
    dut->xt_cm01h = xt;
    dut->xe_cm01h = xe;
  }
  void reset() {
    dut->rst_n = 0;
    drive(In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m = Model{};
  }
  // The oldest of r by allocation order (young: the youngest).
  int oldest(uint64_t r) const {
    int b = -1;
    for (unsigned e = 0; e < kNE; ++e)
      if (r >> e & 1) {
        if (b < 0) b = int(e);
        else if (ctl == "young" ? seq[e] > seq[b] : seq[e] < seq[b]) b = int(e);
      }
    return b;
  }
  bool gate(const In &in, unsigned b) const {
    if (ctl == "nogate") return true;
    // A pass takes only on a bank with no launch this cycle and ge2
    // (MI-91 (5)): it launches a cycle after the first passes beside it.
    return !(in.used >> b & 1) && (in.ge2 >> b & 1);
  }
  // The next state from the old state o and this cycle's inputs.
  Model next(const Model &o, const In &in, bool &picked, bool *took) {
    Model n = o;
    n.tq = 0;
    rd_pair = -1;
    // The age order: last cycle's leads, this cycle's entries, slot order.
    n.mvq = in.mv;
    n.raq = (in.rg | in.rf | in.rd) != 0 || in.xv != 0;
    n.wlq = in.wv;
    unsigned occ = 0;
    for (unsigned k = 0; k < kNC; ++k) occ += o.cv[k];
    // A pick, or the walker's read, leaves a register free past the held
    // ones, those its queue reserves and last cycle's pick's (noroom: one
    // too few); a pair's way 1 keeps one if spare past those and this
    // cycle's pick or walker's load (pairroom: always).
    const unsigned rsv = occ + o.nr + o.pv;
    // and the TLB's pass queue holds kNS picks (qroom: one too many).
    const bool qroom = o.ni + o.pv < (ctl == "qroom" ? kNS + 1 : kNS);
    const bool room = (ctl == "noroom" ? rsv < kNC + 1 : rsv < kNC) && qroom;
    const bool wroom = rsv < kNC;
    const bool spare = ctl == "pairroom" || occ + o.nr + 3 <= kNC;
    cov_full += !room && (in.rg | in.rf | in.rd);
    // The pick.
    const uint64_t mask = o.pk >= 0 ? ~(uint64_t(1) << o.pk) : ~uint64_t(0);
    // rf may follow itself while rm stands (norm: never).
    const uint64_t fmask = o.pk >= 0 ? ~((uint64_t(1) << o.pk) & ~(ctl == "norm" ? 0 : in.rm)) : ~uint64_t(0);
    const uint64_t g = in.rg & mask, f = in.rf & fmask, d = in.rd & mask;
    // Re-asks: the lowest quarter offering, last cycle's masked (xmask: not).
    const unsigned xm = in.xv & ((o.px >= 0 && ctl != "xmask") ? ~(1u << o.px) : ~0u);
    int px = -1;
    for (unsigned k = 0; k < kNS && px < 0; ++k)
      if (xm >> k & 1) px = int(k);
    int pk = -1;
    if (room && !o.ws) {
      if (ctl == "order") pk = f ? oldest(f) : g ? oldest(g) : oldest(d);
      else if (g) pk = oldest(g);
      else if (ctl == "xorder" && f) { pk = oldest(f); px = -1; }
      else if (px >= 0) pk = -1;
      else pk = f ? oldest(f) : oldest(d);
      if (pk >= 0) px = -1;
      cov_xoverf += px >= 0 && f;
    } else {
      px = -1;
    }
    if (o.raq || o.pv) {
      n.pk = pk;
      n.px = px;
      n.pv = pk >= 0 || px >= 0;
      n.pkv = pk >= 0;
      n.pe = pk >= 0 ? unsigned(pk) : 0;
      n.bb = o.pk >= 0 && pk == o.pk;
    }
    picked = n.pkv && (o.raq || o.pv);
    cov_x += n.px >= 0 && (o.raq || o.pv);
    if (pk >= 0 && (o.raq || o.pv)) {
      cov_g += (g >> pk & 1);
      cov_f += !(g >> pk & 1) && (f >> pk & 1);
      cov_d += !(g >> pk & 1) && !(f >> pk & 1);
    }
    // The pick's footprint, read a cycle on with its line (before this
    // edge's allocations write the table).
    unsigned pfp = 0;
    if (o.pv && o.px >= 0) pfp = fpe[in.xe[o.px]];
    else if (o.pv && in.kd[o.pk] == 0) pfp = fpe[o.pk];
    // The ages and footprints written at this edge (after this cycle's pick reads them).
    for (unsigned s = 0; s < kNS; ++s)
      if (o.mvq >> s & 1) { seq[in.me[s]] = ++nseq; fpe[in.me[s]] = in.mp[s]; }
    // A cycle after the pick: its VPN, and its place in the queue at the TLB.
    bool py = false;                // the pick read is a pair's
    if (o.pv && o.px >= 0) {
      const uint64_t a = in.xl[o.px];
      n.vq = uint32_t(a >> kOW);
      n.q.push_back({o.pe, 0, unsigned(a & ((1u << kOW) - 1)), in.xt[o.px], true, in.xi[o.px], pfp});
    } else if (o.pv) {
      const bool bb = o.bb && ctl != "bbva";
      const uint64_t a = bb ? in.vn[o.pk] : in.va[o.pk];
      n.vq = uint32_t(a >> kOW);
      Q e{o.pe, in.kd[o.pk], unsigned(a & ((1u << kOW) - 1)), bb ? in.tn[o.pk] : in.tg[o.pk], false, 0, pfp};
      const bool y = (bb ? in.pn1 : in.p1) >> o.pk & 1;
      e.y = y && spare;
      e.d = y && !spare;
      py = y;
      cov_pairroom += e.d;
      if (y) rd_pair = int(o.pe);
      e.off1 = bb ? in.vn1[o.pk] : in.va1[o.pk];
      e.t1 = bb ? in.tn1[o.pk] : in.rt1[o.pk];
      n.q.push_back(e);
      cov_bb += o.bb;
    }

    if (o.ni || o.pgq) n.pgq = in.pg;
    const Q head = o.q.empty() ? Q{} : o.q.front();
    if (o.pgq && !n.q.empty()) n.q.pop_front();
    n.ni = o.ni + o.pv - o.pgq;
    // A read takes the spare register for any pick, given back a cycle on
    // if it read no pair.
    const bool spr = o.pv && spare && ctl != "pairroom";
    n.nr = o.nr + (o.pv ? 1 + spr : 0) - o.rel - (o.pgq ? 1 + head.y : 0);
    if (o.pv || o.pgq || o.rel) n.rel = spr && !py;
    cov_q += o.ni == kNS;
    ++cov_occ[o.ni < kNS ? o.ni : kNS];   // the pick queue's occupancy (MI-55: slice 3 prices a second loop from it)
    if (o.pgq || o.tx || o.tx1) {
      n.tx = o.pgq && !in.ph && !head.x;
      n.tx1 = o.pgq && ((head.d && ctl != "pairdrop") || (!in.ph && head.y && ctl != "pairmiss"));
      n.tt1 = head.t1;
      n.xm = (o.pgq && !in.ph && head.x) ? 1u << (head.id % kNS) : 0;
      n.te = head.e;
      n.tt = head.t;
    }
    cov_xm += o.pgq && !in.ph && head.x;
    cov_pairmiss += o.pgq && !in.ph && head.y;
    cov_tx += o.pgq && !in.ph;
    // The walker's read: staged, loaded while there is room.
    const bool wl = o.ws && wroom;
    cov_wwait += o.ws && !wroom;
    if (o.wlq || o.ws) n.ws = o.wlq || (o.ws && !wl);
    if (o.wlq) { n.wa = in.wpa; n.wf = in.wf; }
    // The candidates: a hit the first free register, its pair's way 1 the
    // next, the walker the last while a grant is in hand (else the first).
    // In order from the pointer (round robin; control rrfixed: from 0).
    int f0 = -1, f1 = -1, hf = -1;   // the first two free, and the last (a pair's way 1)
    const unsigned rp = ctl == "rrfixed" ? 0 : o.rr;
    for (unsigned i = 0; i < kNC; ++i) {
      const unsigned k = (rp + i) % kNC;
      if (!o.cv[k]) { if (f0 < 0) f0 = int(k); else if (f1 < 0) f1 = int(k); hf = int(k); }
    }
    const bool rl = o.pgq && in.ph;
    const int lw = !wl ? -1 : !o.pgq ? f0 : (hf == f0 || (head.y && hf == f1)) ? -1 : hf;
    const int lr = !rl ? -1 : f0;
    const int l1 = !(rl && head.y) ? -1 : f1;
    if (o.pgq && f0 >= 0) n.rr = (unsigned(head.y && f1 >= 0 ? f1 : f0) + 1) % kNC;
    else if (lw >= 0) n.rr = (unsigned(lw) + 1) % kNC;
    if (rl && head.y && (l1 < 0 || l1 == lw || l1 == lr) && ++fails <= 20)
      std::fprintf(stderr, "pass: cycle %llu: a pair's hit finds no second register\n", (unsigned long long)cyc);
    cov_two += lw >= 0 && lr >= 0;
    cov_pair += l1 >= 0;
    cov_three += lw >= 0 && l1 >= 0;
    // The take: eligible ones, oldest loaded first, each skipped if its
    // footprint meets a first pass's or an older one taken this cycle.
    // MA 696: register k is on slot k mod kNS, which offers the older of its
    // loaded registers (slotfree: every loaded register offered).
    bool el[kNC] = {}, tkn[kNC] = {};
    unsigned ord[kNC];
    for (unsigned k = 0; k < kNC; ++k) {
      ord[k] = k;
      const unsigned b = unsigned(o.ca[k] & (kNB - 1));
      const unsigned sl = k % kNS;
      bool of = o.cv[k];
      for (unsigned j = sl; j < kNC; j += kNS)
        if (j != k && o.cv[j] && o.cs[j] < o.cs[k] && ctl != "slotfree") of = false;
      cov_slotwait += o.cv[k] && !of;
      const bool own = (in.own >> sl & 1) && ctl != "owned";
      const bool fo = (o.cp[k] & in.own) && ctl != "overfirst";
      el[k] = of && !own && !fo && gate(in, b);
      cov_fpo += of && !(in.own >> sl & 1) && (o.cp[k] & in.own) && gate(in, b);
    }
    std::sort(ord, ord + kNC, [&](unsigned a, unsigned c) { return o.cs[a] < o.cs[c]; });
    // A pair's two (each naming the other) are exempt from each other
    // (pairgate: not).
    auto mate = [&](unsigned j, unsigned k) {
      return ctl != "pairgate" && j != k && o.py[j] && o.py[k] && o.pw[j] == k && o.pw[k] == j;
    };
    bool held_fp = false;
    for (unsigned i = 0; i < kNC; ++i) {
      const unsigned k = ord[i];
      if (!el[k]) continue;
      unsigned acc = 0;
      bool viamate = false;
      for (unsigned j = 0; j < kNC; ++j)
        if (tkn[j]) {
          if (!mate(j, k)) acc |= o.cp[j];
          else viamate = viamate || (o.cp[j] & o.cp[k]);
        }
      if ((o.cp[k] & acc) && ctl != "overpass" && !kPopBuild) { ++cov_fpc; held_fp = true; continue; }
      tkn[k] = true;
      cov_pairtk += viamate;
      cov_skip += held_fp;
    }
    for (unsigned k = 0; k < kNC; ++k) {
      const unsigned b = unsigned(o.ca[k] & (kNB - 1));
      const bool tk = tkn[k];
      cov_own += o.cv[k] && (in.own >> (k % kNS) & 1);
      cov_gate += o.cv[k] && !(in.own >> (k % kNS) & 1) && !gate(in, b);
      cov_race += o.cv[k] && tk && (int(k) == lw || int(k) == lr);
      took[k] = tk;
      cov_take += tk;
      if (tk) n.tq |= 1u << k;
      n.cv[k] = int(k) == lw || int(k) == lr || int(k) == l1 || (o.cv[k] && !tk);
      if (int(k) == lw) {
        n.ca[k] = o.wa; n.cf[k] = o.wf; n.ck[k] = kWalk; n.ce[k] = 0; n.ct[k] = 0; n.cr[k] = false;
        n.cp[k] = 0; n.cs[k] = ++n.ncs; n.py[k] = false;
        ++cov_walk;
      } else if (int(k) == l1) {
        n.ca[k] = (uint64_t(in.pp) << kOW) | head.off1;
        n.cf[k] = in.pf ^ lofold(head.off1);
        n.ck[k] = head.k;
        n.ce[k] = head.e;
        n.ct[k] = head.t1;
        n.cr[k] = false;
        n.ci[k] = head.id;
        n.cp[k] = head.fp;
        n.py[k] = true;
        n.pw[k] = unsigned(lr);
      } else if (int(k) == lr) {
        n.py[k] = head.y;
        n.pw[k] = unsigned(l1 >= 0 ? l1 : 0);
        n.ca[k] = (uint64_t(in.pp) << kOW) | head.off;
        n.cf[k] = in.pf ^ lofold(head.off);
        n.ck[k] = head.k;
        n.ce[k] = head.e;
        n.ct[k] = head.t;
        n.cr[k] = head.x;
        n.ci[k] = head.id;
        n.cp[k] = head.fp;
      }
      cov_xtake += tk && o.cr[k];
    }
    if (lr >= 0) n.cs[lr] = ++n.ncs;   // after the walker's, loaded beside it
    if (l1 >= 0) n.cs[l1] = ++n.ncs;   // and its pair's after it
    return n;
  }
  void check() {
    ++checked;
    bool ok = bool(dut->pv_cm02h) == m.pv && bool(dut->pk_cm02h) == m.pkv &&
              (!m.pkv || dut->pe_cm02h == m.pe) && bool(dut->tx_cm03h) == m.tx &&
              unsigned(dut->xg_cm02h) == (m.px >= 0 ? 1u << m.px : 0u) && unsigned(dut->xm_cm03h) == m.xm &&
              (!m.tx || (dut->te_cm03h == m.te && dut->tt_cm03h == m.tt)) && bool(dut->wb_cm02h) == m.ws &&
              unsigned(dut->tq_cm03h) == m.tq && bool(dut->tx1_cm03h) == m.tx1 &&
              (!m.tx1 || (dut->tt1_cm03h == m.tt1 && dut->te_cm03h == m.te));
    if (vq_due) ok = ok && dut->vq_cm03h == m.vq;
    {  // cs: a slot's candidate valid, any of its registers (r mod kNS)
      unsigned mcs = 0;
      for (unsigned k = 0; k < kNC; ++k) mcs |= unsigned(m.cv[k]) << (ctl == "csmap" ? k : k % kNS);
      ++checked;
      ok = ok && unsigned(dut->cs_cm02h) == mcs;
    }
    for (unsigned k = 0; k < kNC; ++k) {
      ++checked;
      ok = ok && bool(dut->cv_cm02h >> k & 1) == m.cv[k];
      if (!m.cv[k]) continue;
      ok = ok && getb(dut->ca_cm02h, k * kLW, kLW) == m.ca[k] &&
           unsigned(getb(&dut->cf_cm02h, k * kFW, kFW)) == m.cf[k] &&
           unsigned(dut->ck_cm02h >> (k * kKW) & 7) == m.ck[k] &&
           unsigned(uint64_t(dut->ct_cm02h) >> (k * kTW) & ((1u << kTW) - 1)) == m.ct[k] &&
           bool(dut->cr_cm02h >> k & 1) == m.cr[k] &&
           (!m.cr[k] || (uint64_t(dut->ci_cm02h) >> (k * 8) & 0xff) == m.ci[k]) &&
           (m.cr[k] || unsigned(uint64_t(dut->ce_cm02h) >> (k * kEW) & ((1u << kEW) - 1)) == m.ce[k]);
    }
    // The miss a cycle on (MA-54): tv is last cycle's tx, te4/tt4 its entry and tag.
    ++checked;
    ok = ok && bool(dut->tv_cm04h) == ptx && (!ptx || (dut->te_cm04h == pte && dut->tt_cm04h == ptt));
    ok = ok && bool(dut->tv1_cm04h) == ptx1 && (!ptx1 || (dut->tt1_cm04h == ptt1 && dut->te_cm04h == pte));
    ptx = m.tx; pte = m.te; ptt = m.tt; ptx1 = m.tx1; ptt1 = m.tt1;
    if (!ok && ++fails <= 20)
    {
      unsigned mcv = 0;
      for (unsigned k = 0; k < kNC; ++k) mcv |= unsigned(m.cv[k]) << k;
      std::fprintf(stderr, "pass: cycle %llu: an output differs (pv %d/%d pe %u/%u tx %d/%d cv %x/%x tq %x/%x)\n",
                   (unsigned long long)cyc, int(dut->pv_cm02h), int(m.pv), unsigned(dut->pe_cm02h), m.pe,
                   int(dut->tx_cm03h), int(m.tx), unsigned(dut->cv_cm02h), mcv, unsigned(dut->tq_cm03h), m.tq);
    }
  }
  int rd_pair = -1;               // the entry whose pick read a pair this cycle (the requester's count)
  bool vq_due = false;
  bool ptx = false;              // last cycle's miss, its entry and tag
  bool ptx1 = false;
  unsigned ptt1 = 0;
  decltype(m.te) pte{};
  decltype(m.tt) ptt{};
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  bool pct(unsigned p) { return below(100) < p; }
};

// The requester's view of each MQ entry.
struct Req { uint64_t va = 0; unsigned tg = 0; bool y = false; unsigned o1 = 0, t1 = 0; };
struct Ent {
  bool live = false;
  unsigned cls = 0;      // 0 none, 1 fired drain, 2 fill or later pass, 3 drain
  unsigned out = 0;      // lookups in flight: picked, not yet missed or taken
  unsigned kd = 0;       // one kind while the entry asks
  std::deque<Req> u;     // its requests not yet picked (rf: may be several, MA rev 272)
  Req hold, hold2;       // the last pick's request, and the one before
  bool p1 = false, p2 = false;   // picked last cycle; and the cycle before
};
Req rndReq(std::mt19937_64 &r) {
  return {(uint64_t(0x100 + r() % 64) << kOW) | (r() % (1u << kOW)), unsigned(r() % (1u << kTW))};
}
// A pair's way 1 (an rf request's alone): another line of the page, its own tag.
void rndPair(Req &q, std::mt19937_64 &r, unsigned pct) {
  q.y = r() % 100 < pct;
  q.o1 = unsigned(r() % (1u << kOW));
  q.t1 = unsigned(r() % (1u << kTW));
}

uint32_t ppnOf(uint32_t vpn) { return vpn * 2654435761u ^ 0x5a5a; }

int run(const std::string &scenario, const char *vcd, const std::string &ctl) {
  Bench b(vcd, ctl);
  Gen g(0x9a55);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  // Rates (percent): allocation, ask, grant, hit, walker, own, gate.
  unsigned pa = 0, pask = 0, pgr = 0, phit = 90, pw = 0, pown = 0, pgate = 95;
  Ent ent[kNE];
  unsigned nme[kNS] = {}, pme[kNS] = {}, pmv = 0;
  In prev{};
  std::deque<uint32_t> tq;        // miu_tlb's pass queue, as the bench plays it
  bool res_due = false;
  uint32_t res_vpn = 0;
  bool pv_seen = false;
  unsigned walk_quiet = 0;
  uint64_t picks = 0, ends = 0;
  // miu_ids' offers: per quarter, offered (xv), in flight (picked: xv held
  // a cycle more, then low), or idle; a miss offers again a cycle on.
  struct Xq { int st = 0; unsigned id = 0, t = 0; uint64_t l = 0; unsigned hold = 0; unsigned e = 0; };
  Xq xq[kNS];
  unsigned pxr = 8;
  Gen gx(0x5e1);   // the offers' own stream, so the other inputs' stay as they were
  Gen gf(0xf00);   // the footprints' own stream
  Gen go(0x0a1);   // A1's first passes, own's stream
  Gen gp(0x9a1);   // the pairs' own stream
  unsigned ppair = 0;
  bool alloc_ever[kNE] = {};
  // An entry's requests carry tags of their own (as a later pass's {record,
  // L} names one request: pick_once): each entry numbers its requests' tags,
  // way 1's too, so no two of its requests in flight share one.
  unsigned tcn[kNE] = {};
  unsigned tc_ok = 0, tc_short = 0;   // last cycle's takes' banks: within the gate, past it
  auto uniq = [&](Req &q, unsigned e) { q.tg = tcn[e]++ & 0xFFu; q.t1 = tcn[e]++ & 0xFFu; };
  // used: last cycle's launches per bank, as miu_lead flops them. A first
  // pass launches the cycle after A1 owns its slot, on a bank of its own
  // (its own stream); a pass two cycles after its take (H-1 to H+1). lu is
  // the launches of the cycle before, la this cycle's, lb next cycle's.
  Gen gu(0x0ed);
  unsigned lu = 0, la = 0, lb = 0, lc = 0;
  for (unsigned i = 0; i < n; ++i) {
    if (scenario == "medium") { pa = 6; pask = 4; pgr = 50; pw = 1; pown = 30; ppair = 30; }
    else if (scenario == "high") { pa = 25; pask = 15; pgr = 70; pw = 3; pown = 60; ppair = 50; }
    else if (rnd) {
      ppair = 50;
      // Quiet, busy, and a drain in which A1 takes every candidate (the
      // registers free: a walker's read beside a pair's hit).
      const unsigned ph3 = (i / 256) % 3;
      const bool busy = ph3 == 1;
      pa = busy ? 30 : 8; pask = busy ? 20 : 5; pgr = busy ? 45 : 80; pw = busy ? 4 : 1;
      pown = busy ? 70 : 25; pgate = busy ? 80 : 97; phit = busy ? 80 : 95;
      if (ph3 == 2) { pask = 25; pgr = 95; pw = 8; pown = 0; pgate = 100; phit = 97; }
    }
    In in{};
    // miu_mq: entries a cycle after their lead (chosen with it, in nme).
    for (unsigned s = 0; s < kNS; ++s) in.me[s] = (prev.mv >> s & 1) ? nme[s] : 0;
    // Its footprint: 4, 2 or 1 sections (32, 16, 8-bit), at random.
    for (unsigned s = 0; s < kNS; ++s) {
      const unsigned w = gf.below(3);
      in.mp[s] = w == 0 ? 0xfu : w == 1 ? 0x3u << (2 * gf.below(2)) : 1u << gf.below(kNS);
    }
    unsigned cme[kNS] = {};
    for (unsigned s = 0; s < kNS; ++s)
      if (g.pct(pa)) {
        // A free entry (none taken this cycle or last): allocate it.
        for (unsigned tries = 0; tries < 8; ++tries) {
          const unsigned e = g.below(kNE);
          bool busy = ent[e].live;
          for (unsigned t = 0; t < kNS; ++t)
            busy = busy || ((in.mv >> t & 1) && cme[t] == e) || ((prev.mv >> t & 1) && nme[t] == e) || ((pmv >> t & 1) && pme[t] == e);
          if (busy) continue;
          in.mv |= 1u << s;
          cme[s] = e;
          break;
        }
      }
    // Entries whose age was written last cycle are live from now.
    for (unsigned s = 0; s < kNS; ++s)
      if (pmv >> s & 1) { ent[pme[s]] = Ent{}; ent[pme[s]].live = true; alloc_ever[pme[s]] = true; }
    // The requester: asks, and frees what is idle.
    for (unsigned e = 0; e < kNE; ++e) {
      Ent &x = ent[e];
      if (!x.live) continue;
      if (!x.cls && !x.out && g.pct(pask)) {
        x.cls = 1 + g.below(3);
        x.kd = g.below(kWalk);
        // A fill or later pass may queue more behind it (miu_rec's stages).
        const unsigned nr = x.cls == 2 ? 1 + g.below(3) : 1;
        for (unsigned j = 0; j < nr; ++j) {
          Req q = rndReq(g.r);
          if (x.cls == 2) rndPair(q, gp.r, ppair);
          uniq(q, e);
          x.u.push_back(q);
        }
      } else if (!x.cls && !x.out && x.u.empty() && g.pct(2)) {
        x.live = false;
      }
      // The values a pick reads a cycle on: va the last pick's (vn when the
      // entry was picked the cycle before as well); otherwise what stands.
      const Req nx = x.u.empty() ? x.hold : x.u.front();
      Req junk = rndReq(g.r);
      rndPair(junk, gp.r, 50);
      const Req *ra, *rn;
      if (x.p1 && x.p2)  { ra = &x.hold2; rn = &x.hold; }
      else if (x.p1)     { ra = &x.hold;  rn = &nx; }
      else               { ra = &nx;      rn = &junk; }
      in.va[e] = ra->va; in.tg[e] = ra->tg;
      in.vn[e] = rn->va; in.tn[e] = rn->tg;
      in.p1 |= uint64_t(ra->y) << e; in.va1[e] = ra->o1; in.rt1[e] = ra->t1;
      in.pn1 |= uint64_t(rn->y) << e; in.vn1[e] = rn->o1; in.tn1[e] = rn->t1;
      in.kd[e] = x.kd;
      const bool up = !x.u.empty();
      if (x.cls == 1 && up) in.rg |= uint64_t(1) << e;
      if (x.cls == 2 && up) in.rf |= uint64_t(1) << e;
      if (x.cls == 3 && up) in.rd |= uint64_t(1) << e;
      if (x.cls == 2 && up && g.pct(75)) in.rm |= uint64_t(1) << e;
      b.cov_rmlow += x.cls == 2 && up && x.p1 && !(in.rm >> e & 1);
    }
    // miu_ids' offers: often in the random run, for coverage; rare in the
    // clock-gating scenarios, as in the model (at most one re-ask ever
    // waited, on rope and the streams; none on coremark).
    if (scenario == "idle") pxr = 0;
    else if (scenario == "medium") pxr = 1;
    else if (scenario == "high") pxr = 2;
    for (unsigned k = 0; k < kNS; ++k) {
      Xq &x = xq[k];
      if (x.st == 0 && gx.pct(pxr)) {
        x.st = 1;
        x.id = gx.below(40) * kNS + k;
        // Its entry: one allocated before (its footprint known).
        x.e = gx.below(kNE);
        for (unsigned t = 0; t < kNE && !alloc_ever[x.e]; ++t) x.e = (x.e + 1) % kNE;
        const Req r = rndReq(gx.r);
        x.l = r.va;
        x.t = r.tg;
      } else if (x.st == 3 && x.hold == 0) {
        x.st = 1;   // offered again after a miss
      }
      const bool up = x.st == 1 || (x.st == 2 && x.hold > 0);
      if (x.hold) --x.hold;
      in.xv |= unsigned(up) << k;
      in.xi[k] = up || x.st == 2 ? x.id : gx.below(256);
      in.xl[k] = up || x.st == 2 ? x.l : rndReq(gx.r).va;
      in.xt[k] = up || x.st == 2 ? x.t : gx.below(256);
      in.xe[k] = up || x.st == 2 ? x.e : gx.below(kNE);
    }
    // A1.
    // own: the OR of this cycle's first passes' footprints (MA rev 497), as
    // A1 co-issues them, disjoint: a memop at pown percent, 32-bit (all
    // four sections) half the time, else 16 or 8-bit, and a second beside a
    // narrow one at pown percent. Its own stream, so the others' stay.
    if (go.pct(pown)) {
      const unsigned w = go.below(10);
      unsigned f = w < 5 ? 0xfu : w < 8 ? 0x3u << (2 * go.below(2)) : 1u << go.below(kNS);
      if (f != 0xfu && go.pct(pown)) {
        const unsigned h = go.pct(50) ? (~f & 0xfu) : (1u << go.below(kNS)) & ~f;
        f |= h;
      }
      in.own = f;
    }
    for (unsigned bk = 0; bk < kNB; ++bk) {
      in.ge1 |= unsigned(g.pct(pgate)) << bk;
      in.ge2 |= unsigned(g.pct(pgate - 10)) << bk;
    }
    // The count behind the gate (take_credit): a take with no launch on its
    // bank and ge2 leaves the bank two cycles' credit a cycle on, as no spend
    // is counted on it between; a take past the gate (only a stale read's,
    // under a control) may find it short, and the bench plays it short.
    in.ge1 = (in.ge1 | tc_ok) & ~tc_short;
    in.ge2 = (in.ge2 | tc_ok) & ~tc_short;
    in.used = lu;
    // The walker: one read, while wb is low and none sent in the last cycles.
    if (!b.dut->wb_cm02h && walk_quiet == 0 && g.pct(pw)) {
      in.wv = true;
      walk_quiet = 3;
    } else if (walk_quiet) {
      --walk_quiet;
    }
    if (prev.wv) { in.wpa = (uint64_t(g.r()) & ((uint64_t(1) << kLW) - 1)); in.wf = g.below(1u << kFW); }
    // miu_tlb: the result a cycle after its grant; a grant from the queue.
    if (res_due) {
      in.ph = g.pct(phit);
      in.pp = ppnOf(res_vpn);
      in.pf = ccv::skel::wayFoldTag(in.pp, kFW);
    } else {
      in.pp = uint32_t(g.r());
      in.pf = g.below(1u << kFW);
    }
    res_due = false;
    if (!tq.empty() && g.pct(pgr)) {
      in.pg = true;
      res_due = true;
      res_vpn = tq.front();
      tq.pop_front();
    }
    {
      // --control rflate: the requester's ports (levels, lines, tags, kinds,
      // rm and the pairs') driven as they stood last cycle, a cycle past
      // their lag; --control xvlate: miu_ids' offers likewise. The model
      // sees them on time; the RTL picks a request again the cycle its mask
      // has passed, and pick_stands (xpick_stands) must fire.
      In dr = in;
      if (ctl == "rflate") {
        dr.rg = prev.rg; dr.rf = prev.rf; dr.rd = prev.rd; dr.rm = prev.rm; dr.p1 = prev.p1; dr.pn1 = prev.pn1;
        for (unsigned e = 0; e < kNE; ++e) {
          dr.va[e] = prev.va[e]; dr.kd[e] = prev.kd[e]; dr.tg[e] = prev.tg[e]; dr.vn[e] = prev.vn[e];
          dr.tn[e] = prev.tn[e]; dr.va1[e] = prev.va1[e]; dr.rt1[e] = prev.rt1[e]; dr.vn1[e] = prev.vn1[e];
          dr.tn1[e] = prev.tn1[e];
        }
      }
      // --control gelate: miu_cred's ge1/ge2 a cycle past their lag;
      // --control usedlate: miu_lead's used likewise. take_credit must fire.
      if (ctl == "gelate") { dr.ge1 = prev.ge1; dr.ge2 = prev.ge2; }
      if (ctl == "usedlate") dr.used = prev.used;
      if (ctl == "xvlate") {
        dr.xv = prev.xv;
        for (unsigned k = 0; k < kNS; ++k) {
          dr.xi[k] = prev.xi[k]; dr.xl[k] = prev.xl[k]; dr.xt[k] = prev.xt[k]; dr.xe[k] = prev.xe[k];
        }
      }
      b.drive(dr);
    }
    bool picked = false, took[kNC] = {};
    const Model o = b.m;
    b.edge();
    b.m = b.next(o, in, picked, took);
    b.vq_due = pv_seen;
    b.check();
    // The RTL's takes, by bank: within the gate (as the bench drove it on
    // time) or past it.
    tc_ok = tc_short = 0;
    for (unsigned k = 0; k < kNC; ++k)
      if (b.dut->tq_cm03h >> k & 1) {
        const unsigned bk = unsigned(getb(b.dut->ca_cm02h, k * kLW, 3));
        ((in.ge2 >> bk & 1) && !(in.used >> bk & 1) ? tc_ok : tc_short) |= 1u << bk;
      }
    tc_ok &= ~tc_short;
    // The requester sees the pick, a miss and a take.
    if (pv_seen) tq.push_back(uint32_t(b.dut->vq_cm03h));
    pv_seen = b.dut->pv_cm02h;
    // The pick the requester sees is the RTL's (pk, pe), as in MIU: with
    // the model in step the same, and a model-only control then fails on
    // mismatches, not on pick_once (a request the RTL picks leaves its queue).
    const int pe = b.dut->pk_cm02h ? int(b.dut->pe_cm02h) : -1;
    (void)picked;
    for (unsigned e = 0; e < kNE; ++e) {
      Ent &x = ent[e];
      if (int(e) != pe) { x.p1 = x.p2 = false; continue; }
      x.p2 = x.p1;
      x.p1 = true;
      x.hold2 = x.hold;
      if (!x.u.empty()) { x.hold = x.u.front(); x.u.pop_front(); }
      if (x.u.empty()) x.cls = 0;
      ++x.out;
      ++picks;
    }
    // A pick read as a pair: its second line in flight too.
    if (b.rd_pair >= 0) { ++ent[b.rd_pair].out; ++picks; }
    // miu_ids sees a pick (in flight: held a cycle more), a miss (offered
    // again a cycle on) and a take (the re-ask launched).
    for (unsigned k = 0; k < kNS; ++k)
      if (b.m.xm >> k & 1) { xq[k].st = 3; xq[k].hold = 1; }
    for (unsigned k = 0; k < kNC; ++k)
      if (took[k] && o.cr[k]) xq[o.ci[k] % kNS].st = 0;
    // The pick miu_ids sees is the RTL's (xg), as in MIU, and it holds the
    // offer a cycle on whatever else the model ends for the quarter: a
    // model-only control (xmask) then fails on mismatches, not on
    // xpick_stands. With the model in step, no miss or take meets a pick.
    for (unsigned k = 0; k < kNS; ++k)
      if (b.dut->xg_cm02h >> k & 1) { xq[k].st = 2; xq[k].hold = 1; }
    if (b.m.tx || b.m.tx1) {
      Ent &x = ent[b.m.te];
      const unsigned nm = b.m.tx + b.m.tx1;
      x.out = x.out > nm ? x.out - nm : 0;
      if (x.cls == 0 || x.cls == 2) { x.cls = 2; Req q = rndReq(g.r); uniq(q, b.m.te); x.u.push_back(q); }
      ends += nm;
    }
    for (unsigned k = 0; k < kNC; ++k)
      if (took[k] && o.ck[k] != kWalk && !o.cr[k]) { Ent &x = ent[o.ce[k]]; if (x.out) --x.out; ++ends; }
    if (tq.size() > kNS && ++b.fails <= 20)
      std::fprintf(stderr, "pass: cycle %llu: %zu picks at the TLB, over its %u\n",
                   (unsigned long long)b.cyc, tq.size(), kNS);
    for (unsigned k = 0; k < kNS; ++k)
      if (in.own >> k & 1) lb |= 1u << gu.below(kNB);
    for (unsigned k = 0; k < kNC; ++k)
      if (took[k]) lc |= 1u << unsigned(o.ca[k] & (kNB - 1));
    lu = la; la = lb; lb = lc; lc = 0;
    // The memop valid that pairs with pme (cme a cycle ago): last cycle's,
    // read before prev moves on.
    pmv = prev.mv;
    prev = in;
    for (unsigned s = 0; s < kNS; ++s) { pme[s] = nme[s]; nme[s] = cme[s]; }
  }
  if (rnd && (!b.cov_g || !b.cov_f || !b.cov_d || !b.cov_full || !b.cov_wwait || !b.cov_own || !b.cov_gate ||
              !b.cov_two || !b.cov_q || !b.cov_occ[0] || !b.cov_occ[kNS] || !b.cov_tx || !b.cov_take || !b.cov_walk || !b.cov_bb || !b.cov_rmlow || ends + kNS * 2 < picks ||
              !b.cov_x || !b.cov_xm || !b.cov_xtake || !b.cov_xoverf || !b.cov_fpo || !b.cov_fpc || !b.cov_skip ||
              !b.cov_pair || !b.cov_three || !b.cov_pairtk || !b.cov_pairmiss || !b.cov_pairroom || !b.cov_slotwait)) {
    std::fprintf(stderr, "pass: coverage: pairs loaded %u, three loads %u, taken together %u, missed %u, way 1 dropped %u, "
                 "behind its slot's elder %u\n",
                 b.cov_pair, b.cov_three, b.cov_pairtk, b.cov_pairmiss, b.cov_pairroom, b.cov_slotwait);
    std::fprintf(stderr, "pass: coverage: A1 gate: held by a first pass %u, by an older candidate %u, a younger taken past %u\n",
                 b.cov_fpo, b.cov_fpc, b.cov_skip);
    std::fprintf(stderr, "pass: coverage: re-asks picked %u, missed %u, taken %u, over a fill %u\n", b.cov_x, b.cov_xm,
                 b.cov_xtake, b.cov_xoverf);
    std::fprintf(stderr, "pass: coverage: fired %u fill %u drain %u full %u walker waits %u owned %u gated %u "
                 "two loads %u queue full %u misses %u takes %u walker reads %u back-to-back %u rm low %u; "
                 "picks %llu ended %llu\n",
                 b.cov_g, b.cov_f, b.cov_d, b.cov_full, b.cov_wwait, b.cov_own, b.cov_gate, b.cov_two, b.cov_q,
                 b.cov_tx, b.cov_take, b.cov_walk, b.cov_bb, b.cov_rmlow, (unsigned long long)picks,
                 (unsigned long long)ends);
    ++b.fails;
  }
  std::printf("pass%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && ctl.empty())
    std::printf("pass: coverage: fired %u fill %u drain %u full %u walker waits %u owned %u gated %u two loads %u "
                "queue full %u misses %u takes %u walker reads %u back-to-back %u rm low %u; picks %llu ended %llu\n",
                b.cov_g, b.cov_f, b.cov_d, b.cov_full, b.cov_wwait, b.cov_own, b.cov_gate, b.cov_two, b.cov_q,
                b.cov_tx, b.cov_take, b.cov_walk, b.cov_bb, b.cov_rmlow, (unsigned long long)picks,
                (unsigned long long)ends);
  if (rnd && ctl.empty())
    std::printf("pass: coverage: A1 gate: held by a first pass %u, by an older candidate %u, a younger taken past %u\n",
                b.cov_fpo, b.cov_fpc, b.cov_skip);
  if (rnd && ctl.empty())
    std::printf("pass: coverage: pairs loaded %u, three loads %u, taken together %u, missed %u, way 1 dropped %u\n",
                b.cov_pair, b.cov_three, b.cov_pairtk, b.cov_pairmiss, b.cov_pairroom);
  if (rnd && ctl.empty()) {
    std::printf("pass: pick queue occupancy (cycles at 0..%u):", kNS);
    for (unsigned i = 0; i <= kNS; ++i) std::printf(" %u", b.cov_occ[i]);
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
      if (ctl != "young" && ctl != "order" && ctl != "owned" && ctl != "nogate" && ctl != "noroom" &&
          ctl != "norm" && ctl != "bbva" && ctl != "xorder" && ctl != "xmask" && ctl != "overpass" &&
          ctl != "overfirst" && ctl != "pairgate" && ctl != "pairroom" && ctl != "pairmiss" && ctl != "pairdrop" &&
          ctl != "slotfree" && ctl != "qroom" && ctl != "rrfixed" && ctl != "csmap" &&
          ctl != "rflate" && ctl != "xvlate" && ctl != "gelate" && ctl != "usedlate") {
        std::fprintf(stderr, "pass: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "pass: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
