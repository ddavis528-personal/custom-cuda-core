//===-- btag_tb.cpp - dcu_btag bench: one bank's tag RFs and compare -------===//
//
// Drives one bank (BANK 0 at the unit's size) as the block does: each
// request slot's lead (its valid and lead_set_index's bank bits) on the
// channel's wires in H+1; each slot's set from its dcu_cap in D0, which
// dcu_cap captures every cycle (noise included) from the lead wires; each
// slot's line PA from its dcu_cap in D1, held from the payload a lookup
// brought until the next; and writes on the tag RFs' port, the lead a cycle
// ahead of the set and the words. Checks, every cycle, the result flops
// (hit, the way one-hot, its state and dirty) against a value model of the
// DCU model's tag lookup (sim/dcu/dcu_core.cpp, find()): the lowest slot
// whose lead names the bank reads the set's words at D0's edge, read before
// a write at the same edge; the words are compared with that slot's tag at
// D1; the result holds until the next lookup's.
// Random mode covers: several slots naming the bank in one cycle, hits in
// every way, misses on an invalid way with a matching tag, a write to the
// set being read at the same edge, back-to-back lookups and holds.
// The relook port (DI-70): an ask (xv) at H+1 reads in a cycle when no lead
// names the bank, its set (xs) at D0 and its line (xl) at D1 held as
// dcu_bctl holds them, noise otherwise; its result comes as a lead's.
// The fill's tag RMW (DI-25; MA revs 234, 239 and 240): dcu_bctl's offer
// (mc), taken in a cycle when no lead names the bank and no relook asks; at
// D0 (the fill's W) its set (ms), way (mwy) and dcu_bctl's confirmation
// (mw; a read not confirmed is spare and writes nothing); a cycle on the
// way's new entry (me). The model writes the way alone then, as a write with byte enables
// would: the RTL's whole-word write from its read must agree. Random mode
// covers RMWs waiting on a lead and on a relook, spare reads, same-set
// RMWs back to back and an RMW beside a lookup of its set.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no work; medium preloads the tags
// and then looks up on about a third of the cycles; high nearly every
// cycle; both hit about nine times in ten, as an L1 does, with a relook now
// and then. --control highest (the model picks the highest slot), --control
// wbr (the model sees a same-edge write before the read), --control
// xbusy (the model takes a relook beside a lead) and --control rmwrbw (an
// RMW asks again, same set, the cycle after its take: its read meets the
// first's write, which it loses; run with +ccv_assert_off=1, as
// btag_rmw_rbw names it first) must fail.
// The prefetch bits (DI-231, MA rev 557): each fill carries its line's bit
// (mpf); at a lookup's D2 the hit way's bit (pf) must be the set's bit as
// of then: fills, the write port's zero words and earlier clears included,
// whatever the D0 read missed. A demand's lookup (pu, dcu_bctl's flop,
// drawn at random on fresh lookups, hit or miss) clears its hit's bit
// unless a clear is held (kb: one pends and cannot write this cycle, a fill
// writing another set or the write port writing), when that clear is lost,
// or a fill writes the hit's way this cycle; a fill to the pending clear's
// set merges it, and one to its way drops it. eu, a cycle after a fill's
// write, is its victim valid, its bit set, and another line.
// --control pfnobyp (the model takes the bit the D0 read saw) and --control
// pfheld (the model clears a held clear's bit anyway) must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_btag.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kSlots = 4, kNB = 3, kWS = 9, kWays = 8, kWT = 32, kWE = kWT + 3;
constexpr unsigned kWL = 41, kNRF = 2, kWPR = 4, kWW = kWPR * kWE, kSets = 1u << (kWS - kNB);
constexpr unsigned kBank = 0;

struct Ent {
  uint32_t tag = 0;
  unsigned st = 0;   // 0 invalid
  bool dirty = false;
};
using Set = std::array<Ent, kWays>;

struct Res {
  bool hit = false;
  unsigned way = 0;   // one-hot
  unsigned st = 0;
  bool dirty = false;
  bool operator==(const Res &o) const {
    return hit == o.hit && way == o.way && st == o.st && dirty == o.dirty;
  }
};

