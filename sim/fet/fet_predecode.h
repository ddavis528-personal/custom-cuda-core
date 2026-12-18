//===-- fet_predecode.h - FET's predecode, from the ISA's encodings -------===//
//
// What D needs from an instruction's first bytes, and nothing more (FET F1,
// F5): its length, its fet_kind, its decode-queue slot count (TI-46 (b)),
// and a jump's offset. Written from ISA v1.9 at the pinned compiler snapshot
// (docs/isa-v1.9-operation-map-and-encoding.md): section 2 for the length
// and the format tag, section 3 for Formats E, K, D, M and I.
//
// Nothing in either repo maps bytes to an ops.json row, so FET decodes the
// few fields it needs itself, as its RTL will. The block wrapper checks every
// fetched instruction's kind and slots against the oracle record's opcode
// row (check side only); a drift fails there.
//===----------------------------------------------------------------------===//
#ifndef CCV_FET_PREDECODE_H
#define CCV_FET_PREDECODE_H

#include <cstdint>

namespace ccv {
namespace fet {

/// fet_kind (TI-836's names, ops.json at TI's 59caf4841).
enum class Kind : uint8_t { None, Branch, Jump, Ret, BarWait, TimedWait, Exit, Chwidth };
const char *kindName(Kind k);

struct Pre {
  unsigned bytes = 0;   ///< 2, 4 or 6
  Kind kind = Kind::None;
  unsigned slots = 1;   ///< decode-queue slots DEC cracks it into
  int64_t off = 0;      ///< a jump's or branch's signed halfword offset
  /// The length code as ccv_fet_dec_instr's `length` carries it: bytes / 2 - 1.
  unsigned lenCode() const { return bytes / 2 - 1; }
};

/// Bits [1:0] of the first halfword give the length (ISA section 2).
inline unsigned lengthOf(uint16_t first) {
  switch (first & 3u) {
  case 0: return 4;
  case 3: return 6;
  default: return 2;
  }
}

/// Predecode an instruction whose first bytes are `w`, little-endian, at
/// least lengthOf(w) bytes valid. `brk` names a negative control.
Pre predecode(uint64_t w, const char *brk = "");

} // namespace fet
} // namespace ccv

#endif
