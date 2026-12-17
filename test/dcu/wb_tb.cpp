//===-- wb_tb.cpp - dcu_wb bench: the writeback buffers -------------------------===//
//
// Drives dcu_wb as the DCU does: each bank's dcu_bctl holds victim reads
// waiting (ewt, from its flop: one waiting with no offer; it falls the
// cycle after its offer rises), takes its read on the offer a cycle or more
// later (vr), and puts the victim's entry on vent a cycle on; its dcu_btag
// pulses vtv (vtl, the victim valid) at the fill's tag RMW's W + 2, W at
// G + 2 or later, with the line on vtp from then until its next pulse
// (other fills' pulses come on the bank by G + 1 and after the victim's
// pulse's next cycle, and on other banks at any time); its dcu_bdat puts the line on dq from G + 3 (held through G + 4) and
// its recomputed check bits on rc at G + 4, the line stored with single-bit
// and double-bit errors in some code words; dcu_fill's pick sends a full
// buffer now and then, the older first mostly (snt); noise on every input
// otherwise.
//
// Checks, every cycle, against a value model at the RTL's stages (rtl/dcu/
// dcu_wb.sv's header): the offers (wof), each buffer's state, line, entry
// and data (each code word corrected, sim/skel/secded.h, the RTL's code bit
// for bit), which is older, the CE and UE pulses at G + 5; and the wait
// bound: a bank whose ewt stays up is offered before 8 offers go to others.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no victim; medium a victim read
// queued on about one cycle in 24; high one in 3.
// --control nofix|fixed|early|nowait labels a control build
// (CCV_CTL_WB_NOFIX, _FIXED, _EARLY, _NOWAIT), which must fail; --control
// unoffered reads a bank's victim with no offer, which wb_read_offered must
// catch; held pulses the bank again the cycle after a victim's (midway),
// which wb_victim_held must catch; invalid pulses a victim's as not valid
// (midway), which wb_victim_valid must catch.
//===----------------------------------------------------------------------===//

#include "Vdcu_wb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include "secded.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <type_traits>
#include <vector>

