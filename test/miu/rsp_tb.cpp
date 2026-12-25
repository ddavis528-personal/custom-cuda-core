//===-- rsp_tb.cpp - miu_rsp bench: R1, a first pass's hit and its data ---===//
//
// Drives miu_rsp as its neighbours do. An R1 event at cycle t puts memops
// on address slots with disjoint footprints (1, 2 or 4 pipes, lead pipe =
// address slot, aligned): each has a fresh MQ entry, whose echo, A1 view
// (chwidth, pipes) and lane map are written at random; its groups (32/F
// lanes each, group g on lookup slot a+g) launch a first pass when they
// hold an active lane, unless A2 dropped it, and each launched pass gets a
// response (its hit) or not (a miss). miu_hitq's R1 flops (hv, he, hs) and
// the MQ views are driven at t, the rsp valids at t-1 (they land at 11 and
// miu_rsp flops them). Stray responses (refills) land on slots no first
// pass holds.
// Passes (slice 2, MI-76 (a)): a lookup slot outside every first pass's
// footprint may carry a later pass, with hitq's pass bit, its tag and a
// lane mask (pm). Its memop's entry is on a data slot no first pass covers
// (RA-28 (a), A1's gate), entry / 10 (miu_mq's partition). It hits when its
// response lands. Some cycles put two passes of one memop (they merge) or
// of two memops on one data slot (the lowest lookup slot's wins, the other
// yields).
// MI-187 (MA rev 508): a pass reads its memop's echo, A1 bits and lane map
// from its record's copy (cp, by hitq's one-hot hr; a pass's tag {record,
// L}), never from the MQ entry: on about half of the pass memops the bench
// writes the entry with another memop's values (the entry freed and reused
// under the held pass, MA-54), and some cycles put a new memop's pass on an
// entry another record's pass still names (they yield, not merge: passes
// merge by record). hd names a first pass's entry only.
// Checks, a cycle on, against a value model: each data slot's valid (every
// group with an active lane has its pass and its response) and, under it,
// the lead fields, rob_tag, done_row, rs_idx, the entry, dst_width and
// every lane's {rsp slot, address [6:0]} select (a pass's: its lanes only);
// the pass flag and tag; each lookup slot's yield and its tag. The module's
// assertions fail the run if one fires.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle no event; medium an event on about a third of
// the cycles; high one every cycle.
// Controls, each of which must fail: partial models data valid on any of
// the memop's passes hitting; nogroup models every lane on the lead slot;
// nomerge models a memop's second pass in a cycle yielding; passslot models
// a pass's data on its lookup slot; mq-read-after-free models a pass's
// echo, A1 bits and lane map read from its MQ entry; rrpass models rr (a
// standing hit's reservation back to miu_rec, dv and not ps; MA 708) set
// for a pass's data too. rr is checked every cycle.
//===----------------------------------------------------------------------===//
#include "Vmiu_rsp.h"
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

constexpr unsigned kNS = 4, kNL = 32, kNE = 40, kEW = 6, kSB = 2, kLB = 7, kXW = kSB + kLB;
// The echo's fields, most significant first, and the A1 view's.
constexpr unsigned kTW = ccv::prov::kWRobTag, kDW = 2, kIW = ccv::prov::kWRsIdx, kGW = ccv::prov::kWPhysReg,
                   kOW = ccv::kWPhysPos, kPW = ccv::prov::kWPhysPred;
constexpr unsigned kHW = kTW + kDW + kIW + kGW + kOW + kPW + kNL;
constexpr unsigned kCW = ccv::kWChwidth;
constexpr unsigned kMOP = kCW + ccv::kMiuPipes + ccv::kWDisp + 1 + ccv::kLWSpace + ccv::kLWOrdering + 1 + 4 + 1 + 2 + 1;
constexpr unsigned kAW = kMOP + ccv::prelim::kWMemOp + ccv::prov::kWCtaSlot + ccv::kWWarpId;
static_assert(kHW <= 64 && kAW == 63, "the MQ views' widths (miu_mq): HI from the generated rob_tag (OI-318)");