/// One cycle's wires, as generated.
struct Wires {
  unsigned rv = 0;                  // a bit a slot
  std::array<uint32_t, kSlots> lsi{};   // the lead wires (bank bits included)
  std::array<uint64_t, kSlots> pa{};    // the payload wires' line PA
  unsigned twe = 0;                 // a bit an RF: a write's lead
  uint32_t twa = 0;                 // its set and words, on the wire a cycle on
  std::array<Set, 1> words{};       // the set's 8 ways, both RFs' words
  bool xv = false;                  // a relook's ask
  uint32_t xs = 0;                  // its set in the bank, on the wire a cycle on
  uint64_t xl = 0;                  // its line PA, two cycles on
  bool mc = false;                  // a fill's tag RMW is offered
  bool mw = false;                  // at D0: the grant confirmed (else a spare read)
  uint32_t ms = 0;                  // at D0 (the cycle after its grant): its set,
  unsigned mwy = 0;                 // its way,
  uint64_t me = 0;                  // and its entry, on the wire a cycle on
  bool mpf = false;                 // with its line's prefetch bit
};

template <class W> void setBits(W &w, unsigned lo, unsigned n, uint64_t v) {
  for (unsigned i = 0; i < n; ++i) {
    const unsigned b = lo + i;
    const uint32_t m = 1u << (b % 32);
    if ((v >> i) & 1) w[b / 32] |= m;
    else w[b / 32] &= ~m;
  }
}

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_btag> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_multi = 0, cov_miss_inv = 0, cov_same_edge = 0, cov_b2b = 0, cov_hold = 0;
  unsigned cov_xtaken = 0, cov_xbusy = 0, cov_xhit = 0;
  unsigned cov_mgrant = 0, cov_mspare = 0, cov_mlead = 0, cov_mrelook = 0, cov_mb2b = 0, cov_mlook = 0;
  unsigned cov_pfhit = 0, cov_pfbyp = 0, cov_pfclr = 0, cov_pfheld = 0, cov_pflost = 0, cov_pumiss = 0, cov_pfmerge = 0, cov_pfpend = 0,
           cov_eu = 0, cov_vt = 0, pfchecked = 0;
  std::array<unsigned, kWays> cov_way{};
  bool highest = false, wbr = false, xbusy = false, rmwrbw = false, pfnobyp = false, pfheld = false;
  // The prefetch bits: each set's, a bit a way, as of now; the word the last
  // read saw; the pending clear's set (-1 none); the lookup at D2 now.
  std::vector<unsigned> pfm = std::vector<unsigned>(kSets);
  unsigned pfrd = 0;
  int pend = -1;
  bool mpfw = false;                     // the granted RMW's bit
  bool d2 = false;                       // a lookup's result is fresh this cycle
  uint32_t d2set = 0, rset = 0;          // its set; the last read's set
  unsigned d2pfr = 0;                    // the word its D0 read saw

  // The value model.
  std::vector<Set> mem = std::vector<Set>(kSets);
  std::array<uint64_t, kSlots> hold{};   // each dcu_cap's held line PA
  Wires prev, prev2;                     // the wires one and two cycles back
  int pick1 = -1, pick2 = -1;            // the pick of the leads 1 and 2 cycles back
  Set rd{};                              // the words the last read took
  int mset = -1;                         // a granted RMW's set, written at this edge
  uint64_t mlast = ~uint64_t(0);         // the last granted take's cycle and set
  uint32_t mlset = 0;
  unsigned mway = 0;
  Ent ment{};
  bool have = false;
  Res want{};

  Bench(const char *vcd_path, bool hi, bool wb, bool xb, bool rr, bool nb, bool ph)
      : highest(hi), wbr(wb), xbusy(xb), rmwrbw(rr), pfnobyp(nb), pfheld(ph) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_btag>(ctx.get());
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
  void reset() {
    dut->rst_n = 0;
    dut->rv_cc01h = 0;
    dut->xv_cc01h = 0;
    dut->mc_cc01h = 0;
    dut->mw_cc02h = 0;
    dut->twe_cc02h = 0;
    dut->pu_cc04h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const char *what) {
    if (++fails <= 20) std::fprintf(stderr, "btag: cycle %llu: %s\n", (unsigned long long)cyc, what);
  }
  /// The read a cycle's leads make: a slot, -2 the relook (asked, and no
  /// lead names the bank), -3 the RMW (asked, and neither), -1 none.
  int pickOf(const Wires &w) const {
    int p = -1;
    for (unsigned s = 0; s < kSlots; ++s)
      if ((w.rv >> s & 1) && (w.lsi[s] & ((1u << kNB) - 1)) == kBank) {
        if (p < 0 || highest) p = int(s);
      }
    if (w.xv && (p < 0 || xbusy)) p = -2;
    if (w.mc && p == -1) p = -3;
    return p;
  }
  static uint64_t wordBits(const Set &x, unsigned r, unsigned k) {   // way r*4+k's entry
    const Ent &e = x[r * kWPR + k];
    return uint64_t(e.tag) | uint64_t(e.st) << kWT | uint64_t(e.dirty) << (kWT + 2);
  }

  /// One cycle: `w` is this cycle's wires; `noise` puts values on wires that
  /// carry nothing this cycle.
  void step(const Wires &w, uint64_t noise) {
    dut->rv_cc01h = w.rv;
    uint32_t lsb = 0;
    uint64_t lsi2 = 0;
    for (unsigned s = 0; s < kSlots; ++s) {
      lsb |= (w.lsi[s] & 7u) << (s * kNB);
      lsi2 |= uint64_t(prev.lsi[s]) << (s * kWS);   // dcu_cap holds last cycle's lead wires
    }
    dut->lsb_cc01h = lsb;
    dut->lsi_cc02h = lsi2;
    // The relook: the ask now, its set a cycle on, its line two (dcu_bctl's
    // flops hold them); noise when no ask is there.
    dut->xv_cc01h = w.xv;
    dut->xs_cc02h = prev.xv ? prev.xs : uint32_t(noise >> 7) & (kSets - 1);
    dut->xl_cc03h = prev2.xv ? prev2.xl : (noise * 3) & ((uint64_t(1) << kWL) - 1);
    for (unsigned s = 0; s < kSlots; ++s) setBits(dut->pa_cc03h, s * kWL, kWL, hold[s]);
    // The RMW: the grant now; its set and way at D0 (dcu_bctl's flops, noise
    // otherwise); the entry a cycle on.
    const bool mtk = pickOf(prev) == -3, mw1 = pick1 == -3;
    dut->mc_cc01h = w.mc;
    dut->mw_cc02h = mtk && w.mw;
    dut->ms_cc02h = mtk ? w.ms : uint32_t(noise >> 13) & (kSets - 1);
    dut->mwy_cc02h = mtk ? w.mwy : unsigned(noise >> 21) & (kWays - 1);
    dut->me_cc03h = mw1 ? prev.me : (noise * 5) & ((uint64_t(1) << kWE) - 1);
    dut->mpf_cc03h = mw1 ? prev.mpf : (noise >> 29) & 1;
    dut->twe_cc02h = w.twe;
    // The write's set and words follow its lead by a cycle; noise otherwise.
    const bool wr = prev.twe != 0;
    dut->twa_cc03h = wr ? prev.twa : uint32_t(noise & (kSets - 1));
    for (unsigned r = 0; r < kNRF; ++r)
      for (unsigned k = 0; k < kWPR; ++k)
        setBits(dut->twd_cc03h, r * kWW + k * kWE, kWE,
                wr ? wordBits(prev.words[0], r, k) : (noise * (r * 4 + k + 1)) & ((uint64_t(1) << kWE) - 1));

    // The prefetch bits at a lookup's D2 (this cycle, before its edge): the
    // hit way's bit as of now, the hold, and dcu_bctl's take (pu).
    const bool fw = mset >= 0;                       // a fill writes this cycle
    const bool kbm = pend >= 0 && (fw ? unsigned(mset) != unsigned(pend) : wr);
    bool pu = false;
    unsigned pclr = 0;                               // the way a take clears (one-hot)
    if (d2 && want.hit) {
      const unsigned cur = pfnobyp ? d2pfr : pfm[d2set];
      const bool pfw = cur & want.way;
      ++pfchecked;
      cov_pfhit += pfw;
      cov_pfbyp += ((d2pfr ^ pfm[d2set]) & want.way) != 0;
      cov_pfpend += pend == int(d2set);
      if (bool(dut->pf_cc04h) != pfw) {
        char m[120];
        std::snprintf(m, sizeof m, "pf differs: set %u way %02x got %d want %d", d2set, want.way,
                      int(dut->pf_cc04h), int(pfw));
        fail(m);
      }
      if (pfw && kbm) ++cov_pfheld;
    }
    if (d2) {
      // dcu_bctl's pu: a demand's lookup, hit or miss. Its hit's clear is
      // lost under a hold (--control pfheld clears anyway), and none is
      // made where a fill writes the hit's way this cycle (tag-stale).
      pu = (noise >> 33) % 4 != 0 || !noise;
      const bool pfw = want.hit && (pfm[d2set] & want.way);
      if (pu && pfw && kbm) ++cov_pflost;
      if (pu && pfw && (!kbm || pfheld) && !(fw && unsigned(mset) == d2set && (want.way >> mway & 1)))
        pclr = want.way;
      cov_pumiss += pu && !want.hit;
    }
    if (bool(dut->kb_cc04h) != kbm) fail("kb differs");
    dut->pu_cc04h = pu;
    // eu, a cycle after the fill's write: its victim valid, its bit set, and
    // another line (as of now, before this edge).
    const bool euw = fw && mem[mset][mway].st && (pfm[mset] >> mway & 1) && mem[mset][mway].tag != ment.tag;
    edge();
    if (bool(dut->eu_cc04h) != euw) fail("eu differs");
    cov_eu += euw;
    // The victim entry (DI-256 (4)), a cycle after the fill's write: the
    // way's old tag and whether it was valid, its set and this bank.
    if (bool(dut->vtv_cc04h) != fw) fail("vtv differs");
    if (fw) {
      const Ent &v = mem[mset][mway];
      const uint64_t vp = uint64_t(v.tag) << kWS | uint64_t(mset) << kNB | kBank;
      if (bool(dut->vtl_cc04h) != (v.st != 0)) fail("vtl differs");
      if (v.st && uint64_t(dut->vtp_cc04h) != vp) {
        char m[120];
        std::snprintf(m, sizeof m, "vtp differs: set %d way %u got %llx want %llx", mset, mway,
                      (unsigned long long)dut->vtp_cc04h, (unsigned long long)vp);
        fail(m);
      }
      cov_vt += v.st != 0;
    }
    const std::vector<unsigned> pfnow = pfm;
    // The bits at this edge: the fill's way, the write port's zero word, the
    // clear (held when pending can't write: --control pfheld clears anyway).
    if (pend >= 0) {
      const bool merged = fw && unsigned(mset) == unsigned(pend);
      cov_pfmerge += merged;
      if (merged || (!fw && !wr) || (wr && prev.twa == unsigned(pend))) pend = -1;
    }
    if (pclr) {
      ++cov_pfclr;
      pfm[d2set] &= ~pclr;
      if (pend < 0 || pfheld) pend = int(d2set);
    }
    if (fw) pfm[mset] = (pfm[mset] & ~(1u << mway)) | unsigned(mpfw) << mway;
    if (wr) pfm[prev.twa] = 0;

    // The model's edge: the read (pick of last cycle's leads, at the set its
    // dcu_cap held) before the write (lead last cycle, data this cycle).
    const int pk = pickOf(prev);
    // The bits this edge's read sees: the word before this edge's writes.
    const uint32_t nrset = pk >= 0 ? prev.lsi[pk] >> kNB : pk == -2 ? prev.xs : 0;
    const unsigned npfrd = pfnow[nrset];
    auto doRead = [&] {
      if (pk >= 0) rd = mem[prev.lsi[pk] >> kNB];
      if (pk == -2) rd = mem[prev.xs];
    };
    // The RMW's write lands at this edge: the way alone (the model's), after
    // the read at this edge (read before write).
    auto doRmw = [&] {
      if (mset >= 0) mem[mset][mway] = ment;
      mset = -1;
      if (mtk && w.mw) {
        mset = int(w.ms);
        mway = w.mwy;
        ment.tag = uint32_t(w.me);
        ment.st = unsigned(w.me >> kWT) & 3;
        ment.dirty = (w.me >> (kWT + 2)) & 1;
        mpfw = w.mpf;
      }
    };
    cov_mspare += mtk && !w.mw;
    if (mtk && w.mw) {
      ++cov_mgrant;
      cov_mb2b += mlast == cyc - 2 && mlset == w.ms;
      mlast = cyc;
      mlset = w.ms;
    }
    if (mset >= 0 && pk >= 0 && unsigned(mset) == prev.lsi[pk] >> kNB) ++cov_mlook;
    if (prev.xv) {
      if (pk == -2) ++cov_xtaken;
      else ++cov_xbusy;
    }
    auto doWrite = [&] {
      if (!wr) return;
      Set &x = mem[prev.twa];
      for (unsigned r = 0; r < kNRF; ++r)
        if (prev.twe >> r & 1)
          for (unsigned k = 0; k < kWPR; ++k) x[r * kWPR + k] = prev.words[0][r * kWPR + k];
    };
    // The compare: the read of two cycles' leads back, at this cycle's PA.
    if (pick1 >= 0 || pick1 == -2) {
      const uint32_t tag = uint32_t((pick1 == -2 ? prev2.xl : hold[pick1]) >> kWS);
      Res r{};
      for (unsigned i = 0; i < kWays; ++i)
        if (rd[i].st && rd[i].tag == tag) {
          r.hit = true;
          r.way |= 1u << i;
          r.st |= rd[i].st;
          r.dirty |= rd[i].dirty;
          ++cov_way[i];
        } else if (!rd[i].st && rd[i].tag == tag) {
          ++cov_miss_inv;
        }
      cov_b2b += have && pick2 >= 0;
      cov_xhit += pick1 == -2 && r.hit;
      want = r;
      have = true;
      d2 = true;
      d2set = rset;
      d2pfr = pfrd;
    } else {
      cov_hold += have;
      d2 = false;
    }
    rset = nrset;
    pfrd = npfrd;
    if (pk >= 0 && wr && prev.twa == prev.lsi[pk] >> kNB) ++cov_same_edge;
    if (pk == -2 && wr && prev.twa == prev.xs) ++cov_same_edge;
    if (wbr) { doWrite(); doRead(); }
    else     { doRead(); doWrite(); }
    doRmw();

    // dcu_cap's hold: a slot valid last cycle takes this cycle's payload.
    for (unsigned s = 0; s < kSlots; ++s)
      if (prev.rv >> s & 1) hold[s] = w.pa[s];
    pick2 = pick1;
    pick1 = pk;
    prev2 = prev;
    prev = w;

    if (!have) return;
    ++checked;
    Res got;
    got.hit = dut->hit_cc04h;
    got.way = dut->way_cc04h;
    got.st = dut->st_cc04h;
    got.dirty = dut->dty_cc04h;
    if (!(got == want)) {
      char m[160];
      std::snprintf(m, sizeof m, "result differs: got hit %d way %02x st %u dirty %d, want hit %d way %02x st %u dirty %d",
                    got.hit, got.way, got.st, got.dirty, want.hit, want.way, want.st, want.dirty);
      fail(m);
    }
  }
};

