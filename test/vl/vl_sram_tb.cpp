// tools/check-skel.sh: the array macros' RTL (rtl/macro/, Verilated through
// test/vl/vl_sram_top.sv) and their C++ model (sim/skel/sram.h) driven by
// the same random stream, every rdata compared before every edge. Every
// word is written whole first, so neither reads what its simulator left in
// an unwritten word. The 1RW SRAM is accessed at most every other cycle
// (DA tab rev 123), its read data two cycles on, whole words (no byte
// enables; Daniel, 2026-11-17); each register file every cycle, reading the
// word it writes at the same edge about one cycle in four (read before
// write), the _be one byte-masked. Any difference fails, and so does a
// violation the model counts.
// Controls, each of which must be caught (VL_CONTROL=...):
//   wbr      the model's _be register file applies its write before its read
//   wbr3     the model's plain register file applies its write before its read
//   nomask   the model's _be register file writes every byte whatever wmask says
//   mask     the model's plain register file honours a random byte mask
//   late     the model's 1rw edge a cycle late: its data a cycle after the RTL's
//   early    the model's 1rw data compared a cycle ahead of the RTL's: a read
//            sampled a cycle early
//   b2b      the stream sets the 1rw's ce two cycles running once: the RTL's
//            sram_ce_every_other assertion stops the run (check-skel.sh
//            requires its message) and the model counts the violation
// BIST and repair (DA rulings TI-474 to TI-476): u_1rwr (an SRAM over 8 KiB
// of data, so with a spare column), u_rfber and u_rfr take the same stream
// with their BIST and repair pins driven: in phases of 64 cycles, BIST's
// override on or off (its inputs random either way, so an input it fails
// to override differs), the spare row on or off at a row the stream
// favours, the spare column likewise; every word, the spare row and the
// spare column written first. u_1rw, u_rfbe and u_rf leave the pins off,
// the tie-off, and match the model as before. Controls, each caught:
//   norow    the spare row selected, its mux not applied: the model takes
//            rep_row_en as 0 (all three)
//   nocol    the spare column's likewise (u_1rwr)
//   bist-<p> BIST's override not applied to port p: the model takes the
//            functional pin for its bist_ twin (p: ce, we, addr, wdata on
//            the SRAM; re, raddr, we, waddr, wdata, wmask on the register
//            files)
// Scan around the array (Daniel, 2026-11-28): the same three take scan_en
// in phases too (about one in four), with it set rdata the injection flops'
// (the array's read data captured at each edge under scan_en); the other
// three leave it off, the tie-off, bit for bit as before. Control, caught:
//   noscan   the scan injection mux missing: the model takes scan_en as 0
#include "Vvl_sram_top.h"
#include "verilated.h"
#include "sram.h"

#include <cstdio>
#include <cstdlib>
#include <memory>
#include <random>
#include <string>

using ccv::skel::Bits;

namespace {
Bits bits(uint32_t n, uint64_t v) {
  Bits b(n);
  b.set(0, n, v);
  return b;
}
} // namespace