enum class Ctl { none, partial, nogroup, nomerge, passslot, readfree, overlap, rrpass };
constexpr unsigned kNR = ccv::kMiuMemopsInflight, kNC = kNE / kNS;
constexpr unsigned kRTW = 5 + (kNR <= 8 ? 3 : 7);   // {record, L}: hitq's $clog2(NR) + 5
constexpr unsigned kXA = kCW + kNS + 3, kCP = kHW + kXA + kNL * kLB;   // miu_rec's copy
static_assert(kNR == 8, "hr in a uint32_t and a 3-bit record field: the bench is built at 8 records");

int g_argc;
char **g_argv;

template <typename W> uint64_t getW(const W &w, unsigned lo, unsigned n) {
  uint64_t v = 0;
  for (unsigned i = 0; i < n; ++i) v |= uint64_t(w[(lo + i) / 32] >> ((lo + i) % 32) & 1u) << i;
  return v;
}
template <typename W> void setW(W &w, unsigned lo, unsigned n, uint64_t v) {
  for (unsigned i = 0; i < n; ++i) {
    const unsigned b = lo + i;
    w[b / 32] = (w[b / 32] & ~(1u << (b % 32))) | (uint32_t(v >> i & 1u) << (b % 32));
  }
}
uint64_t getI(uint64_t w, unsigned lo, unsigned n) { return w >> lo & ((1ull << n) - 1); }

struct Row {                    // an MQ entry as R1 reads it
  uint64_t rt = 0, dr = 0, ri = 0, pd = 0, pp = 0, pr = 0;
  uint32_t am = 0;
  unsigned cw = 0, pipes = 0, xz = 0;
  unsigned lm[kNL] = {};
};

