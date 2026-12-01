//===-- sram_test.cpp - the SRAM macros' cycle model, alone --------*- C++ -*-===//
//
// sram.h's three macros against their contract (rtl/macro/, AR's register
// rev 344, DA tab rev 123, MA-16; byte enables, Daniel, 2026-11-17),
// directed, cycle by cycle:
//   1rw   a read's data appears two cycles after the edge that samples it
//         (not one), and holds until the next read's; a write reads nothing,
//         leaves rdata alone and replaces the whole word (no byte enables);
//         !ce does nothing; ce every other cycle counts no violation
//   rf    a read of the word written at the same edge returns the OLD word
//         (read before write), the new one at the next read; a read and a
//         write of different words in one cycle both happen; the plain rf
//         writes whole words whatever wmask holds, the _be one only the
//         bytes wmask selects.
// Its controls, each of which must fail the property it guards:
//   wbr      a write-before-read 1r1w (the write applied first): the
//            same-edge read returns the new word
//   nomask   the _be rf writes every byte whatever wmask says: a masked
//            byte changes
//   mask     the plain rf honours a byte mask: an unselected byte is kept
//   early    rdata sampled a cycle early: the read's data is not there
//   b2b      ce two cycles running: counted as a violation
// Test and repair (DA rulings TI-474 to TI-476), directed:
//   bist     BIST's override takes every input from its bist_ twin: a write
//            through it lands at bist_addr, not addr, and a read returns it
//   row      the spare row takes word rep_row's writes and reads; the
//            array's row keeps its word, read again once the repair is off
//   col      on an SRAM over 8 KiB of data, the spare column takes bit
//            rep_col likewise; an SRAM of 8 KiB has none
// Error injection and SECDED (the SRAM model's own; TI-475 (4)): a block
// model's array, an Sram1rw of (72,64) words encoded and decoded with
// secded.h, read back under CCV_SRAM_ECC_INJECT's single errors, every one
// corrected (its bin sram_ecc_fix) and the data exact; and the double-error
// test, CCV_SRAM_ECC_INJECT_BITS=2, every injected read detected (ded),
// none taken as corrected. Their controls: with no injection the bin stays
// empty (noinject), and the raw word taken uncorrected differs (rawread).
// The lockstep against the Verilated RTL is test/vl/vl_sram_tb.cpp.
// Prints one line; exits 0 when every check and every control holds.
//===----------------------------------------------------------------------===//
#include "sram.h"
#include "secded.h"

#include <cstdio>

using namespace ccv::skel;

namespace {

Bits word(uint32_t w, uint64_t v) {
  Bits b(w);
  b.set(0, w > 64 ? 64 : w, v);
  if (w > 64) b.set(w - 32, 32, v >> 7);
  return b;
}
Bits ones(uint32_t n) {
  Bits b(n);
  for (uint32_t i = 0; i != n; ++i) b.setBit(i, true);
  return b;
}

// The 1r1w's edge, its write applied before its read: control wbr.
void edgeWbr(Rf1r1w &m) {
  const bool re = m.re;
  m.re = false;
  m.edge();
  m.re = re;
  const bool we = m.we;
  m.we = false;
  m.edge();
  m.we = we;
}

} // namespace

