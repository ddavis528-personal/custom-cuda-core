//===-- fix_tb.cpp - dcu_fix bench: the CE rewrite, one held and one pending ---===//
//
// Drives dcu_fix as its neighbours do: each bank's dcu_bdat raises a CE's
// lead (ce2) and, a cycle on, the read's row, several banks in a cycle at
// times, rows from a small pool so that rewrites repeat and meet other
// writes; each bank's dcu_bctl takes the rewrite's request (lead, payload a
// cycle on, held) and grants it 3 to 7 cycles after the lead, makes a
// granted write a read when a write has landed on its row since its read
// (dcu_bctl's fk), and writes other lines (fills and stores: we, sa) in any
// cycle it does not grant the rewrite; a read's line is on dq from G + 3 and
// its recomputed check bits on rc at G + 4, noise otherwise.
//
// Checks, every cycle, against a value model of the DCU model's dcu_fix
// (sim/dcu/dcu_core.cpp: eccOnHit, fixStart, fixDone, serve's EccR and EccW)
// at the RTL's stages (rtl/dcu/dcu_fix.sv's header): the request's lead,
// write bit and row. At each write's grant, the line written (fxd) is the
// line read at the rewrite's read, each code word corrected and re-encoded
// with sim/skel/secded.h (the RTL's code bit for bit), or as read if it is
// now uncorrectable; and read to write is 5 cycles or more (kFixRdWr).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no CE; medium a CE on about one
// cycle in 12; high one on about one in 3.
// --control nocancel labels a dcu_fix_nc build (an entry's cancel ignored),
// which must fail; dcu_fix_3 (a third rewrite held) is caught by the RTL's
// assertion fix_two.
//===----------------------------------------------------------------------===//
#include "Vdcu_fix.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include "secded.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <optional>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNB = 8, kWRW = 9, kNI = 8, kK = 128, kR = 9, kCW = kK + kR, kRows = 6;

int g_argc;
char **g_argv;

template <typename W> void setBit(W &w, unsigned bit, bool v) {
  const uint32_t m = uint32_t(1) << (bit % 32);
  w[bit / 32] = v ? (w[bit / 32] | m) : (w[bit / 32] & ~m);
}
template <typename W> bool getBit(const W &w, unsigned bit) { return (w[bit / 32] >> (bit % 32)) & 1; }
template <typename W> uint64_t getBits(const W &w, unsigned lsb, unsigned width) {
  uint64_t v = 0;
  for (unsigned i = 0; i < width; ++i) v |= uint64_t(getBit(w, lsb + i)) << i;
  return v;
}
template <typename W> void setBits(W &w, unsigned lsb, unsigned width, uint64_t v) {
  for (unsigned i = 0; i < width; ++i) setBit(w, lsb + i, (v >> i) & 1);
}

// A line as stored: each code word's data and check bits.
struct Line {
  std::array<std::vector<bool>, kNI> d;
  std::array<uint32_t, kNI> c{};
  Line() {
    for (auto &x : d) x.assign(kK, false);
  }
};

ccv::skel::Secded &code() {
  static ccv::skel::Secded s(kK);
  return s;
}
ccv::skel::Bits toBits(const std::vector<bool> &v) {
  ccv::skel::Bits b(kK);
  for (unsigned i = 0; i < kK; ++i) b.setBit(i, v[i]);
  return b;
}
Line goodLine(std::mt19937_64 &r) {
  Line l;
  for (unsigned i = 0; i < kNI; ++i) {
    for (unsigned b = 0; b < kK; ++b) l.d[i][b] = r() & 1;
    l.c[i] = code().encode(toBits(l.d[i]));
  }
  return l;
}
// The line a rewrite writes from the one it read: each word corrected and
// re-encoded, or as read if uncorrectable (ccv_common_secded_fix's ded).
Line corrected(const Line &in, unsigned &ded) {
  Line o = in;
  for (unsigned i = 0; i < kNI; ++i) {
    const auto res = code().decode(toBits(in.d[i]), in.c[i]);
    if (res.ded) {
      ++ded;
      continue;
    }
    for (unsigned b = 0; b < kK; ++b) o.d[i][b] = res.q.bit(b);
    o.c[i] = code().encode(res.q);
  }
  return o;
}

