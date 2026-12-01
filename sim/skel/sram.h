//===-- sram.h - the array macros' cycle model      ----------------*- C++ -*-===//
//
// The C++ host's view of rtl/macro/ccv_common_sram_1rw.sv,
// ccv_common_rf_1r1w.sv and ccv_common_rf_1r1w_be.sv (AR's register rev
// 344; DA tab rev 123 and MA-16; byte enables, Daniel, 2026-11-17;
// docs/rtl-coding-style.md, "Hard macros"), cycle for cycle, for a block
// model that keeps an array as its RTL will: behind a macro's ports, its
// index flopped at the macro's edge.
//
// A cycle is: set the inputs, read rdata() (the value since the last edge),
// then edge(). Every input is sampled at the edge, as the macro's input
// register does it, so an edge's effect is visible only after it:
//   Sram1rw   ce && we: write the whole word (no read that cycle; an SRAM
//             has no byte enables);
//             ce && !we: rdata is word addr after the NEXT edge (two cycles:
//             the bank is busy in between); !ce: nothing. ce is never set
//             two cycles running (DA tab rev 123): each time it is, the
//             model counts a violation (violations()), as the RTL's
//             sram_ce_every_other assertion fires.
//   Rf1r1w    a register file, every cycle: we: write; re: rdata is word
//             raddr after the edge, as it stood BEFORE this edge's write
//             (read before write). Rf1r1w(w, d) writes whole words, as
//             ccv_common_rf_1r1w; Rf1r1w(w, d, true) only the bytes
//             wmask selects, as ccv_common_rf_1r1w_be.
// rdata holds the last word read when there is no read, as the RTL's. An
// unwritten word reads as zero here and as whatever the simulator gives in
// RTL; a lockstep check writes before it reads (sram_test.cpp).
//
// W is in bits, a multiple of 8 with byte enables; wmask has a bit per
// byte, byte 0 in bit 0, and is read only with byte enables.
// Data is Bits (bits.h): bit i of a word is bit i of the RTL's vector.
//
// Test and repair, as the RTL's (DA rulings TI-474 to TI-476;
// docs/rtl-coding-style.md, "Array test and repair"): bist_en takes every
// functional input from its bist_ twin; rep_row_en sends every access to
// word rep_row to the spare row, the array's row untouched; on an SRAM over
// CCV_MACRO_COL_REPAIR_BYTES of data (Sram1rw(w, d, dataW)), rep_col_en
// takes bit rep_col of every word from the spare column, the array's
// column untouched. All of them zero (the tie-off) is the macro without
// them. test/vl/vl_sram_tb.cpp holds both to the RTL with them driven.
//
// Scan around the array, as the RTL's (Daniel, 2026-11-28; "Array test and
// repair"): scan_en, tied off (false) in mission mode, where the model is
// what it was without it. Each edge with scan_en set captures the array's
// read data, as it stood before the edge, into the injection flops (inj_),
// and while scan_en is set rdata() is theirs, the wrapper's 2:1 mux. The
// shadow flops on the inputs feed only the scan chain, which no model reads.
// test/vl/vl_sram_tb.cpp holds both to the RTL with scan_en driven.
//
// Error injection (DA ruling TI-475 (4); the SRAM model's own): with
// CCV_SRAM_ECC_INJECT=N, every Nth read an Sram1rw delivers comes with
// CCV_SRAM_ECC_INJECT_BITS bits flipped (1, the default: a single error the
// block's SECDED corrects; 2: a double error it detects), counted in
// injected(). A block model behind Sram1rw decodes with secded.h, as its
// RTL will, and counts a correction in its bin sram_ecc_fix
// (sram_test.cpp's ECC section is that model, alone).
//===----------------------------------------------------------------------===//
#ifndef CCV_SKEL_SRAM_H
#define CCV_SKEL_SRAM_H

#include "bits.h"
#include "ccv_params.h"

#include <cassert>
#include <cstdint>
#include <cstdlib>
#include <vector>

namespace ccv {
namespace skel {

namespace sram_detail {
/// Bytes of `src` into `dst` where `mask` (a bit per byte) is set.
inline void writeBytes(Bits &dst, const Bits &src, const Bits &mask) {
  assert(dst.size() == src.size() && mask.size() * 8 == dst.size());
  for (uint32_t b = 0; b != mask.size(); ++b)
    if (mask.bit(b)) dst.set(b * 8, 8, src.get(b * 8, 8));
}
} // namespace sram_detail

/// The injection knobs (CCV_SRAM_ECC_INJECT, _BITS), read once.
inline unsigned sramEnv(const char *n, unsigned dflt) {
  const char *v = std::getenv(n);
  return v && *v ? unsigned(std::strtoul(v, nullptr, 0)) : dflt;
}

/// One port, every other cycle at most: a write, or a read whose data
/// arrives two edges on.
class Sram1rw {
public:
  /// dataW: the data bits of a word (the RTL's DATA_W), which decide column
  /// repair; 0 takes w.
  Sram1rw(uint32_t w, uint32_t d, uint32_t dataW = 0)
      : w_(w), colRepair_(uint64_t(dataW ? dataW : w) * d >
                          uint64_t(ccv::kMacroColRepairBytes) * 8),
        mem_(d + 1, Bits(w)), scol_(d + 1, false), rdata_(w), inj_(w) {
    assert(w >= 1 && d >= 2);
  }
  uint32_t width() const { return w_; }
  uint32_t depth() const { return uint32_t(mem_.size() - 1); }
  bool colRepair() const { return colRepair_; }