namespace {

constexpr unsigned kNBK = 8, kNWB = 2, kWL = 41, kWE = 7, kNI = 8, kK = 128, kR = 9, kCW = kK + kR,
                   kWD = kNI * kK;

int g_argc;
char **g_argv;

template <typename W> void setBit(W &w, unsigned bit, bool v) {
  if constexpr (std::is_integral_v<W>) {
    w = v ? (w | (W(1) << bit)) : (w & ~(W(1) << bit));
  } else {
    const uint32_t m = uint32_t(1) << (bit % 32);
    w[bit / 32] = v ? (w[bit / 32] | m) : (w[bit / 32] & ~m);
  }
}
template <typename W> bool getBit(const W &w, unsigned bit) {
  if constexpr (std::is_integral_v<W>) return (w >> bit) & 1;
  else return (w[bit / 32] >> (bit % 32)) & 1;
}
template <typename W> uint64_t getBits(const W &w, unsigned lsb, unsigned width) {
  uint64_t v = 0;
  for (unsigned i = 0; i < width; ++i) v |= uint64_t(getBit(w, lsb + i)) << i;
  return v;
}
template <typename W> void setBits(W &w, unsigned lsb, unsigned width, uint64_t v) {
  for (unsigned i = 0; i < width; ++i) setBit(w, lsb + i, (v >> i) & 1);
}

ccv::skel::Secded &code() {
  static ccv::skel::Secded s(kK);
  return s;
}
ccv::skel::Bits toBits(const std::vector<bool> &v) {
  ccv::skel::Bits b(kK);
  for (unsigned i = 0; i < kK; ++i) b.setBit(i, v[i]);
  return b;
}

// A victim: its line as stored (each code word's data and check bits, with
// its errors), its PA line and its entry.
struct Victim {
  std::array<std::vector<bool>, kNI> d;
  std::array<uint32_t, kNI> c{};
  uint64_t pa = 0;
  unsigned ent = 0;
};
// What the buffer takes: each word corrected (as read if uncorrectable).
std::vector<bool> corrected(const Victim &v, bool &ue, bool &ce) {
  std::vector<bool> o(kWD);
  ue = ce = false;
  for (unsigned i = 0; i < kNI; ++i) {
    const auto res = code().decode(toBits(v.d[i]), v.c[i]);
    ue = ue || res.ded;
    ce = ce || res.sec;
    for (unsigned b = 0; b < kK; ++b) o[i * kK + b] = res.ded ? bool(v.d[i][b]) : res.q.bit(b);
  }
  ce = ce && !ue;
  return o;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_wb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_wb>(ctx.get());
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
    dut->ewt_cc03h = 0;
    dut->vr_cc04h = 0;
    dut->snt_cc04h = 0;
    dut->vtv_cc04h = 0;   // btag is reset too: no pulse
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "wb: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
  void putDq(unsigned b, const Victim &v) {
    for (unsigned i = 0; i < kNI; ++i) {
      for (unsigned x = 0; x < kK; ++x) setBit(dut->dq_cc07h, (b * kNI + i) * kCW + x, v.d[i][x]);
      setBits(dut->dq_cc07h, (b * kNI + i) * kCW + kK, kR, v.c[i]);
    }
  }
  void putRc(unsigned b, const Victim &v) {
    for (unsigned i = 0; i < kNI; ++i) setBits(dut->rc_cc08h, (b * kNI + i) * kR, kR, code().encode(toBits(v.d[i])));
  }
  std::vector<bool> getWd(unsigned k) const {
    std::vector<bool> o(kWD);
    for (unsigned x = 0; x < kWD; ++x) o[x] = getBit(dut->wd_cc09h, k * kWD + x);
    return o;
  }
};

// The RTL's state, mirrored (rtl/dcu/dcu_wb.sv): the flops, stepped a cycle.
struct Model {
  unsigned ewtq = 0, rs = 0, fl = 0, of = 0, ob = 0, rr = 0, old = 0, uem = 0;   // uem: held by a UE
  unsigned lv = 0;   // the lines live for the prefetch check (DI-245): captured, until sent
  unsigned cv = 0, lc = 0;   // the victim's pulse taken (a cycle on, the line in); the line in
  std::array<unsigned, kNWB> ph{};
  unsigned wv() const { return fl & lc & ~uem; }
  std::array<unsigned, kNWB> bk{};
  std::array<bool, 5> g{};
  std::array<unsigned, 5> gb{};
  bool pue = false, pce = false;   // the G + 4 read's UE and CE, flopped (G + 5)
  std::array<uint64_t, kNWB> pa{};
  std::array<unsigned, kNWB> ent{};
  std::array<std::vector<bool>, kNWB> data;
  bool ce = false, ue = false;
  bool fixed = false;
  // A step: this cycle's inputs; corr is the G + 4 read's corrected line
  // (with its ue and ce), vent the G + 1 read's, vtv the banks' pulses and
  // vtp their lines.
  void step(unsigned ewt, unsigned vr, unsigned snt, unsigned vtv, const std::array<uint64_t, kNBK> &vtp,
            unsigned vent, const std::vector<bool> &corr, bool cue, bool cce) {
    // the offer
    unsigned pk = 0;
    for (unsigned j = kNBK; j >= 1; --j) {
      const unsigned b = fixed ? j - 1 : (rr + j) % kNBK;
      if (ewtq >> b & 1) pk = 1u << b;
    }
    bool fr = false;
    unsigned fb = 0;
    for (int k = kNWB - 1; k >= 0; --k)
      if (!(rs >> k & 1) && !(fl >> k & 1)) fr = true, fb = unsigned(k);
    const bool go = fr && !of && pk;
    const bool rg = (vr & of) != 0;
    // G + 1: the line and entry; G + 4: the data, the state
    const unsigned nrs0 = rs, nfl0 = fl;
    unsigned nrs = nrs0, nfl = nfl0, nold = old;
    if (g[0]) ent[gb[0]] = vent;
    unsigned ncv = 0;
    for (unsigned k = 0; k < kNWB; ++k) {
      if (cv >> k & 1)
        for (unsigned b = 0; b < kNBK; ++b)
          if (bk[k] >> b & 1) pa[k] = vtp[b];
      if ((ph[k] >= 2 || (fl >> k & 1)) && !(lc >> k & 1) && (vtv & bk[k])) ncv |= 1u << k;
    }
    lv = (lv & ~snt) | cv;
    lc = cv | (lc & ~(fl & snt));
    cv = ncv;
    for (unsigned k = 0; k < kNWB; ++k)
      ph[k] = rg && ob == k ? 1 : ph[k] == 5 ? 0 : ph[k] ? ph[k] + 1 : 0;
    for (unsigned k = 0; k < kNWB; ++k) {
      if (go && fb == k) nrs |= 1u << k;
      if (g[3] && gb[3] == k) data[k] = corr;
      if (g[4] && gb[4] == k) {
        nrs &= ~(1u << k);
        nfl |= 1u << k;          // full; a UE's is held, never offered
        if (pue) uem |= 1u << k;
        const unsigned o = (k + 1) % kNWB;
        nold = (fl >> o & 1) && !(snt >> o & 1) ? o : k;
      }
      if (snt >> k & 1) nfl &= ~(1u << k);
    }
    ue = g[4] && pue;
    ce = g[4] && pce;
    if (g[3]) pue = cue, pce = cce;
    rs = nrs, fl = nfl, old = nold;
    if (go) {
      for (unsigned b = 0; b < kNBK; ++b)
        if (pk >> b & 1) rr = b;
      bk[fb] = pk;
      of = pk, ob = fb;
    } else if (rg) {
      of = 0;
    }
    for (int s = 4; s >= 1; --s) g[s] = g[s - 1], gb[s] = gb[s - 1];
    g[0] = rg;
    gb[0] = ob;   // the RTL's b pipe takes ob's value before this edge
    ewtq = ewt;
  }
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  const bool rnd = scenario.empty();
  const uint64_t n = rnd ? 40000 : 4000;
  const unsigned rate = scenario == "high" ? 3 : scenario == "medium" ? 24 : 6;   // a victim queued on 1 in rate
  b.reset();
  Model m;
  m.fixed = ctl == "fixed";
  for (auto &x : m.data) x.assign(kWD, false);

