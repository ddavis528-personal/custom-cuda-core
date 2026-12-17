//===-- dec_decode.h - DEC's decode of an instruction word ------*- C++ -*-===//
//
// D11 (1), D12 (1)-(2): DEC decodes the word FET delivered, from TI's
// generated table (kOpEnc, encOfWord, encField; TI-855/856), never from
// ccv-sim's record. The record is for checks only (CLAUDE.md, the swap
// boundary): checkAgainst() compares what the word decodes to with what
// ccv-sim ran.
//
// Each operand's role (register read or written, qualifier, immediate and
// its sign) comes from kOpEncOpnds (dec_opnd.h), parallel to kOpEnc. Until
// gen-ops emits those roles itself, sim/dec/opnd-stopgap.py writes it from
// the same CCV.json (EI row to TI).
//
// Not yet here, each waiting on gen-ops:
//   - an operand outside its allowed range (D12 (2)-(3): fence scope 3-7,
//     barrier ID 16-63): the ranges column and ccv_op_legal. srd's
//     selector 8-15 needs nothing, since its value is in the rows' masks and
//     such a word matches no row;
//   - D12 (10)'s unclaimed-record assertion: their masks and values.
//===----------------------------------------------------------------------===//
#ifndef CCV_DEC_DECODE_H
#define CCV_DEC_DECODE_H

#include "stub.h"

#include <string>
#include <vector>

namespace ccv {
namespace skel {
namespace decw {

/// A word decoded: its table entry and row, and its operands by role, each
/// list in the record's operand order (ccv-sim's imms and quals are too).
struct Decoded {
  const OpEnc *enc = nullptr;
  const OpInfo *op = nullptr;   ///< null: F-ILLEGAL
  unsigned len = 0;             ///< bytes, FET's
  std::string why;              ///< why it is illegal
  std::vector<unsigned> gin;    ///< GPRs read, a tied input as its field
  int gdst = -1, pdst = -1;     ///< GPR and predicate written
  std::vector<unsigned> quals;  ///< qualifier fields: [1:0] index, [2] negate
  std::vector<int64_t> imms;    ///< immediates, sign-extended where signed
  /// The source registers in src_arch order (srcRegs' rules, from fields).
  std::vector<unsigned> src;
  bool src_ok = true;
};

/// The word's low `len` bytes, first byte lowest, against kOpEnc. A word
/// that matches no row, or a row of another length, is F-ILLEGAL.
/// `brk` names a negative control (the kernel's --break): dec-no-sext reads
/// every immediate unsigned, dec-swap-src swaps the first two GPRs read.
/// checkAgainst() must name each.
Decoded decodeWord(uint64_t word, unsigned len, const std::string &brk = {});

/// A uop and its sub-id (a crack's k, kUidSubLsb; 0 otherwise).
struct Uop {
  Bits bits;
  unsigned sub = 0;
};
struct Built {
  std::vector<Uop> uops;
  bool pair = false;
  std::vector<std::string> errs;   ///< model failures
};

/// The uops a legal instruction decodes to, from its fields and FET's
/// message `f` (ccv_fet_dec_instr): one, a pair (Format M), or a crack
/// (chwidth.multi, ld.pred/st.pred: one per register of the mask).
Built buildUops(const Decoded &d, const Bits &f, const Ch &c);

/// Where the word's decode differs from what ccv-sim ran: each is a model
/// failure (D11 (1)). Empty when they agree.
std::vector<std::string> checkAgainst(const Decoded &d, const Record &r);

/// The slots FET counted for a decoded row (slotsOf, from fields).
unsigned slotsOfDecoded(const Decoded &d);

}  // namespace decw
}  // namespace skel
}  // namespace ccv

#endif