  // The inputs, as the pins hold them this cycle.
  bool ce = false, we = false;
  uint32_t addr = 0;
  Bits wdata;
  // BIST and repair (zero: tied off).
  bool bist_en = false, bist_ce = false, bist_we = false;
  uint32_t bist_addr = 0;
  Bits bist_wdata;
  bool rep_row_en = false, rep_col_en = false;
  uint32_t rep_row = 0, rep_col = 0;
  // Scan (false: tied off).
  bool scan_en = false;

  /// Injection: every Nth read delivered with `bits` bits flipped (0: none).
  unsigned inject_every = sramEnv("CCV_SRAM_ECC_INJECT", 0);
  unsigned inject_bits = sramEnv("CCV_SRAM_ECC_INJECT_BITS", 1);

  const Bits &rdata() const { return scan_en ? inj_ : rdata_; }
  /// Edges that sampled ce set the cycle after one that did.
  uint64_t violations() const { return violations_; }
  /// Reads delivered with bits flipped.
  uint64_t injected() const { return injected_; }

  void edge() {
    // Scan: the injection flops take the array's read data first.
    if (scan_en) inj_ = rdata_;
    // A read sampled at the last edge delivers its word at this one, as
    // the array stood before this edge's write (the RTL's nonblocking read).
    if (pend_) deliver();
    pend_ = false;
    const bool e_ce = bist_en ? bist_ce : ce;
    const bool e_we = bist_en ? bist_we : we;
    const uint32_t e_addr = bist_en ? bist_addr : addr;
    violations_ += e_ce && ceLast_;
    ceLast_ = e_ce;
    if (!e_ce) return;
    assert(e_addr < depth());
    assert(!rep_col_en || (colRepair_ && rep_col < w_));
    const uint32_t row = rep_row_en && e_addr == rep_row ? depth() : e_addr;
    const bool col = colRepair_ && rep_col_en;
    if (e_we) {
      const Bits &wd = bist_en ? bist_wdata : wdata;
      assert(wd.size() == w_);
      const bool keep = col ? mem_[row].bit(rep_col) : false;
      mem_[row] = wd;
      if (col) {
        mem_[row].setBit(rep_col, keep);    // the array's column is not written
        scol_[row] = wd.bit(rep_col);
      }
    } else {
      pend_ = true;
      prow_ = row, pcol_on_ = col, pcol_ = rep_col;
    }
  }

private:
  void deliver() {
    rdata_ = mem_[prow_];
    if (pcol_on_) rdata_.setBit(pcol_, scol_[prow_]);
    if (inject_every && ++reads_ % inject_every == 0) {
      // Distinct bits, spread over the word, data and check bits alike.
      const uint32_t b0 = uint32_t((reads_ / inject_every * 7) % w_);
      for (unsigned i = 0; i != inject_bits && i != w_; ++i) {
        const uint32_t b = (b0 + i * (w_ / 2 ? w_ / 2 : 1) + i) % w_;
        rdata_.setBit(b, !rdata_.bit(b));
      }
      ++injected_;
    }
  }

  uint32_t w_;
  bool colRepair_;
  std::vector<Bits> mem_;     // the D rows, then the spare row
  std::vector<bool> scol_;    // the spare column, a bit a row (the spare's too)
  Bits rdata_;
  Bits inj_;                  // the scan injection flops
  bool pend_ = false, ceLast_ = false, pcol_on_ = false;
  uint32_t prow_ = 0, pcol_ = 0;
  uint64_t violations_ = 0, reads_ = 0, injected_ = 0;
};

/// A register file: a read port and a write port on one clock, each every
/// cycle, read before write; byte enables only if `byteEn`.
class Rf1r1w {
public:
  Rf1r1w(uint32_t w, uint32_t d, bool byteEn = false)
      : w_(w), byteEn_(byteEn), mem_(d + 1, Bits(w)), rdata_(w), inj_(w) {
    assert(d >= 2 && (!byteEn || w % 8 == 0));
  }
  bool byteEnables() const { return byteEn_; }
  uint32_t width() const { return w_; }
  uint32_t depth() const { return uint32_t(mem_.size() - 1); }

  bool re = false, we = false;
  uint32_t raddr = 0, waddr = 0;
  Bits wdata, wmask;
  // BIST and repair (zero: tied off).
  bool bist_en = false, bist_re = false, bist_we = false;
  uint32_t bist_raddr = 0, bist_waddr = 0;
  Bits bist_wdata, bist_wmask;
  bool rep_row_en = false;
  uint32_t rep_row = 0;
  // Scan (false: tied off).
  bool scan_en = false;

  const Bits &rdata() const { return scan_en ? inj_ : rdata_; }

  void edge() {
    // Scan: the injection flops take the array's read data first.
    if (scan_en) inj_ = rdata_;
    const bool e_re = bist_en ? bist_re : re, e_we = bist_en ? bist_we : we;
    const uint32_t e_raddr = bist_en ? bist_raddr : raddr;
    const uint32_t e_waddr = bist_en ? bist_waddr : waddr;
    // The read first: it sees the word as it stood before this edge.
    if (e_re) {
      assert(e_raddr < depth());
      rdata_ = mem_[row(e_raddr)];
    }
    if (e_we) {
      const Bits &wd = bist_en ? bist_wdata : wdata;
      assert(e_waddr < depth() && wd.size() == w_);
      if (byteEn_)
        sram_detail::writeBytes(mem_[row(e_waddr)], wd, bist_en ? bist_wmask : wmask);
      else
        mem_[row(e_waddr)] = wd;
    }
  }

private:
  uint32_t row(uint32_t a) const { return rep_row_en && a == rep_row ? depth() : a; }

  uint32_t w_;
  bool byteEn_;
  std::vector<Bits> mem_;     // the D rows, then the spare row
  Bits rdata_;
  Bits inj_;                  // the scan injection flops
};

} // namespace skel
} // namespace ccv

#endif // CCV_SKEL_SRAM_H