// The value model of dcu_fix's state at the RTL's flops (dcu_fix.sv): the
// pick, the new CE, e0 and e1 and e0's phase, the request.
enum Ph : unsigned { ASK = 0, RW = 1, G1 = 2, G2 = 3, WW = 4, DN = 5 };
struct Model {
  bool nocancel = false;
  bool pv = false;
  unsigned pb = 0;
  bool nv = false;
  unsigned nb = 0, nr = 0;
  bool v0 = false, v1 = false, x0 = false, x1 = false;
  unsigned b0 = 0, b1 = 0, r0 = 0, r1 = 0, ph = ASK;
  unsigned fxv = 0;
  bool fxw = false;
  unsigned fxa = 0;
  bool rg = false;   // the read granted last cycle (rg at G + 1)
  unsigned rgBank = 0, rgRow = 0;
  // Counts.
  unsigned taken = 0, full = 0, dup = 0, dropBefore = 0, dropAfter = 0, writes = 0, reads = 0;

  bool hit(unsigned we, unsigned g, const std::array<unsigned, kNB> &sa, unsigned b, unsigned r) const {
    return !nocancel && (we >> b & 1) && !(g >> b & 1) && sa[b] == r;
  }
  void step(unsigned ce, const std::array<unsigned, kNB> &row, unsigned fxg, unsigned we,
            const std::array<unsigned, kNB> &sa) {
    const bool g0 = v0 && (fxg >> b0 & 1);
    const bool c0 = hit(we, fxg, sa, b0, r0), c1 = hit(we, fxg, sa, b1, r1), cn = hit(we, fxg, sa, nb, nr);
    const bool isDup = (v0 && b0 == nb && r0 == nr) || (v1 && b1 == nb && r1 == nr);
    const bool ask = v0 && ph == ASK && !x0;
    const bool askw = v0 && ph == G2 && !x0;
    const bool fr = v0 && ((ph == ASK && x0) || (ph == G2 && x0) || ph == DN);
    if (fr) (ph == DN ? writes : ph == ASK ? dropBefore : dropAfter) += 1;
    unsigned phn = ph;
    switch (ph) {
      case ASK: phn = ask ? RW : ASK; break;
      case RW: phn = g0 ? G1 : RW; break;
      case G1: phn = G2; break;
      case G2: phn = askw ? WW : ASK; break;
      case WW: phn = g0 ? DN : WW; break;
      default: phn = ASK; break;
    }
    bool nv0 = v0 && !fr, nx0 = x0 || c0, nv1 = v1, nx1 = x1 || c1;
    unsigned nb0 = b0, nr0 = r0, nb1 = b1, nr1 = r1;
    if (fr) {
      phn = ASK;
      nv0 = v1, nx0 = x1 || c1, nb0 = b1, nr0 = r1, nv1 = false;
    }
    if (nv) {
      if (isDup) ++dup;
      else if (nv0 && nv1) ++full;
      else {
        ++taken;
        if (!nv0) nv0 = true, nx0 = cn, nb0 = nb, nr0 = nr, phn = ASK;
        else nv1 = true, nx1 = cn, nb1 = nb, nr1 = nr;
      }
    }
    // The request.
    if (ask || askw) {
      fxw = askw;
      fxa = r0;
    }
    fxv = (ask || askw) ? 1u << b0 : 0;
    rg = g0 && ph == RW;
    if (rg) ++reads, rgBank = b0, rgRow = r0;
    // The new CE.
    const bool pv2 = pv;
    if (pv2) nb = pb, nr = row[pb];
    nv = pv2;
    pv = ce != 0;
    for (int b = kNB - 1; b >= 0; --b)
      if (ce >> b & 1) pb = unsigned(b);
    v0 = nv0, v1 = nv1, x0 = nx0, x1 = nx1, b0 = nb0, b1 = nb1, r0 = nr0, r1 = nr1, ph = phn;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_fix> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_fix>(ctx.get());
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
  void quiet() {
    dut->ce_cc02h = 0;
    dut->fxg_cc04h = 0;
    dut->we_cc04h = 0;
  }
  void reset() {
    dut->rst_n = 0;
    quiet();
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "fix: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
  Line getFxd() const {
    Line l;
    for (unsigned i = 0; i < kNI; ++i) {
      for (unsigned b = 0; b < kK; ++b) l.d[i][b] = getBit(dut->fxd_cc10h, i * kCW + b);
      l.c[i] = uint32_t(getBits(dut->fxd_cc10h, i * kCW + kK, kR));
    }
    return l;
  }
  void putDq(unsigned bank, const Line &l) {
    for (unsigned i = 0; i < kNI; ++i) {
      const unsigned base = (bank * kNI + i) * kCW;
      for (unsigned b = 0; b < kK; ++b) setBit(dut->dq_cc07h, base + b, l.d[i][b]);
      setBits(dut->dq_cc07h, base + kK, kR, l.c[i]);
    }
  }
  void putRc(unsigned bank, const Line &l) {
    for (unsigned i = 0; i < kNI; ++i)
      setBits(dut->rc_cc08h, (bank * kNI + i) * kR, kR, code().encode(toBits(l.d[i])));
  }
};

bool sameLine(const Line &a, const Line &b) { return a.d == b.d && a.c == b.c; }

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  Model m;
  m.nocancel = false;   // the model keeps the cancel; a nocancel build must differ
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  const unsigned ceRate = rnd ? 12 : scenario == "high" ? 3 : 12;
  const bool noise = rnd;

  // The banks' lines, by bank and row (the pool's rows).
  std::array<std::array<unsigned, kRows>, kNB> rowOf{};
  std::array<std::array<Line, kRows>, kNB> mem;
  for (unsigned k = 0; k < kNB; ++k)
    for (unsigned j = 0; j < kRows; ++j) {
      rowOf[k][j] = below(1u << kWRW);
      for (unsigned i = 0; i < j; ++i)
        if (rowOf[k][i] == rowOf[k][j]) rowOf[k][j] = (rowOf[k][j] + 1) & ((1u << kWRW) - 1), i = unsigned(-1);
      mem[k][j] = goodLine(r);
    }
  auto slot = [&](unsigned k, unsigned row) -> int {
    for (unsigned j = 0; j < kRows; ++j)
      if (rowOf[k][j] == row) return int(j);
    return -1;
  };
  // dcu_bctl's side of the request, per bank: the lead's cycle, the payload,
  // the grant's cycle; and fk (a write on the rewrite's row since its read).
  struct Req {
    bool on = false, w = false;
    unsigned row = 0;
    uint64_t lead = 0, grant = 0;
  };
  std::array<Req, kNB> rq{};
  std::array<bool, kNB> fk{};
  std::array<unsigned, kNB> fkRow{};
  // The rewrite's read: its line and grant cycle, for the data and the
  // write's check.
  struct Rd {
    unsigned bank = 0;
    uint64_t g = 0;
    Line l;
  };
  std::optional<Rd> rd;
  std::optional<Line> want;   // the line the write must carry
  uint64_t wantAfter = 0;     // its read's grant
  unsigned ded = 0, killed = 0, multiCe = 0, wbFix = 0;
  // A CE's row goes out a cycle after its lead (the lead's banks, their rows).
  std::array<unsigned, kNB> rowNext{};
  unsigned ceNext = 0;

  b.reset();
  for (uint64_t c = 0; c < n; ++c) {
    auto &d = *b.dut;
    // ---- Outputs of this cycle against the model ----------------------------
    b.expect(d.fxv_cc05h == m.fxv, "fxv " + std::to_string(d.fxv_cc05h) + " want " + std::to_string(m.fxv));
    if (m.fxv) {
      b.expect(bool(d.fxw_cc05h) == m.fxw, "fxw");
      b.expect(d.fxa_cc05h == m.fxa, "fxa " + std::to_string(d.fxa_cc05h) + " want " + std::to_string(m.fxa));
    }
    // A new request: dcu_bctl takes it.
    for (unsigned k = 0; k < kNB; ++k)
      if (d.fxv_cc05h >> k & 1) {
        if (rq[k].on) b.fail("a request while one waits at bank " + std::to_string(k));
        rq[k] = Req{true, bool(d.fxw_cc05h), unsigned(d.fxa_cc05h), c, c + 3 + (rnd ? below(5) : scenario == "high" ? 0 : below(3))};
      }

    // ---- Inputs of this cycle -----------------------------------------------
    unsigned ce = 0, fxg = 0, we = 0;
    std::array<unsigned, kNB> rowIn{}, sa{};
    // The CEs: a lead now, the row next cycle; each injects its bit.
    for (unsigned k = 0; k < kNB; ++k) rowIn[k] = (ceNext >> k & 1) ? rowNext[k] : noise ? below(1u << kWRW) : 0;
    ceNext = 0;
    if (scenario != "idle" && below(ceRate) == 0) {
      const unsigned nce = below(8) == 0 ? 2 + below(2) : 1;
      for (unsigned q = 0; q < nce; ++q) {
        const unsigned k = below(kNB), j = below(kRows);
        if (ceNext >> k & 1) continue;
        ceNext |= 1u << k;
        rowNext[k] = rowOf[k][j];
        Line &l = mem[k][j];
        bool err = false;
        for (unsigned i = 0; i < kNI; ++i)
          if (code().decode(toBits(l.d[i]), l.c[i]).syn) err = true;
        if (!err) {   // a single flipped bit, data or check
          const unsigned i = below(kNI), bit = below(kCW);
          if (bit < kK) l.d[i][bit] = !l.d[i][bit];
          else l.c[i] ^= 1u << (bit - kK);
          if (rnd && below(10) == 0) {   // and, now and then, a second one later: uncorrectable
            const unsigned b2 = (bit + 1 + below(kCW - 1)) % kCW;
            if (b2 < kK) l.d[i][b2] = !l.d[i][b2];
            else l.c[i] ^= 1u << (b2 - kK);
          }
        }
      }
      if (__builtin_popcount(ceNext) > 1) ++multiCe;
    }
    ce = ceNext;   // the lead now, its row next cycle
    // The banks: the rewrite's grant, else now and then another write.
    for (unsigned k = 0; k < kNB; ++k) {
      Req &q = rq[k];
      if (q.on && q.grant == c) {
        fxg |= 1u << k;
        const int j = slot(k, q.row);
        if (!q.w) {   // the read: dcu_bctl's fk starts over
          fk[k] = false;
          fkRow[k] = q.row;
          if (j >= 0) rd = Rd{k, c, mem[k][unsigned(j)]};
          else rd = Rd{k, c, goodLine(r)};
        } else if (fk[k]) {
          ++killed;   // dcu_bctl made it a read
        } else {
          we |= 1u << k;
          sa[k] = q.row;
          ++wbFix;
          b.expect(want.has_value(), "a write with no read before it");
          if (want) {
            b.expect(c >= wantAfter + 5, "rewrite written " + std::to_string(c - wantAfter) + " cycles after its read");
            b.expect(sameLine(b.getFxd(), *want), "the line written is not the read's, corrected");
          }
          if (j >= 0) mem[k][unsigned(j)] = b.getFxd();
        }
        q.on = false;
        continue;
      }
      if (scenario != "idle" && below(rnd ? 14 : 20) == 0) {   // a fill's or a store's write
        const unsigned j = below(kRows);
        we |= 1u << k;
        sa[k] = rowOf[k][j];
        mem[k][j] = goodLine(r);
        if (sa[k] == fkRow[k]) fk[k] = true;
      } else {
        sa[k] = noise ? below(1u << kWRW) : 0;
      }
    }
    // The read's data: dq from G + 3 (held through G + 4), rc at G + 4.
    if (noise)
      for (unsigned w = 0; w < (kNB * kNI * kCW + 31) / 32; ++w) d.dq_cc07h[w] = uint32_t(r());
    if (noise)
      for (unsigned w = 0; w < (kNB * kNI * kR + 31) / 32; ++w) d.rc_cc08h[w] = uint32_t(r());
    if (rd && (c == rd->g + 3 || c == rd->g + 4)) b.putDq(rd->bank, rd->l);
    if (rd && c == rd->g + 4) {
      b.putRc(rd->bank, rd->l);
      want = corrected(rd->l, ded);
      wantAfter = rd->g;
    }
    d.ce_cc02h = ce;
    for (unsigned k = 0; k < kNB; ++k) setBits(d.row_cc03h, k * kWRW, kWRW, rowIn[k]);
    d.fxg_cc04h = fxg;
    d.we_cc04h = we;
    for (unsigned k = 0; k < kNB; ++k) setBits(d.sa_cc04h, k * kWRW, kWRW, sa[k]);
    m.step(ce, rowIn, fxg, we, sa);
    b.edge();
  }
  if (rnd && ctl.empty() &&
      (!m.writes || !m.full || !m.dup || !m.dropBefore || !m.dropAfter || !ded || !killed || !multiCe)) {
    std::fprintf(stderr,
                 "fix: coverage: taken %u writes %u full %u dup %u dropped before read %u after %u "
                 "uncorrectable words %u killed %u multi-bank CEs %u\n",
                 m.taken, m.writes, m.full, m.dup, m.dropBefore, m.dropAfter, ded, killed, multiCe);
    ++b.fails;
  }
  if (rnd)
    std::printf("fix: coverage: taken=%u reads=%u writes=%u written=%u full=%u dup=%u drop_before=%u "
                "drop_after=%u ded_words=%u killed=%u multi_ce=%u\n",
                m.taken, m.reads, m.writes, wbFix, m.full, m.dup, m.dropBefore, m.dropAfter, ded, killed, multiCe);
  const std::string tag = ctl.empty() ? ":" : " control " + ctl + ":";
  std::printf("fix%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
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
      if (ctl != "nocancel") {
        std::fprintf(stderr, "fix: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "fix: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