  std::array<std::deque<Victim>, kNBK> wait;   // each bank's victim reads waiting
  std::array<bool, kNBK> held{};                // the bank holds the offer (wof seen)
  std::array<uint64_t, kNBK> heldAt{};          // when its wof rose
  std::array<unsigned, kNBK> passed{};          // offers to others while its ewt stays up
  unsigned ewt = 0;                             // the banks' ewt flops
  struct Read {
    uint64_t g;
    unsigned bank;
    Victim v;
  };
  std::deque<Read> reads;
  // The banks' btag: the victims' pulses due (at; no other pulse from quiet
  // to at + 1) and the line on vtp; a bank's next EvictR after its fill's
  // write (nextRead), so its pulse may land at the next read's G + 1.
  struct Pulse {
    uint64_t at, quiet, line;
  };
  std::array<std::deque<Pulse>, kNBK> vt;
  std::array<uint64_t, kNBK> nextRead{}, vtpq{};
  bool brk = false;   // the held/invalid control's one break
  unsigned late = 0, vtNoise = 0, lineWait = 0;   // lineWait: a full buffer waiting for its line
  unsigned offers = 0, nreads = 0, ceN = 0, ueN = 0, sends = 0, bothFull = 0, fullWait = 0, maxPassed = 0,
           unoffered = 0, liveUnsent = 0;   // liveUnsent: a live line not yet full (its read in flight)
  uint64_t resetAt = ~uint64_t(0);   // a UE holds its buffer until the machine check's reset
  unsigned ueHeld = 0;
  for (uint64_t c = 0; c < n; ++c) {
    auto &d = *b.dut;
    if (c == resetAt) {
      b.reset();
      m = Model();
      m.fixed = ctl == "fixed";
      for (auto &x : m.data) x.assign(kWD, false);
      held.fill(false);
      passed.fill(0);
      reads.clear();
      for (auto &q : vt) q.clear();
      nextRead.fill(0), vtpq.fill(0);
      ewt = 0;
      resetAt = ~uint64_t(0);
    }
    if (m.uem && resetAt == ~uint64_t(0)) resetAt = c + 40, ++ueHeld;
    // ---- Outputs against the model -------------------------------------------------
    b.expect(d.wof_cc05h == m.of, "wof " + std::to_string(d.wof_cc05h) + " want " + std::to_string(m.of));
    b.expect(d.wv_cc10h == m.wv(), "wv " + std::to_string(d.wv_cc10h) + " want " + std::to_string(m.wv()));
    b.expect(bool(d.wue_cc10h) == m.ue, "UE");
    b.expect(bool(d.wce_cc10h) == m.ce, "CE");
    if (m.wv() == 3) {
      b.expect(d.wold_cc05h == m.old, "the older buffer");
      ++bothFull;
    }
    // The banks' copies of the lines and live bits (DI-245, MA rev 568).
    for (unsigned cp = 0; cp < 2; ++cp) {
      b.expect(((unsigned(d.wklv_cc06h) >> (cp * kNWB)) & ((1u << kNWB) - 1)) == m.lv,
               "copy " + std::to_string(cp) + "'s live bits " + std::to_string(((unsigned(d.wklv_cc06h) >> (cp * kNWB)) & ((1u << kNWB) - 1))) +
                   " want " + std::to_string(m.lv));
      for (unsigned k = 0; k < kNWB; ++k)
        if (m.lv >> k & 1)
          b.expect(getBits(d.wkpa_cc06h, (cp * kNWB + k) * kWL, kWL) == m.pa[k],
                   "copy " + std::to_string(cp) + " of buffer " + std::to_string(k) + "'s line");
    }
    if (m.lv & ~m.wv()) ++liveUnsent;
    if (m.fl & ~m.lc & ~m.uem) ++lineWait;
    for (unsigned k = 0; k < kNWB; ++k)
      if (m.wv() >> k & 1) {
        b.expect(getBits(d.wpa_cc06h, k * kWL, kWL) == m.pa[k], "buffer " + std::to_string(k) + "'s line");
        b.expect(getBits(d.went_cc06h, k * kWE, kWE) == m.ent[k], "buffer " + std::to_string(k) + "'s entry");
        b.expect(b.getWd(k) == m.data[k], "buffer " + std::to_string(k) + "'s data is not the victim's, corrected");
      }

    // ---- The banks: offers seen, reads taken ------------------------------------------
    unsigned vr = 0;
    for (unsigned bk = 0; bk < kNBK; ++bk) {
      if ((d.wof_cc05h >> bk & 1) && !held[bk]) held[bk] = true, heldAt[bk] = c, ++offers;
      if (held[bk] && c >= heldAt[bk] + 1 && c >= nextRead[bk] && below(3) == 0 && !wait[bk].empty()) {
        vr |= 1u << bk;
        reads.push_back({c, bk, wait[bk].front()});
        // the fill's write W at G + 2 or later (mostly soon): its pulse at W + 2;
        // the bank's next EvictR after W
        const uint64_t w = c + 2 + (below(4) ? below(2) : below(12));
        vt[bk].push_back({w + 2, c + 2, wait[bk].front().pa});
        nextRead[bk] = w + 1;
        wait[bk].pop_front();
        held[bk] = false;
        ++nreads;
      }
    }
    if (ctl == "unoffered" && c == n / 2)
      for (unsigned bk = 0; bk < kNBK; ++bk)
        if (!(d.wof_cc05h >> bk & 1) && !wait[bk].empty()) {
          vr |= 1u << bk;
          ++unoffered;
          break;
        }
    // the wait bound: offers to other banks while a bank's ewt stays up
    for (unsigned bk = 0; bk < kNBK; ++bk) {
      if (!(ewt >> bk & 1)) passed[bk] = 0;
      else if (d.wof_cc05h & ~(1u << bk) && d.wof_cc05h != 0 && heldAt[__builtin_ctz(d.wof_cc05h)] == c)
        ++passed[bk];
      if (passed[bk] > maxPassed) maxPassed = passed[bk];
      if (rnd || ctl == "fixed") b.expect(passed[bk] < kNBK, "bank " + std::to_string(bk) + " passed over 8 times");
    }
    if (ewt && (m.rs | m.fl) == 3) ++fullWait;

    // ---- Inputs: noise, then the reads' data ------------------------------------------
    const bool noise = scenario == "medium" ? below(4) == 0 : scenario != "idle";
    if (noise) {
      for (unsigned w = 0; w < (kNBK * kNI * kCW + 31) / 32; ++w) d.dq_cc07h[w] = uint32_t(r());
      for (unsigned w = 0; w < (kNBK * kNI * kR + 31) / 32; ++w) d.rc_cc08h[w] = uint32_t(r());
      d.vent_cc05h = (uint64_t(r()) << 32 | r()) & ((uint64_t(1) << (kNBK * kWE)) - 1);
    }
    // btag's pulses: the victim's at W + 2, its line held; other fills' pulses
    // on the bank before G + 2 and after the victim's pulse's next cycle
    unsigned vtv = 0, vtl = 0;
    for (unsigned bk = 0; bk < kNBK; ++bk) {
      bool busy = false;
      for (const auto &p : vt[bk]) busy = busy || (c >= p.quiet && c <= p.at + 1);
      if (!vt[bk].empty() && c == vt[bk].front().at) {
        const Pulse &p = vt[bk].front();
        vtv |= 1u << bk, vtl |= 1u << bk, vtpq[bk] = p.line;
        if (ctl == "invalid" && c >= n / 2 && !brk) vtl &= ~(1u << bk), brk = true;
        if (p.at > p.quiet + 4) ++late;
      } else if (ctl == "held" && c >= n / 2 && !brk && !vt[bk].empty() && c == vt[bk].front().at + 1) {
        vtv |= 1u << bk, vtl |= 1u << bk, brk = true;
      } else if (!busy && scenario != "idle" && below(scenario == "medium" ? 40 : 8) == 0) {
        vtv |= 1u << bk, vtl |= below(2) << bk, vtpq[bk] = r() & ((uint64_t(1) << kWL) - 1);
        ++vtNoise;
      }
      while (!vt[bk].empty() && c > vt[bk].front().at + 1) vt[bk].pop_front();
      setBits(d.vtp_cc05h, bk * kWL, kWL, vtpq[bk]);
    }
    d.vtv_cc04h = vtv;
    d.vtl_cc04h = vtl;
    unsigned vent = 0;
    std::vector<bool> corr(kWD, false);
    bool cue = false, cce = false;
    for (const auto &rd : reads) {
      if (c == rd.g + 1) {
        setBits(d.vent_cc05h, rd.bank * kWE, kWE, rd.v.ent);
        vent = rd.v.ent;
      }
      if (c == rd.g + 3 || c == rd.g + 4) b.putDq(rd.bank, rd.v);
      if (c == rd.g + 4) {
        b.putRc(rd.bank, rd.v);
        corr = corrected(rd.v, cue, cce);
        ueN += cue, ceN += cce;
      }
    }
    while (!reads.empty() && c >= reads.front().g + 4) reads.pop_front();
    d.vr_cc04h = vr;

    // ---- The pick: a full buffer sent now and then, the older first mostly ---------------
    unsigned snt = 0;
    if (m.wv() && below(scenario == "high" ? 4 : 12) == 0) {
      unsigned k = m.wv() == 3 ? (below(5) ? m.old : 1 - m.old) : (m.wv() == 1 ? 0 : 1);
      snt = 1u << k;
      ++sends;
    }
    d.snt_cc04h = snt;

    // ---- New victims; the banks' ewt for next cycle ------------------------------------
    if (scenario != "idle" && below(rate) == 0) {
      Victim v;
      for (unsigned i = 0; i < kNI; ++i) {
        v.d[i].resize(kK);
        for (unsigned x = 0; x < kK; ++x) v.d[i][x] = r() & 1;
        v.c[i] = code().encode(toBits(v.d[i]));
        const unsigned e = below(2400);   // a stored error: one bit (1 in 20), two (1 in 2400)
        const unsigned nb = e == 0 ? 2 : e < 120 ? 1 : 0;
        unsigned b0 = kCW;
        for (unsigned k = 0; k < nb; ++k) {
          unsigned bit = below(kCW);
          while (bit == b0) bit = below(kCW);
          b0 = bit;
          if (bit < kK) v.d[i][bit] = !v.d[i][bit];
          else v.c[i] ^= 1u << (bit - kK);
        }
      }
      v.pa = (r() & ((uint64_t(1) << kWL) - 1));
      v.ent = below(1u << kWE);
      // high leans on the upper banks (the round robin's test)
      const unsigned bk = scenario == "high" || rnd ? (below(3) ? 4 + below(4) : below(8)) : below(8);
      wait[bk].push_back(v);
    }
    unsigned newEwt = 0;
    for (unsigned bk = 0; bk < kNBK; ++bk)
      if (!wait[bk].empty() && !held[bk] && !(vr >> bk & 1)) newEwt |= 1u << bk;
    // (a bank that read this cycle drops its ewt at its read, unless another waits)
    for (unsigned bk = 0; bk < kNBK; ++bk)
      if ((vr >> bk & 1) && !wait[bk].empty()) newEwt |= 1u << bk;

    m.step(ewt, vr, snt, vtv, vtpq, vent, corr, cue, cce);
    d.ewt_cc03h = ewt;
    b.edge();
    ewt = newEwt;
  }
  if (rnd && ctl.empty() && (!offers || !nreads || !ceN || !ueN || !ueHeld || !bothFull || !fullWait ||
                                maxPassed < 2 || !liveUnsent || !late || !vtNoise || !lineWait)) {
    std::fprintf(stderr, "wb: coverage: offers %u reads %u ce %u ue %u both_full %u full_wait %u max_passed %u live_unsent %u "
                 "late_line %u vt_noise %u line_wait %u\n",
                 offers, nreads, ceN, ueN, bothFull, fullWait, maxPassed, liveUnsent, late, vtNoise, lineWait);
    ++b.fails;
  }
  if (rnd)
    std::printf("wb: coverage: offers=%u reads=%u sends=%u ce=%u ue=%u both_full=%u full_wait=%u max_passed=%u "
                "ue_held=%u unoffered=%u live_unsent=%u late_line=%u vt_noise=%u line_wait=%u\n",
                offers, nreads, sends, ceN, ueN, bothFull, fullWait, maxPassed, ueHeld, unoffered, liveUnsent, late, vtNoise,
                lineWait);
  const std::string tag = ctl.empty() ? ":" : " control " + ctl + ":";
  std::printf("wb%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "nofix" && ctl != "fixed" && ctl != "early" && ctl != "nowait" && ctl != "unoffered" && ctl != "held" &&
          ctl != "invalid") {
        std::fprintf(stderr, "wb: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "wb: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