int main(int argc, char **argv) {
  const unsigned long cycles = argc > 1 ? std::strtoul(argv[1], nullptr, 10) : 100000;
  const std::string control = std::getenv("VL_CONTROL") ? std::getenv("VL_CONTROL") : "";
  auto ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  auto m = std::make_unique<Vvl_sram_top>(ctx.get());
  ccv::skel::Sram1rw a(37, 12);
  ccv::skel::Rf1r1w b(56, 10, true);
  ccv::skel::Rf1r1w c(32, 6, control == "mask");
  std::mt19937_64 rng(20261113);
  auto pick = [&](unsigned n) { return unsigned(rng() % n); };
  unsigned long diffs = 0, collide = 0, reads = 0;
  bool pend = false;     // control late: the edge held back a cycle
  ccv::skel::Sram1rw a_late = a;
  bool ce_last = false;  // the 1rw's ce at the last edge
  uint64_t rtl_last = 0; // control early: the RTL's rdata a cycle ago
  m->clk = 0;
  m->eval();
  const unsigned long init = 24;  // 12 words written, every other cycle
  // u_1rwr, u_rfber, u_rfr and their models, on a stream of their own.
  constexpr unsigned ED = 2080, FD = 10, GD = 6;
  ccv::skel::Sram1rw e(37, ED, 32);
  ccv::skel::Rf1r1w f(56, FD, true);
  ccv::skel::Rf1r1w g(32, GD);
  std::mt19937_64 rng2(20261128);
  auto pick2 = [&](unsigned n) { return unsigned(rng2() % n); };
  auto ctl = [&](const char *p) { return control == std::string("bist-") + p; };
  // u_1rwr's fill: every row, then the spare row, column repair off; the
  // same again with it on (the spare column); a write every other cycle.
  const unsigned long init2 = 4 * (ED + 1);
  bool e_last = false;              // u_1rwr's effective ce at the last edge
  bool e_bist = false, e_row = false, e_col = false, f_bist = false, f_row = false;
  bool e_scan = false, f_scan = false, g_scan = false;
  unsigned long n_scan = 0;
  unsigned e_rrow = 0, e_rcol = 0, f_rrow = 0, g_rrow = 0;
  unsigned long n_bist = 0, n_row = 0, n_col = 0;
  if (!e.colRepair()) {
    std::printf("DIFFER: the model's 2080 x 37 SRAM of 32 data bits has no column repair\n");
    return 1;
  }
  for (unsigned long t = 0; t != init2 + cycles; ++t) {
    const bool fill = t < init;      // u_1rw, u_rfbe, u_rf's fill
    // The inputs, the same to both.
    a.ce = fill ? t % 2 == 0 : !ce_last && pick(4) != 0;
    if (control == "b2b" && (t == init + 100 || t == init + 101)) a.ce = true;
    a.we = fill || pick(2);
    a.addr = fill ? unsigned(t / 2) : pick(12);
    a.wdata = bits(37, rng());
    b.we = (fill && t < 10) || (!fill && pick(3) != 0);
    b.waddr = fill ? unsigned(t % 10) : pick(10);
    b.re = !fill && pick(4) != 0;
    b.raddr = !fill && pick(4) == 0 ? b.waddr : pick(10);
    b.wdata = bits(56, rng());
    b.wmask = bits(7, fill ? 0x7f : rng());
    c.we = (fill && t < 6) || (!fill && pick(3) != 0);
    c.waddr = fill ? unsigned(t % 6) : pick(6);
    c.re = !fill && pick(4) != 0;
    c.raddr = !fill && pick(4) == 0 ? c.waddr : pick(6);
    c.wdata = bits(32, rng());
    c.wmask = bits(4, fill ? 0xf : rng());   // read only by control mask
    m->ce = a.ce, m->we = a.we, m->addr = a.addr;
    m->wdata = a.wdata.get(0, 37);
    m->re2 = b.re, m->raddr2 = b.raddr, m->we2 = b.we, m->waddr2 = b.waddr;
    m->wdata2 = b.wdata.get(0, 56), m->wmask2 = uint8_t(b.wmask.get(0, 7));
    m->re3 = c.re, m->raddr3 = c.raddr, m->we3 = c.we, m->waddr3 = c.waddr;
    m->wdata3 = uint32_t(c.wdata.get(0, 32));
    // -- u_1rwr, u_rfber, u_rfr: BIST and repair driven --------------------
    const bool fill2 = t < init2;
    if (!fill2 && (t - init2) % 64 == 0) {
      e_bist = pick2(3) == 0, e_row = pick2(2), e_col = pick2(2);
      f_bist = pick2(3) == 0, f_row = pick2(2);
      e_rrow = pick2(16), e_rcol = pick2(37), f_rrow = pick2(FD), g_rrow = pick2(GD);
      e_scan = pick2(4) == 0, f_scan = pick2(4) == 0, g_scan = pick2(4) == 0;
    }
    auto eaddr = [&] { return pick2(4) == 0 ? e_rrow : pick2(8) == 0 ? pick2(ED) : pick2(16); };
    if (fill2) {
      // Step k of the fill: row k % (ED + 1) (ED: the spare row, via rep_row
      // 0), column repair on in the second half.
      const unsigned k = unsigned(t / 2);
      const bool spare = k % (ED + 1) == ED;
      e.ce = t % 2 == 0, e.we = true, e.addr = spare ? 0 : k % (ED + 1);
      e.wdata = bits(37, rng2());
      e.bist_en = false, e.bist_ce = false, e.bist_we = false, e.bist_addr = 0;
      e.bist_wdata = bits(37, 0);
      e.rep_row_en = spare, e.rep_row = 0;
      e.rep_col_en = k >= ED + 1, e.rep_col = 0;
    } else {
      const bool ok = !e_last;
      e.ce = ok && pick2(4) != 0, e.we = pick2(2), e.addr = eaddr();
      e.wdata = bits(37, rng2());
      e.bist_ce = ok && pick2(4) != 0, e.bist_we = pick2(2), e.bist_addr = eaddr();
      e.bist_wdata = bits(37, rng2());
      e.bist_en = e_bist, e.rep_row_en = e_row, e.rep_row = e_rrow;
      e.rep_col_en = e_col, e.rep_col = e_rcol;
    }
    const bool rf_fill = t < FD + 1 + GD + 1;
    auto rf_in = [&](ccv::skel::Rf1r1w &r, unsigned d, unsigned w, unsigned rrow, bool bist,
                     bool row, unsigned long tt) {
      if (rf_fill) {
        // Every row, then the spare row (rep_row 0), each register file in turn.
        const bool mine = tt <= d;
        r.we = mine, r.waddr = mine && tt < d ? unsigned(tt) : 0, r.re = false, r.raddr = 0;
        r.rep_row_en = mine && tt == d, r.rep_row = 0, r.bist_en = false;
        r.bist_re = r.bist_we = false, r.bist_raddr = r.bist_waddr = 0;
        r.wdata = bits(w, rng2()), r.wmask = bits(w / 8, (1ull << (w / 8)) - 1);
        r.bist_wdata = bits(w, 0), r.bist_wmask = bits(w / 8, 0);
        return;
      }
      auto a = [&] { return pick2(3) == 0 ? rrow : pick2(d); };
      r.we = pick2(3) != 0, r.waddr = a(), r.re = pick2(4) != 0;
      r.raddr = pick2(4) == 0 ? r.waddr : a();
      r.wdata = bits(w, rng2()), r.wmask = bits(w / 8, rng2());
      r.bist_we = pick2(3) != 0, r.bist_waddr = a(), r.bist_re = pick2(4) != 0;
      r.bist_raddr = pick2(4) == 0 ? r.bist_waddr : a();
      r.bist_wdata = bits(w, rng2()), r.bist_wmask = bits(w / 8, rng2());
      r.bist_en = bist, r.rep_row_en = row, r.rep_row = rrow;
    };
    e.scan_en = !fill2 && e_scan;
    f.scan_en = !fill2 && f_scan;
    g.scan_en = !fill2 && g_scan;
    rf_in(f, FD, 56, f_rrow, f_bist, f_row, t);
    rf_in(g, GD, 32, g_rrow, f_bist, f_row, t >= FD + 1 ? t - (FD + 1) : GD + 1);
    m->ce4 = e.ce, m->we4 = e.we, m->addr4 = e.addr, m->wdata4 = e.wdata.get(0, 37);
    m->bist_en4 = e.bist_en, m->bist_ce4 = e.bist_ce, m->bist_we4 = e.bist_we;
    m->bist_addr4 = e.bist_addr, m->bist_wdata4 = e.bist_wdata.get(0, 37);
    m->rep_row_en4 = e.rep_row_en, m->rep_row4 = e.rep_row;
    m->rep_col_en4 = e.rep_col_en, m->rep_col4 = e.rep_col;
    m->re5 = f.re, m->we5 = f.we, m->raddr5 = f.raddr, m->waddr5 = f.waddr;
    m->wdata5 = f.wdata.get(0, 56), m->wmask5 = uint8_t(f.wmask.get(0, 7));
    m->bist_en5 = f.bist_en, m->bist_re5 = f.bist_re, m->bist_we5 = f.bist_we;
    m->bist_raddr5 = f.bist_raddr, m->bist_waddr5 = f.bist_waddr;
    m->bist_wdata5 = f.bist_wdata.get(0, 56), m->bist_wmask5 = uint8_t(f.bist_wmask.get(0, 7));
    m->rep_row_en5 = f.rep_row_en, m->rep_row5 = f.rep_row;
    m->re6 = g.re, m->we6 = g.we, m->raddr6 = g.raddr, m->waddr6 = g.waddr;
    m->wdata6 = uint32_t(g.wdata.get(0, 32));
    m->bist_en6 = g.bist_en, m->bist_re6 = g.bist_re, m->bist_we6 = g.bist_we;
    m->bist_raddr6 = g.bist_raddr, m->bist_waddr6 = g.bist_waddr;
    m->bist_wdata6 = uint32_t(g.bist_wdata.get(0, 32));
    m->rep_row_en6 = g.rep_row_en, m->rep_row6 = g.rep_row;
    m->scan_en4 = e.scan_en, m->scan_en5 = f.scan_en, m->scan_en6 = g.scan_en;
    if (!fill2) {
      n_bist += e.bist_en || f.bist_en;
      n_row += e.rep_row_en && (e.bist_en ? e.bist_ce && e.bist_addr == e.rep_row
                                          : e.ce && e.addr == e.rep_row);
      n_col += e.rep_col_en && (e.bist_en ? e.bist_ce : e.ce);
      n_scan += e.scan_en || f.scan_en || g.scan_en;
    }
    // The controls: the model's view of the pins, where it differs.
    if (control == "norow") e.rep_row_en = f.rep_row_en = g.rep_row_en = false;
    if (control == "nocol") e.rep_col_en = false;
    if (control == "noscan") e.scan_en = f.scan_en = g.scan_en = false;
    if (ctl("ce")) e.bist_ce = e.ce;
    if (ctl("addr")) e.bist_addr = e.addr;
    for (ccv::skel::Rf1r1w *r : {&f, &g}) {
      if (ctl("re")) r->bist_re = r->re;
      if (ctl("raddr")) r->bist_raddr = r->raddr;
      if (ctl("waddr")) r->bist_waddr = r->waddr;
      if (ctl("we")) r->bist_we = r->we;
      if (ctl("wdata")) r->bist_wdata = r->wdata;
      if (ctl("wmask")) r->bist_wmask = r->wmask;
    }
    if (ctl("we")) e.bist_we = e.we;
    if (ctl("wdata")) e.bist_wdata = e.wdata;
    m->eval();
    if (!fill2 && (m->rdata4 != e.rdata().get(0, 37) || m->rdata5 != f.rdata().get(0, 56) ||
                   m->rdata6 != g.rdata().get(0, 32))) {
      if (++diffs <= 3)
        std::printf("cycle %lu: bist/repair rtl %010llx %014llx %08x, model %010llx %014llx "
                    "%08llx\n", t, (unsigned long long)m->rdata4,
                    (unsigned long long)m->rdata5, unsigned(m->rdata6),
                    (unsigned long long)e.rdata().get(0, 37),
                    (unsigned long long)f.rdata().get(0, 56),
                    (unsigned long long)g.rdata().get(0, 32));
    }
    e_last = m->bist_en4 ? m->bist_ce4 : m->ce4;
    // Before the edge: rdata as both hold it.
    if (!fill) {
      const uint64_t ma = (control == "late" ? a_late : a).rdata().get(0, 37);
      const uint64_t ra = control == "early" ? rtl_last : uint64_t(m->rdata);
      if (ra != ma || m->rdata2 != b.rdata().get(0, 56) || m->rdata3 != c.rdata().get(0, 32)) {
        if (++diffs <= 3)
          std::printf("cycle %lu: rtl %010llx %014llx %08llx, model %010llx %014llx %08llx\n",
                      t, (unsigned long long)m->rdata, (unsigned long long)m->rdata2,
                      (unsigned long long)m->rdata3, (unsigned long long)ma,
                      (unsigned long long)b.rdata().get(0, 56),
                      (unsigned long long)c.rdata().get(0, 32));
      }
    }
    rtl_last = m->rdata;
    ce_last = a.ce;
    collide += b.re && b.we && b.raddr == b.waddr;
    collide += c.re && c.we && c.raddr == c.waddr;
    reads += a.ce && !a.we;
    // The edge.
    m->clk = 1;
    m->eval();
    m->clk = 0;
    m->eval();
    if (control == "nomask" && b.we) b.wmask = bits(7, 0x7f);
    if (control == "late") {
      if (pend) a_late.edge();
      a_late.ce = a.ce, a_late.we = a.we, a_late.addr = a.addr;
      a_late.wdata = a.wdata;
      pend = true;
    }
    a.edge();
    auto rf_edge = [](ccv::skel::Rf1r1w &r, bool wbr) {
      if (!wbr) return r.edge();
      const bool re = r.re;
      r.re = false;
      r.edge();
      r.re = re, r.we = false;
      r.edge();
    };
    rf_edge(b, control == "wbr");
    rf_edge(c, control == "wbr3");
    e.edge();
    f.edge();
    g.edge();
  }
  m->final();
  const uint64_t viol = a.violations() + e.violations();
  std::printf("%s cycles=%lu reads=%lu same-word=%lu diffs=%lu violations=%llu "
              "bist=%lu spare-row=%lu spare-col=%lu scan=%lu\n",
              diffs || viol ? "DIFFER" : "agree", cycles, reads, collide, diffs,
              (unsigned long long)viol, n_bist, n_row, n_col, n_scan);
  return diffs || viol ? 1 : 0;
}