struct Gen {
  std::mt19937_64 r;
  std::array<uint32_t, 12> pool{};
  explicit Gen(uint64_t seed) : r(seed) {
    for (auto &p : pool) p = uint32_t(r());
  }
  unsigned below(unsigned n) { return unsigned(r() % n); }
  uint32_t tag() { return below(5) ? pool[below(unsigned(pool.size()))] : uint32_t(r()); }
  /// A set's 8 ways: no tag in two valid ways (a line is in one way).
  Set set() {
    Set x{};
    for (unsigned i = 0; i < kWays; ++i) {
      x[i].st = below(4) ? 1 + below(3) : 0;
      x[i].dirty = r() & 1;
      for (;;) {
        x[i].tag = pool[below(unsigned(pool.size()))];
        bool dup = false;
        for (unsigned j = 0; j < i; ++j) dup |= x[j].st && x[i].st && x[j].tag == x[i].tag;
        if (!dup) break;
      }
    }
    return x;
  }
};

int run(const std::string &scenario, const char *vcd, bool hi, bool wb, bool xb, bool rr, bool nb, bool ph) {
  Bench b(vcd, hi, wb, xb, rr, nb, ph);
  Gen g(0xb7a9);
  b.reset();
  const bool rnd = scenario.empty();
  // Preload every set, both RFs (random mode and the busy scenarios).
  if (scenario != "idle") {
    for (unsigned s = 0; s < kSets; ++s) {
      Wires w{};
      w.twe = 3;
      w.twa = s;
      w.words[0] = g.set();
      b.step(w, 0);
    }
    b.step(Wires{}, 0);
  }
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  Wires last{};
  bool mask = false;                  // a fill waits for the tag port
  uint32_t mreq = 0;                  // the ask's set
  for (unsigned i = 0; i < n; ++i) {
    Wires w{};
    // Hot stretches (random mode, every other 2048 cycles): lookups, fills
    // and writes in four sets, lookups hitting mostly and fills mostly
    // prefetches', so a clear pends beside a fill or a write, is held, merges
    // and is looked up again (DI-231).
    const bool hot = rnd && (i / 2048) % 2;
    auto hset = [&] { return hot ? (g.below(4) * 13 + 5) & (kSets - 1) : g.below(kSets); };
    unsigned rate = scenario == "idle" ? 0 : scenario == "medium" ? (i % 3 == 0 ? 9 : 0)
                    : scenario == "high" ? 9 : ((i / 64) % 2 ? 9 : 3);
    for (unsigned s = 0; s < kSlots; ++s) {
      const bool v = g.below(10) < rate && (rnd || s == 0 || g.below(4) == 0);
      // A lookup names this bank half the time in random mode.
      const uint32_t set = hset();
      const uint32_t bank = rnd ? (g.below(2) ? kBank : g.below(8)) : kBank;
      if (v) {
        w.rv |= 1u << s;
        w.lsi[s] = set << kNB | bank;
      } else {
        w.lsi[s] = rnd && g.below(2) ? g.below(512) : last.lsi[s];   // noise, or still
      }
      // The payload wire: the line PA a lookup led last cycle, its set's bits
      // agreeing with its lead; else noise or still.
      if (last.rv >> s & 1) {
        // The clock-gating scenarios look up as an L1 does, hitting about
        // nine times in ten, in whichever way holds the line; random mode
        // draws from the tag pool (hits, misses and invalid-way matches).
        uint32_t tag = g.tag();
        const Set &x = b.mem[last.lsi[s] >> kNB];
        if ((!rnd || hot) && g.below(10) < 9) {
          // Hot: a prefetched line (its bit set) mostly.
          const unsigned w0 = g.below(kWays), pfs = hot && g.below(3) ? b.pfm[last.lsi[s] >> kNB] : 0;
          for (unsigned k = 0; k < kWays; ++k)
            if (x[(w0 + k) % kWays].st && (!pfs || (pfs >> (w0 + k) % kWays & 1))) {
              tag = x[(w0 + k) % kWays].tag;
              break;
            }
        }
        w.pa[s] = uint64_t(tag) << kWS | last.lsi[s];
      }
      else w.pa[s] = rnd && g.below(2) ? (g.r() & ((uint64_t(1) << kWL) - 1)) : last.pa[s];
    }
    // A relook's ask (dcu_bctl asks from a flop and holds its set and line):
    // in random mode a fifth of the cycles, often while a lead names the
    // bank; in the busy scenarios one cycle in 16. Its line is in its set
    // (a hit, mostly) or a pool tag.
    if (scenario != "idle" && g.below(rnd ? 5 : 16) == 0) {
      w.xv = true;
      w.xs = g.below(kSets);
      const Set &x = b.mem[w.xs];
      uint32_t tag = g.tag();
      if (g.below(4)) {
        const unsigned w0 = g.below(kWays);
        for (unsigned k = 0; k < kWays; ++k)
          if (x[(w0 + k) % kWays].st) { tag = x[(w0 + k) % kWays].tag; break; }
      }
      w.xl = uint64_t(tag) << kWS | uint64_t(w.xs) << kNB | kBank;
    }
    // The fill's tag RMW: a fill is offered (mc) until a cycle when no lead
    // names the bank and no relook asks, when dcu_btag takes it; dcu_bctl
    // confirms most takes (mw) and leaves the rest spare, offering the fill
    // again. A confirmed one is not offered the cycle after (the fill's W
    // takes the bank). The entry keeps a line in one way. Under --control
    // rmwrbw a granted RMW's set is granted again the cycle after.
    if (scenario != "idle") {
      if (b.pickOf(b.prev) == -3) {
        w.ms = mreq;
        w.mwy = g.below(kWays);
        Set x = b.mem[w.ms];
        if (b.mset == int(w.ms)) x[b.mway] = b.ment;
        Ent e;
        e.tag = g.tag();
        e.st = g.below(5) ? 1 + g.below(3) : 0;
        e.dirty = g.r() & 1;
        for (unsigned k = 0; k < kWays; ++k)
          if (k != w.mwy && x[k].st && x[k].tag == e.tag) e.st = 0;
        w.me = uint64_t(e.tag) | uint64_t(e.st) << kWT | uint64_t(e.dirty) << (kWT + 2);
        w.mpf = hot ? g.below(4) != 0 : g.below(2);
        w.mw = b.rmwrbw || g.below(4) != 0;
        if (b.rmwrbw || !w.mw) mask = true;
      } else if (!mask && g.below(hot ? 2 : rnd ? 6 : 24) == 0) {
        mask = true;
        mreq = g.below(2) && b.prev.rv ? (b.prev.lsi[__builtin_ctz(b.prev.rv)] >> kNB) & (kSets - 1)
                                       : hset();
      }
      w.mc = mask;
      if (mask && b.pickOf(w) != -3)     // the port is a lead's or a relook's: it waits
        ++(b.pickOf(w) == -2 ? b.cov_mrelook : b.cov_mlead);
      if (b.pickOf(w) == -3) mask = false;
    }
    if (rnd && __builtin_popcount(w.rv) > 1) {
      unsigned named = 0;
      for (unsigned s = 0; s < kSlots; ++s) named += (w.rv >> s & 1) && (w.lsi[s] & 7) == kBank;
      b.cov_multi += named > 1;
    }
    // Writes (random mode): to a set a lookup names now, often, so a write
    // and a read meet at one edge.
    if (rnd && g.below(6) == 0) {
      w.twe = 1 + g.below(3);
      w.twa = g.below(2) && b.prev.rv ? (b.prev.lsi[__builtin_ctz(b.prev.rv)] >> kNB) : hset();
      // Keep a line in one way: the RF a write leaves alone keeps its ways.
      Set x = g.set();
      const Set &cur = b.mem[w.twa];
      for (unsigned r = 0; r < kNRF; ++r)
        if (!(w.twe >> r & 1))
          for (unsigned k = 0; k < kWPR; ++k) x[r * kWPR + k] = cur[r * kWPR + k];
      bool ok = true;
      for (unsigned i = 0; i < kWays; ++i)
        for (unsigned j = 0; j < i; ++j) ok &= !(x[i].st && x[j].st && x[i].tag == x[j].tag);
      if (!ok) w.twe = 0;
      w.words[0] = x;
    }
    // A write already in flight to the same set changes it a cycle on; a
    // second write to a set in the next cycle could pair with the first
    // RF's old ways, so writes do not come back to back.
    if (b.prev.twe) w.twe = 0;
    // The write port and an RMW share the RFs' write pins and a set's words:
    // no write lands at an RMW's read or write edge (btag_rmw_one_writer).
    if (b.pickOf(b.prev) == -3 || b.pickOf(w) == -3 || b.mset >= 0) w.twe = 0;
    b.step(w, rnd ? g.r() : 0);
    last = w;
  }
  bool cov_ways = true;
  for (unsigned c : b.cov_way) cov_ways &= c > 0;
  if (rnd && (!b.cov_multi || !b.cov_miss_inv || !b.cov_same_edge || !b.cov_b2b || !b.cov_hold || !cov_ways ||
              !b.cov_xtaken || !b.cov_xbusy || !b.cov_xhit || !b.cov_mgrant || !b.cov_mspare ||
              !b.cov_mlead || !b.cov_mrelook || !b.cov_mb2b || !b.cov_mlook || !b.cov_pfhit || !b.cov_pfbyp ||
              !b.cov_pfclr || !b.cov_pfheld || !b.cov_pflost || !b.cov_pumiss || !b.cov_pfmerge || !b.cov_pfpend || !b.cov_eu || !b.cov_vt)) {
    std::fprintf(stderr, "btag: coverage: several slots %u, invalid-way tag matches %u, same-edge writes %u, back to back %u, holds %u, every way hit %d, relooks taken %u, held off by a lead %u, hit %u\n",
                 b.cov_multi, b.cov_miss_inv, b.cov_same_edge, b.cov_b2b, b.cov_hold, cov_ways,
                 b.cov_xtaken, b.cov_xbusy, b.cov_xhit);
    std::fprintf(stderr, "btag: coverage: RMWs %u, spare reads %u, waiting on a lead %u, on a relook %u, same set back to back %u, beside a lookup of the set %u\n",
                 b.cov_mgrant, b.cov_mspare, b.cov_mlead, b.cov_mrelook, b.cov_mb2b, b.cov_mlook);
    std::fprintf(stderr, "btag: coverage: prefetch hits %u, bits a bypass changed %u, clears %u, held %u, lost %u, demand misses %u, merged %u, lookups of the pending set %u, evicted unused %u, valid victims %u\n",
                 b.cov_pfhit, b.cov_pfbyp, b.cov_pfclr, b.cov_pfheld, b.cov_pflost, b.cov_pumiss, b.cov_pfmerge, b.cov_pfpend, b.cov_eu, b.cov_vt);
    ++b.fails;
  }
  const char *ctl = hi ? " control highest:" : wb ? " control wbr:" : xb ? " control xbusy:"
                  : rr ? " control rmwrbw:" : nb ? " control pfnobyp:" : ph ? " control pfheld:" : ":";
  std::printf("btag%s %s: %llu cycles, %u values checked (%u prefetch bits), %u mismatches: %s\n", ctl,
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.pfchecked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  bool hi = false, wb = false, xb = false, rr = false, nb = false, ph = false;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "highest")) hi = true;
      else if (!std::strcmp(argv[i + 1], "wbr")) wb = true;
      else if (!std::strcmp(argv[i + 1], "xbusy")) xb = true;
      else if (!std::strcmp(argv[i + 1], "rmwrbw")) rr = true;
      else if (!std::strcmp(argv[i + 1], "pfnobyp")) nb = true;
      else if (!std::strcmp(argv[i + 1], "pfheld")) ph = true;
      else {
        std::fprintf(stderr, "btag: unknown control %s\n", argv[i + 1]);
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "btag: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, hi, wb, xb, rr, nb, ph);
}