struct Want {                   // a data slot's expected flops
  bool dv = false, ps = false;
  Row r;
  unsigned e = 0, ls[kNL] = {}, pt = 0;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_rsp> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->fatalOnError(false);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_rsp>(ctx.get());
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
  void writeRow(unsigned e, const Row &r) {
    const unsigned b = e * kHW;
    setW(dut->hi_cm02h, b, kNL, r.am);
    setW(dut->hi_cm02h, b + kNL, kPW, r.pr);
    setW(dut->hi_cm02h, b + kNL + kPW, kOW, r.pp);
    setW(dut->hi_cm02h, b + kNL + kPW + kOW, kGW, r.pd);
    setW(dut->hi_cm02h, b + kNL + kPW + kOW + kGW, kIW, r.ri);
    setW(dut->hi_cm02h, b + kNL + kPW + kOW + kGW + kIW, kDW, r.dr);
    setW(dut->hi_cm02h, b + kNL + kPW + kOW + kGW + kIW + kDW, kTW, r.rt);
    setW(dut->a1_cm02h, e * kAW + kMOP - kCW - kNS, kNS, r.pipes);
    setW(dut->a1_cm02h, e * kAW + kMOP - kCW, kCW, r.cw);
    setW(dut->a1_cm02h, e * kAW, 3, r.xz);
    for (unsigned l = 0; l < kNL; ++l) setW(dut->lm_cm07h, (e * kNL + l) * kLB, kLB, r.lm[l]);
  }
  // A record's copy (miu_rec, MI-187): {echo, {chwidth, pipes, xfer_size,
  // xfer_signed}, lane map}, the echo as the entry's.
  void writeCopy(unsigned rc, const Row &r) {
    const unsigned b = rc * kCP, x = b + kNL * kLB, h = x + kXA;
    for (unsigned l = 0; l < kNL; ++l) setW(dut->cp_cm07h, b + l * kLB, kLB, r.lm[l]);
    setW(dut->cp_cm07h, x, 3, r.xz);
    setW(dut->cp_cm07h, x + 3, kNS, r.pipes);
    setW(dut->cp_cm07h, x + 3 + kNS, kCW, r.cw);
    setW(dut->cp_cm07h, h, kNL, r.am);
    setW(dut->cp_cm07h, h + kNL, kPW, r.pr);
    setW(dut->cp_cm07h, h + kNL + kPW, kOW, r.pp);
    setW(dut->cp_cm07h, h + kNL + kPW + kOW, kGW, r.pd);
    setW(dut->cp_cm07h, h + kNL + kPW + kOW + kGW, kIW, r.ri);
    setW(dut->cp_cm07h, h + kNL + kPW + kOW + kGW + kIW, kDW, r.dr);
    setW(dut->cp_cm07h, h + kNL + kPW + kOW + kGW + kIW + kDW, kTW, r.rt);
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  uint64_t bits(unsigned n) { return r() & ((1ull << n) - 1); }
};

// The footprint partitions of the 4 slots: a list of (lead slot, F).
const std::vector<std::vector<std::pair<unsigned, unsigned>>> kParts = {
    {{0, 4}}, {{0, 2}, {2, 2}}, {{0, 2}, {2, 1}, {3, 1}}, {{0, 1}, {1, 1}, {2, 2}},
    {{0, 1}, {1, 1}, {2, 1}, {3, 1}}};

int run(const std::string &scenario, const char *vcd, Ctl ctl) {
  Bench b(vcd);
  Gen g(0x125);
  b.dut->rst_n = 0;
  for (unsigned i = 0; i < 4; ++i) b.edge();
  b.dut->rst_n = 1;
  b.edge();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  unsigned cov_f[5] = {}, cov_miss = 0, cov_drop = 0, cov_empty = 0, cov_stray = 0;
  unsigned cov_pass = 0, cov_merge = 0, cov_yield = 0, cov_pmiss = 0, cov_reuse = 0, cov_share = 0, cov_rr = 0;
  unsigned yv = 0, yt[kNS] = {}, yv_n = 0, yt_n[kNS] = {};
  Want want[kNS];
  bool check = false;
  // The next event's rsp valids, driven a cycle ahead.
  bool ev_next = false;
  unsigned v_next = 0;
  // The event planned for the next cycle: its hitq outputs and rows.
  unsigned hv_n = 0, he_n = 0, hs_n = 0, hp_n = 0, ht_n = 0;
  uint32_t pm_n[kNS] = {};
  std::vector<std::pair<unsigned, Row>> rows_n;
  std::vector<std::pair<unsigned, Row>> recs_n;   // the pass memops' records and their copies
  uint32_t hr_n = 0;
  Want want_n[kNS];
  auto plan = [&]() {
    hv_n = he_n = hs_n = hp_n = ht_n = v_next = yv_n = hr_n = 0;
    recs_n.clear();
    for (unsigned k = 0; k < kNS; ++k) pm_n[k] = 0, yt_n[k] = 0;
    unsigned cover = 0;   // lookup slots (sections) the first passes' memops cover
    rows_n.clear();
    for (unsigned a = 0; a < kNS; ++a) want_n[a] = Want();
    const auto &part = kParts[g.below(unsigned(kParts.size()))];
    bool used[kNE] = {};
    for (const auto &pf : part) {
      const unsigned a = pf.first, f = pf.second;
      if (g.below(4) == 0) continue;   // no memop on this slot
      unsigned e;
      do e = g.below(kNE);
      while (used[e]);
      used[e] = true;
      Row r;
      r.rt = g.bits(kTW);
      r.dr = g.bits(kDW);
      r.ri = g.bits(kIW);
      r.pd = g.bits(kGW);
      r.pp = g.bits(kOW);
      r.pr = g.bits(kPW);
      r.cw = unsigned(g.bits(kCW));
      r.xz = unsigned(g.bits(3));
      r.pipes = ((1u << f) - 1u) << a;
      // Active lanes: whole, a random mask, or one group emptied.
      r.am = g.below(3) == 0 ? ~0u : uint32_t(g.bits(32));
      const unsigned gl = kNL / f;
      const uint32_t gm = gl == 32 ? ~0u : (1u << gl) - 1u;   // a group's lanes
      if (f > 1 && g.below(4) == 0) {
        r.am &= ~(gm << (gl * g.below(f)));
        ++cov_empty;
      }
      if (!r.am) r.am = 1u << g.below(kNL);
      for (unsigned l = 0; l < kNL; ++l) r.lm[l] = unsigned(g.bits(kLB));
      rows_n.push_back({e, r});
      cover |= r.pipes;
      bool ok = true;
      bool any = false, anyhit = false;
      for (unsigned gi = 0; gi < f; ++gi) {
        const unsigned k = a + gi;
        const bool act = (r.am >> (gi * gl) & gm) != 0;
        if (!act) continue;
        const bool drop = g.below(12) == 0;
        cov_drop += drop;
        if (!drop) {
          hv_n |= 1u << k;
          he_n |= e << (k * kEW);
          hs_n |= a << (k * kSB);
          // A first pass carries a tag too (its slot's leader in L's field,
          // miu_pass's candidate tag); only a pass's is read.
          ht_n |= unsigned(g.bits(kRTW)) << (k * kRTW);
          any = true;
        }
        const bool hit = !drop && g.below(10) != 0;
        cov_miss += !drop && !hit;
        if (hit) {
          v_next |= 1u << k;
          anyhit = true;
        }
        if (!hit) ok = false;
      }
      Want &w = want_n[a];
      w.dv = ctl == Ctl::partial ? anyhit : any && ok;
      w.r = r;
      w.e = e;
      for (unsigned l = 0; l < kNL; ++l) w.ls[l] = ctl == Ctl::nogroup ? a : a + l / gl;
      if (w.dv) ++cov_f[f];
    }
    // Passes, on lookup slots no first pass's memop covers; their memops'
    // data slots outside every first pass's footprint.
    std::vector<unsigned> free_a;
    for (unsigned a = 0; a < kNS; ++a)
      if (!(cover >> a & 1u)) free_a.push_back(a);
    struct P { unsigned k, e, a, t, rc; uint32_t m; bool hit; Row r; };
    std::vector<P> ps;
    uint32_t taken[kNR] = {};   // lanes already in a pass of the record this cycle
    bool rc_used[kNR] = {};
    unsigned n_rc = 0;
    for (unsigned k = 0; k < kNS && !free_a.empty(); ++k) {
      if (cover >> k & 1u || g.below(3) == 0) continue;
      P p;
      p.k = k;
      const unsigned c = g.below(4);
      if (c == 0 && !ps.empty()) {          // another pass of a memop already here
        const P &o = ps[g.below(unsigned(ps.size()))];
        p.e = o.e, p.a = o.a, p.rc = o.rc, p.r = o.r;
      } else {                              // a new memop's pass, on a new record
        if (n_rc == kNR) continue;
        do p.rc = g.below(kNR);
        while (rc_used[p.rc]);
        rc_used[p.rc] = true;
        ++n_rc;
        Row r;
        r.rt = g.bits(kTW), r.dr = g.bits(kDW), r.ri = g.bits(kIW), r.pd = g.bits(kGW);
        r.pp = g.bits(kOW), r.pr = g.bits(kPW), r.cw = unsigned(g.bits(kCW)), r.xz = unsigned(g.bits(3));
        r.am = uint32_t(g.bits(32)) | 1u;
        for (unsigned l = 0; l < kNL; ++l) r.lm[l] = unsigned(g.bits(kLB));
        if (c == 1 && !ps.empty()) {        // the entry another record's pass names (freed, reused)
          const P &o = ps[g.below(unsigned(ps.size()))];
          p.e = o.e, p.a = o.a;
          ++cov_share;
        } else {
          p.a = free_a[g.below(unsigned(free_a.size()))];
          do p.e = p.a * kNC + g.below(kNC);
          while (used[p.e]);
          used[p.e] = true;
        }
        r.pipes = 1u << p.a;
        p.r = r;
        recs_n.push_back({p.rc, r});
        // The entry: the memop's own values, or (freed and reused under the
        // pass, MA-54) another memop's.
        Row er = r;
        if (g.below(2) == 0) {
          er.rt = g.bits(kTW), er.dr = g.bits(kDW), er.ri = g.bits(kIW), er.pd = g.bits(kGW);
          er.pp = g.bits(kOW), er.pr = g.bits(kPW), er.cw = unsigned(g.bits(kCW)), er.xz = unsigned(g.bits(3));
          er.pipes = 1u << g.below(kNS);
          er.am = uint32_t(g.bits(32)) | 1u;
          for (unsigned l = 0; l < kNL; ++l) er.lm[l] = unsigned(g.bits(kLB));
          ++cov_reuse;
        }
        rows_n.push_back({p.e, er});
      }
      uint32_t m = uint32_t(g.bits(32)) & ~taken[p.rc];
      if (!m) {
        const uint32_t left = ~taken[p.rc];
        if (!left) continue;
        m = left & (~left + 1u);
      }
      // Control overlap: a merged pass's mask also takes a lane an earlier
      // pass of its record holds (miu_rsp's merge_disjoint must catch it).
      if (ctl == Ctl::overlap && taken[p.rc]) m |= taken[p.rc] & (~taken[p.rc] + 1u);
      taken[p.rc] |= m;
      p.m = m;
      p.t = p.rc << 5 | unsigned(g.bits(5));
      p.hit = g.below(6) != 0;
      cov_pmiss += !p.hit;
      ps.push_back(p);
      hv_n |= 1u << k;
      hp_n |= 1u << k;
      he_n |= p.e << (k * kEW);
      ht_n |= p.t << (k * kRTW);
      hr_n |= 1u << (k * kNR + p.rc);
      pm_n[k] = m;
      if (p.hit) v_next |= 1u << k;
    }
    // The value model: per data slot, the lowest hitting pass's memop wins;
    // its passes merge; the other memops' passes yield.
    for (unsigned a = 0; a < kNS; ++a) {
      const P *f = nullptr;
      for (const P &p : ps)
        if (p.hit && p.a == a && (!f || p.k < f->k)) f = &p;
      if (!f) continue;
      Want &w = want_n[a];
      w.r = f->r;
      if (ctl == Ctl::readfree)   // the entry's values, as the last write left them
        for (const auto &er : rows_n)
          if (er.first == f->e) w.r = er.second;
      w.dv = w.ps = true;
      w.e = f->e;
      w.pt = f->t;
      w.r.am = 0;
      unsigned nw = 0;
      for (const P &p : ps) {
        if (!p.hit || p.a != a) continue;
        const bool win = p.rc == f->rc && (ctl != Ctl::nomerge || &p == f);
        if (win) {
          ++nw;
          w.r.am |= p.m;
          for (unsigned l = 0; l < kNL; ++l)
            if (p.m >> l & 1u) w.ls[l] = ctl == Ctl::passslot ? a : p.k;
        } else {
          yv_n |= 1u << p.k;
          yt_n[p.k] = p.t;
          ++cov_yield;
        }
      }
      ++cov_pass;
      cov_merge += nw > 1;
    }
    // Stray responses: refills on slots with no first pass.
    for (unsigned k = 0; k < kNS; ++k)
      if (!(hv_n >> k & 1u) && g.below(6) == 0) {
        v_next |= 1u << k;
        ++cov_stray;
      }
  };
  b.dut->v_cm11h = 0;
  b.dut->hv_cm12h = 0;
  for (unsigned i = 0; i < n; ++i) {
    // The flops now hold last cycle's R1.
    if (check) {
      ++b.checked;
      bool ok = true;
      for (unsigned k = 0; k < kNS; ++k) {
        const bool y = b.dut->yv_cm13h >> k & 1u;
        if (y != (yv >> k & 1u) || (y && getI(b.dut->yt_cm13h, k * kRTW, kRTW) != yt[k])) {
          ok = false;
          if (b.fails < 20)
            std::fprintf(stderr, "rsp: cycle %llu: lookup slot %u yield %u, want %u\n",
                         (unsigned long long)b.cyc, k, y, yv >> k & 1u);
        }
      }
      for (unsigned a = 0; a < kNS; ++a) {
        const Want &w = want[a];
        const bool dv = b.dut->dv_cm13h >> a & 1u;
        // rr (MA 708): a standing hit's reservation back, dv and not ps,
        // every cycle (rrpass: a pass's data taken as one too).
        const bool rr = b.dut->rr_cm13h >> a & 1u;
        const bool wrr = w.dv && (!w.ps || ctl == Ctl::rrpass);
        cov_rr += wrr;
        if (rr != wrr) {
          ok = false;
          if (b.fails < 20)
            std::fprintf(stderr, "rsp: cycle %llu: slot %u reservation back %u, want %u\n",
                         (unsigned long long)b.cyc, a, rr, wrr);
        }
        if (dv != w.dv) {
          ok = false;
          if (b.fails < 20)
            std::fprintf(stderr, "rsp: cycle %llu: slot %u data valid %u, want %u\n",
                         (unsigned long long)b.cyc, a, dv, w.dv);
          continue;
        }
        if (!dv) continue;
        const uint32_t am = uint32_t(getW(b.dut->am_cm13h, a * kNL, kNL));
        bool f = am != w.r.am || getI(b.dut->pd_cm13h, a * kGW, kGW) != w.r.pd ||
                 getI(b.dut->pp_cm13h, a * kOW, kOW) != w.r.pp || getI(b.dut->dw_cm13h, a * kCW, kCW) != w.r.cw ||
                 getI(b.dut->xz_cm13h, a * 3, 3) != w.r.xz ||
                 getI(b.dut->pr_cm13h, a * kPW, kPW) != w.r.pr || getI(b.dut->rt_cm13h, a * kTW, kTW) != w.r.rt ||
                 getI(b.dut->dr_cm13h, a * kDW, kDW) != w.r.dr || getI(b.dut->ri_cm13h, a * kIW, kIW) != w.r.ri ||
                 getI(b.dut->me_cm13h, a * kEW, kEW) != w.e ||
                 (b.dut->ps_cm13h >> a & 1u) != w.ps ||
                 (w.ps && getI(b.dut->pt_cm13h, a * kRTW, kRTW) != w.pt);
        for (unsigned l = 0; l < kNL; ++l) {
          if (w.ps && !(w.r.am >> l & 1u)) continue;
          const uint64_t x = getW(b.dut->xs_cm13h, (a * kNL + l) * kXW, kXW);
          if ((x & ((1u << kLB) - 1)) != w.r.lm[l] || (x >> kLB) != w.ls[l]) f = true;
        }
        if (f) {
          ok = false;
          if (b.fails < 20)
            std::fprintf(stderr, "rsp: cycle %llu: slot %u payload or selects differ (entry %u)\n",
                         (unsigned long long)b.cyc, a, w.e);
        }
      }
      if (!ok) ++b.fails;
    }
    // This cycle's R1: drive the event planned last cycle.
    const bool ev = ev_next;
    if (ev) {
      for (const auto &er : rows_n) b.writeRow(er.first, er.second);
      for (const auto &rr : recs_n) b.writeCopy(rr.first, rr.second);
      b.dut->hr_cm12h = hr_n;
      b.dut->hv_cm12h = hv_n;
      b.dut->he_cm12h = he_n;
      for (unsigned k = 0; k < kNS; ++k)   // miu_hitq's one-hot copy of a first pass's entry
        for (unsigned e = 0; e < kNE; ++e)
          setW(b.dut->hd_cm12h, k * kNE + e, 1,
               !(hp_n >> k & 1u) && (he_n >> (k * kEW) & ((1u << kEW) - 1)) == e);
      b.dut->hs_cm12h = hs_n;
      b.dut->hp_cm12h = hp_n;
      b.dut->ht_cm12h = ht_n;
      for (unsigned k = 0; k < kNS; ++k) setW(b.dut->pm_cm12h, k * kNL, kNL, pm_n[k]);
      for (unsigned a = 0; a < kNS; ++a) want[a] = want_n[a];
      yv = yv_n;
      for (unsigned k = 0; k < kNS; ++k) yt[k] = yt_n[k];
    } else {
      b.dut->hv_cm12h = 0;
      b.dut->hp_cm12h = 0;
      b.dut->hr_cm12h = 0;
      for (unsigned a = 0; a < kNS; ++a) want[a] = Want();
      yv = 0;
    }
    // The next event, its rsp valids now (they land at 11).
    const unsigned dens = scenario == "idle" ? 0 : scenario == "medium" ? (i % 3 == 0 ? 10 : 0)
                          : scenario == "high" ? 10 : (i / 300) % 2 ? 9 : 3;
    ev_next = g.below(10) < dens;
    if (ev_next) plan();
    b.dut->v_cm11h = ev_next ? v_next : 0;
    check = true;
    b.edge();
    if (Verilated::gotError() || b.ctx->gotFinish()) {
      ++b.fails;
      std::fprintf(stderr, "rsp: cycle %llu: an assertion fired\n", (unsigned long long)b.cyc);
      break;
    }
  }
  if (rnd && (!cov_f[1] || !cov_f[2] || !cov_f[4] || !cov_miss || !cov_drop || !cov_empty || !cov_stray ||
              !cov_pass || !cov_merge || !cov_yield || !cov_pmiss || !cov_reuse || !cov_share || !cov_rr)) {
    std::fprintf(stderr, "rsp: coverage: data F=1 %u F=2 %u F=4 %u, misses %u, drops %u, empty groups %u, strays %u, "
                 "passes %u, merges %u, yields %u, pass misses %u, reused entries %u, shared entries %u, "
                 "reservations back %u\n",
                 cov_f[1], cov_f[2], cov_f[4], cov_miss, cov_drop, cov_empty, cov_stray, cov_pass, cov_merge,
                 cov_yield, cov_pmiss, cov_reuse, cov_share, cov_rr);
    ++b.fails;
  }
  const char *cn = ctl == Ctl::partial ? " control partial:" : ctl == Ctl::nogroup ? " control nogroup:"
                   : ctl == Ctl::nomerge ? " control nomerge:" : ctl == Ctl::passslot ? " control passslot:"
                   : ctl == Ctl::readfree ? " control mq-read-after-free:"
                   : ctl == Ctl::overlap ? " control overlap:"
                   : ctl == Ctl::rrpass ? " control rrpass:" : ":";
  std::printf("rsp%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", cn,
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
      if (!std::strcmp(argv[i + 1], "partial")) ctl = Ctl::partial;
      else if (!std::strcmp(argv[i + 1], "nogroup")) ctl = Ctl::nogroup;
      else if (!std::strcmp(argv[i + 1], "nomerge")) ctl = Ctl::nomerge;
      else if (!std::strcmp(argv[i + 1], "passslot")) ctl = Ctl::passslot;
      else if (!std::strcmp(argv[i + 1], "mq-read-after-free")) ctl = Ctl::readfree;
      else if (!std::strcmp(argv[i + 1], "overlap")) ctl = Ctl::overlap;
      else if (!std::strcmp(argv[i + 1], "rrpass")) ctl = Ctl::rrpass;
      else {
        std::fprintf(stderr, "rsp: unknown control %s\n", argv[i + 1]);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "rsp: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