int main() {
  int bad = 0, checks = 0;
  auto expect = [&](bool c, const char *what) {
    ++checks;
    if (!c) {
      std::printf("sram_test: FAIL %s\n", what);
      ++bad;
    }
  };
  const uint32_t W = 128, D = 8;

  // -- 1rw: every other cycle, a read's data two edges on -----------------
  {
    Sram1rw m(W, D);
    const Bits A = word(W, 0xa0a0a0a0a0a0a0a0ull), B = word(W, 0xb1b1b1b1b1b1b1b1ull);
    // Cycle 0: write A at 3; cycle 1 idle; cycle 2: write B at 5; cycle 3 idle.
    m.ce = m.we = true, m.addr = 3, m.wdata = A;
    m.edge();
    m.ce = false;
    m.edge();
    m.ce = true, m.addr = 5, m.wdata = B;
    m.edge();
    m.ce = false;
    m.edge();
    expect(!m.rdata().any(), "1rw: a write reads nothing");
    // Cycle 4: read 3. Its data is there only after the edge after next.
    m.ce = true, m.we = false, m.addr = 3;
    const Bits before = m.rdata();
    m.edge();
    const Bits one = m.rdata();     // a cycle after the sampling edge
    m.ce = false;
    m.edge();
    expect(before != A && one != A && m.rdata() == A,
           "1rw: read data two cycles after the edge that samples it, not one");
    // Control early: the same read sampled a cycle early misses its word.
    expect(one != m.rdata(), "control early: data sampled a cycle early differs");
    // Idle, then a write (not to 3): rdata holds through both.
    m.addr = 5;
    m.edge();
    expect(m.rdata() == A, "1rw: !ce holds rdata");
    m.ce = m.we = true, m.addr = 3, m.wdata = word(W, 0x5a);
    m.edge();
    m.ce = false;
    m.edge();
    expect(m.rdata() == A, "1rw: a write leaves rdata alone");
    // Read 3 back: the whole word replaced.
    m.ce = true, m.we = false;
    m.edge();
    m.ce = false;
    m.edge();
    expect(m.rdata() == word(W, 0x5a), "1rw: a write replaces the whole word");
    // !ce with we: nothing written.
    m.we = true, m.addr = 5, m.wdata = word(W, 0);
    m.edge();
    m.ce = true, m.we = false;
    m.edge();
    m.ce = false;
    m.edge();
    expect(m.rdata() == B, "1rw: !ce writes nothing");
    expect(m.violations() == 0, "1rw: every other cycle counts no violation");
    // Control b2b: ce two cycles running is counted, once per offending edge.
    m.ce = true, m.we = false, m.addr = 3;
    m.edge();
    m.edge();
    m.edge();
    expect(m.violations() == 2, "control b2b: ce set two cycles running is a violation");
  }

  // -- rf_1r1w and rf_1r1w_be: read before write ------------------------------
  for (int be = 0; be != 2; ++be)
  for (int wbr = 0; wbr != 2; ++wbr) {
    Rf1r1w m(W, D, be);
    auto edge = [&] { wbr ? edgeWbr(m) : m.edge(); };
    m.wmask = ones(W / 8);
    m.we = true, m.waddr = 2, m.wdata = word(W, 0x1111);
    edge();
    // The same edge reads 2 and writes it: the old word comes back.
    m.re = true, m.raddr = 2, m.we = true, m.waddr = 2, m.wdata = word(W, 0x2222);
    edge();
    const bool old = m.rdata() == word(W, 0x1111);
    if (!wbr)
      expect(old, "rf: a read of the word written at the same edge is the old word");
    else
      expect(!old, "control wbr: a write-before-read model returns the new word");
    // The next read sees the write; a write elsewhere at the same edge.
    m.we = true, m.waddr = 6, m.wdata = word(W, 0x6666);
    edge();
    if (!wbr) {
      expect(m.rdata() == word(W, 0x2222), "rf: the next read sees the write");
      m.we = false, m.raddr = 6;
      edge();
      expect(m.rdata() == word(W, 0x6666), "rf: a read and a write of different words");
      m.re = false, m.raddr = 2;
      edge();
      expect(m.rdata() == word(W, 0x6666), "rf: no read holds rdata");
    }
  }

  // -- byte enables: the _be rf's alone (Daniel, 2026-11-17) -----------------
  {
    Bits mask(W / 8);
    mask.setBit(0, true), mask.setBit(W / 8 - 1, true);
    const Bits A = word(W, 0xa0a0a0a0a0a0a0a0ull);
    Bits want = A;
    want.set(0, 8, 0), want.set(W - 8, 8, 0);
    Bits got[2];
    for (int be = 0; be != 2; ++be) {
      Rf1r1w m(W, D, be);
      m.wmask = ones(W / 8);
      m.we = true, m.waddr = 4, m.wdata = A;
      m.edge();
      m.wmask = mask, m.wdata = word(W, 0);
      m.edge();
      m.we = false, m.re = true, m.raddr = 4;
      m.edge();
      if (be)
        expect(m.rdata() == want, "rf_be: wmask writes only its bytes");
      else
        expect(m.rdata() == word(W, 0), "rf: a write replaces the whole word, wmask unread");
      got[be] = m.rdata();
    }
    // Control nomask: the _be write with every byte written.
    Bits all = A;
    sram_detail::writeBytes(all, word(W, 0), ones(W / 8));
    expect(all != want, "control nomask: ignoring wmask changes the word");
    // Control mask: the same writes to a plain rf that honoured the mask
    // (the _be model) read back otherwise.
    expect(got[0] != got[1], "control mask: a byte-masked plain rf keeps a byte");
  }

  // -- BIST's override, the spare row and the spare column -------------------
  {
    // An Sram1rw cycle: set the inputs with f, edge, then an idle edge.
    auto step = [](Sram1rw &m, auto f) {
      f(m);
      m.edge();
      m.ce = m.bist_ce = false;
      m.edge();
    };
    auto wr = [&](Sram1rw &m, uint32_t a, const Bits &v) {
      step(m, [&](Sram1rw &x) { x.ce = x.we = true, x.addr = a, x.wdata = v; });
    };
    auto rd = [&](Sram1rw &m, uint32_t a) {
      step(m, [&](Sram1rw &x) { x.ce = true, x.we = false, x.addr = a; });
      return m.rdata();
    };
    const uint32_t BW = 72, BD = 1024;   // 8 KiB of data: no spare column
    Sram1rw m(BW, BD, 64), big(BW, 2048, 64);
    expect(!m.colRepair() && big.colRepair(),
           "col: an SRAM of 8 KiB has no spare column, one of 16 KiB has");
    const Bits A = word(BW, 0xaaaa), B = word(BW, 0xbbbb), C = word(BW, 0xcccc);
    for (uint32_t a : {3u, 7u}) wr(m, a, A);
    // BIST: a write through the override at 7, the functional pins at 3.
    step(m, [&](Sram1rw &x) {
      x.ce = x.we = true, x.addr = 3, x.wdata = C;
      x.bist_en = x.bist_ce = x.bist_we = true, x.bist_addr = 7, x.bist_wdata = B;
    });
    m.bist_en = false;
    expect(rd(m, 7) == B && rd(m, 3) == A, "bist: the override writes bist_wdata at bist_addr");
    m.bist_en = true, m.bist_we = false, m.bist_addr = 7, m.addr = 3;
    step(m, [&](Sram1rw &x) { x.bist_ce = true, x.ce = true, x.we = true; });
    expect(m.rdata() == B, "bist: the override reads at bist_addr, a read whatever we says");
    m.bist_en = false;
    // The spare row at 3: a write goes there, the array's row keeps A.
    m.rep_row_en = true, m.rep_row = 3;
    wr(m, 3, C);
    expect(rd(m, 3) == C, "row: the spare row takes rep_row's write and read");
    m.rep_row_en = false;
    expect(rd(m, 3) == A, "row: the array's row is untouched under the repair");
    // Control row: the mux not applied reads the array's row.
    expect(rd(m, 3) != C, "control row: without the mux, the spare row's word is lost");
    // The spare column at bit 5 of the 16 KiB SRAM.
    wr(big, 9, A);
    big.rep_col_en = true, big.rep_col = 5;
    Bits flip = A;
    flip.setBit(5, !A.bit(5));
    wr(big, 9, flip);
    expect(rd(big, 9) == flip, "col: the spare column takes bit rep_col's write and read");
    big.rep_col_en = false;
    expect(rd(big, 9) == A, "col: the array's column is untouched under the repair");
  }

  // -- error injection under SECDED: single corrected, double detected -------
  {
    const uint32_t K = 64, D2 = 64;
    const Secded code(K);
    const uint32_t W2 = K + code.checkBits();
    auto run = [&](unsigned every, unsigned nbits, bool raw, unsigned &fix, unsigned &ded,
                   unsigned &wrong) {
      Sram1rw m(W2, D2, K);
      m.inject_every = every, m.inject_bits = nbits;
      std::vector<Bits> data;
      for (uint32_t a = 0; a != D2; ++a) {
        Bits d = word(K, 0x9e3779b97f4a7c15ull * (a + 1));
        data.push_back(d);
        Bits wd(W2);
        wd.set(0, K, d.get(0, K));
        wd.set(K, code.checkBits(), code.encode(d));
        m.ce = m.we = true, m.addr = a, m.wdata = wd;
        m.edge();
        m.ce = false;
        m.edge();
      }
      fix = ded = wrong = 0;
      for (unsigned pass = 0; pass != 3; ++pass)
        for (uint32_t a = 0; a != D2; ++a) {
          m.ce = true, m.we = false, m.addr = a;
          m.edge();
          m.ce = false;
          m.edge();
          Bits d(K);
          d.set(0, K, m.rdata().get(0, K));
          const auto r = code.decode(d, uint32_t(m.rdata().get(K, code.checkBits())));
          fix += r.sec, ded += r.ded;            // r.sec: the bin sram_ecc_fix
          wrong += !r.ded && (raw ? d : r.q) != data[a];
        }
      return m.injected();
    };
    unsigned fix, ded, wrong;
    const uint64_t n1 = run(7, 1, false, fix, ded, wrong);
    expect(n1 > 20 && fix == n1 && ded == 0 && wrong == 0,
           "ecc: every single injected error corrected, the data exact (sram_ecc_fix)");
    const unsigned sram_ecc_fix = fix;
    run(0, 1, false, fix, ded, wrong);
    expect(fix == 0, "control noinject: with no injection the bin stays empty");
    run(7, 1, true, fix, ded, wrong);
    expect(wrong > 0, "control rawread: the uncorrected word differs");
    const uint64_t n2 = run(5, 2, false, fix, ded, wrong);
    expect(n2 > 20 && ded == n2 && fix == 0 && wrong == 0,
           "ecc double: every double error detected (ded), none taken as corrected");
    std::printf("sram_test: injection %llu single (sram_ecc_fix=%u), %llu double (ded=%u)\n",
                (unsigned long long)n1, sram_ecc_fix, (unsigned long long)n2, ded);
  }

  if (!bad)
    std::printf("sram_test: 1rw every other cycle, read two cycles after, held, "
                "whole words, no read on a write; rf_1r1w and _be read before write, "
                "only _be byte-masked; BIST's override, the spare row and column; single "
                "errors corrected, double detected (%d checks); controls wbr, nomask, mask, "
                "early, b2b, row, noinject, rawread caught\n", checks);
  return bad ? 1 : 0;
}
